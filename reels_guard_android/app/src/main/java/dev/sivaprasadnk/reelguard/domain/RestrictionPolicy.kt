package dev.sivaprasadnk.reelguard.domain

enum class UsageSeverity {
    GREEN,
    ORANGE,
    RED,
    PAUSED,
}

enum class RestrictionReason {
    NONE,
    REELS_LIMIT_REACHED,
    HOURLY_LIMIT_REACHED,
    INSTAGRAM_TIME_LIMIT_REACHED,
}

data class RestrictionDecision(
    val shouldRestrict: Boolean,
    val reason: RestrictionReason,
    val severity: UsageSeverity,
    val canDismissOverlay: Boolean,
    val blocksCurrentScreen: Boolean,
)

/**
 * Central policy engine determining dashboard severity colors and whether Instagram Reels
 * (or all of Instagram when a daily time limit is exceeded) should be restricted.
 */
object RestrictionPolicy {

    fun evaluate(
        reelsWatched: Int,
        dailyLimit: Int,
        instagramTimeMs: Long,
        dailyTimeLimitMinutes: Int?,
        trackingEnabled: Boolean,
        strictModeEnabled: Boolean,
        overrideActive: Boolean,
        screenType: InstagramScreenType,
        hourlyReelsWatched: Int = 0,
        hourlyLimit: Int? = null,
    ): RestrictionDecision {
        if (!trackingEnabled) {
            return RestrictionDecision(
                shouldRestrict = false,
                reason = RestrictionReason.NONE,
                severity = UsageSeverity.PAUSED,
                canDismissOverlay = true,
                blocksCurrentScreen = false,
            )
        }

        val safeLimit = dailyLimit.coerceAtLeast(1)
        val reelsRatio = reelsWatched.toFloat() / safeLimit.toFloat()
        val reelsLimitReached = reelsWatched >= safeLimit
        val hourlyLimitReached = hourlyLimit != null && hourlyLimit > 0 && hourlyReelsWatched >= hourlyLimit

        val timeLimitMs = dailyTimeLimitMinutes?.takeIf { it > 0 }?.let { it * 60_000L }
        val timeLimitReached = timeLimitMs != null && instagramTimeMs >= timeLimitMs

        val severity = when {
            reelsLimitReached || hourlyLimitReached || timeLimitReached -> UsageSeverity.RED
            reelsRatio >= 0.75f -> UsageSeverity.ORANGE
            else -> UsageSeverity.GREEN
        }

        if (overrideActive) {
            return RestrictionDecision(
                shouldRestrict = false,
                reason = RestrictionReason.NONE,
                severity = severity,
                canDismissOverlay = true,
                blocksCurrentScreen = false,
            )
        }

        return when {
            timeLimitReached -> RestrictionDecision(
                shouldRestrict = true,
                reason = RestrictionReason.INSTAGRAM_TIME_LIMIT_REACHED,
                severity = UsageSeverity.RED,
                canDismissOverlay = !strictModeEnabled,
                blocksCurrentScreen = screenType != InstagramScreenType.NON_INSTAGRAM,
            )

            reelsLimitReached -> RestrictionDecision(
                shouldRestrict = true,
                reason = RestrictionReason.REELS_LIMIT_REACHED,
                severity = UsageSeverity.RED,
                canDismissOverlay = !strictModeEnabled,
                // Restrict Instagram completely once the daily Reels limit is reached.
                blocksCurrentScreen = screenType != InstagramScreenType.NON_INSTAGRAM,
            )

            hourlyLimitReached -> RestrictionDecision(
                shouldRestrict = true,
                reason = RestrictionReason.HOURLY_LIMIT_REACHED,
                severity = UsageSeverity.RED,
                canDismissOverlay = !strictModeEnabled,
                blocksCurrentScreen = screenType != InstagramScreenType.NON_INSTAGRAM,
            )

            else -> RestrictionDecision(
                shouldRestrict = false,
                reason = RestrictionReason.NONE,
                severity = severity,
                canDismissOverlay = true,
                blocksCurrentScreen = false,
            )
        }
    }
}
