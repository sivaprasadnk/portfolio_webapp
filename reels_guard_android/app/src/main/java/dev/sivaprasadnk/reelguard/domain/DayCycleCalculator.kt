package dev.sivaprasadnk.reelguard.domain

import java.time.Duration
import java.time.LocalTime
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter

/**
 * Computes logical "wellness day" keys and countdowns aligned with the user's configured
 * daily reset time (e.g., 00:00 midnight or 04:00 AM).
 */
object DayCycleCalculator {

    private val dateFormatter: DateTimeFormatter = DateTimeFormatter.ISO_LOCAL_DATE

    fun currentDateKey(
        now: ZonedDateTime,
        resetHour: Int,
        resetMinute: Int,
    ): String {
        val clampedHour = resetHour.coerceIn(0, 23)
        val clampedMinute = resetMinute.coerceIn(0, 59)
        val resetTime = LocalTime.of(clampedHour, clampedMinute)
        val logicalDate = if (now.toLocalTime().isBefore(resetTime)) {
            now.toLocalDate().minusDays(1)
        } else {
            now.toLocalDate()
        }
        return logicalDate.format(dateFormatter)
    }

    fun currentCycleStart(
        now: ZonedDateTime,
        resetHour: Int,
        resetMinute: Int,
    ): ZonedDateTime {
        val clampedHour = resetHour.coerceIn(0, 23)
        val clampedMinute = resetMinute.coerceIn(0, 59)
        val resetTime = LocalTime.of(clampedHour, clampedMinute)
        val startDate = if (now.toLocalTime().isBefore(resetTime)) {
            now.toLocalDate().minusDays(1)
        } else {
            now.toLocalDate()
        }
        return startDate.atTime(resetTime).atZone(now.zone)
    }

    fun nextResetZonedDateTime(
        now: ZonedDateTime,
        resetHour: Int,
        resetMinute: Int,
    ): ZonedDateTime {
        val clampedHour = resetHour.coerceIn(0, 23)
        val clampedMinute = resetMinute.coerceIn(0, 59)
        val resetTime = LocalTime.of(clampedHour, clampedMinute)
        val candidateToday = now.toLocalDate().atTime(resetTime).atZone(now.zone)
        return if (now.isBefore(candidateToday)) {
            candidateToday
        } else {
            candidateToday.plusDays(1)
        }
    }

    fun formatTimeUntilReset(
        now: ZonedDateTime,
        resetHour: Int,
        resetMinute: Int,
    ): String {
        val next = nextResetZonedDateTime(now, resetHour, resetMinute)
        val minutesTotal = Duration.between(now, next).toMinutes().coerceAtLeast(0)
        val hours = minutesTotal / 60
        val minutes = minutesTotal % 60
        return when {
            hours > 0 && minutes > 0 -> "${hours}h ${minutes}m"
            hours > 0 -> "${hours}h"
            else -> "${minutes}m"
        }
    }
}
