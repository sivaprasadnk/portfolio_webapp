package dev.sivaprasadnk.reelguard

import android.app.Application
import dev.sivaprasadnk.reelguard.data.local.ReelGuardDatabase
import dev.sivaprasadnk.reelguard.data.preferences.PreferencesRepository
import dev.sivaprasadnk.reelguard.data.repository.UsageRepository
import dev.sivaprasadnk.reelguard.data.usage.InstagramUsageStatsReader
import dev.sivaprasadnk.reelguard.service.DailyResetScheduler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class AppContainer(application: Application) {
    val database: ReelGuardDatabase = ReelGuardDatabase.build(application)
    val preferencesRepository = PreferencesRepository(application)
    val usageStatsReader = InstagramUsageStatsReader(application)
    val usageRepository = UsageRepository(
        usageDao = database.usageDao(),
        preferencesRepository = preferencesRepository,
        usageStatsReader = usageStatsReader,
    )
    val dailyResetScheduler = DailyResetScheduler(application)
}

class ReelGuardApp : Application() {
    lateinit var container: AppContainer
        private set

    private val appScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
        appScope.launch {
            val prefs = container.preferencesRepository.getCurrentPreferences()
            container.usageRepository.ensureTodayInitialized()
            container.dailyResetScheduler.scheduleNextReset(prefs.resetHour, prefs.resetMinute)
        }
    }
}
