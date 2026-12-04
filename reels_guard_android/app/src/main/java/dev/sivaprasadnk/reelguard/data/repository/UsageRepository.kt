package dev.sivaprasadnk.reelguard.data.repository

import dev.sivaprasadnk.reelguard.data.local.DailyUsageEntity
import dev.sivaprasadnk.reelguard.data.local.ReelEventEntity
import dev.sivaprasadnk.reelguard.data.local.UsageDao
import dev.sivaprasadnk.reelguard.data.preferences.AppPreferences
import dev.sivaprasadnk.reelguard.data.preferences.PreferencesRepository
import dev.sivaprasadnk.reelguard.data.preferences.ThemeMode
import dev.sivaprasadnk.reelguard.data.usage.InstagramUsageStatsReader
import dev.sivaprasadnk.reelguard.domain.DailyUsageSummary
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.time.ZonedDateTime
import java.time.temporal.ChronoUnit

@OptIn(ExperimentalCoroutinesApi::class)
class UsageRepository(
    private val usageDao: UsageDao,
    private val preferencesRepository: PreferencesRepository,
    private val usageStatsReader: InstagramUsageStatsReader,
) {
    private val writeMutex = Mutex()

    val preferencesFlow: Flow<AppPreferences> = preferencesRepository.preferencesFlow

    fun observeTodayUsage(): Flow<DailyUsageSummary> =
        preferencesFlow.flatMapLatest { prefs ->
            val dateKey = DayCycleCalculator.currentDateKey(
                ZonedDateTime.now(),
                prefs.resetHour,
                prefs.resetMinute,
            )
            val overrideActive = prefs.overrideDateKey == dateKey
            usageDao.observeDailyUsage(dateKey).map { entity ->
                val raw = entity?.toDomain() ?: DailyUsageSummary(
                    dateKey = dateKey,
                    reelsWatched = 0,
                    dailyLimit = prefs.dailyLimit,
                    instagramTimeMs = 0L,
                    limitExceeded = false,
                )
                if (!overrideActive && raw.reelsWatched > prefs.dailyLimit) {
                    raw.copy(reelsWatched = prefs.dailyLimit, limitExceeded = true)
                } else {
                    raw
                }
            }
        }

    fun observeHistory(): Flow<List<DailyUsageSummary>> =
        usageDao.observeAllDailyUsage().map { list -> list.map { it.toDomain() } }

    fun observeTodayEventTimestamps(): Flow<List<Long>> =
        preferencesFlow.flatMapLatest { prefs ->
            val dateKey = DayCycleCalculator.currentDateKey(
                ZonedDateTime.now(),
                prefs.resetHour,
                prefs.resetMinute,
            )
            usageDao.observeTimestampsForDate(dateKey)
        }

    suspend fun getCurrentHourReelsCount(now: ZonedDateTime = ZonedDateTime.now()): Int {
        val start = now.truncatedTo(ChronoUnit.HOURS)
        val startMs = start.toInstant().toEpochMilli()
        val endMs = start.plusHours(1).toInstant().toEpochMilli()
        return usageDao.countEventsInRange(startMs, endMs)
    }

    suspend fun setHourlyLimit(limit: Int?) {
        preferencesRepository.setHourlyLimit(limit)
    }

    suspend fun getCurrentDateKey(): String {
        val prefs = preferencesRepository.getCurrentPreferences()
        return DayCycleCalculator.currentDateKey(
            ZonedDateTime.now(),
            prefs.resetHour,
            prefs.resetMinute,
        )
    }

    suspend fun ensureTodayInitialized(): DailyUsageEntity = writeMutex.withLock {
        val prefs = preferencesRepository.getCurrentPreferences()
        val now = ZonedDateTime.now()
        val dateKey = DayCycleCalculator.currentDateKey(now, prefs.resetHour, prefs.resetMinute)
        val existing = usageDao.getDailyUsage(dateKey)
        if (existing != null) {
            return existing
        }
        val cycleStartMs = DayCycleCalculator.currentCycleStart(now, prefs.resetHour, prefs.resetMinute)
            .toInstant()
            .toEpochMilli()
        val igTime = usageStatsReader.getInstagramForegroundTimeMs(cycleStartMs, System.currentTimeMillis()) ?: 0L
        val created = DailyUsageEntity(
            dateKey = dateKey,
            reelsWatched = 0,
            dailyLimit = prefs.dailyLimit,
            instagramTimeMs = igTime,
            limitExceeded = false,
            updatedAtMs = System.currentTimeMillis(),
        )
        usageDao.upsertDailyUsage(created)
        return created
    }

    suspend fun getTodaySignatures(): Pair<String, List<String>> {
        val prefs = preferencesRepository.getCurrentPreferences()
        val dateKey = DayCycleCalculator.currentDateKey(
            ZonedDateTime.now(),
            prefs.resetHour,
            prefs.resetMinute,
        )
        return dateKey to usageDao.getSignaturesForDate(dateKey)
    }

    suspend fun recordReelWatched(signature: String, timestampMs: Long = System.currentTimeMillis()): DailyUsageEntity =
        writeMutex.withLock {
            val prefs = preferencesRepository.getCurrentPreferences()
            val now = ZonedDateTime.now()
            val dateKey = DayCycleCalculator.currentDateKey(now, prefs.resetHour, prefs.resetMinute)
            val existing = usageDao.getDailyUsage(dateKey)
            val currentCount = existing?.reelsWatched ?: 0
            val overrideActive = prefs.overrideDateKey == dateKey
            val cycleStartMs = DayCycleCalculator.currentCycleStart(now, prefs.resetHour, prefs.resetMinute)
                .toInstant()
                .toEpochMilli()
            val igTime = usageStatsReader.getInstagramForegroundTimeMs(cycleStartMs, timestampMs)
                ?: (existing?.instagramTimeMs ?: 0L)

            if (!overrideActive && currentCount >= prefs.dailyLimit) {
                val cappedCount = prefs.dailyLimit
                val capped = DailyUsageEntity(
                    dateKey = dateKey,
                    reelsWatched = cappedCount,
                    dailyLimit = prefs.dailyLimit,
                    instagramTimeMs = igTime,
                    limitExceeded = true,
                    updatedAtMs = timestampMs,
                )
                usageDao.upsertDailyUsage(capped)
                return@withLock capped
            }

            val newCount = currentCount + 1

            usageDao.insertReelEvent(
                ReelEventEntity(
                    dateKey = dateKey,
                    signature = signature,
                    timestampMs = timestampMs,
                ),
            )

            val updated = DailyUsageEntity(
                dateKey = dateKey,
                reelsWatched = newCount,
                dailyLimit = prefs.dailyLimit,
                instagramTimeMs = igTime,
                limitExceeded = newCount >= prefs.dailyLimit,
                updatedAtMs = timestampMs,
            )
            usageDao.upsertDailyUsage(updated)

            // Prune detailed reel events older than 14 days while keeping daily summaries forever.
            val fourteenDaysAgo = timestampMs - (14L * 24L * 60L * 60L * 1000L)
            usageDao.pruneReelEventsBefore(fourteenDaysAgo)
            updated
        }

    suspend fun syncInstagramTime(): DailyUsageEntity = writeMutex.withLock {
        val prefs = preferencesRepository.getCurrentPreferences()
        val now = ZonedDateTime.now()
        val dateKey = DayCycleCalculator.currentDateKey(now, prefs.resetHour, prefs.resetMinute)
        val existing = usageDao.getDailyUsage(dateKey)
        val nowMs = System.currentTimeMillis()
        val cycleStartMs = DayCycleCalculator.currentCycleStart(now, prefs.resetHour, prefs.resetMinute)
            .toInstant()
            .toEpochMilli()
        val igTime = usageStatsReader.getInstagramForegroundTimeMs(cycleStartMs, nowMs)
            ?: (existing?.instagramTimeMs ?: 0L)
        val watched = existing?.reelsWatched ?: 0
        val updated = DailyUsageEntity(
            dateKey = dateKey,
            reelsWatched = watched,
            dailyLimit = prefs.dailyLimit,
            instagramTimeMs = igTime,
            limitExceeded = watched >= prefs.dailyLimit,
            updatedAtMs = nowMs,
        )
        usageDao.upsertDailyUsage(updated)
        updated
    }

    suspend fun updateDailyLimit(newLimit: Int) {
        preferencesRepository.setDailyLimit(newLimit)
        writeMutex.withLock {
            val prefs = preferencesRepository.getCurrentPreferences()
            val dateKey = DayCycleCalculator.currentDateKey(
                ZonedDateTime.now(),
                prefs.resetHour,
                prefs.resetMinute,
            )
            val existing = usageDao.getDailyUsage(dateKey)
            if (existing != null) {
                usageDao.upsertDailyUsage(
                    existing.copy(
                        dailyLimit = prefs.dailyLimit,
                        limitExceeded = existing.reelsWatched >= prefs.dailyLimit,
                        updatedAtMs = System.currentTimeMillis(),
                    ),
                )
            }
        }
    }

    suspend fun updateResetTime(hour: Int, minute: Int) {
        preferencesRepository.setResetTime(hour, minute)
        ensureTodayInitialized()
    }

    suspend fun setTrackingEnabled(enabled: Boolean) {
        preferencesRepository.setTrackingEnabled(enabled)
    }

    suspend fun setStrictModeEnabled(enabled: Boolean) {
        preferencesRepository.setStrictModeEnabled(enabled)
    }

    suspend fun setDailyTimeLimitMinutes(minutes: Int?) {
        preferencesRepository.setDailyTimeLimitMinutes(minutes)
    }

    suspend fun setThemeMode(themeMode: ThemeMode) {
        preferencesRepository.setThemeMode(themeMode)
    }

    suspend fun setOverridePin(pin: String) {
        preferencesRepository.setOverridePin(pin)
    }

    suspend fun grantIntentionalOverrideForToday() {
        val dateKey = getCurrentDateKey()
        preferencesRepository.setOverrideDateKey(dateKey)
    }

    suspend fun clearIntentionalOverride() {
        preferencesRepository.setOverrideDateKey("")
    }
}
