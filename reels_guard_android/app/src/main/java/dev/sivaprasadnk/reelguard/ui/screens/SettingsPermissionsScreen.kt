package dev.sivaprasadnk.reelguard.ui.screens

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.data.preferences.ThemeMode
import dev.sivaprasadnk.reelguard.ui.components.StatusBadge
import dev.sivaprasadnk.reelguard.ui.restriction.RestrictionActivity
import dev.sivaprasadnk.reelguard.ui.theme.WellnessGreen
import dev.sivaprasadnk.reelguard.ui.theme.WellnessOrange
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SettingsPermissionsScreen(
    state: ReelGuardUiState,
    onSetThemeMode: (ThemeMode) -> Unit,
    onRefreshPermissions: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val perms = state.permissions

    val notificationLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) {
        onRefreshPermissions()
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text(
            text = "Settings & Permissions",
            style = MaterialTheme.typography.headlineMedium,
        )
        Text(
            text = "ReelGuard requests permissions transparently and runs 100% locally on your device.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        PermissionCard(
            title = "1. Accessibility Service (Required)",
            rationale = "Inspects visible Instagram UI structure so ReelGuard counts only Reels and ignores Home Feed posts, Stories, DMs, Profiles, Comments, and Live videos.",
            granted = perms.accessibilityEnabled,
            actionLabel = if (perms.accessibilityEnabled) "Manage Accessibility" else "Enable Accessibility",
            onAction = {
                context.startActivity(
                    Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
            },
        )

        PermissionCard(
            title = "2. Display Over Other Apps (Required)",
            rationale = "Allows ReelGuard to show the full-screen restriction overlay immediately when your daily Reels limit is reached.",
            granted = perms.overlayGranted,
            actionLabel = if (perms.overlayGranted) "Granted" else "Allow Overlay",
            onAction = {
                context.startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:${context.packageName}"),
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
            },
        )

        PermissionCard(
            title = "3. Usage Access (Recommended)",
            rationale = "Enables accurate foreground time tracking for Instagram (`com.instagram.android`) and supports optional daily Instagram time limits.",
            granted = perms.usageAccessGranted,
            actionLabel = if (perms.usageAccessGranted) "Manage Access" else "Grant Usage Access",
            onAction = {
                context.startActivity(
                    Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
            },
        )

        PermissionCard(
            title = "4. Notifications",
            rationale = "Shows a quiet persistent monitor indicator with your remaining Reels count and reset countdown.",
            granted = perms.notificationsGranted,
            actionLabel = if (perms.notificationsGranted) "Granted" else "Allow Notifications",
            onAction = {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !perms.notificationsGranted) {
                    notificationLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    context.startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }
            },
        )

        PermissionCard(
            title = "5. Battery Optimization Exemption",
            rationale = "Prevents aggressive OEM background killers from stopping the monitoring service mid-day.",
            granted = perms.batteryOptimizationIgnored,
            actionLabel = if (perms.batteryOptimizationIgnored) "Unrestricted" else "Ignore Battery Optimization",
            onAction = {
                runCatching {
                    context.startActivity(
                        Intent(
                            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:${context.packageName}"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }.onFailure {
                    context.startActivity(
                        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                }
            },
        )

        // Theme Selector Card
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Appearance",
                    style = MaterialTheme.typography.titleMedium,
                )
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    ThemeMode.entries.forEach { mode ->
                        FilterChip(
                            selected = state.preferences.themeMode == mode,
                            onClick = { onSetThemeMode(mode) },
                            label = {
                                Text(
                                    when (mode) {
                                        ThemeMode.DARK -> "Dark"
                                        ThemeMode.LIGHT -> "Light"
                                        ThemeMode.SYSTEM -> "System"
                                    },
                                )
                            },
                        )
                    }
                }
            }
        }

        // Test Restriction Screen + Transparency Card
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Detection Transparency & Limitations",
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = "• Instagram is a third-party app whose view IDs can change across updates. ReelGuard combines `clips_*` resource IDs with full-screen pager & action-rail heuristics while explicitly excluding Stories (`reel_viewer_*`), Home Feed, DMs, Profiles, Comments, and Live streams.\n" +
                        "• When Instagram updates its layout or hides accessibility labels, detection confidence can vary; ReelGuard never uses private APIs or bypasses Android security.\n" +
                        "• Instagram installed on this device: ${if (perms.instagramInstalled) "Detected" else "Not detected"}",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )

                OutlinedButton(
                    onClick = {
                        context.startActivity(
                            RestrictionActivity.createIntent(
                                context = context,
                                reelsWatched = state.todayUsage.reelsWatched,
                                dailyLimit = state.preferences.dailyLimit,
                                timeUntilReset = state.timeUntilReset,
                                strictMode = state.preferences.strictModeEnabled,
                                reason = state.decision.reason,
                                isPreview = true,
                            ),
                        )
                    },
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Preview Restriction Screen")
                }
            }
        }

        Spacer(modifier = Modifier.height(8.dp))
    }
}

@Composable
private fun PermissionCard(
    title: String,
    rationale: String,
    granted: Boolean,
    actionLabel: String,
    onAction: () -> Unit,
) {
    Card(
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                    modifier = Modifier.weight(1f),
                )
                StatusBadge(
                    text = if (granted) "Granted" else "Needed",
                    color = if (granted) WellnessGreen else WellnessOrange,
                )
            }

            Text(
                text = rationale,
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )

            Button(
                onClick = onAction,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text(actionLabel)
            }
        }
    }
}
