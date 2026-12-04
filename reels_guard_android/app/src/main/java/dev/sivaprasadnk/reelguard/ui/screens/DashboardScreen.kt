package dev.sivaprasadnk.reelguard.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.domain.UsageSeverity
import dev.sivaprasadnk.reelguard.ui.components.CircularUsageRing
import dev.sivaprasadnk.reelguard.ui.components.MetricCard
import dev.sivaprasadnk.reelguard.ui.components.StatusBadge
import dev.sivaprasadnk.reelguard.ui.components.formatDurationMillis
import dev.sivaprasadnk.reelguard.ui.theme.WellnessBlue
import dev.sivaprasadnk.reelguard.ui.theme.WellnessGreen
import dev.sivaprasadnk.reelguard.ui.theme.WellnessOrange
import dev.sivaprasadnk.reelguard.ui.theme.WellnessRed
import dev.sivaprasadnk.reelguard.ui.theme.toColor
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState

@Composable
fun DashboardScreen(
    state: ReelGuardUiState,
    onOpenLimitConfig: () -> Unit,
    onOpenPermissions: () -> Unit,
    onClearOverride: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val severityColor = state.decision.severity.toColor()
    val statusLabel = when {
        !state.preferences.trackingEnabled -> "Tracking Paused"
        state.overrideActiveToday -> "Override Active Today"
        state.decision.shouldRestrict -> "Restriction Active"
        state.decision.severity == UsageSeverity.ORANGE -> "Nearing Daily Limit"
        else -> "Within Healthy Limit"
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        // Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column {
                Text(
                    text = "ReelGuard",
                    style = MaterialTheme.typography.headlineMedium,
                )
                Text(
                    text = "Instagram Reels Wellness Monitor",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            StatusBadge(text = statusLabel, color = severityColor)
        }

        // Permission / Accessibility alert banner
        if (!state.permissions.allCorePermissionsGranted) {
            Card(
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(
                    containerColor = WellnessOrange.copy(alpha = 0.14f),
                ),
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Rounded.WarningAmber,
                            contentDescription = null,
                            tint = WellnessOrange,
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = if (!state.permissions.accessibilityEnabled) {
                                "Accessibility Monitoring Disabled"
                            } else {
                                "Complete Permissions Setup"
                            },
                            style = MaterialTheme.typography.titleMedium,
                            color = WellnessOrange,
                        )
                    }
                    Text(
                        text = "ReelGuard needs Accessibility access to distinguish Instagram Reels from Home Feed, Stories, and DMs, plus Overlay permission to enforce limits.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurface,
                    )
                    Button(
                        onClick = onOpenPermissions,
                        colors = ButtonDefaults.buttonColors(containerColor = WellnessOrange),
                    ) {
                        Text("Configure Permissions")
                    }
                }
            }
        }

        // Main Circular Progress Card
        Card(
            shape = RoundedCornerShape(24.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 24.dp, horizontal = 16.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                CircularUsageRing(
                    progressFraction = state.progressFraction,
                    watched = state.todayUsage.reelsWatched,
                    limit = state.preferences.dailyLimit,
                    severity = state.decision.severity,
                )

                Spacer(modifier = Modifier.height(16.dp))

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Schedule,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                    Text(
                        text = "Resets in ${state.timeUntilReset} (at %02d:%02d)".format(
                            state.preferences.resetHour,
                            state.preferences.resetMinute,
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }

        // 4 Metric Cards (2x2): Daily Limit / Watched / Remaining / This Hour
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            MetricCard(
                label = "Daily Limit",
                value = "${state.preferences.dailyLimit}",
                accent = WellnessBlue,
                modifier = Modifier.weight(1f),
            )
            MetricCard(
                label = "Watched Today",
                value = "${state.todayUsage.reelsWatched}",
                accent = severityColor,
                modifier = Modifier.weight(1f),
            )
        }

        val hourlyCap = state.preferences.hourlyLimit
        val hourlyValue = if (hourlyCap != null) {
            "${state.hourlySummary.currentHourCount}/$hourlyCap"
        } else {
            "${state.hourlySummary.currentHourCount}"
        }
        val hourlyAccent = if (hourlyCap != null && state.hourlySummary.currentHourCount >= hourlyCap) {
            WellnessRed
        } else {
            WellnessBlue
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            MetricCard(
                label = "Remaining",
                value = "${state.remainingReels}",
                accent = if (state.remainingReels == 0) WellnessRed else WellnessGreen,
                modifier = Modifier.weight(1f),
            )
            MetricCard(
                label = "This Hour (${state.hourlySummary.currentHourLabel})",
                value = hourlyValue,
                accent = hourlyAccent,
                modifier = Modifier.weight(1f),
            )
        }

        // Instagram Time Spent + Restriction Mode Card
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Rounded.NotificationsActive,
                            contentDescription = null,
                            tint = WellnessBlue,
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = "Instagram Time Today",
                            style = MaterialTheme.typography.titleMedium,
                        )
                    }
                    Text(
                        text = if (state.permissions.usageAccessGranted) {
                            formatDurationMillis(state.todayUsage.instagramTimeMs)
                        } else {
                            "Grant Usage Access"
                        },
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = if (state.permissions.usageAccessGranted) {
                            MaterialTheme.colorScheme.onSurface
                        } else {
                            WellnessOrange
                        },
                    )
                }

                state.preferences.dailyTimeLimitMinutes?.let { capMinutes ->
                    Text(
                        text = "Optional daily Instagram time cap: ${capMinutes}m",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = if (state.preferences.strictModeEnabled) Icons.Rounded.Lock else Icons.Rounded.Shield,
                            contentDescription = null,
                            tint = if (state.preferences.strictModeEnabled) WellnessRed else WellnessGreen,
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = if (state.preferences.strictModeEnabled) {
                                "Strict Mode Enabled"
                            } else {
                                "Standard Mode (Full IG block at limit)"
                            },
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                    StatusBadge(
                        text = if (state.preferences.strictModeEnabled) "Strict" else "Standard",
                        color = if (state.preferences.strictModeEnabled) WellnessRed else WellnessGreen,
                    )
                }

                Text(
                    text = "Live monitor: ${state.runtimeStatus.lastDetectedScreen.displayLabel} (${state.runtimeStatus.lastDetectionReason})",
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        // Actions Row
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            FilledTonalButton(
                onClick = onOpenLimitConfig,
                modifier = Modifier.weight(1f),
            ) {
                Icon(Icons.Rounded.Tune, contentDescription = null)
                Spacer(modifier = Modifier.width(6.dp))
                Text("Configure Limit")
            }

            if (state.overrideActiveToday) {
                OutlinedButton(
                    onClick = onClearOverride,
                    modifier = Modifier.weight(1f),
                ) {
                    Text("Re-Enable Lock")
                }
            }
        }

        Spacer(modifier = Modifier.height(8.dp))
    }
}
