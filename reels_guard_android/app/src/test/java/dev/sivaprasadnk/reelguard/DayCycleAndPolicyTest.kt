package dev.sivaprasadnk.reelguard

import dev.sivaprasadnk.reelguard.domain.DailyUsageSummary
import dev.sivaprasadnk.reelguard.domain.DayCycleCalculator
import dev.sivaprasadnk.reelguard.domain.InstagramScreenType
import dev.sivaprasadnk.reelguard.domain.RestrictionPolicy
import dev.sivaprasadnk.reelguard.domain.RestrictionReason
import dev.sivaprasadnk.reelguard.domain.StatisticsCalculator
import dev.sivaprasadnk.reelguard.domain.UsageSeverity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneId
import java.time.ZonedDateTime

class DayCycleAndPolicyTest {

    @Test
    fun `day cycle calculator aligns date key with custom reset time`() {
        val zone = ZoneId.of("UTC")
        val beforeReset = ZonedDateTime.of(2026, 11, 23, 3, 30, 0, 0, zone)
        val afterReset = ZonedDateTime.of(2026, 11, 23, 4, 5, 0, 0, zone)

        assertEquals("2026-11-22", DayCycleCalculator.currentDateKey(beforeReset, 4, 0))
        assertEquals("2026-11-23", DayCycleCalculator.currentDateKey(afterReset, 4, 0))
        assertEquals("30m", DayCycleCalculator.formatTimeUntilReset(beforeReset, 4, 0))
    }

    @Test
    fun `restriction policy selectively blocks Reels without blocking DMs or Profile`() {
        val green = RestrictionPolicy.evaluate(
            reelsWatched = 10,
            dailyLimit = 20,
            instagramTimeMs = 600_000L,
            dailyTimeLimitMinutes = null,
            trackingEnabled = true,
            strictModeEnabled = false,
            overrideActive = false,
            screenType = InstagramScreenType.REELS_FEED,
        )
        assertEquals(UsageSeverity.GREEN, green.severity)
        assertFalse(green.shouldRestrict)

        val orange = RestrictionPolicy.evaluate(
            reelsWatched = 15,
            dailyLimit = 20,
            instagramTimeMs = 600_000L,
            dailyTimeLimitMinutes = null,
            trackingEnabled = true,
            strictModeEnabled = false,
            overrideActive = false,
            screenType = InstagramScreenType.REELS_FEED,
        )
        assertEquals(UsageSeverity.ORANGE, orange.severity)
        assertFalse(orange.shouldRestrict)

        val redReels = RestrictionPolicy.evaluate(
            reelsWatched = 20,
            dailyLimit = 20,
            instagramTimeMs = 600_000L,
            dailyTimeLimitMinutes = null,
            trackingEnabled = true,
            strictModeEnabled = true,
            overrideActive = false,
            screenType = InstagramScreenType.REELS_FEED,
        )
        assertEquals(UsageSeverity.RED, redReels.severity)
        assertTrue(redReels.shouldRestrict)
        assertTrue(redReels.blocksCurrentScreen)
        assertFalse(redReels.canDismissOverlay)
        assertEquals(RestrictionReason.REELS_LIMIT_REACHED, redReels.reason)

        val redDms = RestrictionPolicy.evaluate(
            reelsWatched = 20,
            dailyLimit = 20,
            instagramTimeMs = 600_000L,
            dailyTimeLimitMinutes = null,
            trackingEnabled = true,
            strictModeEnabled = true,
            overrideActive = false,
            screenType = InstagramScreenType.DIRECT_MESSAGES,
        )
        assertTrue(redDms.shouldRestrict)
        assertTrue(redDms.blocksCurrentScreen)
    }

    @Test
    fun `statistics calculator computes weekly points, monthly summary, and best day`() {
        val records = listOf(
            DailyUsageSummary("2026-11-23", 15, 20, 900_000L, false),
            DailyUsageSummary("2026-11-22", 24, 20, 1_500_000L, true),
            DailyUsageSummary("2026-11-21", 6, 20, 300_000L, false),
        )

        val weekly = StatisticsCalculator.buildWeeklyPoints(records, "2026-11-23", 20)
        assertEquals(7, weekly.size)
        assertEquals(15, weekly.last().reelsWatched)

        val monthly = StatisticsCalculator.calculateMonthlyStats(records, "2026-11-23")
        assertEquals(45, monthly.totalReels)
        assertEquals(3, monthly.daysTracked)
        assertEquals(2, monthly.daysWithinLimit)
        assertEquals(1, monthly.daysExceeded)
        assertEquals("2026-11-21", monthly.bestDay?.dateKey)
        assertEquals(1, monthly.currentStreakDays)
    }

    @Test
    fun `hourly summary counts current hour, peak hour, and enforces optional hourly cap`() {
        val zone = ZoneId.of("UTC")
        val now = ZonedDateTime.of(2026, 11, 23, 17, 40, 0, 0, zone)
        val timestamps = listOf(
            ZonedDateTime.of(2026, 11, 23, 14, 10, 0, 0, zone).toInstant().toEpochMilli(),
            ZonedDateTime.of(2026, 11, 23, 14, 20, 0, 0, zone).toInstant().toEpochMilli(),
            ZonedDateTime.of(2026, 11, 23, 14, 30, 0, 0, zone).toInstant().toEpochMilli(),
            ZonedDateTime.of(2026, 11, 23, 17, 5, 0, 0, zone).toInstant().toEpochMilli(),
            ZonedDateTime.of(2026, 11, 23, 17, 25, 0, 0, zone).toInstant().toEpochMilli(),
        )

        val hourly = StatisticsCalculator.buildHourlySummary(timestamps, now, resetHour = 0)
        assertEquals(2, hourly.currentHourCount)
        assertEquals("17:00–18:00", hourly.currentHourLabel)
        assertEquals("14:00–15:00", hourly.peakHourLabel)
        assertEquals(3, hourly.peakHourCount)
        assertEquals(24, hourly.points.size)

        val hourlyDecision = RestrictionPolicy.evaluate(
            reelsWatched = 5,
            dailyLimit = 20,
            instagramTimeMs = 120_000L,
            dailyTimeLimitMinutes = null,
            trackingEnabled = true,
            strictModeEnabled = false,
            overrideActive = false,
            screenType = InstagramScreenType.HOME_FEED,
            hourlyReelsWatched = 3,
            hourlyLimit = 3,
        )
        assertTrue(hourlyDecision.shouldRestrict)
        assertTrue(hourlyDecision.blocksCurrentScreen)
        assertEquals(RestrictionReason.HOURLY_LIMIT_REACHED, hourlyDecision.reason)
    }
}
