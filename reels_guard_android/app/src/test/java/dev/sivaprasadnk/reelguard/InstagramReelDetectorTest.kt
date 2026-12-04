package dev.sivaprasadnk.reelguard

import dev.sivaprasadnk.reelguard.domain.InstagramReelDetector
import dev.sivaprasadnk.reelguard.domain.InstagramScreenType
import dev.sivaprasadnk.reelguard.domain.NodeBounds
import dev.sivaprasadnk.reelguard.domain.UiNodeSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class InstagramReelDetectorTest {

    private val detector = InstagramReelDetector()

    @Test
    fun `detects Reels feed using clips resource ids and generates stable signature`() {
        val nodes = listOf(
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/clips_viewer_view_pager",
                className = "androidx.viewpager2.widget.ViewPager2",
                isScrollable = true,
                bounds = NodeBounds(0, 0, 1080, 2200),
            ),
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/clips_author_username",
                text = "@nature_filmmaker",
            ),
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/clips_audio_info",
                text = "Original audio - nature_filmmaker",
            ),
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/clips_caption",
                text = "Morning mist over the valley",
            ),
        )

        val result = detector.analyze(
            packageName = InstagramReelDetector.INSTAGRAM_PACKAGE,
            nodes = nodes,
            viewportWidth = 1080,
            viewportHeight = 2400,
        )

        assertEquals(InstagramScreenType.REELS_FEED, result.screenType)
        assertNotNull(result.reelSignature)
    }

    @Test
    fun `detects Reels via structural fallback when clips ids are obfuscated`() {
        val nodes = listOf(
            UiNodeSnapshot(
                className = "androidx.viewpager2.widget.ViewPager2",
                isScrollable = true,
                bounds = NodeBounds(0, 0, 1080, 2150),
            ),
            UiNodeSnapshot(
                contentDescription = "Reels",
                isSelected = true,
            ),
            UiNodeSnapshot(contentDescription = "Like"),
            UiNodeSnapshot(contentDescription = "Comment"),
            UiNodeSnapshot(contentDescription = "Share"),
            UiNodeSnapshot(contentDescription = "Audio"),
            UiNodeSnapshot(text = "@creator_one"),
        )

        val result = detector.analyze(
            packageName = InstagramReelDetector.INSTAGRAM_PACKAGE,
            nodes = nodes,
            viewportWidth = 1080,
            viewportHeight = 2400,
        )

        assertEquals(InstagramScreenType.REELS_FEED, result.screenType)
        assertNotNull(result.reelSignature)
    }

    @Test
    fun `distinct reels produce distinct signatures while metric refresh keeps same signature`() {
        val reel1Initial = listOf(
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_viewer"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_author_username", text = "@alice"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_caption", text = "Sunset timelapse"),
            UiNodeSnapshot(text = "1,204"),
        )
        val reel1Refreshed = listOf(
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_viewer"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_author_username", text = "@alice"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_caption", text = "Sunset timelapse"),
            UiNodeSnapshot(text = "1,205"),
        )
        val reel2 = listOf(
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_viewer"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_author_username", text = "@bob"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/clips_caption", text = "Coffee art"),
        )

        val res1A = detector.analyze(InstagramReelDetector.INSTAGRAM_PACKAGE, reel1Initial)
        val res1B = detector.analyze(InstagramReelDetector.INSTAGRAM_PACKAGE, reel1Refreshed)
        val res2 = detector.analyze(InstagramReelDetector.INSTAGRAM_PACKAGE, reel2)

        assertEquals(res1A.reelSignature, res1B.reelSignature)
        assertNotEquals(res1A.reelSignature, res2.reelSignature)
    }

    @Test
    fun `excludes Stories even with Instagram internal reel_viewer ids`() {
        val storyNodes = listOf(
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/reel_viewer_root"),
            UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/reel_viewer_progress_bar"),
            UiNodeSnapshot(text = "Send message"),
        )
        val result = detector.analyze(InstagramReelDetector.INSTAGRAM_PACKAGE, storyNodes)
        assertEquals(InstagramScreenType.STORIES, result.screenType)
        assertNull(result.reelSignature)
    }

    @Test
    fun `excludes Home Feed, Direct Messages, Profile, Comments, and Live`() {
        val homeFeed = detector.analyze(
            InstagramReelDetector.INSTAGRAM_PACKAGE,
            listOf(
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/main_feed_list"),
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/reel_tray"),
                UiNodeSnapshot(contentDescription = "Reels", isSelected = false),
            ),
        )
        assertEquals(InstagramScreenType.HOME_FEED, homeFeed.screenType)

        val dms = detector.analyze(
            InstagramReelDetector.INSTAGRAM_PACKAGE,
            listOf(
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/direct_thread_recyclerview"),
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/row_thread_composer_edittext"),
            ),
        )
        assertEquals(InstagramScreenType.DIRECT_MESSAGES, dms.screenType)

        val profile = detector.analyze(
            InstagramReelDetector.INSTAGRAM_PACKAGE,
            listOf(
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/profile_header_container"),
                UiNodeSnapshot(text = "Posts"),
                UiNodeSnapshot(text = "Followers"),
                UiNodeSnapshot(text = "Following"),
            ),
        )
        assertEquals(InstagramScreenType.PROFILE, profile.screenType)

        val comments = detector.analyze(
            InstagramReelDetector.INSTAGRAM_PACKAGE,
            listOf(
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/comment_composer_edittext"),
                UiNodeSnapshot(text = "Add a comment..."),
            ),
        )
        assertEquals(InstagramScreenType.COMMENTS_SHEET, comments.screenType)

        val live = detector.analyze(
            InstagramReelDetector.INSTAGRAM_PACKAGE,
            listOf(
                UiNodeSnapshot(viewIdResourceName = "com.instagram.android:id/live_badge"),
                UiNodeSnapshot(text = "LIVE"),
            ),
        )
        assertEquals(InstagramScreenType.LIVE_VIDEO, live.screenType)
    }

    @Test
    fun `detects Reels inside coordinator_root_layout and Litho TalkBack nodes while ignoring off-screen tabs`() {
        val nodes = listOf(
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/coordinator_root_layout",
                bounds = NodeBounds(0, 0, 1080, 2400),
            ),
            // Off-screen cached Home Feed node at negative X should be ignored
            UiNodeSnapshot(
                viewIdResourceName = "com.instagram.android:id/main_feed_list",
                bounds = NodeBounds(-1080, 0, 0, 2400),
            ),
            UiNodeSnapshot(
                className = "androidx.recyclerview.widget.RecyclerView",
                isScrollable = true,
                bounds = NodeBounds(0, 0, 1080, 2200),
            ),
            UiNodeSnapshot(
                contentDescription = "Reel by @travel_diary",
                bounds = NodeBounds(40, 1750, 500, 1820),
            ),
            UiNodeSnapshot(contentDescription = "Like", bounds = NodeBounds(940, 1350, 1040, 1450)),
            UiNodeSnapshot(contentDescription = "View comments", bounds = NodeBounds(940, 1470, 1040, 1570)),
            UiNodeSnapshot(contentDescription = "Share", bounds = NodeBounds(940, 1590, 1040, 1690)),
            UiNodeSnapshot(contentDescription = "Original audio - ocean_waves", bounds = NodeBounds(40, 2050, 600, 2120)),
        )

        val result = detector.analyze(
            packageName = InstagramReelDetector.INSTAGRAM_PACKAGE,
            nodes = nodes,
            viewportWidth = 1080,
            viewportHeight = 2400,
        )

        assertEquals(InstagramScreenType.REELS_FEED, result.screenType)
        assertNotNull(result.reelSignature)
    }
}
