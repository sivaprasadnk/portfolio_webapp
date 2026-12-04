package dev.sivaprasadnk.reelguard.service

import dev.sivaprasadnk.reelguard.domain.InstagramScreenType
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class RuntimeStatus(
    val isAccessibilityConnected: Boolean = false,
    val isMonitoringServiceRunning: Boolean = false,
    val lastDetectedScreen: InstagramScreenType = InstagramScreenType.NON_INSTAGRAM,
    val lastDetectionReason: String = "Waiting for Instagram activity",
    val isOverlayVisible: Boolean = false,
)

object ServiceRuntimeState {
    private val _status = MutableStateFlow(RuntimeStatus())
    val status: StateFlow<RuntimeStatus> = _status.asStateFlow()

    fun setAccessibilityConnected(connected: Boolean) {
        _status.value = _status.value.copy(isAccessibilityConnected = connected)
    }

    fun setMonitoringServiceRunning(running: Boolean) {
        _status.value = _status.value.copy(isMonitoringServiceRunning = running)
    }

    fun updateDetection(screenType: InstagramScreenType, reason: String) {
        _status.value = _status.value.copy(
            lastDetectedScreen = screenType,
            lastDetectionReason = reason,
        )
    }

    fun setOverlayVisible(visible: Boolean) {
        _status.value = _status.value.copy(isOverlayVisible = visible)
    }
}
