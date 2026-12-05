package com.example.netsa_mobile

import android.os.SystemClock

object SosHardwareDetector {
    private const val VOLUME_WINDOW_MS = 3500L
    private const val POWER_WINDOW_MS = 9000L
    private const val TRIGGER_COOLDOWN_MS = 4000L

    private val volumeEvents = mutableListOf<Pair<String, Long>>()
    private val powerEvents = mutableListOf<Long>()
    private var lastTriggerAt = 0L
    @Volatile
    var lastAccessibilityVolumeAt = 0L

    @Synchronized
    fun recordVolumePress(
        direction: String,
        pattern: String,
        fromAccessibility: Boolean = false,
    ): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (fromAccessibility) {
            lastAccessibilityVolumeAt = now
        } else if (now - lastAccessibilityVolumeAt < 180L) {
            return false
        }

        if (now - lastTriggerAt < TRIGGER_COOLDOWN_MS) return false

        volumeEvents.add(direction to now)
        volumeEvents.removeAll { now - it.second > VOLUME_WINDOW_MS }

        val matched = when (pattern) {
            "Down ×3" -> endsWith(listOf("DOWN", "DOWN", "DOWN"))
            "Up-Down-Up" -> endsWith(listOf("UP", "DOWN", "UP"))
            "Any Volume ×5" -> volumeEvents.size >= 5
            else -> endsWith(listOf("DOWN", "DOWN", "DOWN"))
        }

        if (matched) {
            volumeEvents.clear()
            lastTriggerAt = now
        }
        return matched
    }

    @Synchronized
    fun recordPowerToggle(requiredCount: Int): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (now - lastTriggerAt < TRIGGER_COOLDOWN_MS) return false

        powerEvents.add(now)
        powerEvents.removeAll { now - it > POWER_WINDOW_MS }

        if (powerEvents.size >= requiredCount.coerceIn(3, 7)) {
            powerEvents.clear()
            lastTriggerAt = now
            return true
        }
        return false
    }

    private fun endsWith(expected: List<String>): Boolean {
        if (volumeEvents.size < expected.size) return false
        val offset = volumeEvents.size - expected.size
        for (i in expected.indices) {
            if (volumeEvents[offset + i].first != expected[i]) return false
        }
        return true
    }
}
