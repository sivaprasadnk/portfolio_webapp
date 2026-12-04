package dev.sivaprasadnk.reelguard.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey
import dev.sivaprasadnk.reelguard.domain.DailyUsageSummary

@Entity(tableName = "daily_usage")
data class DailyUsageEntity(
    @PrimaryKey
    val dateKey: String,
    val reelsWatched: Int,
    val dailyLimit: Int,
    val instagramTimeMs: Long,
    val limitExceeded: Boolean,
    val updatedAtMs: Long,
) {
    fun toDomain(): DailyUsageSummary = DailyUsageSummary(
        dateKey = dateKey,
        reelsWatched = reelsWatched,
        dailyLimit = dailyLimit,
        instagramTimeMs = instagramTimeMs,
        limitExceeded = limitExceeded,
    )
}
