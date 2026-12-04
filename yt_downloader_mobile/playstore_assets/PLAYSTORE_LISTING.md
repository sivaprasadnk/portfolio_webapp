# Google Play Store Listing — StreamSave Studio

## 1. App Identity & Categorization
- **App Name (Title)** *(30 characters max)*:
  `StreamSave: Media & Audio` *(25 chars)*
  *(Alternative short title: `StreamSave Studio` — 17 chars)*
- **Package Name / Application ID**:
  `dev.sivaprasadnk.yt_downloader_mobile`
- **Version / Build Code**:
  `1.0.2` (`versionCode: 3`)
- **Default Language**:
  `English (United States) – en-US`
- **App or Game**:
  `App`
- **Category**:
  `Video Players & Editors` (or `Tools`)
- **Tags**:
  `Video players & editors`, `Tools`, `Audio & music`, `Utilities`
- **Pricing**:
  `Free` (No ads, no in-app purchases)
- **Privacy Policy URL**:
  `https://sivaprasadnk.dev/streamsave/privacy-policy`

---

## 2. Short Description *(80 characters max)*
```text
On-device 4K/1080p MP4 media studio, HQ audio muxer, HD covers & VTT subtitles.
```
*(79 characters)*

---

## 3. Full Description *(4,000 characters max)*
```text
StreamSave Studio is a fast, clean, and ad-free mobile media studio for inspecting and saving Creative Commons / open-licensed HD & 4K video streams, standalone HQ audio tracks, high-resolution cover artwork, closed-caption subtitles (.VTT), and structured JSON metadata directly on your phone.

🔗 SHARE & INSPECT OPEN MEDIA LINKS
• Share open media links from browsers or messaging apps into StreamSave Studio to automatically inspect available video, audio, cover, and subtitle tracks.
• Test with built-in Creative Commons Open Movie presets (such as Blender Foundation CC-BY open films) right from the studio bar.

🎬 4K, 1440P & 1080P VIDEO + AUDIO ON-DEVICE MUXING
• Inspect and save video streams from 360p SD up to 720p HD, 1080p Full HD, 1440p 2K QHD, and 2160p 4K UHD.
• Automatic on-device Android MediaMuxer combines adaptive HD video-only streams with high-bitrate audio into a single ready-to-play MP4 or WebM file.
• Filter streams by All, MP4, or WebM container with clear codec and file-size badges.

🎧 STANDALONE HQ AUDIO, HD COVERS & SUBTITLES (.VTT)
• Audio Tracks: Save standalone M4A (AAC) and WebM (Opus) audio streams for offline playback.
• HD Cover Artwork: Preview and save Max Resolution (1280×720 HD), Standard, High, and Medium JPEG cover frames.
• Closed Captions & Metadata: Export subtitle tracks as .VTT files and save complete media metadata snapshots as formatted JSON.

⚡ INLINE PROGRESS & INSTANT 1-TAP CANCEL
• Real-time MB and percentage progress bar inside the active stream card.
• Instant 1-tap Cancel aborts active socket connections immediately and cleans up temporary files.

📂 PHONE GALLERY, DOWNLOADS & OFFLINE LIBRARY
• Automatically exports MP4 videos and JPEG covers to your phone's Photos/Gallery album (StreamSave Studio) and public Downloads folder.
• Built-in Offline Downloads Library lets you filter saved videos, audio, covers, and subtitles, or share files via the native share sheet.

🔒 GOOGLE PLAY IN-APP UPDATES & PRIVACY FIRST
• Supports official Google Play In-App Updates.
• 100% on-device stream processing and muxing — no accounts, no ads, and no tracking SDKs.
```

---

## 4. Release Notes (What's New in v1.0.2+3) *(500 characters max)*
```text
🚀 What's New in StreamSave Studio v1.0.2 (Build 3):
• Updated branding and store assets to StreamSave Studio for Creative Commons & open media streams
• Official Google Play In-App Update integration
• Fast on-device 4K / 1080p video + audio MediaMuxer with real-time inline MB/% progress & instant Cancel
• Offline Downloads Library with Gallery & Downloads export
```

---

## 5. Google Play Console Resubmission Checklist (To Fix Rejection)
1. **Replace ALL Store Listing Screenshots (`en-US`)** in **Grow → Store presence → Main store listing** with the newly generated compliant screenshots in `playstore_assets/screenshots/`:
   - `phone_1_extract_and_share.png`
   - `phone_2_hd_video_inline_progress.png`
   - `phone_3_audio_covers_subtitles.png`
   - `phone_4_library_and_updates.png`
   *(Make sure to delete the old `APP_SCREENSHOT-6344.png` that had "Share Links Directly from YouTube" in the header!)*
2. **Replace Feature Graphic & App Icon** in Main store listing with:
   - `playstore_assets/feature_graphic_1024x500.png`
   - `playstore_assets/app_icon_512x512.png`
3. **Update App Name, Short Description & Full Description** in Main store listing using Sections 1–3 above (removing all mentions of "YouTube" and "YT Downloader").
4. **Upload the new signed App Bundle (`versionCode: 3`)**:
   - `playstore_assets/yt_downloader_v1.0.2+3_release.aab`
