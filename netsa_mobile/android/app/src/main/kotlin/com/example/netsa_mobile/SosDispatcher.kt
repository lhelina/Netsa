package com.example.netsa_mobile

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

object SosDispatcher {
    private val executor = Executors.newSingleThreadExecutor()
    @Volatile
    private var lastDispatchElapsedMs = 0L

    fun triggerAsync(
        context: Context,
        triggerSource: String,
        contactsOverride: List<EmergencyContact>? = null,
        configOverride: SosNativeConfig? = null,
        onComplete: ((Map<String, Any?>) -> Unit)? = null,
    ) {
        val appContext = context.applicationContext
        executor.execute {
            val result = triggerBlocking(
                appContext = appContext,
                uiContext = context,
                triggerSource = triggerSource,
                contactsOverride = contactsOverride,
                configOverride = configOverride,
            )
            onComplete?.invoke(result)
        }
    }

    fun triggerBlocking(
        appContext: Context,
        uiContext: Context? = null,
        triggerSource: String,
        contactsOverride: List<EmergencyContact>? = null,
        configOverride: SosNativeConfig? = null,
    ): Map<String, Any?> {
        val powerManager = appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = powerManager?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "netsa:sos_dispatch",
        )
        runCatching { wakeLock?.acquire(15_000L) }
        return try {
            triggerBlockingInternal(
                appContext = appContext,
                uiContext = uiContext,
                triggerSource = triggerSource,
                contactsOverride = contactsOverride,
                configOverride = configOverride,
            )
        } finally {
            runCatching {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            }
        }
    }

    private fun triggerBlockingInternal(
        appContext: Context,
        uiContext: Context? = null,
        triggerSource: String,
        contactsOverride: List<EmergencyContact>? = null,
        configOverride: SosNativeConfig? = null,
    ): Map<String, Any?> {
        val nowElapsed = SystemClock.elapsedRealtime()
        if (nowElapsed - lastDispatchElapsedMs < 2500L) {
            SosStorage.loadLastDispatch(appContext)?.let { return it }
        }
        lastDispatchElapsedMs = nowElapsed

        val config = configOverride ?: SosStorage.loadConfig(appContext)
        val contacts = contactsOverride ?: SosStorage.loadContacts(appContext)
        val location = if (config.includeLocation) resolveBestLocation(appContext) else null

        val mapsUrl = location?.let {
            String.format(Locale.US, "https://maps.google.com/?q=%.6f,%.6f", it.latitude, it.longitude)
        }
        val baseMessage = config.customMessage.trim().ifEmpty {
            "SOS! I need urgent help."
        }
        val body = buildString {
            append(baseMessage)
            if (mapsUrl != null) {
                append(' ')
                append(mapsUrl)
            } else if (config.includeLocation) {
                append(" (Location unavailable)")
            }
        }

        vibrateSubtle(appContext)

        var sentCount = 0
        var usedFallback = false
        var errorMessage: String? = null

        if (contacts.isEmpty()) {
            errorMessage = "No saved emergency contacts on this device."
        } else {
            val hasSmsPermission = ContextCompat.checkSelfPermission(
                appContext,
                Manifest.permission.SEND_SMS,
            ) == PackageManager.PERMISSION_GRANTED

            if (hasSmsPermission) {
                val smsManager = getSmsManager(appContext)
                if (smsManager != null) {
                    val parts = smsManager.divideMessage(body)
                    for (contact in contacts) {
                        val sanitizedPhone = contact.phone.replace(Regex("[^+0-9]"), "")
                        if (sanitizedPhone.isEmpty()) continue
                        try {
                            if (parts.size > 1) {
                                smsManager.sendMultipartTextMessage(
                                    sanitizedPhone,
                                    null,
                                    parts,
                                    null,
                                    null,
                                )
                            } else {
                                smsManager.sendTextMessage(
                                    sanitizedPhone,
                                    null,
                                    body,
                                    null,
                                    null,
                                )
                            }
                            sentCount++
                        } catch (e: Exception) {
                            errorMessage = e.message ?: "Failed to send SMS to ${contact.phone}"
                        }
                    }
                } else {
                    errorMessage = "SMS service unavailable on this device."
                }
            }

            if (sentCount == 0 && uiContext != null) {
                usedFallback = openSmsComposerFallback(uiContext, contacts, body)
                if (usedFallback && errorMessage == null && !hasSmsPermission) {
                    errorMessage = "SEND_SMS permission not granted; opened SMS app."
                }
            } else if (!hasSmsPermission && errorMessage == null) {
                errorMessage = "SEND_SMS permission not granted."
            }
        }

        val statusSummary = when {
            contacts.isEmpty() -> "No saved emergency contacts."
            sentCount > 0 && mapsUrl != null -> "Sent SOS SMS + location to $sentCount of ${contacts.size} contact(s)."
            sentCount > 0 -> "Sent SOS SMS to $sentCount of ${contacts.size} contact(s)."
            usedFallback -> "Opened SMS composer with SOS message."
            else -> errorMessage ?: "Could not send SOS SMS."
        }

        val timestampFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }

        val payload = mapOf<String, Any?>(
            "triggerSource" to triggerSource,
            "timestampIso" to timestampFormat.format(Date()),
            "messageBody" to body,
            "recipientCount" to contacts.size,
            "sentCount" to sentCount,
            "statusSummary" to statusSummary,
            "latitude" to location?.latitude,
            "longitude" to location?.longitude,
            "mapsUrl" to mapsUrl,
            "usedComposerFallback" to usedFallback,
            "errorMessage" to errorMessage,
        )

        SosStorage.saveLastDispatch(appContext, payload)
        SosEventBus.emit(payload)
        return payload
    }

    private fun getSmsManager(context: Context): SmsManager? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }

    private fun openSmsComposerFallback(
        context: Context,
        contacts: List<EmergencyContact>,
        body: String,
    ): Boolean {
        val phones = contacts.joinToString(",") { it.phone }
        val intent = Intent(Intent.ACTION_SENDTO).apply {
            data = Uri.parse("smsto:${Uri.encode(phones)}")
            putExtra("sms_body", body)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    private fun resolveBestLocation(context: Context): Location? {
        val hasFine = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasFine && !hasCoarse) return null

        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        val providers = buildList {
            if (hasFine && runCatching { lm.isProviderEnabled(LocationManager.GPS_PROVIDER) }.getOrDefault(false)) {
                add(LocationManager.GPS_PROVIDER)
            }
            if (runCatching { lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER) }.getOrDefault(false)) {
                add(LocationManager.NETWORK_PROVIDER)
            }
            add(LocationManager.PASSIVE_PROVIDER)
        }

        var bestLast: Location? = null
        for (provider in providers) {
            val loc = runCatching { lm.getLastKnownLocation(provider) }.getOrNull() ?: continue
            if (bestLast == null || loc.time > bestLast.time) {
                bestLast = loc
            }
        }

        // If we already have a very fresh fix (< 90s old), return immediately for speed.
        if (bestLast != null && System.currentTimeMillis() - bestLast.time < 90_000L) {
            return bestLast
        }

        // Otherwise try a quick active fix with a 3-second cap so SOS SMS never stalls.
        val activeProvider = providers.firstOrNull { it != LocationManager.PASSIVE_PROVIDER }
            ?: return bestLast

        val latch = CountDownLatch(1)
        var freshLocation: Location? = null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            runCatching {
                lm.getCurrentLocation(
                    activeProvider,
                    null,
                    context.mainExecutor,
                ) { loc ->
                    freshLocation = loc
                    latch.countDown()
                }
            }.onFailure { latch.countDown() }
        } else {
            val listener = object : LocationListener {
                override fun onLocationChanged(loc: Location) {
                    freshLocation = loc
                    latch.countDown()
                }

                @Deprecated("Deprecated in Java")
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            }
            runCatching {
                @Suppress("DEPRECATION")
                lm.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
            }.onFailure { latch.countDown() }
        }

        runCatching { latch.await(3, TimeUnit.SECONDS) }
        return freshLocation ?: bestLast
    }

    private fun vibrateSubtle(context: Context) {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(VibratorManager::class.java)
                vm?.defaultVibrator?.vibrate(
                    VibrationEffect.createOneShot(180, VibrationEffect.DEFAULT_AMPLITUDE),
                )
            } else {
                @Suppress("DEPRECATION")
                val v = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v?.vibrate(VibrationEffect.createOneShot(180, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    v?.vibrate(180)
                }
            }
        }
    }
}
