package dev.sivaprasadnk.reelguard.ui.restriction

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Block
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.domain.RestrictionReason
import dev.sivaprasadnk.reelguard.ui.MainActivity
import dev.sivaprasadnk.reelguard.ui.components.StatusBadge
import dev.sivaprasadnk.reelguard.ui.theme.ReelGuardTheme
import dev.sivaprasadnk.reelguard.ui.theme.WellnessOrange
import dev.sivaprasadnk.reelguard.ui.theme.WellnessRed

class RestrictionActivity : ComponentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        val watched = intent.getIntExtra(EXTRA_WATCHED, 20)
        val limit = intent.getIntExtra(EXTRA_LIMIT, 20)
        val countdown = intent.getStringExtra(EXTRA_RESET_COUNTDOWN) ?: "midnight"
        val strictMode = intent.getBooleanExtra(EXTRA_STRICT_MODE, false)
        val isPreview = intent.getBooleanExtra(EXTRA_IS_PREVIEW, false)
        val reasonName = intent.getStringExtra(EXTRA_REASON) ?: RestrictionReason.REELS_LIMIT_REACHED.name
        val reason = runCatching { RestrictionReason.valueOf(reasonName) }
            .getOrDefault(RestrictionReason.REELS_LIMIT_REACHED)

        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() {
                    if (!strictMode || isPreview) {
                        finish()
                    }
                }
            },
        )

        setContent {
            ReelGuardTheme {
                RestrictionScreenContent(
                    reelsWatched = watched,
                    dailyLimit = limit,
                    timeUntilReset = countdown,
                    strictMode = strictMode,
                    reason = reason,
                    isPreview = isPreview,
                    onReturnToDashboard = {
                        startActivity(
                            Intent(this, MainActivity::class.java).apply {
                                addFlags(
                                    Intent.FLAG_ACTIVITY_NEW_TASK or
                                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                                )
                            },
                        )
                        finish()
                    },
                    onDismiss = { finish() },
                )
            }
        }
    }

    companion object {
        private const val EXTRA_WATCHED = "extra_watched"
        private const val EXTRA_LIMIT = "extra_limit"
        private const val EXTRA_RESET_COUNTDOWN = "extra_reset_countdown"
        private const val EXTRA_STRICT_MODE = "extra_strict_mode"
        private const val EXTRA_REASON = "extra_reason"
        private const val EXTRA_IS_PREVIEW = "extra_is_preview"

        fun createIntent(
            context: Context,
            reelsWatched: Int,
            dailyLimit: Int,
            timeUntilReset: String,
            strictMode: Boolean,
            reason: RestrictionReason,
            isPreview: Boolean,
        ): Intent = Intent(context, RestrictionActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            putExtra(EXTRA_WATCHED, reelsWatched)
            putExtra(EXTRA_LIMIT, dailyLimit)
            putExtra(EXTRA_RESET_COUNTDOWN, timeUntilReset)
            putExtra(EXTRA_STRICT_MODE, strictMode)
            putExtra(EXTRA_REASON, reason.name)
            putExtra(EXTRA_IS_PREVIEW, isPreview)
        }
    }
}

@Composable
private fun RestrictionScreenContent(
    reelsWatched: Int,
    dailyLimit: Int,
    timeUntilReset: String,
    strictMode: Boolean,
    reason: RestrictionReason,
    isPreview: Boolean,
    onReturnToDashboard: () -> Unit,
    onDismiss: () -> Unit,
) {
    Surface(
        modifier = Modifier.fillMaxSize(),
        color = MaterialTheme.colorScheme.background,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(24.dp),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(28.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Block,
                        contentDescription = null,
                        tint = WellnessRed,
                        modifier = Modifier.size(56.dp),
                    )
                    Spacer(modifier = Modifier.height(12.dp))
                    StatusBadge(
                        text = if (isPreview) "PREVIEW MODE" else "LIMIT REACHED",
                        color = WellnessRed,
                    )
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(
                        text = when (reason) {
                            RestrictionReason.INSTAGRAM_TIME_LIMIT_REACHED -> "Daily Instagram time limit reached!"
                            RestrictionReason.HOURLY_LIMIT_REACHED -> "Hourly Reels limit reached!"
                            else -> "You've reached your daily Reels limit!"
                        },
                        style = MaterialTheme.typography.headlineMedium,
                        textAlign = TextAlign.Center,
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                    Text(
                        text = "Watched $reelsWatched of $dailyLimit Reels today",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = WellnessRed,
                        textAlign = TextAlign.Center,
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "Next daily reset in $timeUntilReset",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    if (strictMode) {
                        Spacer(modifier = Modifier.height(12.dp))
                        Text(
                            text = "Strict Mode is enabled. Further Reels viewing stays blocked until reset or an intentional override in ReelGuard.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = WellnessOrange,
                            textAlign = TextAlign.Center,
                        )
                    }
                    Spacer(modifier = Modifier.height(24.dp))
                    Button(
                        onClick = onReturnToDashboard,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text("Return to Dashboard")
                    }
                    if (!strictMode || isPreview) {
                        Spacer(modifier = Modifier.height(10.dp))
                        OutlinedButton(
                            onClick = onDismiss,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(if (isPreview) "Close Preview" else "Dismiss")
                        }
                    }
                }
            }
        }
    }
}
