package com.example.netsa_mobile

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.util.Locale
import java.util.UUID

class VoiceAssistantBridge(private val context: Context) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    var eventSink: EventChannel.EventSink? = null

    private var speechRecognizer: SpeechRecognizer? = null
    private var mediaRecorder: MediaRecorder? = null
    private var recordedFile: File? = null
    private var amplitudeRunnable: Runnable? = null

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeakText: String? = null
    private var pendingSpeakLang: String? = null
    private var mediaPlayer: MediaPlayer? = null

    fun hasMicPermission(): Boolean =
        ContextCompat.checkSelfPermission(
            appContext,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED

    fun startListening(language: String, preferRecorder: Boolean = false): Map<String, Any?> {
        if (!hasMicPermission()) {
            return mapOf("started" to false, "error" to "Microphone permission required.")
        }

        stopListeningInternal(emitCancel = false)

        // Android's SpeechRecognizer lacks Afaan Oromoo / Tigrinya on most devices;
        // record directly for backend /api/ai/voice/transcribe for om/ti.
        val supportsLiveSpeech = language == "en" || language == "am"
        val recognizerAvailable =
            !preferRecorder && supportsLiveSpeech && SpeechRecognizer.isRecognitionAvailable(appContext)
        if (recognizerAvailable) {
            mainHandler.post { startSpeechRecognizer(language) }
            return mapOf("started" to true, "mode" to "speech_recognizer")
        }

        val startedRecorder = startAudioRecorder()
        return if (startedRecorder) {
            mapOf("started" to true, "mode" to "recorder")
        } else {
            mapOf("started" to false, "error" to "Could not access microphone.")
        }
    }

    fun stopListening(): Map<String, Any?> {
        if (mediaRecorder != null) {
            val filePath = stopAudioRecorder(keepFile = true)
            return if (filePath != null) {
                emit(mapOf("type" to "recorded_file", "path" to filePath))
                mapOf("stopped" to true, "mode" to "recorder", "path" to filePath)
            } else {
                mapOf("stopped" to false, "error" to "No recorded audio.")
            }
        }
        mainHandler.post {
            runCatching { speechRecognizer?.stopListening() }
        }
        return mapOf("stopped" to true, "mode" to "speech_recognizer")
    }

    fun cancelListening() {
        stopListeningInternal(emitCancel = true)
    }

    fun speakText(text: String, language: String) {
        val clean = text.trim()
        if (clean.isEmpty()) return
        stopSpeaking()
        mainHandler.post {
            if (tts == null) {
                pendingSpeakText = clean
                pendingSpeakLang = language
                tts = TextToSpeech(appContext) { status ->
                    ttsReady = status == TextToSpeech.SUCCESS
                    if (ttsReady) {
                        configureTtsListener()
                        val queuedText = pendingSpeakText
                        val queuedLang = pendingSpeakLang ?: language
                        pendingSpeakText = null
                        pendingSpeakLang = null
                        if (!queuedText.isNullOrEmpty()) {
                            speakWithTts(queuedText, queuedLang)
                        }
                    } else {
                        emit(mapOf("type" to "tts_error", "message" to "Device speech engine unavailable."))
                    }
                }
            } else if (ttsReady) {
                speakWithTts(clean, language)
            } else {
                pendingSpeakText = clean
                pendingSpeakLang = language
            }
        }
    }

    fun playAudioUrl(url: String) {
        stopSpeaking()
        mainHandler.post {
            runCatching {
                val player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                            .build(),
                    )
                    setDataSource(url)
                    setOnPreparedListener {
                        emit(mapOf("type" to "tts_start"))
                        it.start()
                    }
                    setOnCompletionListener {
                        emit(mapOf("type" to "tts_done"))
                        releasePlayer()
                    }
                    setOnErrorListener { _, _, _ ->
                        emit(mapOf("type" to "tts_error", "message" to "Could not play voice audio."))
                        releasePlayer()
                        true
                    }
                    prepareAsync()
                }
                mediaPlayer = player
            }.onFailure {
                emit(mapOf("type" to "tts_error", "message" to (it.message ?: "Audio playback failed.")))
            }
        }
    }

    fun stopSpeaking() {
        mainHandler.post {
            pendingSpeakText = null
            pendingSpeakLang = null
            runCatching { tts?.stop() }
            releasePlayer()
            emit(mapOf("type" to "tts_done"))
        }
    }

    fun dispose() {
        stopListeningInternal(emitCancel = false)
        mainHandler.post {
            releasePlayer()
            runCatching {
                tts?.stop()
                tts?.shutdown()
            }
            tts = null
            ttsReady = false
        }
    }

    private fun startSpeechRecognizer(language: String) {
        runCatching { speechRecognizer?.destroy() }
        val recognizer = SpeechRecognizer.createSpeechRecognizer(appContext)
        speechRecognizer = recognizer

        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                emit(mapOf("type" to "listening", "mode" to "speech_recognizer"))
            }

            override fun onBeginningOfSpeech() {}

            override fun onRmsChanged(rmsdB: Float) {
                emit(mapOf("type" to "rms", "db" to rmsdB))
            }

            override fun onBufferReceived(buffer: ByteArray?) {}

            override fun onEndOfSpeech() {
                emit(mapOf("type" to "processing"))
            }

            override fun onError(error: Int) {
                val message = when (error) {
                    SpeechRecognizer.ERROR_AUDIO -> "Microphone audio error."
                    SpeechRecognizer.ERROR_CLIENT -> "Speech recognizer canceled."
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission required."
                    SpeechRecognizer.ERROR_NETWORK,
                    SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network error during speech recognition."
                    SpeechRecognizer.ERROR_NO_MATCH -> "No speech heard. Try speaking closer to the mic."
                    SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Speech recognizer is busy. Try again."
                    SpeechRecognizer.ERROR_SERVER -> "Speech recognition server unavailable."
                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech detected."
                    SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                    SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
                        "Language not installed for on-device speech."
                    else -> "Could not recognize speech ($error)."
                }
                val canFallbackToRecorder = error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED ||
                    error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ||
                    error == SpeechRecognizer.ERROR_SERVER ||
                    error == SpeechRecognizer.ERROR_NETWORK
                emit(
                    mapOf(
                        "type" to "error",
                        "code" to error,
                        "message" to message,
                        "canFallbackToRecorder" to canFallbackToRecorder,
                    ),
                )
            }

            override fun onResults(results: Bundle?) {
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val transcript = matches?.firstOrNull()?.trim().orEmpty()
                if (transcript.isNotEmpty()) {
                    emit(mapOf("type" to "final", "text" to transcript))
                } else {
                    emit(mapOf("type" to "error", "message" to "No speech heard. Please try again."))
                }
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val transcript = matches?.firstOrNull()?.trim().orEmpty()
                if (transcript.isNotEmpty()) {
                    emit(mapOf("type" to "partial", "text" to transcript))
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) {}
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeTagFor(language))
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, localeTagFor(language))
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        recognizer.startListening(intent)
    }

    private fun startAudioRecorder(): Boolean {
        val outputFile = File(appContext.cacheDir, "netsa_voice_input.m4a")
        runCatching { if (outputFile.exists()) outputFile.delete() }
        val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(appContext)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
        return runCatching {
            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioEncodingBitRate(64_000)
                setAudioSamplingRate(16_000)
                setOutputFile(outputFile.absolutePath)
                prepare()
                start()
            }
            mediaRecorder = recorder
            recordedFile = outputFile
            emit(mapOf("type" to "listening", "mode" to "recorder"))
            startAmplitudePolling()
            true
        }.getOrElse {
            runCatching { recorder.release() }
            mediaRecorder = null
            recordedFile = null
            false
        }
    }

    private fun stopAudioRecorder(keepFile: Boolean): String? {
        stopAmplitudePolling()
        val recorder = mediaRecorder ?: return null
        val file = recordedFile
        mediaRecorder = null
        recordedFile = null
        runCatching {
            recorder.stop()
        }
        runCatching {
            recorder.release()
        }
        if (!keepFile) {
            runCatching { file?.delete() }
            return null
        }
        return if (file != null && file.exists() && file.length() > 0L) file.absolutePath else null
    }

    private fun stopListeningInternal(emitCancel: Boolean) {
        if (mediaRecorder != null) {
            stopAudioRecorder(keepFile = false)
        }
        mainHandler.post {
            runCatching {
                speechRecognizer?.cancel()
                speechRecognizer?.destroy()
            }
            speechRecognizer = null
            if (emitCancel) {
                emit(mapOf("type" to "canceled"))
            }
        }
    }

    private fun startAmplitudePolling() {
        stopAmplitudePolling()
        val task = object : Runnable {
            override fun run() {
                val recorder = mediaRecorder ?: return
                val amp = runCatching { recorder.maxAmplitude }.getOrDefault(0)
                val normalizedDb = (amp / 3276.7f).coerceIn(0f, 10f)
                emit(mapOf("type" to "rms", "db" to normalizedDb))
                mainHandler.postDelayed(this, 100L)
            }
        }
        amplitudeRunnable = task
        mainHandler.postDelayed(task, 100L)
    }

    private fun stopAmplitudePolling() {
        amplitudeRunnable?.let { mainHandler.removeCallbacks(it) }
        amplitudeRunnable = null
    }

    private fun configureTtsListener() {
        tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {
                emit(mapOf("type" to "tts_start"))
            }

            override fun onDone(utteranceId: String?) {
                emit(mapOf("type" to "tts_done"))
            }

            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                emit(mapOf("type" to "tts_error", "message" to "Could not speak text."))
            }
        })
    }

    private fun speakWithTts(text: String, language: String) {
        val engine = tts ?: return
        val desiredLocale = Locale.forLanguageTag(localeTagFor(language))
        val availability = engine.isLanguageAvailable(desiredLocale)
        if (availability >= TextToSpeech.LANG_AVAILABLE) {
            engine.language = desiredLocale
        } else {
            val fallback = Locale.US
            if (engine.isLanguageAvailable(fallback) >= TextToSpeech.LANG_AVAILABLE) {
                engine.language = fallback
            }
        }
        val utteranceId = UUID.randomUUID().toString()
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
    }

    private fun releasePlayer() {
        mediaPlayer?.let { player ->
            runCatching {
                if (player.isPlaying) player.stop()
                player.release()
            }
        }
        mediaPlayer = null
    }

    private fun localeTagFor(language: String): String = when (language) {
        "am" -> "am-ET"
        "om" -> "om-ET"
        "ti" -> "ti-ET"
        else -> "en-US"
    }

    private fun emit(payload: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}
