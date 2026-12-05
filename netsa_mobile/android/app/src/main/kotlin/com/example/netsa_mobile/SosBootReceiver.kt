package com.example.netsa_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class SosBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val config = SosStorage.loadConfig(context)
        if (config.protectionActive) {
            runCatching { SosProtectionService.start(context) }
        }
    }
}
