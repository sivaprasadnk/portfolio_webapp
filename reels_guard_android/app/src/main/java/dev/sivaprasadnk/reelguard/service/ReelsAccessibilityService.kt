package dev.sivaprasadnk.reelguard.service

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import dev.sivaprasadnk.reelguard.ReelGuardApp
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import dev.sivaprasadnk.reelguard.domain.InstagramReelDetector
import dev.sivaprasadnk.reelguard.domain.InstagramScreenType
import dev.sivaprasadnk.reelguard.domain.NodeBounds
import dev.sivaprasadnk.reelguard.domain.ReelCountDeduplicator
import dev.sivaprasadnk.reelguard.domain.RestrictionPolicy
import dev.sivaprasadnk.reelguard.domain.UiNodeSnapshot
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.time.ZonedDateTime

class ReelsAccessibilityService : AccessibilityService() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val detector = InstagramReelDetector()
    private val deduplicator = ReelCountDeduplicator()

    private lateinit var overlayController: RestrictionOverlayController

    private var lastContentAnalysisElapsedMs = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        overlayController = RestrictionOverlayController(this)
        ServiceRuntimeState.setAccessibilityConnected(true)

        val app = application as ReelGuardApp
        scope.launch {
            app.container.usageRepository.ensureTodayInitialized()
            val (dateKey, signatures) = app.container.usageRepository.getTodaySignatures()
            deduplicator.seedFromPersistedSignatures(dateKey, signatures)
        }
        MonitoringForegroundService.start(this)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val currentEvent = event ?: return
        val pkg = currentEvent.packageName?.toString()
        if (pkg != InstagramReelDetector.INSTAGRAM_PACKAGE) {
            val eventClass = currentEvent.className?.toString().orEmpty()
            val isOwnOverlay = pkg == packageName && !eventClass.contains("Activity")
            if (currentEvent.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
                !isOwnOverlay
            ) {
                overlayController.hide()
                ServiceRuntimeState.updateDetection(
                    InstagramScreenType.NON_INSTAGRAM,
                    "User switched outside Instagram",
                )
            }
            return
        }

        val nowElapsed = SystemClock.elapsedRealtime()
        val isStateChange = currentEvent.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        if (!isStateChange && (nowElapsed - lastContentAnalysisElapsedMs) < 220L) {
            return
        }
        lastContentAnalysisElapsedMs = nowElapsed

        ServiceRuntimeState.setAccessibilityConnected(true)

        val root = rootInActiveWindow
            ?: currentEvent.source
            ?: windows?.firstOrNull {
                it.root?.packageName?.toString() == InstagramReelDetector.INSTAGRAM_PACKAGE
            }?.root
            ?: return
        val metrics = resources.displayMetrics
        val snapshots = collectSnapshots(
            root = root,
            maxNodes = 600,
            viewportWidth = metrics.widthPixels,
            viewportHeight = metrics.heightPixels,
        )
        val result = detector.analyze(
            packageName = pkg,
            nodes = snapshots,
            viewportWidth = metrics.widthPixels,
            viewportHeight = metrics.heightPixels,
            eventClassName = currentEvent.className?.toString(),
        )
        ServiceRuntimeState.updateDetection(result.screenType, result.reason)

        val app = application as ReelGuardApp
        val repo = app.container.usageRepository
        val prefsRepo = app.container.preferencesRepository
        val statsReader = app.container.usageStatsReader

        scope.launch {
            val prefs = prefsRepo.getCurrentPreferences()
            val now = ZonedDateTime.now()
            val dateKey = DayCycleCalculator.currentDateKey(now, prefs.resetHour, prefs.resetMinute)

            val overrideActive = prefs.overrideDateKey == dateKey
            var today = repo.ensureTodayInitialized()
            var hourlyCount = repo.getCurrentHourReelsCount(now)
            val alreadyAtDailyLimit = !overrideActive && today.reelsWatched >= prefs.dailyLimit
            val alreadyAtHourlyLimit = !overrideActive &&
                prefs.hourlyLimit != null &&
                hourlyCount >= prefs.hourlyLimit

            val shouldCount = prefs.trackingEnabled &&
                !alreadyAtDailyLimit &&
                !alreadyAtHourlyLimit &&
                deduplicator.shouldCountReel(dateKey, result, System.currentTimeMillis())

            if (shouldCount && result.reelSignature != null) {
                today = repo.recordReelWatched(result.reelSignature)
                hourlyCount = repo.getCurrentHourReelsCount(now)
                MonitoringForegroundService.refreshNotification(this@ReelsAccessibilityService)
            }

            val cycleStartMs = DayCycleCalculator.currentCycleStart(now, prefs.resetHour, prefs.resetMinute)
                .toInstant()
                .toEpochMilli()
            val igTimeMs = statsReader.getInstagramForegroundTimeMs(cycleStartMs, System.currentTimeMillis())
                ?: today.instagramTimeMs

            val decision = RestrictionPolicy.evaluate(
                reelsWatched = today.reelsWatched,
                dailyLimit = prefs.dailyLimit,
                instagramTimeMs = igTimeMs,
                dailyTimeLimitMinutes = prefs.dailyTimeLimitMinutes,
                trackingEnabled = prefs.trackingEnabled,
                strictModeEnabled = prefs.strictModeEnabled,
                overrideActive = overrideActive,
                screenType = result.screenType,
                hourlyReelsWatched = hourlyCount,
                hourlyLimit = prefs.hourlyLimit,
            )

            if (decision.shouldRestrict && decision.blocksCurrentScreen) {
                val timeUntilReset = DayCycleCalculator.formatTimeUntilReset(
                    now,
                    prefs.resetHour,
                    prefs.resetMinute,
                )
                overlayController.show(
                    reelsWatched = today.reelsWatched,
                    dailyLimit = prefs.dailyLimit,
                    hourlyWatched = hourlyCount,
                    hourlyLimit = prefs.hourlyLimit,
                    timeUntilReset = timeUntilReset,
                    strictMode = prefs.strictModeEnabled,
                    reason = decision.reason,
                    onDismissNonStrict = {
                        performGlobalAction(GLOBAL_ACTION_HOME)
                    },
                )
            } else {
                overlayController.hide()
            }
        }
    }

    override fun onInterrupt() {
        overlayController.hide()
    }

    override fun onDestroy() {
        ServiceRuntimeState.setAccessibilityConnected(false)
        overlayController.hide()
        scope.cancel()
        super.onDestroy()
    }

    private fun collectSnapshots(
        root: AccessibilityNodeInfo,
        maxNodes: Int,
        viewportWidth: Int,
        viewportHeight: Int,
    ): List<UiNodeSnapshot> {
        val result = ArrayList<UiNodeSnapshot>(minOf(maxNodes, 256))
        val queue = ArrayDeque<Pair<AccessibilityNodeInfo, Int>>()
        val rect = Rect()
        queue.add(root to 0)

        while (queue.isNotEmpty() && result.size < maxNodes) {
            val (node, depth) = queue.removeFirst()
            if (!node.isVisibleToUser) continue

            node.getBoundsInScreen(rect)
            val completelyOffScreen = rect.right <= 0 ||
                rect.bottom <= 0 ||
                (viewportWidth > 0 && rect.left >= viewportWidth) ||
                (viewportHeight > 0 && rect.top >= viewportHeight)
            if (depth > 1 && completelyOffScreen) continue

            result.add(
                UiNodeSnapshot(
                    viewIdResourceName = node.viewIdResourceName,
                    className = node.className?.toString(),
                    text = node.text?.toString(),
                    contentDescription = node.contentDescription?.toString(),
                    isSelected = node.isSelected,
                    isClickable = node.isClickable,
                    isScrollable = node.isScrollable,
                    isVisibleToUser = node.isVisibleToUser,
                    bounds = NodeBounds(rect.left, rect.top, rect.right, rect.bottom),
                    depth = depth,
                ),
            )
            val childCount = node.childCount
            for (i in 0 until childCount) {
                val child = node.getChild(i) ?: continue
                queue.add(child to (depth + 1))
            }
        }
        return result
    }
}
