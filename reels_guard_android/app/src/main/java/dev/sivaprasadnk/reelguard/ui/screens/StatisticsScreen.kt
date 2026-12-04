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
import androidx.compose.material.icons.rounded.EmojiEvents
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.ui.components.HourlyBarChart
import dev.sivaprasadnk.reelguard.ui.components.MetricCard
import dev.sivaprasadnk.reelguard.ui.components.WeeklyBarChart
import dev.sivaprasadnk.reelguard.ui.theme.WellnessBlue
import dev.sivaprasadnk.reelguard.ui.theme.WellnessGreen
import dev.sivaprasadnk.reelguard.ui.theme.WellnessOrange
import dev.sivaprasadnk.reelguard.ui.theme.WellnessRed
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState

@Composable
fun StatisticsScreen(
    state: ReelGuardUiState,
    modifier: Modifier = Modifier,
) {
    val monthly = state.monthlyStats

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text(
            text = "Statistics",
            style = MaterialTheme.typography.headlineMedium,
        )
        Text(
            text = "Weekly trend, 30-day totals, and your lowest Reels consumption day.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        // Weekly Usage Chart Card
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
                        text = "Last 7 Days",
                        style = MaterialTheme.typography.titleLarge,
                    )
                    Text(
                        text = "Dashed line = Daily limit",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }

                WeeklyBarChart(points = state.weeklyPoints)
            }
        }

        // Today's Hourly Breakdown Card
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
                        text = "Today's Hourly Count",
                        style = MaterialTheme.typography.titleLarge,
                    )
                    Text(
                        text = "Now (${state.hourlySummary.currentHourLabel}): ${state.hourlySummary.currentHourCount}",
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                        color = WellnessBlue,
                    )
                }

                HourlyBarChart(points = state.hourlySummary.points)

                val peak = state.hourlySummary.peakHourLabel
                Text(
                    text = if (peak != null) {
                        "Peak hour today: $peak (${state.hourlySummary.peakHourCount} Reels)"
                    } else {
                        "No Reels watched today yet."
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }

        // Monthly Stats Grid (2x2)
        Text(
            text = "30-Day Overview",
            style = MaterialTheme.typography.titleLarge,
        )

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            MetricCard(
                label = "Total Reels (30d)",
                value = "${monthly.totalReels}",
                accent = WellnessBlue,
                modifier = Modifier.weight(1f),
            )
            MetricCard(
                label = "Daily Average",
                value = "%.1f".format(monthly.averagePerDay),
                accent = WellnessOrange,
                modifier = Modifier.weight(1f),
            )
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            MetricCard(
                label = "Days Within Limit",
                value = "${monthly.daysWithinLimit}",
                accent = WellnessGreen,
                modifier = Modifier.weight(1f),
            )
            MetricCard(
                label = "Days Exceeded",
                value = "${monthly.daysExceeded}",
                accent = WellnessRed,
                modifier = Modifier.weight(1f),
            )
        }

        // Best Day Card
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(
                containerColor = WellnessGreen.copy(alpha = 0.12f),
            ),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    imageVector = Icons.Rounded.EmojiEvents,
                    contentDescription = null,
                    tint = WellnessGreen,
                )
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Best Day (Lowest Reels)",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = WellnessGreen,
                    )
                    val best = monthly.bestDay
                    Text(
                        text = if (best != null) {
                            "${best.dateKey}: ${best.reelsWatched} Reels watched (Limit ${best.dailyLimit})"
                        } else {
                            "No tracked days in the last 30 days yet."
                        },
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurface,
                    )
                    if (monthly.currentStreakDays > 0) {
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(
                            text = "Current streak within limit: ${monthly.currentStreakDays} day(s)",
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }

        Spacer(modifier = Modifier.height(8.dp))
    }
}
