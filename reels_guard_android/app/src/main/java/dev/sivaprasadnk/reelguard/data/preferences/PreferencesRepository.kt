package dev.sivaprasadnk.reelguard.data.preferences

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

private val Context.reelGuardDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "reelguard_preferences",
)

class PreferencesRepository(private val context: Context) {

    private object Keys {
        val DAILY_LIMIT = intPreferencesKey("daily_limit")
        val HOURLY_LIMIT = intPreferencesKey("hourly_limit")
        val RESET_HOUR = intPreferencesKey("reset_hour")
        val RESET_MINUTE = intPreferencesKey("reset_minute")
        val TRACKING_ENABLED = booleanPreferencesKey("tracking_enabled")
        val STRICT_MODE_ENABLED = booleanPreferencesKey("strict_mode_enabled")
        val DAILY_TIME_LIMIT_MINUTES = intPreferencesKey("daily_time_limit_minutes")
        val THEME_MODE = stringPreferencesKey("theme_mode")
        val OVERRIDE_PIN = stringPreferencesKey("override_pin")
        val OVERRIDE_DATE_KEY = stringPreferencesKey("override_date_key")
    }

    val preferencesFlow: Flow<AppPreferences> = context.reelGuardDataStore.data.map { prefs ->
        val hourlyLimit = prefs[Keys.HOURLY_LIMIT]?.takeIf { it > 0 }
        val timeLimit = prefs[Keys.DAILY_TIME_LIMIT_MINUTES]?.takeIf { it > 0 }
        val theme = prefs[Keys.THEME_MODE]?.let { raw ->
            runCatching { ThemeMode.valueOf(raw) }.getOrNull()
        } ?: ThemeMode.DARK
        AppPreferences(
            dailyLimit = (prefs[Keys.DAILY_LIMIT] ?: 20).coerceIn(1, 500),
            hourlyLimit = hourlyLimit,
            resetHour = (prefs[Keys.RESET_HOUR] ?: 0).coerceIn(0, 23),
            resetMinute = (prefs[Keys.RESET_MINUTE] ?: 0).coerceIn(0, 59),
            trackingEnabled = prefs[Keys.TRACKING_ENABLED] ?: true,
            strictModeEnabled = prefs[Keys.STRICT_MODE_ENABLED] ?: false,
            dailyTimeLimitMinutes = timeLimit,
            themeMode = theme,
            overridePin = prefs[Keys.OVERRIDE_PIN] ?: "",
            overrideDateKey = prefs[Keys.OVERRIDE_DATE_KEY] ?: "",
        )
    }

    suspend fun getCurrentPreferences(): AppPreferences = preferencesFlow.first()

    suspend fun setDailyLimit(limit: Int) {
        val clamped = limit.coerceIn(1, 500)
        context.reelGuardDataStore.edit { it[Keys.DAILY_LIMIT] = clamped }
    }

    suspend fun setHourlyLimit(limit: Int?) {
        context.reelGuardDataStore.edit { prefs ->
            if (limit == null || limit <= 0) {
                prefs.remove(Keys.HOURLY_LIMIT)
            } else {
                prefs[Keys.HOURLY_LIMIT] = limit.coerceIn(1, 200)
            }
        }
    }

    suspend fun setResetTime(hour: Int, minute: Int) {
        context.reelGuardDataStore.edit {
            it[Keys.RESET_HOUR] = hour.coerceIn(0, 23)
            it[Keys.RESET_MINUTE] = minute.coerceIn(0, 59)
        }
    }

    suspend fun setTrackingEnabled(enabled: Boolean) {
        context.reelGuardDataStore.edit { it[Keys.TRACKING_ENABLED] = enabled }
    }

    suspend fun setStrictModeEnabled(enabled: Boolean) {
        context.reelGuardDataStore.edit { it[Keys.STRICT_MODE_ENABLED] = enabled }
    }

    suspend fun setDailyTimeLimitMinutes(minutes: Int?) {
        context.reelGuardDataStore.edit { prefs ->
            if (minutes == null || minutes <= 0) {
                prefs.remove(Keys.DAILY_TIME_LIMIT_MINUTES)
            } else {
                prefs[Keys.DAILY_TIME_LIMIT_MINUTES] = minutes.coerceIn(5, 720)
            }
        }
    }

    suspend fun setThemeMode(themeMode: ThemeMode) {
        context.reelGuardDataStore.edit { it[Keys.THEME_MODE] = themeMode.name }
    }

    suspend fun setOverridePin(pin: String) {
        val clean = pin.filter { it.isDigit() }.take(4)
        context.reelGuardDataStore.edit { it[Keys.OVERRIDE_PIN] = clean }
    }

    suspend fun setOverrideDateKey(dateKey: String) {
        context.reelGuardDataStore.edit { it[Keys.OVERRIDE_DATE_KEY] = dateKey }
    }
}
