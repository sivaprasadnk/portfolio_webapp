package dev.sivaprasadnk.reelguard.data.local

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "reel_events",
    indices = [Index(value = ["dateKey", "timestampMs"])],
)
data class ReelEventEntity(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0L,
    val dateKey: String,
    val signature: String,
    val timestampMs: Long,
)
