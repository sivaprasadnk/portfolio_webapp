package dev.sivaprasadnk.reelguard.ui.navigation

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.Dashboard
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.navigation.NavDestination.Companion.hierarchy
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import dev.sivaprasadnk.reelguard.data.preferences.ThemeMode
import dev.sivaprasadnk.reelguard.ui.screens.DashboardScreen
import dev.sivaprasadnk.reelguard.ui.screens.HistoryScreen
import dev.sivaprasadnk.reelguard.ui.screens.LimitConfigScreen
import dev.sivaprasadnk.reelguard.ui.screens.SettingsPermissionsScreen
import dev.sivaprasadnk.reelguard.ui.screens.StatisticsScreen
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardUiState
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardViewModel

enum class ReelGuardRoute(
    val route: String,
    val label: String,
    val icon: ImageVector,
) {
    DASHBOARD("dashboard", "Dashboard", Icons.Rounded.Dashboard),
    LIMITS("limits", "Limits", Icons.Rounded.Tune),
    HISTORY("history", "History", Icons.Rounded.History),
    STATS("stats", "Stats", Icons.Rounded.BarChart),
    SETTINGS("settings", "Settings", Icons.Rounded.Settings),
}

@Composable
fun ReelGuardNavGraph(
    state: ReelGuardUiState,
    viewModel: ReelGuardViewModel,
) {
    val navController = rememberNavController()
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentDestination = backStackEntry?.destination

    fun navigateSingleTop(target: ReelGuardRoute) {
        navController.navigate(target.route) {
            popUpTo(navController.graph.findStartDestination().id) {
                saveState = true
            }
            launchSingleTop = true
            restoreState = true
        }
    }

    Scaffold(
        bottomBar = {
            NavigationBar {
                ReelGuardRoute.entries.forEach { tab ->
                    val selected = currentDestination?.hierarchy?.any { it.route == tab.route } == true
                    NavigationBarItem(
                        selected = selected,
                        onClick = { navigateSingleTop(tab) },
                        icon = { Icon(tab.icon, contentDescription = tab.label) },
                        label = { Text(tab.label) },
                    )
                }
            }
        },
    ) { innerPadding ->
        NavHost(
            navController = navController,
            startDestination = ReelGuardRoute.DASHBOARD.route,
            modifier = Modifier.padding(innerPadding),
        ) {
            composable(ReelGuardRoute.DASHBOARD.route) {
                DashboardScreen(
                    state = state,
                    onOpenLimitConfig = { navigateSingleTop(ReelGuardRoute.LIMITS) },
                    onOpenPermissions = { navigateSingleTop(ReelGuardRoute.SETTINGS) },
                    onClearOverride = viewModel::clearOverride,
                )
            }
            composable(ReelGuardRoute.LIMITS.route) {
                LimitConfigScreen(
                    state = state,
                    onUpdateDailyLimit = viewModel::updateDailyLimit,
                    onSetHourlyLimit = viewModel::setHourlyLimit,
                    onUpdateResetTime = viewModel::updateResetTime,
                    onSetTrackingEnabled = viewModel::setTrackingEnabled,
                    onSetStrictModeEnabled = viewModel::setStrictModeEnabled,
                    onSetDailyTimeLimitMinutes = viewModel::setDailyTimeLimitMinutes,
                    onSetOverridePin = viewModel::setOverridePin,
                    onGrantOverrideToday = viewModel::grantOverrideToday,
                )
            }
            composable(ReelGuardRoute.HISTORY.route) {
                HistoryScreen(state = state)
            }
            composable(ReelGuardRoute.STATS.route) {
                StatisticsScreen(state = state)
            }
            composable(ReelGuardRoute.SETTINGS.route) {
                SettingsPermissionsScreen(
                    state = state,
                    onSetThemeMode = { mode: ThemeMode -> viewModel.setThemeMode(mode) },
                    onRefreshPermissions = viewModel::refreshPermissionsAndUsage,
                )
            }
        }
    }
}
