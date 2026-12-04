package dev.sivaprasadnk.reelguard.domain

import java.security.MessageDigest

/**
 * Heuristic UI hierarchy analyzer that inspects visible Instagram accessibility nodes
 * and distinguishes active Reels playback from Home Feed, Stories, Direct Messages,
 * Profiles, Comments sheets, and Live broadcasts.
 */
class InstagramReelDetector {

    companion object {
        const val INSTAGRAM_PACKAGE = "com.instagram.android"

        private val COMMENTS_IDS = listOf(
            "comment_composer",
            "comments_sheet",
            "row_comment",
            "comment_list",
            "comments_thread",
        )

        private val DM_IDS = listOf(
            "direct_thread",
            "direct_inbox",
            "row_thread_composer",
            "message_list",
            "direct_messaging",
            "thread_fragment",
            "direct_private_share",
        )

        private val LIVE_IDS = listOf(
            "live_badge",
            "iglive_",
            "broadcast_",
            "live_video",
        )

        // Note: Instagram internally names Stories viewer classes/IDs `reel_viewer_*`,
        // whereas Reels use `clips_*`. Explicitly excluding `reel_viewer_*` prevents
        // miscounting Stories as Reels.
        private val STORY_IDS = listOf(
            "reel_viewer_progress",
            "story_progress",
            "reel_viewer_root",
            "reel_viewer_container",
            "reel_viewer_header",
            "story_reply",
        )

        // Do NOT include generic container IDs like `coordinator_root_layout` because
        // Instagram reuses them across all tabs including Reels.
        private val PROFILE_IDS = listOf(
            "profile_header",
            "row_profile_header",
            "profile_tab_layout",
            "profile_bio",
            "profile_user_info",
        )

        private val HOME_FEED_IDS = listOf(
            "reel_tray",
            "tray_list",
            "main_feed_list",
            "row_feed_photo_profile_name",
            "feed_recycler_view",
        )

        private val CLIPS_CORE_IDS = listOf(
            "clips_viewer",
            "clips_video",
            "clips_author",
            "clips_ufi",
            "clips_caption",
            "clips_audio",
            "clips_media",
            "clips_item",
            "clips_overlay",
            "clips_root",
            "reel_player",
        )

        private val CHROME_WORDS = setOf(
            "reels",
            "home",
            "search",
            "explore",
            "profile",
            "follow",
            "following",
            "like",
            "unlike",
            "comment",
            "comments",
            "share",
            "send",
            "more",
            "audio",
            "original audio",
            "mute",
            "unmute",
            "remix",
            "sponsored",
        )

        private val VOLATILE_METRIC_REGEX = Regex(
            """^\d[\d,.]*\s*[KMBkmb]?$|^\d{1,2}:\d{2}$""",
        )
    }

    fun analyze(
        packageName: String?,
        nodes: List<UiNodeSnapshot>,
        viewportWidth: Int = 1080,
        viewportHeight: Int = 2400,
        eventClassName: String? = null,
    ): ReelDetectionResult {
        if (packageName != INSTAGRAM_PACKAGE) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.NON_INSTAGRAM,
                reelSignature = null,
                confidence = 1f,
                reason = "Foreground package is not Instagram",
            )
        }

        // Ignore invisible or completely off-screen nodes (e.g., off-screen tabs in ViewPager)
        val visibleNodes = nodes.filter { node ->
            if (!node.isVisibleToUser) return@filter false
            val b = node.bounds
            if (b.right == 0 && b.bottom == 0 && b.left == 0 && b.top == 0) {
                // Keep synthetic/headless nodes in tests that omit bounds
                true
            } else {
                val withinX = b.right > 0 && (viewportWidth <= 0 || b.left < viewportWidth)
                val withinY = b.bottom > 0 && (viewportHeight <= 0 || b.top < viewportHeight)
                withinX && withinY
            }
        }

        if (visibleNodes.isEmpty()) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.OTHER_INSTAGRAM,
                reelSignature = null,
                confidence = 0.2f,
                reason = "No visible accessibility nodes",
            )
        }

        val lowerIds = visibleNodes.mapNotNull { it.viewIdResourceName?.lowercase() }
        val lowerTexts = visibleNodes.mapNotNull { it.text?.trim()?.lowercase()?.takeIf(String::isNotEmpty) }
        val lowerDescs = visibleNodes.mapNotNull { it.contentDescription?.trim()?.lowercase()?.takeIf(String::isNotEmpty) }
        val lowerEventClass = eventClassName?.lowercase().orEmpty()

        // 1. Exclude Comments bottom sheet (can overlay Reels without changing the Reel itself)
        if (hasAnyId(lowerIds, COMMENTS_IDS) ||
            lowerTexts.any { it.startsWith("add a comment") } ||
            (lowerTexts.any { it == "comments" } && lowerIds.any { it.contains("bottom_sheet") || it.contains("composer") })
        ) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.COMMENTS_SHEET,
                reelSignature = null,
                confidence = 0.95f,
                reason = "Comments overlay or composer detected",
            )
        }

        // 2. Exclude Direct Messages
        if (hasAnyId(lowerIds, DM_IDS) ||
            lowerEventClass.contains("direct") ||
            (lowerTexts.any { it == "message..." || it == "messages" } && lowerTexts.any { it == "notes" || it == "requests" })
        ) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.DIRECT_MESSAGES,
                reelSignature = null,
                confidence = 0.95f,
                reason = "Direct Messages inbox or thread detected",
            )
        }

        // 3. Exclude Live Video
        if (hasAnyId(lowerIds, LIVE_IDS) ||
            lowerTexts.any { it == "live" } ||
            lowerDescs.any { it == "live" || it.contains("live video") || it.contains("watching now") }
        ) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.LIVE_VIDEO,
                reelSignature = null,
                confidence = 0.92f,
                reason = "Instagram Live indicator detected",
            )
        }

        // 4. Exclude Stories (including Instagram's `reel_viewer_*` internal naming)
        val hasClipsCore = hasAnyId(lowerIds, CLIPS_CORE_IDS)
        if (hasAnyId(lowerIds, STORY_IDS) ||
            (!hasClipsCore && lowerTexts.any { it == "send message" }) ||
            lowerDescs.any { it.contains("story") && (it.contains("progress") || it.contains("pause")) }
        ) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.STORIES,
                reelSignature = null,
                confidence = 0.94f,
                reason = "Instagram Stories viewer detected",
            )
        }

        // 5. Exclude Profile screen
        val hasProfileCluster =
            lowerTexts.any { it == "posts" || it.endsWith(" posts") } &&
                lowerTexts.any { it == "followers" || it.endsWith(" followers") } &&
                lowerTexts.any { it == "following" || it.endsWith(" following") }
        if (!hasClipsCore && (hasAnyId(lowerIds, PROFILE_IDS) || hasProfileCluster)) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.PROFILE,
                reelSignature = null,
                confidence = 0.92f,
                reason = "Instagram Profile layout detected",
            )
        }

        // 6. Exclude Home Feed (when not inside clips viewer)
        if (!hasClipsCore && hasAnyId(lowerIds, HOME_FEED_IDS)) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.HOME_FEED,
                reelSignature = null,
                confidence = 0.90f,
                reason = "Instagram Home Feed layout detected",
            )
        }

        // 7. Detect Reels Feed via strong `clips_*` resource IDs
        val hasFullScreenContainer = visibleNodes.any { node ->
            val cls = node.className?.lowercase().orEmpty()
            val isPagerOrList = cls.contains("viewpager") ||
                cls.contains("pager") ||
                node.isScrollable
            val largeHeight = viewportHeight <= 0 || node.bounds.height >= (viewportHeight * 0.60f)
            val largeWidth = viewportWidth <= 0 || node.bounds.width >= (viewportWidth * 0.75f)
            isPagerOrList && largeHeight && largeWidth
        }

        if (hasClipsCore) {
            val signature = extractReelSignature(visibleNodes, viewportHeight)
            return ReelDetectionResult(
                screenType = InstagramScreenType.REELS_FEED,
                reelSignature = signature,
                confidence = if (hasFullScreenContainer) 0.98f else 0.90f,
                reason = "Matched Instagram Reels clips_* UI hierarchy",
            )
        }

        // 8. Structural & TalkBack fallback when Instagram obfuscates IDs (Litho / Bloks)
        val reelsTabSelected = visibleNodes.any { node ->
            node.isSelected && (
                node.contentDescription?.equals("Reels", ignoreCase = true) == true ||
                    node.text?.equals("Reels", ignoreCase = true) == true ||
                    node.viewIdResourceName?.lowercase()?.contains("clips_tab") == true
                )
        }

        val hasReelsTopHeader = visibleNodes.any { node ->
            val t = node.text?.trim() ?: node.contentDescription?.trim()
            val isReelsLabel = t.equals("Reels", ignoreCase = true)
            val nearTop = viewportHeight <= 0 || (node.bounds.top >= 0 && node.bounds.bottom in 1..(viewportHeight * 0.25f).toInt())
            isReelsLabel && nearTop
        }

        val hasReelByTalkBack = lowerDescs.any {
            it.contains("reel by ") || it.contains("reels video") || it.contains("video by ")
        }

        val hasLikeSignal = lowerDescs.any {
            it == "like" || it == "unlike" || it.startsWith("like ") || it.endsWith(" likes")
        }
        val hasCommentSignal = lowerDescs.any {
            it == "comment" || it == "comments" || it.contains("comment")
        }
        val hasShareSignal = lowerDescs.any {
            it == "share" || it == "send" || it.startsWith("share ") || it.startsWith("send ") || it.contains("repost")
        }
        val hasAudioOrMoreSignal = lowerDescs.any {
            it.contains("audio") || it.contains("music") || it.contains("more") || it.contains("remix") || it.contains("mute")
        }

        val actionRailSignals = listOf(
            hasLikeSignal,
            hasCommentSignal,
            hasShareSignal,
            hasAudioOrMoreSignal,
        ).count { it }

        if ((hasFullScreenContainer && (reelsTabSelected || hasReelsTopHeader || actionRailSignals >= 3)) ||
            (hasReelByTalkBack && actionRailSignals >= 2) ||
            (reelsTabSelected && actionRailSignals >= 3)
        ) {
            val signature = extractReelSignature(visibleNodes, viewportHeight)
            return ReelDetectionResult(
                screenType = InstagramScreenType.REELS_FEED,
                reelSignature = signature,
                confidence = if (reelsTabSelected && actionRailSignals >= 3) 0.90f else 0.80f,
                reason = "Matched Reels structural & action-rail layout",
            )
        }

        if (lowerIds.any { it.contains("search") || it.contains("explore") }) {
            return ReelDetectionResult(
                screenType = InstagramScreenType.SEARCH_EXPLORE,
                reelSignature = null,
                confidence = 0.8f,
                reason = "Explore / Search screen detected",
            )
        }

        return ReelDetectionResult(
            screenType = InstagramScreenType.OTHER_INSTAGRAM,
            reelSignature = null,
            confidence = 0.5f,
            reason = "Other Instagram screen",
        )
    }

    private fun hasAnyId(ids: List<String>, patterns: List<String>): Boolean =
        ids.any { id -> patterns.any { pattern -> id.contains(pattern) } }

    /**
     * Builds a stable signature for the currently visible Reel using author, audio, and
     * caption signals while ignoring volatile counters (likes/comments/timers) and mute toggles.
     */
    internal fun extractReelSignature(
        nodes: List<UiNodeSnapshot>,
        viewportHeight: Int = 2400,
    ): String {
        val authorCandidate = nodes.firstNotNullOfOrNull { node ->
            val id = node.viewIdResourceName?.lowercase().orEmpty()
            val text = node.text?.trim()?.takeIf { it.isNotEmpty() }
            val desc = node.contentDescription?.trim()?.takeIf { it.isNotEmpty() }
            val lowerDesc = desc?.lowercase().orEmpty()
            when {
                id.contains("clips_author") && text != null -> text
                id.contains("clips_author") && desc != null -> desc
                id.contains("username") && text != null -> text
                lowerDesc.startsWith("reel by ") || lowerDesc.startsWith("video by ") -> desc
                lowerDesc.startsWith("profile picture of ") -> desc
                text != null && text.startsWith("@") && text.length in 2..40 -> text
                else -> null
            }
        }.orEmpty()

        val audioCandidate = nodes.firstNotNullOfOrNull { node ->
            val id = node.viewIdResourceName?.lowercase().orEmpty()
            val text = node.text?.trim()?.takeIf { it.isNotEmpty() }
            val desc = node.contentDescription?.trim()?.takeIf { it.isNotEmpty() }
            val lowerDesc = desc?.lowercase().orEmpty()
            when {
                id.contains("clips_audio") || id.contains("audio_info") || id.contains("music") ->
                    text ?: desc
                lowerDesc.contains("original audio") -> desc
                lowerDesc.contains("audio") && lowerDesc.length > 10 &&
                    !lowerDesc.contains("mute") && !lowerDesc.contains("unmute") -> desc
                else -> null
            }
        }.orEmpty()

        val captionCandidate = nodes.firstNotNullOfOrNull { node ->
            val id = node.viewIdResourceName?.lowercase().orEmpty()
            val text = node.text?.trim()?.takeIf { it.isNotEmpty() }
            when {
                id.contains("clips_caption") && text != null -> text.take(80)
                else -> null
            }
        }.orEmpty()

        val fallbackTokens = if (authorCandidate.isBlank() && audioCandidate.isBlank() && captionCandidate.isBlank()) {
            val textTokens = nodes.asSequence()
                .mapNotNull { it.text?.trim() }
                .filter { isMeaningfulContentToken(it) }
                .distinct()
                .take(4)
                .toList()

            val descTokens = if (textTokens.isEmpty()) {
                nodes.asSequence()
                    .filter { viewportHeight <= 0 || it.bounds.top >= (viewportHeight * 0.40f) || it.bounds.bottom == 0 }
                    .mapNotNull { it.contentDescription?.trim() }
                    .filter { isMeaningfulContentToken(it) }
                    .distinct()
                    .take(4)
                    .toList()
            } else {
                emptyList()
            }

            (textTokens + descTokens).joinToString("|")
        } else {
            ""
        }

        val rawComposite = listOf(
            authorCandidate.lowercase().trim(),
            audioCandidate.lowercase().trim(),
            captionCandidate.lowercase().trim(),
            fallbackTokens.lowercase().trim(),
        ).joinToString("::")

        if (rawComposite.replace("::", "").isBlank()) {
            return "reel-unknown-${nodes.size}"
        }

        return sha256Short(rawComposite)
    }

    private fun isMeaningfulContentToken(token: String): Boolean {
        if (token.length !in 3..90) return false
        if (VOLATILE_METRIC_REGEX.matches(token)) return false
        val lower = token.lowercase()
        if (lower in CHROME_WORDS) return false
        if (lower.startsWith("like ") || lower.startsWith("comment") || lower.startsWith("share")) return false
        return true
    }

    private fun sha256Short(input: String): String {
        val bytes = MessageDigest.getInstance("SHA-256").digest(input.toByteArray())
        return bytes.take(12).joinToString("") { "%02x".format(it) }
    }
}
