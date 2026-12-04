package dev.sivaprasadnk.reelguard.domain

enum class InstagramScreenType(val displayLabel: String) {
    REELS_FEED("Instagram Reels"),
    HOME_FEED("Home Feed"),
    STORIES("Stories"),
    DIRECT_MESSAGES("Direct Messages"),
    PROFILE("Profile"),
    COMMENTS_SHEET("Comments"),
    LIVE_VIDEO("Live Video"),
    SEARCH_EXPLORE("Explore / Search"),
    OTHER_INSTAGRAM("Instagram (Other)"),
    NON_INSTAGRAM("Outside Instagram"),
}

data class NodeBounds(
    val left: Int,
    val top: Int,
    val right: Int,
    val bottom: Int,
) {
    val width: Int get() = (right - left).coerceAtLeast(0)
    val height: Int get() = (bottom - top).coerceAtLeast(0)
}

/**
 * Pure Kotlin snapshot of an AccessibilityNodeInfo so screen analysis can run safely
 * and deterministically in both Android AccessibilityService and JVM unit tests.
 */
data class UiNodeSnapshot(
    val viewIdResourceName: String? = null,
    val className: String? = null,
    val text: String? = null,
    val contentDescription: String? = null,
    val isSelected: Boolean = false,
    val isClickable: Boolean = false,
    val isScrollable: Boolean = false,
    val isVisibleToUser: Boolean = true,
    val bounds: NodeBounds = NodeBounds(0, 0, 0, 0),
    val depth: Int = 0,
)

data class ReelDetectionResult(
    val screenType: InstagramScreenType,
    val reelSignature: String?,
    val confidence: Float,
    val reason: String,
)
