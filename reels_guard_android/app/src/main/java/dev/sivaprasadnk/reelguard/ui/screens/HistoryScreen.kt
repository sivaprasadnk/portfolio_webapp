package dev.sivaprasadnk.reelguard.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import dev.sivaprasadnk.reelguard.domain.DailyUsageSummary
import dev.sivaprasadnk.reelguard.ui.components.StatusBadge
import dev.sivaprasadnk.reelguard.ui.components.formatDurationMillis
import dev.sivaprasadnk.reelguard.ui.theme.WellnessGreen
import dev.sivaprasadnk.reelguard.ui.theme.WellnessRed
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState

private enum class HistoryFilter(val label: String) {
    ALL("All"),
    WITHIN("Within Limit"),
    EXCEEDED("Exceeded"),
}

@Composable
fun HistoryScreen(
    state: ReelGuardUiState,
    modifier: Modifier = Modifier,
) {
    var filter by remember { mutableStateOf(HistoryFilter.ALL) }
    val filtered = remember(state.history, filter) {
        when (filter) {
            HistoryFilter.ALL -> state.history
            HistoryFilter.WITHIN -> state.history.filter { !it.limitExceeded }
            HistoryFilter.EXCEEDED -> state.history.filter { it.limitExceeded }
        }
    }

    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(horizontal = 16.dp, vertical = 14.dp),
    ) {
        Text(
            text = "Usage History",
            style = MaterialTheme.typography.headlineMedium,
        )
        Text(
            text = "Daily Reels count, configured limit, and restriction status.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        Spacer(modifier = Modifier.height(12.dp))

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            HistoryFilter.entries.forEach { item ->
                FilterChip(
                    selected = filter == item,
                    onClick = { filter = item },
                    label = { Text(item.label) },
                )
            }
        }

        Spacer(modifier = Modifier.height(10.dp))

        if (filtered.isEmpty()) {
            Card(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(20.dp),
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(28.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Text(
                        text = "No usage records yet",
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "Once Instagram Reels monitoring is active, each day's Reels count and limit status will appear here.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        } else {
            LazyColumn(
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                items(filtered, key = { it.dateKey }) { item ->
                    HistoryDayCard(item = item)
                }
            }
        }
    }
}

@Composable
private fun HistoryDayCard(item: DailyUsageSummary) {
    val ratio = (item.reelsWatched.toFloat() / item.dailyLimit.coerceAtLeast(1).toFloat())
        .coerceIn(0f, 1f)
    val accent = if (item.limitExceeded) WellnessRed else WellnessGreen

    Card(
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = item.dateKey,
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                )
                StatusBadge(
                    text = if (item.limitExceeded) "Limit Reached" else "Within Limit",
                    color = accent,
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(
                    text = "Watched: ${item.reelsWatched} / ${item.dailyLimit} Reels",
                    style = MaterialTheme.typography.bodyLarge,
                )
                if (item.instagramTimeMs > 0L) {
                    Text(
                        text = "IG Time: ${formatDurationMillis(item.instagramTimeMs)}",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }

            LinearProgressIndicator(
                progress = { ratio },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(8.dp),
                color = accent,
                trackColor = MaterialTheme.colorScheme.surfaceVariant,
            )
        }
    }
}
