# SP QR Code Studio

Minimal, privacy-first **QR Code & Barcode Generator + Smart Scanner** for Android, built with Flutter.

## Features
- **9 Smart QR Templates:** Plain Text / URL, Wi-Fi (`WIFI:`), UPI Payment (`upi://pay`), Contact Card (`vCard 3.0`), WhatsApp (`wa.me`), Email (`mailto:`), Phone (`tel:`), SMS (`SMSTO:`), and GPS Location (`geo:`).
- **Custom QR Designer:**
  - Square, Rounded, and Dot matrix module styles + Square, Rounded, and Circle finder eyes.
  - Solid, Linear, and Radial 2-color foreground gradients + curated color presets.
  - Center vector icon badges (**UPI ₹**, **Wi-Fi**, **Chat**, **Link**, **Card**, **QR**) or custom gallery **Logo** overlay with automatic 30% Reed-Solomon (`H`) error correction.
  - Bottom callout frame captions (e.g., `SCAN ME`, `SCAN TO PAY`, `FREE WI-FI`) exported directly in high-resolution `1024px` PNGs.
- **Smart Camera & Gallery Scanner:**
  - Instant structured decoding for Wi-Fi networks (1-tap password copy), UPI payments, vCards, WhatsApp links, URLs, geo coordinates, and 1D/2D product barcodes (`EAN-13`, `UPC`, `Code-128`, `DataMatrix`, `PDF417`, `Aztec`).
  - Torch, camera switch, gallery image scan, haptic toggle, and auto-copy mode.
- **On-Device History & Favorites:** Searchable local history with `All`, `Favorites`, `Scanned`, and `Generated` filters — 100% offline with zero tracking.
- **Share-to-App Integration:** Share any text/URL from another app to generate a QR code immediately, or share an image to decode its QR/barcode.
- **Dynamic Themes:** Glass, Bento, and Cyber visual styles, animated backgrounds, and persistent Dark / Light mode.

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Links
- **Google Play:** `dev.sivaprasadnk.qr_code_studio_mobile`
- **Author:** [sivaprasadnk.dev](https://sivaprasadnk.dev)
