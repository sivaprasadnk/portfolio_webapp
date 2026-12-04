package dev.sivaprasadnk.reelguard

import dev.sivaprasadnk.reelguard.domain.InstagramScreenType
import dev.sivaprasadnk.reelguard.domain.ReelCountDeduplicator
import dev.sivaprasadnk.reelguard.domain.ReelDetectionResult
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReelCountDeduplicatorTest {

    @Test
    fun `counts each unique reel only once despite UI refreshes and comments overlay`() {
        val deduplicator = ReelCountDeduplicator(minTransitionIntervalMs = 1000L)
        val reelA = ReelDetectionResult(InstagramScreenType.REELS_FEED, "sig_a", 0.95f, "test")
        val comments = ReelDetectionResult(InstagramScreenType.COMMENTS_SHEET, null, 0.95f, "comments")
        val reelB = ReelDetectionResult(InstagramScreenType.REELS_FEED, "sig_b", 0.95f, "test")

        assertTrue(deduplicator.shouldCountReel("2026-11-23", reelA, 10_000L))
        // Repeated UI refresh for same reel
        assertFalse(deduplicator.shouldCountReel("2026-11-23", reelA, 11_500L))
        // User opens comments then returns to the same reel
        assertFalse(deduplicator.shouldCountReel("2026-11-23", comments, 12_000L))
        assertFalse(deduplicator.shouldCountReel("2026-11-23", reelA, 13_500L))
        // Rapid scroll jitter within debounce interval (< 1000ms) is ignored
        assertFalse(deduplicator.shouldCountReel("2026-11-23", reelB, 10_500L))
        // Distinct reel after debounce interval increments count
        assertTrue(deduplicator.shouldCountReel("2026-11-23", reelB, 15_000L))
        // Scrolling back up to reelA today does not double-count
        assertFalse(deduplicator.shouldCountReel("2026-11-23", reelA, 17_000L))
    }

    @Test
    fun `seeded persisted signatures prevent recount after service restart and reset on new day`() {
        val deduplicator = ReelCountDeduplicator(minTransitionIntervalMs = 1000L)
        deduplicator.seedFromPersistedSignatures("2026-11-23", listOf("sig_a", "sig_b"))

        val reelB = ReelDetectionResult(InstagramScreenType.REELS_FEED, "sig_b", 0.95f, "test")
        assertFalse(deduplicator.shouldCountReel("2026-11-23", reelB, 20_000L))

        // Next day reset allows counting fresh Reels
        assertTrue(deduplicator.shouldCountReel("2026-11-24", reelB, 30_000L))
    }
}
