package dev.sivaprasadnk.reelguard.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import dev.sivaprasadnk.reelguard.R
import dev.sivaprasadnk.reelguard.ReelGuardApp
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import dev.sivaprasadnk.reelguard.ui.MainActivity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.time.ZonedDateTime

class MonitoringForegroundService : Service() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        ServiceRuntimeState.setMonitoringServiceRunning(true)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = buildNotification(
            watched = 0,
            limit = 20,
            hourlyCount = 0,
            trackingEnabled = true,
            resetCountdown = "today",
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        scope.launch {
            updateNotificationFromRepository()
            while (isActive) {
                delay(60_000L)
                updateNotificationFromRepository()
            }
        }
        return START_STICKY
    }

    private suspend fun updateNotificationFromRepository() {
        val app = application as ReelGuardApp
        val prefs = app.container.preferencesRepository.getCurrentPreferences()
        val now = ZonedDateTime.now()
        val today = app.container.usageRepository.syncInstagramTime()
        val hourlyCount = app.container.usageRepository.getCurrentHourReelsCount(now)
        val countdown = DayCycleCalculator.formatTimeUntilReset(
            now,
            prefs.resetHour,
            prefs.resetMinute,
        )
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(
            NOTIFICATION_ID,
            buildNotification(
                watched = today.reelsWatched,
                limit = prefs.dailyLimit,
                hourlyCount = hourlyCount,
                trackingEnabled = prefs.trackingEnabled,
                resetCountdown = countdown,
            ),
        )
    }

    private fun buildNotification(
        watched: Int,
        limit: Int,
        hourlyCount: Int,
        trackingEnabled: Boolean,
        resetCountdown: String,
    ): Notification {
        val openAppIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val remaining = (limit - watched).coerceAtLeast(0)
        val title = if (!trackingEnabled) {
            "ReelGuard Paused"
        } else if (watched >= limit) {
            "Daily Reels Limit Reached ($watched/$limit)"
        } else {
            "Today: $watched / $limit ($remaining left) • This hour: $hourlyCount"
        }
        val body = "Resets in $resetCountdown • Tap to open dashboard"

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_launcher_foreground)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun createNotificationChannel() {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Reels Usage Monitor",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Displays daily Instagram Reels progress and limit status."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    override fun onDestroy() {
        ServiceRuntimeState.setMonitoringServiceRunning(false)
        scope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val CHANNEL_ID = "reelguard_monitor"
        private const val NOTIFICATION_ID = 4101
        private const val ACTION_REFRESH = "dev.sivaprasadnk.reelguard.ACTION_REFRESH_MONITOR"

        fun start(context: Context) {
            runCatching {
                val intent = Intent(context, MonitoringForegroundService::class.java)
                ContextCompat.startForegroundService(context, intent)
            }
        }

        fun refreshNotification(context: Context) {
            runCatching {
                val intent = Intent(context, MonitoringForegroundService::class.java).apply {
                    action = ACTION_REFRESH
                }
                ContextCompat.startForegroundService(context, intent)
            }
        }
    }
}
