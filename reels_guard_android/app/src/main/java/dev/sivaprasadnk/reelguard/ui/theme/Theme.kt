package dev.sivaprasadnk.reelguard.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import dev.sivaprasadnk.reelguard.data.preferences.ThemeMode
import dev.sivaprasadnk.reelguard.domain.UsageSeverity

val WellnessGreen = Color(0xFF22C55E)
val WellnessOrange = Color(0xFFF59E0B)
val WellnessRed = Color(0xFFEF4444)
val WellnessBlue = Color(0xFF38BDF8)

private val DarkColorScheme = darkColorScheme(
    primary = WellnessGreen,
    onPrimary = Color(0xFF062011),
    secondary = Color(0xFF6366F1),
    onSecondary = Color.White,
    tertiary = WellnessOrange,
    background = Color(0xFF080E1C),
    onBackground = Color(0xFFF1F5F9),
    surface = Color(0xFF10192D),
    onSurface = Color(0xFFF1F5F9),
    surfaceVariant = Color(0xFF19253F),
    onSurfaceVariant = Color(0xFF94A3B8),
    outline = Color(0xFF2B3A55),
    error = WellnessRed,
    onError = Color.White,
)

private val LightColorScheme = lightColorScheme(
    primary = Color(0xFF16A34A),
    onPrimary = Color.White,
    secondary = Color(0xFF4F46E5),
    onSecondary = Color.White,
    tertiary = Color(0xFFD97706),
    background = Color(0xFFF6F8FC),
    onBackground = Color(0xFF0F172A),
    surface = Color.White,
    onSurface = Color(0xFF0F172A),
    surfaceVariant = Color(0xFFE9EFF8),
    onSurfaceVariant = Color(0xFF475569),
    outline = Color(0xFFCBD5E1),
    error = Color(0xFFDC2626),
    onError = Color.White,
)

private val ReelGuardTypography = Typography(
    headlineLarge = TextStyle(fontSize = 30.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.5).sp),
    headlineMedium = TextStyle(fontSize = 24.sp, fontWeight = FontWeight.Bold),
    titleLarge = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold),
    titleMedium = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold),
    bodyLarge = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.Normal),
    bodyMedium = TextStyle(fontSize = 13.5.sp, fontWeight = FontWeight.Normal),
    labelMedium = TextStyle(fontSize = 12.sp, fontWeight = FontWeight.Medium),
)

fun UsageSeverity.toColor(): Color = when (this) {
    UsageSeverity.GREEN -> WellnessGreen
    UsageSeverity.ORANGE -> WellnessOrange
    UsageSeverity.RED -> WellnessRed
    UsageSeverity.PAUSED -> Color(0xFF64748B)
}

@Composable
fun ReelGuardTheme(
    themeMode: ThemeMode = ThemeMode.DARK,
    content: @Composable () -> Unit,
) {
    val useDark = when (themeMode) {
        ThemeMode.DARK -> true
        ThemeMode.LIGHT -> false
        ThemeMode.SYSTEM -> isSystemInDarkTheme()
    }
    MaterialTheme(
        colorScheme = if (useDark) DarkColorScheme else LightColorScheme,
        typography = ReelGuardTypography,
        content = content,
    )
}
