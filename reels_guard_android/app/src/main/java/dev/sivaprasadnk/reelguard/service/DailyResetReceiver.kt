package dev.sivaprasadnk.reelguard.service

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import dev.sivaprasadnk.reelguard.ReelGuardApp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class DailyResetReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val pendingResult = goAsync()
        val app = context.applicationContext as ReelGuardApp
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val prefs = app.container.preferencesRepository.getCurrentPreferences()
                app.container.usageRepository.clearIntentionalOverride()
                app.container.usageRepository.ensureTodayInitialized()
                app.container.dailyResetScheduler.scheduleNextReset(
                    prefs.resetHour,
                    prefs.resetMinute,
                )
                MonitoringForegroundService.refreshNotification(context)
            } finally {
                pendingResult.finish()
            }
        }
    }
}
