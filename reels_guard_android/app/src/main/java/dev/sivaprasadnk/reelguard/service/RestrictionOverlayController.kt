package dev.sivaprasadnk.reelguard.service

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import dev.sivaprasadnk.reelguard.domain.RestrictionReason
import dev.sivaprasadnk.reelguard.ui.MainActivity
import dev.sivaprasadnk.reelguard.ui.restriction.RestrictionActivity

/**
 * Displays a full-screen WindowManager restriction overlay using native Android views
 * (avoids ComposeView lifecycle crashes inside bare AccessibilityService windows).
 * Falls back cleanly to [RestrictionActivity] if overlay permission is not granted.
 */
class RestrictionOverlayController(private val context: Context) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager

    private var overlayView: View? = null
    private var titleView: TextView? = null
    private var subtitleView: TextView? = null
    private var statsView: TextView? = null
    private var resetView: TextView? = null
    private var strictHintView: TextView? = null
    private var dismissButton: Button? = null

    fun show(
        reelsWatched: Int,
        dailyLimit: Int,
        hourlyWatched: Int,
        hourlyLimit: Int?,
        timeUntilReset: String,
        strictMode: Boolean,
        reason: RestrictionReason,
        onDismissNonStrict: () -> Unit,
    ) {
        mainHandler.post {
            if (!Settings.canDrawOverlays(context)) {
                launchFallbackActivity(
                    reelsWatched = reelsWatched,
                    dailyLimit = dailyLimit,
                    timeUntilReset = timeUntilReset,
                    strictMode = strictMode,
                    reason = reason,
                )
                return@post
            }

            if (overlayView == null) {
                createAndAttachOverlay(onDismissNonStrict)
            }
            bindContent(
                reelsWatched = reelsWatched,
                dailyLimit = dailyLimit,
                hourlyWatched = hourlyWatched,
                hourlyLimit = hourlyLimit,
                timeUntilReset = timeUntilReset,
                strictMode = strictMode,
                reason = reason,
            )
            ServiceRuntimeState.setOverlayVisible(overlayView != null)
        }
    }

    fun hide() {
        mainHandler.post {
            val view = overlayView ?: return@post
            runCatching { windowManager.removeViewImmediate(view) }
            overlayView = null
            titleView = null
            subtitleView = null
            statsView = null
            resetView = null
            strictHintView = null
            dismissButton = null
            ServiceRuntimeState.setOverlayVisible(false)
        }
    }

    private fun createAndAttachOverlay(onDismissNonStrict: () -> Unit) {
        val root = FrameLayout(context).apply {
            setBackgroundColor(Color.parseColor("#EB080E1C"))
            isClickable = true
            isFocusable = true
            isFocusableInTouchMode = true
            setOnKeyListener { _, keyCode, event ->
                if (keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                    onDismissNonStrict()
                    hide()
                    true
                } else {
                    false
                }
            }
        }

        val card = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            val padH = dp(24)
            val padV = dp(28)
            setPadding(padH, padV, padH, padV)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#131C31"))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#33EF4444"))
            }
        }

        val badge = TextView(context).apply {
            text = "LIMIT REACHED"
            setTextColor(Color.parseColor("#FCA5A5"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(14), dp(6), dp(14), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#33EF4444"))
                cornerRadius = dp(100).toFloat()
            }
        }

        val title = TextView(context).apply {
            text = "You've reached your daily Reels limit!"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 23f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(18), 0, dp(8))
        }.also { titleView = it }

        val subtitle = TextView(context).apply {
            setTextColor(Color.parseColor("#94A3B8"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(20))
        }.also { subtitleView = it }

        val stats = TextView(context).apply {
            setTextColor(Color.parseColor("#F8FAFC"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dp(18), dp(14), dp(18), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#1E293B"))
                cornerRadius = dp(16).toFloat()
            }
        }.also { statsView = it }

        val reset = TextView(context).apply {
            setTextColor(Color.parseColor("#CBD5E1"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            gravity = Gravity.CENTER
            setPadding(0, dp(14), 0, dp(18))
        }.also { resetView = it }

        val strictHint = TextView(context).apply {
            text = "Strict Mode is active. Reels stay locked until the daily reset or an intentional override inside ReelGuard."
            setTextColor(Color.parseColor("#FBBF24"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(16))
            visibility = View.GONE
        }.also { strictHintView = it }

        val dashboardBtn = Button(context).apply {
            text = "Return to Dashboard"
            isAllCaps = false
            setTextColor(Color.parseColor("#08101E"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#22C55E"))
                cornerRadius = dp(14).toFloat()
            }
            setPadding(dp(20), dp(14), dp(20), dp(14))
            setOnClickListener {
                hide()
                val intent = Intent(context, MainActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    )
                }
                context.startActivity(intent)
            }
        }

        val leaveBtn = Button(context).apply {
            text = "Leave Instagram"
            isAllCaps = false
            setTextColor(Color.parseColor("#CBD5E1"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#1E293B"))
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), Color.parseColor("#334155"))
            }
            setPadding(dp(20), dp(12), dp(20), dp(12))
            setOnClickListener {
                onDismissNonStrict()
                hide()
            }
        }.also { dismissButton = it }

        card.addView(badge)
        card.addView(title)
        card.addView(subtitle)
        card.addView(
            stats,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        card.addView(reset)
        card.addView(strictHint)
        card.addView(
            dashboardBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        card.addView(
            leaveBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(10)
            },
        )

        val cardParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.CENTER,
        ).apply {
            marginStart = dp(24)
            marginEnd = dp(24)
        }
        root.addView(card, cardParams)

        val layoutParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
            PixelFormat.TRANSLUCENT,
        )

        try {
            windowManager.addView(root, layoutParams)
            overlayView = root
        } catch (_: Exception) {
            overlayView = null
        }
    }

    private fun bindContent(
        reelsWatched: Int,
        dailyLimit: Int,
        hourlyWatched: Int,
        hourlyLimit: Int?,
        timeUntilReset: String,
        strictMode: Boolean,
        reason: RestrictionReason,
    ) {
        when (reason) {
            RestrictionReason.INSTAGRAM_TIME_LIMIT_REACHED -> {
                titleView?.text = "Daily Instagram time limit reached!"
                subtitleView?.text = "Take a mindful break. Your daily Instagram usage cap is active."
            }
            RestrictionReason.HOURLY_LIMIT_REACHED -> {
                titleView?.text = "Hourly Reels limit reached!"
                subtitleView?.text = "Instagram is paused for the rest of this hour."
            }
            else -> {
                titleView?.text = "You've reached your daily Reels limit!"
                subtitleView?.text = "Instagram access is paused until your daily reset."
            }
        }
        statsView?.text = if (reason == RestrictionReason.HOURLY_LIMIT_REACHED && hourlyLimit != null) {
            "Watched $hourlyWatched of $hourlyLimit Reels this hour\n($reelsWatched / $dailyLimit today)"
        } else {
            "Watched $reelsWatched of $dailyLimit Reels today • $hourlyWatched this hour"
        }
        resetView?.text = "Next daily reset in $timeUntilReset"
        strictHintView?.visibility = if (strictMode) View.VISIBLE else View.GONE
        dismissButton?.visibility = if (strictMode) View.GONE else View.VISIBLE
    }

    private fun launchFallbackActivity(
        reelsWatched: Int,
        dailyLimit: Int,
        timeUntilReset: String,
        strictMode: Boolean,
        reason: RestrictionReason,
    ) {
        val intent = RestrictionActivity.createIntent(
            context = context,
            reelsWatched = reelsWatched,
            dailyLimit = dailyLimit,
            timeUntilReset = timeUntilReset,
            strictMode = strictMode,
            reason = reason,
            isPreview = false,
        )
        context.startActivity(intent)
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        context.resources.displayMetrics,
    ).toInt()
}
