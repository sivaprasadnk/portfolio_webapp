package dev.sivaprasadnk.reelguard.service

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import java.time.ZonedDateTime

class DailyResetScheduler(private val context: Context) {

    fun scheduleNextReset(resetHour: Int, resetMinute: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val nextReset = DayCycleCalculator.nextResetZonedDateTime(
            ZonedDateTime.now(),
            resetHour,
            resetMinute,
        )
        val triggerAtMs = nextReset.toInstant().toEpochMilli()
        val intent = Intent(context, DailyResetReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            RESET_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            triggerAtMs,
            pendingIntent,
        )
    }

    companion object {
        private const val RESET_REQUEST_CODE = 5102
    }
}
