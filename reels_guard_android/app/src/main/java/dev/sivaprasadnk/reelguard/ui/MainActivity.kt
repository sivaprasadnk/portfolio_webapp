package dev.sivaprasadnk.reelguard.ui

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import dev.sivaprasadnk.reelguard.ReelGuardApp
import dev.sivaprasadnk.reelguard.ui.navigation.ReelGuardNavGraph
import dev.sivaprasadnk.reelguard.ui.theme.ReelGuardTheme
import dev.sivaprasadnk.reelguard.ui.viewmodel.ReelGuardViewModel

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        val app = application as ReelGuardApp
        val factory = ReelGuardViewModel.Factory(app, app.container)

        setContent {
            val viewModel: ReelGuardViewModel = viewModel(factory = factory)
            val state by viewModel.uiState.collectAsStateWithLifecycle()
            val lifecycleOwner = LocalLifecycleOwner.current

            DisposableEffect(lifecycleOwner) {
                val observer = LifecycleEventObserver { _, event ->
                    if (event == Lifecycle.Event.ON_RESUME) {
                        viewModel.refreshPermissionsAndUsage()
                    }
                }
                lifecycleOwner.lifecycle.addObserver(observer)
                onDispose {
                    lifecycleOwner.lifecycle.removeObserver(observer)
                }
            }

            ReelGuardTheme(themeMode = state.preferences.themeMode) {
                ReelGuardNavGraph(
                    state = state,
                    viewModel = viewModel,
                )
            }
        }
    }
}
