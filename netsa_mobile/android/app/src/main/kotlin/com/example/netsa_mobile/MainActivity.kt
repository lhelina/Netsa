package com.example.netsa_mobile

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.text.TextUtils
import android.view.KeyEvent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.example.netsa_mobile/sos"
        private const val EVENT_CHANNEL = "com.example.netsa_mobile/sos_events"
        private const val VOICE_METHOD_CHANNEL = "com.example.netsa_mobile/voice"
        private const val VOICE_EVENT_CHANNEL = "com.example.netsa_mobile/voice_events"
        private const val PERMISSION_REQUEST_CODE = 4401
        private const val MIC_PERMISSION_REQUEST_CODE = 4402
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingMicPermissionResult: MethodChannel.Result? = null
    private var voiceBridge: VoiceAssistantBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    SosEventBus.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    SosEventBus.eventSink = null
                }
            })

        val bridge = voiceBridge ?: VoiceAssistantBridge(this).also { voiceBridge = it }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    bridge.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    bridge.eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasMicPermission" -> result.success(bridge.hasMicPermission())

                    "requestMicPermission" -> {
                        if (bridge.hasMicPermission()) {
                            result.success(true)
                        } else {
                            pendingMicPermissionResult?.success(false)
                            pendingMicPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                MIC_PERMISSION_REQUEST_CODE,
                            )
                        }
                    }

                    "startListening" -> {
                        val language = call.argument<String>("language") ?: "en"
                        val preferRecorder = call.argument<Boolean>("preferRecorder") ?: false
                        result.success(bridge.startListening(language, preferRecorder))
                    }

                    "stopListening" -> result.success(bridge.stopListening())

                    "cancelListening" -> {
                        bridge.cancelListening()
                        result.success(true)
                    }

                    "speakText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val language = call.argument<String>("language") ?: "en"
                        bridge.speakText(text, language)
                        result.success(true)
                    }

                    "playAudioUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (url.isEmpty()) {
                            result.success(false)
                        } else {
                            bridge.playAudioUrl(url)
                            result.success(true)
                        }
                    }

                    "stopSpeaking" -> {
                        bridge.stopSpeaking()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadLocalState" -> {
                        val payload = mapOf(
                            "contactsJson" to SosStorage.loadContactsJson(this),
                            "config" to SosStorage.loadConfig(this).toMap(),
                            "status" to buildStatusMap(),
                            "lastDispatch" to SosStorage.loadLastDispatch(this),
                            "language" to SosStorage.loadLanguage(this),
                        )
                        result.success(payload)
                    }

                    "saveLanguage" -> {
                        val lang = call.argument<String>("language") ?: "English"
                        SosStorage.saveLanguage(this, lang)
                        result.success(null)
                    }

                    "saveContacts" -> {
                        val contactsJson = call.argument<String>("contactsJson") ?: "[]"
                        SosStorage.saveContactsJson(this, contactsJson)
                        result.success(null)
                    }

                    "saveConfig" -> {
                        val args = call.arguments as? Map<*, *>
                        if (args != null) {
                            val nextConfig = SosNativeConfig.fromMap(args)
                            SosStorage.saveConfig(this, nextConfig)
                            if (nextConfig.protectionActive && !SosProtectionService.isRunning) {
                                runCatching { SosProtectionService.start(this) }
                            } else {
                                SosProtectionService.refreshOverlay(this)
                            }
                        }
                        result.success(null)
                    }

                    "getStatus" -> {
                        SosProtectionService.refreshOverlay(this)
                        result.success(buildStatusMap())
                    }

                    "requestPermissions" -> {
                        val missing = buildMissingPermissions()
                        if (missing.isEmpty()) {
                            result.success(buildStatusMap())
                        } else {
                            pendingPermissionResult?.success(buildStatusMap())
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                missing.toTypedArray(),
                                PERMISSION_REQUEST_CODE,
                            )
                        }
                    }

                    "requestBackgroundLocation" -> {
                        val hasFineOrCoarse =
                            hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
                                hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
                            !hasFineOrCoarse ||
                            hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                        ) {
                            result.success(buildStatusMap())
                        } else {
                            pendingPermissionResult?.success(buildStatusMap())
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                                PERMISSION_REQUEST_CODE,
                            )
                        }
                    }

                    "startProtectionService" -> {
                        val config = SosStorage.loadConfig(this).copy(protectionActive = true)
                        SosStorage.saveConfig(this, config)
                        val started = runCatching {
                            SosProtectionService.start(this)
                            true
                        }.getOrDefault(false)
                        result.success(started)
                    }

                    "stopProtectionService" -> {
                        val config = SosStorage.loadConfig(this).copy(protectionActive = false)
                        SosStorage.saveConfig(this, config)
                        SosProtectionService.stop(this)
                        result.success(true)
                    }

                    "openOverlaySettings" -> {
                        val opened = runCatching {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName"),
                            )
                            startActivity(intent)
                            true
                        }.getOrDefault(false)
                        result.success(opened)
                    }

                    "openAccessibilitySettings" -> {
                        val opened = runCatching {
                            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                            true
                        }.getOrDefault(false)
                        result.success(opened)
                    }

                    "openSystemEmergencySosSettings" -> {
                        val opened = runCatching {
                            val candidates = listOf(
                                Intent("android.settings.EMERGENCY_SETTINGS"),
                                Intent("android.settings.SAFETY_CENTER"),
                                Intent(Settings.ACTION_SETTINGS),
                            )
                            var launched = false
                            for (intent in candidates) {
                                if (intent.resolveActivity(packageManager) != null) {
                                    startActivity(intent)
                                    launched = true
                                    break
                                }
                            }
                            launched
                        }.getOrDefault(false)
                        result.success(opened)
                    }

                    "launchLockScreenPad" -> {
                        SosLockPadActivity.launch(this)
                        result.success(true)
                    }

                    "triggerSos" -> {
                        val triggerSource = call.argument<String>("triggerSource") ?: "Manual SOS"
                        val contactsJson = call.argument<String>("contactsJson")
                        val configMap = call.argument<Map<*, *>>("config")
                        if (contactsJson != null) {
                            SosStorage.saveContactsJson(this, contactsJson)
                        }
                        if (configMap != null) {
                            SosStorage.saveConfig(this, SosNativeConfig.fromMap(configMap))
                        }
                        val contactsOverride = contactsJson?.let { SosStorage.parseContacts(it) }
                        val configOverride = configMap?.let { SosNativeConfig.fromMap(it) }
                        SosDispatcher.triggerAsync(
                            context = this,
                            triggerSource = triggerSource,
                            contactsOverride = contactsOverride,
                            configOverride = configOverride,
                        ) { payload ->
                            runOnUiThread {
                                result.success(payload)
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        val config = SosStorage.loadConfig(this)
        if (config.protectionActive && !SosProtectionService.isRunning) {
            runCatching { SosProtectionService.start(this) }
        } else {
            SosProtectionService.refreshOverlay(this)
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN) {
            val direction = when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP -> "UP"
                KeyEvent.KEYCODE_VOLUME_DOWN -> "DOWN"
                else -> null
            }
            if (direction != null) {
                val config = SosStorage.loadConfig(this)
                if (config.volumePatternEnabled &&
                    SosHardwareDetector.recordVolumePress(direction, config.volumePattern)
                ) {
                    SosDispatcher.triggerAsync(
                        context = this,
                        triggerSource = "Volume button (${config.volumePattern})",
                    )
                }
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST_CODE) {
            pendingPermissionResult?.success(buildStatusMap())
            pendingPermissionResult = null
        } else if (requestCode == MIC_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingMicPermissionResult?.success(granted)
            pendingMicPermissionResult = null
        }
    }

    override fun onDestroy() {
        voiceBridge?.dispose()
        voiceBridge = null
        super.onDestroy()
    }

    private fun buildMissingPermissions(): List<String> = buildList {
        if (!hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)) {
            add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        if (!hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)) {
            add(Manifest.permission.ACCESS_COARSE_LOCATION)
        }
        if (!hasPermission(Manifest.permission.SEND_SMS)) {
            add(Manifest.permission.SEND_SMS)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !hasPermission(Manifest.permission.POST_NOTIFICATIONS)
        ) {
            add(Manifest.permission.POST_NOTIFICATIONS)
        }
    }

    private fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    private fun isAccessibilityEnabled(): Boolean {
        val expected = ComponentName(this, SosAccessibilityService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabled)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expected, ignoreCase = true)) {
                return true
            }
        }
        return false
    }

    private fun buildStatusMap(): Map<String, Any> = mapOf(
        "supported" to true,
        "locationGranted" to (
            hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
                hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
            ),
        "backgroundLocationGranted" to (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
                hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            ),
        "smsGranted" to hasPermission(Manifest.permission.SEND_SMS),
        "notificationsGranted" to (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                hasPermission(Manifest.permission.POST_NOTIFICATIONS)
            ),
        "overlayGranted" to Settings.canDrawOverlays(this),
        "accessibilityEnabled" to isAccessibilityEnabled(),
        "protectionServiceRunning" to SosProtectionService.isRunning,
    )
}
