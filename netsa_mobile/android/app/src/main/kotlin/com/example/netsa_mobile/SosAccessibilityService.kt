package com.example.netsa_mobile

import android.accessibilityservice.AccessibilityService
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent

class SosAccessibilityService : AccessibilityService() {
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Key events are handled directly in onKeyEvent.
    }

    override fun onInterrupt() {}

    override fun onKeyEvent(event: KeyEvent): Boolean {
        if (event.action != KeyEvent.ACTION_DOWN) return false

        val direction = when (event.keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> "UP"
            KeyEvent.KEYCODE_VOLUME_DOWN -> "DOWN"
            else -> return false
        }

        val config = SosStorage.loadConfig(this)
        if (!config.volumePatternEnabled) return false

        if (SosHardwareDetector.recordVolumePress(
                direction = direction,
                pattern = config.volumePattern,
                fromAccessibility = true,
            )
        ) {
            SosDispatcher.triggerAsync(
                context = this,
                triggerSource = "Volume button (${config.volumePattern})",
            )
        }
        // Return false so normal volume behavior remains unaltered and discreet.
        return false
    }
}
