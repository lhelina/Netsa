package com.example.netsa_mobile

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.NotificationCompat

class SosProtectionService : Service() {
    companion object {
        private const val CHANNEL_ID = "netsa_sos_monitor"
        private const val NOTIFICATION_ID = 4109
        private const val ACTION_VOLUME_CHANGED = "android.media.VOLUME_CHANGED_ACTION"
        private const val EXTRA_VOLUME_NEW = "android.media.EXTRA_VOLUME_STREAM_VALUE"
        private const val EXTRA_VOLUME_PREV = "android.media.EXTRA_PREV_VOLUME_STREAM_VALUE"

        @Volatile
        var isRunning: Boolean = false
            private set

        fun start(context: Context) {
            val intent = Intent(context.applicationContext, SosProtectionService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.applicationContext.startForegroundService(intent)
            } else {
                context.applicationContext.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.applicationContext.stopService(
                Intent(context.applicationContext, SosProtectionService::class.java),
            )
        }
    }

    private var lastPadLaunchAt = 0L
    private var padShownForCurrentWake = false

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val config = SosStorage.loadConfig(context)
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    padShownForCurrentWake = false
                    if (config.powerPatternEnabled &&
                        SosHardwareDetector.recordPowerToggle(config.powerPressCount)
                    ) {
                        SosDispatcher.triggerAsync(
                            context = context,
                            triggerSource = "Power button ${config.powerPressCount}-press",
                        )
                    }
                }

                Intent.ACTION_SCREEN_ON -> {
                    if (config.powerPatternEnabled &&
                        SosHardwareDetector.recordPowerToggle(config.powerPressCount)
                    ) {
                        SosDispatcher.triggerAsync(
                            context = context,
                            triggerSource = "Power button ${config.powerPressCount}-press",
                        )
                        return
                    }
                    val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                    val isLocked = km?.isKeyguardLocked ?: false
                    if (isLocked &&
                        !padShownForCurrentWake &&
                        config.lGestureEnabled &&
                        config.lockScreenPadEnabled &&
                        Settings.canDrawOverlays(context)
                    ) {
                        val now = SystemClock.elapsedRealtime()
                        if (now - lastPadLaunchAt > 2500L) {
                            lastPadLaunchAt = now
                            padShownForCurrentWake = true
                            SosLockPadActivity.launch(context)
                        }
                    }
                }

                ACTION_VOLUME_CHANGED -> {
                    if (!config.volumePatternEnabled) return
                    val newVal = intent.getIntExtra(EXTRA_VOLUME_NEW, -1)
                    val prevVal = intent.getIntExtra(EXTRA_VOLUME_PREV, -1)
                    if (newVal < 0 || prevVal < 0 || newVal == prevVal) return
                    val direction = if (newVal > prevVal) "UP" else "DOWN"
                    if (SosHardwareDetector.recordVolumePress(direction, config.volumePattern)) {
                        SosDispatcher.triggerAsync(
                            context = context,
                            triggerSource = "Volume button (${config.volumePattern})",
                        )
                    }
                }
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        ensureChannel()
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(ACTION_VOLUME_CHANGED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        runCatching { unregisterReceiver(receiver) }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Protection monitor",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Keeps discreet emergency triggers ready."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildNotification(): Notification {
        val padIntent = Intent(this, SosLockPadActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val padPendingIntent = PendingIntent.getActivity(this, 101, padIntent, flags)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("Protection ready")
            .setContentText("Tap to open quick L-gesture pad")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(padPendingIntent)
            .build()
    }
}
