package dev.sivaprasadnk.reelguard.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface UsageDao {

    @Query("SELECT * FROM daily_usage WHERE dateKey = :dateKey LIMIT 1")
    fun observeDailyUsage(dateKey: String): Flow<DailyUsageEntity?>

    @Query("SELECT * FROM daily_usage WHERE dateKey = :dateKey LIMIT 1")
    suspend fun getDailyUsage(dateKey: String): DailyUsageEntity?

    @Query("SELECT * FROM daily_usage ORDER BY dateKey DESC")
    fun observeAllDailyUsage(): Flow<List<DailyUsageEntity>>

    @Query("SELECT * FROM daily_usage ORDER BY dateKey DESC LIMIT :limit")
    suspend fun getRecentDailyUsage(limit: Int): List<DailyUsageEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertDailyUsage(entity: DailyUsageEntity)

    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun insertReelEvent(event: ReelEventEntity)

    @Query("SELECT signature FROM reel_events WHERE dateKey = :dateKey ORDER BY timestampMs ASC")
    suspend fun getSignaturesForDate(dateKey: String): List<String>

    @Query("SELECT timestampMs FROM reel_events WHERE dateKey = :dateKey ORDER BY timestampMs ASC")
    fun observeTimestampsForDate(dateKey: String): Flow<List<Long>>

    @Query("SELECT COUNT(*) FROM reel_events WHERE timestampMs >= :startMs AND timestampMs < :endMs")
    suspend fun countEventsInRange(startMs: Long, endMs: Long): Int

    @Query("DELETE FROM reel_events WHERE timestampMs < :cutoffMs")
    suspend fun pruneReelEventsBefore(cutoffMs: Long)
}
