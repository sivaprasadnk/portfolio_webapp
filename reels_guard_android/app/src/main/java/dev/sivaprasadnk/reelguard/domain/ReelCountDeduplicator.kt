package dev.sivaprasadnk.reelguard.domain

/**
 * Prevents duplicate Reel counting from rapid AccessibilityService UI refreshes,
 * like/mute toggles, comments opening/closing, or momentary scroll jitter.
 */
class ReelCountDeduplicator(
    private val minTransitionIntervalMs: Long = 1200L,
    private val maxRecentSignatures: Int = 250,
) {
    private var currentDateKey: String? = null
    private var activeSignature: String? = null
    private var lastCountedTimestampMs: Long = 0L
    private val countedSignatures = LinkedHashSet<String>()

    @Synchronized
    fun seedFromPersistedSignatures(
        dateKey: String,
        signatures: List<String>,
    ) {
        if (currentDateKey != dateKey) {
            resetForNewDay(dateKey)
        }
        signatures.forEach { sig ->
            if (sig.isNotBlank()) {
                addBoundedSignature(sig)
            }
        }
        activeSignature = signatures.lastOrNull()
    }

    @Synchronized
    fun resetForNewDay(newDateKey: String) {
        currentDateKey = newDateKey
        activeSignature = null
        lastCountedTimestampMs = 0L
        countedSignatures.clear()
    }

    /**
     * Evaluates a detected Reel observation and returns `true` only when it represents
     * a genuinely new, uncounted Reel watched on the current wellness day.
     */
    @Synchronized
    fun shouldCountReel(
        dateKey: String,
        result: ReelDetectionResult,
        timestampMs: Long,
    ): Boolean {
        if (currentDateKey != dateKey) {
            resetForNewDay(dateKey)
        }

        if (result.screenType != InstagramScreenType.REELS_FEED) {
            // Do not clear `countedSignatures`; also keep `activeSignature` when a temporary
            // comments overlay opens so closing comments does not re-count the same Reel.
            if (result.screenType == InstagramScreenType.NON_INSTAGRAM) {
                // Leaving Instagram still keeps today's countedSignatures so reopening the
                // same Reel immediately does not double-count.
                activeSignature = null
            }
            return false
        }

        val signature = result.reelSignature?.takeIf { it.isNotBlank() } ?: return false

        if (signature == activeSignature) {
            return false
        }

        if (countedSignatures.contains(signature)) {
            activeSignature = signature
            return false
        }

        if (lastCountedTimestampMs > 0L && (timestampMs - lastCountedTimestampMs) < minTransitionIntervalMs) {
            return false
        }

        activeSignature = signature
        lastCountedTimestampMs = timestampMs
        addBoundedSignature(signature)
        return true
    }

    private fun addBoundedSignature(signature: String) {
        countedSignatures.add(signature)
        while (countedSignatures.size > maxRecentSignatures) {
            val eldest = countedSignatures.iterator().next()
            countedSignatures.remove(eldest)
        }
    }
}
