package dev.sivaprasadnk.reelguard.data.usage

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Process
import dev.sivaprasadnk.reelguard.domain.InstagramReelDetector

/**
 * Reads Instagram foreground duration and foreground package state via Android's
 * UsageStatsManager (requires user-granted Usage Access permission).
 */
class InstagramUsageStatsReader(private val context: Context) {

    fun hasUsageAccessPermission(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = appOps.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /**
     * Computes Instagram foreground time in milliseconds between [startMs] and [endMs]
     * from UsageEvents so the window aligns accurately with the user's daily reset time.
     */
    fun getInstagramForegroundTimeMs(startMs: Long, endMs: Long): Long? {
        if (!hasUsageAccessPermission()) return null
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        if (endMs <= startMs) return 0L

        val events = manager.queryEvents(startMs, endMs) ?: return 0L
        val event = UsageEvents.Event()
        var totalMs = 0L
        var activeForegroundStart: Long? = null

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.packageName != InstagramReelDetector.INSTAGRAM_PACKAGE) continue

            when (event.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED -> {
                    if (activeForegroundStart == null) {
                        activeForegroundStart = event.timeStamp.coerceAtLeast(startMs)
                    }
                }

                UsageEvents.Event.ACTIVITY_PAUSED,
                UsageEvents.Event.ACTIVITY_STOPPED -> {
                    val start = activeForegroundStart
                    if (start != null && event.timeStamp >= start) {
                        totalMs += (event.timeStamp - start)
                    }
                    activeForegroundStart = null
                }
            }
        }

        val stillActive = activeForegroundStart
        if (stillActive != null && endMs > stillActive) {
            totalMs += (endMs - stillActive)
        }

        if (totalMs == 0L) {
            // Fallback to aggregated daily stats if discrete events were trimmed by the OS.
            val stats = manager.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, startMs, endMs)
            val igTotal = stats
                ?.filter { it.packageName == InstagramReelDetector.INSTAGRAM_PACKAGE }
                ?.maxOfOrNull { it.totalTimeInForeground }
                ?: 0L
            return igTotal
        }

        return totalMs
    }

    fun getRecentForegroundPackage(windowMs: Long = 10_000L): String? {
        if (!hasUsageAccessPermission()) return null
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val now = System.currentTimeMillis()
        val events = manager.queryEvents(now - windowMs, now) ?: return null
        val event = UsageEvents.Event()
        var lastPkg: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED) {
                lastPkg = event.packageName
            }
        }
        return lastPkg
    }
}
