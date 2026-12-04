package dev.sivaprasadnk.reelguard.data.local

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase

@Database(
    entities = [DailyUsageEntity::class, ReelEventEntity::class],
    version = 1,
    exportSchema = true,
)
abstract class ReelGuardDatabase : RoomDatabase() {
    abstract fun usageDao(): UsageDao

    companion object {
        fun build(context: Context): ReelGuardDatabase = Room.databaseBuilder(
            context.applicationContext,
            ReelGuardDatabase::class.java,
            "reelguard.db",
        ).build()
    }
}
