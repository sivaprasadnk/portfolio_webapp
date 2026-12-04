# ReelGuard — Instagram Reels Usage Tracker & Restrictor

A native Android digital-wellness app written in **Kotlin** and **Jetpack Compose** that tracks how many Instagram Reels you watch each day and enforces configurable daily limits without blocking Direct Messages or Profile browsing.

## Features
- **Dashboard**: Animated circular progress ring (Green `<75%`, Orange `75–99%`, Red `100%+`), Daily Limit / Watched / Remaining cards, live restriction status, Instagram foreground duration today, and reset countdown.
- **Configurable Limits**: Maximum Reels per day (`1–500`), custom daily reset time, tracking pause toggle, **Strict Mode** (non-dismissible lock + intentional same-day override with optional 4-digit PIN), and optional daily Instagram total time cap.
- **Accurate Reels Detection (`AccessibilityService`)**: Inspects `com.instagram.android` UI hierarchy to identify Reels (`clips_*` view IDs + full-screen vertical pager & action-rail heuristics) while explicitly excluding Home Feed, Stories (`reel_viewer_*`), Direct Messages, Profiles, Comments sheets, and Live broadcasts.
- **Duplicate Suppression & Persistence**: `ReelCountDeduplicator` debounces rapid scroll jitter and suppresses recounts from UI refreshes, comment sheets, and service restarts using Room-persisted Reel signatures.
- **Usage History & Statistics**: Filterable daily history, 7-day bar chart with limit reference line, 30-day totals, streak, and lowest-consumption "Best Day" card.
- **Dark & Light Material 3 Themes**.

## Architecture
- **UI**: Jetpack Compose + Material 3 + Navigation Compose (`Dashboard`, `Limits`, `History`, `Stats`, `Settings`) + `RestrictionActivity`.
- **ViewModel**: `ReelGuardViewModel` exposing reactive `StateFlow<ReelGuardUiState>`.
- **Domain**: Pure Kotlin `InstagramReelDetector`, `ReelCountDeduplicator`, `RestrictionPolicy`, `DayCycleCalculator`, `StatisticsCalculator`.
- **Data**: Room (`DailyUsageEntity`, `ReelEventEntity`, `UsageDao`), Preferences DataStore (`PreferencesRepository`), `InstagramUsageStatsReader` (`UsageStatsManager`), `UsageRepository`.
- **System Services**: `ReelsAccessibilityService`, `RestrictionOverlayController` (`WindowManager` `TYPE_APPLICATION_OVERLAY` with `RestrictionActivity` fallback), `MonitoringForegroundService` (`specialUse`), `DailyResetReceiver`, `BootCompletedReceiver`.

## Permissions & Rationale
1. **Accessibility Service** *(Required)*: Reads visible Instagram UI nodes strictly on-device to detect Reels vs other Instagram screens.
2. **Display Over Other Apps** *(Required)*: Renders the full-screen limit screen immediately over Reels.
3. **Usage Access** *(Recommended)*: Measures total daily foreground time in Instagram via `UsageStatsManager`.
4. **Notifications** *(Recommended)*: Shows the persistent monitoring status notification.
5. **Battery Optimization Exemption** *(Recommended)*: Prevents OEM background restrictions from stopping monitoring mid-day.

## Detection Limitations
Instagram is a third-party app and can rename or obfuscate accessibility view IDs across releases. ReelGuard does not use private Instagram APIs or bypass Android security controls; if Instagram hides text/IDs in a future update, structural pager + action-rail fallbacks still operate, though accuracy can vary.

## Build & Test
```powershell
$env:JAVA_HOME = "C:\Program Files\Android\openjdk\jdk-21.0.8"
.\gradlew.bat testDebugUnitTest assembleDebug
```
