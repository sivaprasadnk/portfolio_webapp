package dev.sivaprasadnk.reelguard.domain

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.util.Locale

data class DailyUsageSummary(
    val dateKey: String,
    val reelsWatched: Int,
    val dailyLimit: Int,
    val instagramTimeMs: Long,
    val limitExceeded: Boolean,
)

data class WeeklyPoint(
    val dateKey: String,
    val dayLabel: String,
    val reelsWatched: Int,
    val dailyLimit: Int,
    val exceeded: Boolean,
)

data class HourlyPoint(
    val hour: Int,
    val label: String,
    val reelsWatched: Int,
    val isCurrentHour: Boolean,
)

data class HourlySummary(
    val currentHourCount: Int = 0,
    val currentHourLabel: String = "",
    val peakHourLabel: String? = null,
    val peakHourCount: Int = 0,
    val points: List<HourlyPoint> = emptyList(),
)

data class MonthlyStats(
    val totalReels: Int,
    val averagePerDay: Float,
    val daysTracked: Int,
    val daysWithinLimit: Int,
    val daysExceeded: Int,
    val bestDay: DailyUsageSummary?,
    val currentStreakDays: Int,
)

object StatisticsCalculator {

    fun buildHourlySummary(
        eventTimestampsMs: List<Long>,
        now: ZonedDateTime,
        resetHour: Int,
        zoneId: ZoneId = now.zone,
    ): HourlySummary {
        val currentHour = now.hour
        val currentHourStartMs = now.truncatedTo(ChronoUnit.HOURS).toInstant().toEpochMilli()
        val currentHourEndMs = now.truncatedTo(ChronoUnit.HOURS).plusHours(1).toInstant().toEpochMilli()

        val countsByHour = IntArray(24)
        var currentHourCount = 0

        for (ts in eventTimestampsMs) {
            if (ts in currentHourStartMs until currentHourEndMs) {
                currentHourCount++
            }
            val eventHour = Instant.ofEpochMilli(ts).atZone(zoneId).hour
            countsByHour[eventHour]++
        }

        val startHour = resetHour.coerceIn(0, 23)
        val points = (0..23).map { offset ->
            val hour = (startHour + offset) % 24
            HourlyPoint(
                hour = hour,
                label = "%02d".format(hour),
                reelsWatched = countsByHour[hour],
                isCurrentHour = hour == currentHour,
            )
        }

        val peakPoint = points.filter { it.reelsWatched > 0 }
            .maxByOrNull { it.reelsWatched }

        val nextHour = (currentHour + 1) % 24
        val currentHourLabel = "%02d:00–%02d:00".format(currentHour, nextHour)
        val peakHourLabel = peakPoint?.let {
            val nextPeak = (it.hour + 1) % 24
            "%02d:00–%02d:00".format(it.hour, nextPeak)
        }

        return HourlySummary(
            currentHourCount = currentHourCount,
            currentHourLabel = currentHourLabel,
            peakHourLabel = peakHourLabel,
            peakHourCount = peakPoint?.reelsWatched ?: 0,
            points = points,
        )
    }

    fun buildWeeklyPoints(
        records: List<DailyUsageSummary>,
        todayDateKey: String,
        defaultLimit: Int,
    ): List<WeeklyPoint> {
        val today = runCatching { LocalDate.parse(todayDateKey) }.getOrElse { LocalDate.now() }
        val byDate = records.associateBy { it.dateKey }
        return (6 downTo 0).map { daysAgo ->
            val date = today.minusDays(daysAgo.toLong())
            val key = date.toString()
            val record = byDate[key]
            val label = date.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.getDefault())
            WeeklyPoint(
                dateKey = key,
                dayLabel = label,
                reelsWatched = record?.reelsWatched ?: 0,
                dailyLimit = record?.dailyLimit ?: defaultLimit,
                exceeded = record?.limitExceeded ?: false,
            )
        }
    }

    fun calculateMonthlyStats(
        records: List<DailyUsageSummary>,
        todayDateKey: String,
    ): MonthlyStats {
        val today = runCatching { LocalDate.parse(todayDateKey) }.getOrElse { LocalDate.now() }
        val cutoff = today.minusDays(29)
        val monthlyRecords = records.filter { rec ->
            val parsed = runCatching { LocalDate.parse(rec.dateKey) }.getOrNull() ?: return@filter false
            !parsed.isBefore(cutoff) && !parsed.isAfter(today)
        }.sortedByDescending { it.dateKey }

        if (monthlyRecords.isEmpty()) {
            return MonthlyStats(
                totalReels = 0,
                averagePerDay = 0f,
                daysTracked = 0,
                daysWithinLimit = 0,
                daysExceeded = 0,
                bestDay = null,
                currentStreakDays = 0,
            )
        }

        val totalReels = monthlyRecords.sumOf { it.reelsWatched }
        val daysTracked = monthlyRecords.size
        val daysExceeded = monthlyRecords.count { it.limitExceeded }
        val daysWithinLimit = daysTracked - daysExceeded
        val averagePerDay = totalReels.toFloat() / daysTracked.toFloat()
        val bestDay = monthlyRecords.minWithOrNull(
            compareBy<DailyUsageSummary> { it.reelsWatched }.thenByDescending { it.dateKey },
        )

        var streak = 0
        for (rec in monthlyRecords) {
            if (!rec.limitExceeded) {
                streak++
            } else {
                break
            }
        }

        return MonthlyStats(
            totalReels = totalReels,
            averagePerDay = averagePerDay,
            daysTracked = daysTracked,
            daysWithinLimit = daysWithinLimit,
            daysExceeded = daysExceeded,
            bestDay = bestDay,
            currentStreakDays = streak,
        )
    }
}
