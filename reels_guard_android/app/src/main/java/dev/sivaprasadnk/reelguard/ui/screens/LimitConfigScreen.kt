package dev.sivaprasadnk.reelguard.ui.screens

import android.app.TimePickerDialog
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.ui.theme.WellnessOrange
import dev.sivaprasadnk.reelguard.ui.theme.WellnessRed
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState
import kotlin.math.roundToInt

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun LimitConfigScreen(
    state: ReelGuardUiState,
    onUpdateDailyLimit: (Int) -> Unit,
    onSetHourlyLimit: (Int?) -> Unit,
    onUpdateResetTime: (Int, Int) -> Unit,
    onSetTrackingEnabled: (Boolean) -> Unit,
    onSetStrictModeEnabled: (Boolean) -> Unit,
    onSetDailyTimeLimitMinutes: (Int?) -> Unit,
    onSetOverridePin: (String) -> Unit,
    onGrantOverrideToday: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val prefs = state.preferences
    var showPinDialog by remember { mutableStateOf(false) }
    var showOverrideDialog by remember { mutableStateOf(false) }
    var pinInput by remember { mutableStateOf("") }
    var overrideError by remember { mutableStateOf<String?>(null) }

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text(
            text = "Configure Daily Limit",
            style = MaterialTheme.typography.headlineMedium,
        )
        Text(
            text = "Set your Reels allowance, reset schedule, and enforcement strictness.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        // Daily Reels Limit Card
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
                    Text(
                        text = "Maximum Reels per Day",
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Text(
                        text = "${prefs.dailyLimit} Reels",
                        style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold),
                        color = MaterialTheme.colorScheme.primary,
                    )
                }

                Slider(
                    value = prefs.dailyLimit.coerceIn(1, 100).toFloat(),
                    onValueChange = { onUpdateDailyLimit(it.roundToInt()) },
                    valueRange = 1f..100f,
                )

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        FilledTonalIconButton(
                            onClick = { onUpdateDailyLimit((prefs.dailyLimit - 1).coerceAtLeast(1)) },
                        ) {
                            Icon(Icons.Rounded.Remove, contentDescription = "Decrease limit")
                        }
                        FilledTonalIconButton(
                            onClick = { onUpdateDailyLimit((prefs.dailyLimit + 1).coerceAtMost(500)) },
                        ) {
                            Icon(Icons.Rounded.Add, contentDescription = "Increase limit")
                        }
                    }

                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(5, 10, 20, 30, 50).forEach { preset ->
                            FilterChip(
                                selected = prefs.dailyLimit == preset,
                                onClick = { onUpdateDailyLimit(preset) },
                                label = { Text("$preset") },
                            )
                        }
                    }
                }
            }
        }

        // Tracking & Daily Reset Card
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Enable Reels Tracking",
                            style = MaterialTheme.typography.titleMedium,
                        )
                        Text(
                            text = "Pause counting without uninstalling or disabling Accessibility.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Switch(
                        checked = prefs.trackingEnabled,
                        onCheckedChange = onSetTrackingEnabled,
                    )
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Daily Reset Time",
                            style = MaterialTheme.typography.titleMedium,
                        )
                        Text(
                            text = "Counts reset every day at %02d:%02d".format(
                                prefs.resetHour,
                                prefs.resetMinute,
                            ),
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    OutlinedButton(
                        onClick = {
                            TimePickerDialog(
                                context,
                                { _, selectedHour, selectedMinute ->
                                    onUpdateResetTime(selectedHour, selectedMinute)
                                },
                                prefs.resetHour,
                                prefs.resetMinute,
                                true,
                            ).show()
                        },
                    ) {
                        Icon(Icons.Rounded.Schedule, contentDescription = null)
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("%02d:%02d".format(prefs.resetHour, prefs.resetMinute))
                    }
                }
            }
        }

        // Strict Mode & Intentional Override Card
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
                    Column(modifier = Modifier.weight(1f)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(
                                imageVector = Icons.Rounded.Lock,
                                contentDescription = null,
                                tint = if (prefs.strictModeEnabled) WellnessRed else MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Text(
                                text = "Strict Mode",
                                style = MaterialTheme.typography.titleMedium,
                            )
                        }
                        Text(
                            text = "Removes the overlay dismiss button and immediately re-applies the block if you reopen Reels.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Switch(
                        checked = prefs.strictModeEnabled,
                        onCheckedChange = onSetStrictModeEnabled,
                    )
                }

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    OutlinedButton(
                        onClick = {
                            pinInput = prefs.overridePin
                            showPinDialog = true
                        },
                        modifier = Modifier.weight(1f),
                    ) {
                        Text(if (prefs.overridePin.isBlank()) "Set Override PIN" else "Change PIN")
                    }

                    if (state.todayUsage.limitExceeded && !state.overrideActiveToday) {
                        Button(
                            onClick = {
                                pinInput = ""
                                overrideError = null
                                showOverrideDialog = true
                            },
                            colors = ButtonDefaults.buttonColors(containerColor = WellnessOrange),
                            modifier = Modifier.weight(1f),
                        ) {
                            Text("Intentional Override")
                        }
                    }
                }
            }
        }

        // Optional Hourly Reels Limit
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
                    text = "Optional Hourly Reels Limit",
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = "Pause Instagram for the rest of the hour if you hit this hourly Reels cap.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    val hourlyOptions = listOf<Int?>(null, 3, 5, 10, 15, 20)
                    hourlyOptions.forEach { cap ->
                        FilterChip(
                            selected = prefs.hourlyLimit == cap,
                            onClick = { onSetHourlyLimit(cap) },
                            label = {
                                Text(if (cap == null) "Off" else "$cap / hr")
                            },
                        )
                    }
                }
            }
        }

        // Optional Daily Instagram Time Limit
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
                    text = "Optional Daily Instagram Time Limit",
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = "Requires Usage Access permission. Restricts all Instagram usage if total daily time exceeds your cap.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    val options = listOf<Int?>(null, 15, 30, 45, 60, 90)
                    options.forEach { minutes ->
                        FilterChip(
                            selected = prefs.dailyTimeLimitMinutes == minutes,
                            onClick = { onSetDailyTimeLimitMinutes(minutes) },
                            label = {
                                Text(if (minutes == null) "Off" else "${minutes}m")
                            },
                        )
                    }
                }
            }
        }

        Spacer(modifier = Modifier.height(8.dp))
    }

    if (showPinDialog) {
        AlertDialog(
            onDismissRequest = { showPinDialog = false },
            title = { Text("Override PIN (Optional)") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = "Enter a 4-digit PIN required to grant an intentional same-day override, or leave blank to disable PIN.",
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    OutlinedTextField(
                        value = pinInput,
                        onValueChange = { pinInput = it.filter(Char::isDigit).take(4) },
                        label = { Text("4-digit PIN") },
                        singleLine = true,
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                    )
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        onSetOverridePin(pinInput)
                        showPinDialog = false
                    },
                ) {
                    Text("Save PIN")
                }
            },
            dismissButton = {
                TextButton(onClick = { showPinDialog = false }) {
                    Text("Cancel")
                }
            },
        )
    }

    if (showOverrideDialog) {
        AlertDialog(
            onDismissRequest = { showOverrideDialog = false },
            title = { Text("Intentional Strict Mode Override") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = "Confirm that you intentionally want to unlock Instagram Reels for the rest of today.",
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    if (prefs.overridePin.isNotBlank()) {
                        OutlinedTextField(
                            value = pinInput,
                            onValueChange = {
                                pinInput = it.filter(Char::isDigit).take(4)
                                overrideError = null
                            },
                            label = { Text("Enter 4-digit PIN") },
                            singleLine = true,
                            isError = overrideError != null,
                            supportingText = overrideError?.let { err -> { Text(err) } },
                            visualTransformation = PasswordVisualTransformation(),
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                        )
                    }
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        if (prefs.overridePin.isNotBlank() && pinInput != prefs.overridePin) {
                            overrideError = "Incorrect PIN"
                        } else {
                            onGrantOverrideToday()
                            showOverrideDialog = false
                        }
                    },
                ) {
                    Text("Unlock Today")
                }
            },
            dismissButton = {
                TextButton(onClick = { showOverrideDialog = false }) {
                    Text("Stay Locked")
                }
            },
        )
    }
}
