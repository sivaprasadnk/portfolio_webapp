package dev.sivaprasadnk.reelguard.data.preferences

enum class ThemeMode {
    DARK,
    LIGHT,
    SYSTEM,
}

data class AppPreferences(
    val dailyLimit: Int = 20,
    val hourlyLimit: Int? = null,
    val resetHour: Int = 0,
    val resetMinute: Int = 0,
    val trackingEnabled: Boolean = true,
    val strictModeEnabled: Boolean = false,
    val dailyTimeLimitMinutes: Int? = null,
    val themeMode: ThemeMode = ThemeMode.DARK,
    val overridePin: String = "",
    val overrideDateKey: String = "",
)
