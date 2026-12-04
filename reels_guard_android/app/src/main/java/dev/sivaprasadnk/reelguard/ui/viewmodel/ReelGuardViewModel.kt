package dev.sivaprasadnk.reelguard.ui.viewmodel

import android.Manifest
import android.app.Application
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import dev.sivaprasadnk.reelguard.AppContainer
import dev.sivaprasadnk.reelguard.data.preferences.AppPreferences
import dev.sivaprasadnk.reelguard.data.preferences.ThemeMode
import dev.sivaprasadnk.reelguard.domain.DailyUsageSummary
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import dev.sivaprasadnk.reelguard.domain.HourlySummary
import dev.sivaprasadnk.reelguard.domain.InstagramReelDetector
import dev.sivaprasadnk.reelguard.domain.MonthlyStats
import dev.sivaprasadnk.reelguard.domain.RestrictionDecision
import dev.sivaprasadnk.reelguard.domain.RestrictionPolicy
import dev.sivaprasadnk.reelguard.domain.StatisticsCalculator
import dev.sivaprasadnk.reelguard.domain.WeeklyPoint
import dev.sivaprasadnk.reelguard.service.MonitoringForegroundService
import dev.sivaprasadnk.reelguard.service.ReelsAccessibilityService
import dev.sivaprasadnk.reelguard.service.RuntimeStatus
import dev.sivaprasadnk.reelguard.service.ServiceRuntimeState
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.time.ZonedDateTime

data class PermissionStatus(
    val accessibilityEnabled: Boolean = false,
    val overlayGranted: Boolean = false,
    val usageAccessGranted: Boolean = false,
    val notificationsGranted: Boolean = true,
    val batteryOptimizationIgnored: Boolean = false,
    val instagramInstalled: Boolean = false,
) {
    val allCorePermissionsGranted: Boolean
        get() = accessibilityEnabled && overlayGranted && usageAccessGranted
}

data class ReelGuardUiState(
    val preferences: AppPreferences = AppPreferences(),
    val todayUsage: DailyUsageSummary = DailyUsageSummary(
        dateKey = "",
        reelsWatched = 0,
        dailyLimit = 20,
        instagramTimeMs = 0L,
        limitExceeded = false,
    ),
    val remainingReels: Int = 20,
    val progressFraction: Float = 0f,
    val timeUntilReset: String = "--",
    val decision: RestrictionDecision = RestrictionPolicy.evaluate(
        reelsWatched = 0,
        dailyLimit = 20,
        instagramTimeMs = 0L,
        dailyTimeLimitMinutes = null,
        trackingEnabled = true,
        strictModeEnabled = false,
        overrideActive = false,
        screenType = dev.sivaprasadnk.reelguard.domain.InstagramScreenType.NON_INSTAGRAM,
    ),
    val overrideActiveToday: Boolean = false,
    val history: List<DailyUsageSummary> = emptyList(),
    val weeklyPoints: List<WeeklyPoint> = emptyList(),
    val hourlySummary: HourlySummary = HourlySummary(),
    val monthlyStats: MonthlyStats = MonthlyStats(0, 0f, 0, 0, 0, null, 0),
    val permissions: PermissionStatus = PermissionStatus(),
    val runtimeStatus: RuntimeStatus = RuntimeStatus(),
)

class ReelGuardViewModel(
    application: Application,
    private val container: AppContainer,
) : AndroidViewModel(application) {

    private val permissionsFlow = MutableStateFlow(readPermissions())

    private val todayBundleFlow = combine(
        container.usageRepository.preferencesFlow,
        container.usageRepository.observeTodayUsage(),
        container.usageRepository.observeTodayEventTimestamps(),
    ) { prefs, today, timestamps ->
        Triple(prefs, today, timestamps)
    }

    val uiState: StateFlow<ReelGuardUiState> = combine(
        todayBundleFlow,
        container.usageRepository.observeHistory(),
        permissionsFlow,
        ServiceRuntimeState.status,
    ) { (prefs, today, timestamps), history, permissions, runtime ->
        val now = ZonedDateTime.now()
        val currentDateKey = DayCycleCalculator.currentDateKey(now, prefs.resetHour, prefs.resetMinute)
        val remaining = (prefs.dailyLimit - today.reelsWatched).coerceAtLeast(0)
        val fraction = (today.reelsWatched.toFloat() / prefs.dailyLimit.coerceAtLeast(1).toFloat())
            .coerceIn(0f, 1f)
        val overrideActive = prefs.overrideDateKey == currentDateKey
        val hourlySummary = StatisticsCalculator.buildHourlySummary(
            eventTimestampsMs = timestamps,
            now = now,
            resetHour = prefs.resetHour,
        )
        val decision = RestrictionPolicy.evaluate(
            reelsWatched = today.reelsWatched,
            dailyLimit = prefs.dailyLimit,
            instagramTimeMs = today.instagramTimeMs,
            dailyTimeLimitMinutes = prefs.dailyTimeLimitMinutes,
            trackingEnabled = prefs.trackingEnabled,
            strictModeEnabled = prefs.strictModeEnabled,
            overrideActive = overrideActive,
            screenType = runtime.lastDetectedScreen,
            hourlyReelsWatched = hourlySummary.currentHourCount,
            hourlyLimit = prefs.hourlyLimit,
        )
        val resetCountdown = DayCycleCalculator.formatTimeUntilReset(
            now,
            prefs.resetHour,
            prefs.resetMinute,
        )
        val weekly = StatisticsCalculator.buildWeeklyPoints(history, currentDateKey, prefs.dailyLimit)
        val monthly = StatisticsCalculator.calculateMonthlyStats(history, currentDateKey)

        ReelGuardUiState(
            preferences = prefs,
            todayUsage = today,
            remainingReels = remaining,
            progressFraction = fraction,
            timeUntilReset = resetCountdown,
            decision = decision,
            overrideActiveToday = overrideActive,
            history = history,
            weeklyPoints = weekly,
            hourlySummary = hourlySummary,
            monthlyStats = monthly,
            permissions = permissions,
            runtimeStatus = runtime,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000L),
        initialValue = ReelGuardUiState(),
    )

    init {
        refreshPermissionsAndUsage()
    }

    fun refreshPermissionsAndUsage() {
        permissionsFlow.value = readPermissions()
        viewModelScope.launch {
            container.usageRepository.ensureTodayInitialized()
            container.usageRepository.syncInstagramTime()
        }
    }

    fun updateDailyLimit(limit: Int) {
        viewModelScope.launch {
            container.usageRepository.updateDailyLimit(limit)
            MonitoringForegroundService.refreshNotification(getApplication())
        }
    }

    fun setHourlyLimit(limit: Int?) {
        viewModelScope.launch {
            container.usageRepository.setHourlyLimit(limit)
        }
    }

    fun updateResetTime(hour: Int, minute: Int) {
        viewModelScope.launch {
            container.usageRepository.updateResetTime(hour, minute)
            container.dailyResetScheduler.scheduleNextReset(hour, minute)
            MonitoringForegroundService.refreshNotification(getApplication())
        }
    }

    fun setTrackingEnabled(enabled: Boolean) {
        viewModelScope.launch {
            container.usageRepository.setTrackingEnabled(enabled)
            MonitoringForegroundService.refreshNotification(getApplication())
        }
    }

    fun setStrictModeEnabled(enabled: Boolean) {
        viewModelScope.launch {
            container.usageRepository.setStrictModeEnabled(enabled)
        }
    }

    fun setDailyTimeLimitMinutes(minutes: Int?) {
        viewModelScope.launch {
            container.usageRepository.setDailyTimeLimitMinutes(minutes)
        }
    }

    fun setThemeMode(themeMode: ThemeMode) {
        viewModelScope.launch {
            container.usageRepository.setThemeMode(themeMode)
        }
    }

    fun setOverridePin(pin: String) {
        viewModelScope.launch {
            container.usageRepository.setOverridePin(pin)
        }
    }

    fun grantOverrideToday() {
        viewModelScope.launch {
            container.usageRepository.grantIntentionalOverrideForToday()
        }
    }

    fun clearOverride() {
        viewModelScope.launch {
            container.usageRepository.clearIntentionalOverride()
        }
    }

    private fun readPermissions(): PermissionStatus {
        val ctx = getApplication<Application>()
        val enabledServices = Settings.Secure.getString(
            ctx.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ).orEmpty()
        val expectedComponent = ComponentName(ctx, ReelsAccessibilityService::class.java)
        val accessibilityEnabled = ServiceRuntimeState.status.value.isAccessibilityConnected ||
            enabledServices.split(':').any {
                it.equals(expectedComponent.flattenToString(), ignoreCase = true) ||
                    it.equals(expectedComponent.flattenToShortString(), ignoreCase = true)
            }

        val notificationsGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                ctx,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        val powerManager = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val batteryIgnored = powerManager.isIgnoringBatteryOptimizations(ctx.packageName)

        val instagramInstalled = runCatching {
            ctx.packageManager.getPackageInfo(InstagramReelDetector.INSTAGRAM_PACKAGE, 0)
            true
        }.getOrDefault(false)

        return PermissionStatus(
            accessibilityEnabled = accessibilityEnabled,
            overlayGranted = Settings.canDrawOverlays(ctx),
            usageAccessGranted = container.usageStatsReader.hasUsageAccessPermission(),
            notificationsGranted = notificationsGranted,
            batteryOptimizationIgnored = batteryIgnored,
            instagramInstalled = instagramInstalled,
        )
    }

    class Factory(
        private val application: Application,
        private val container: AppContainer,
    ) : ViewModelProvider.Factory {
        @Suppress("UNCHECKED_CAST")
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            return ReelGuardViewModel(application, container) as T
        }
    }
}
