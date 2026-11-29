# Changelog

## 2026-11-29 (3)

- Closed testing prep: signed release AAB/APK in CI (GitHub secrets), versionCode = CI run number.
- Play Store listing texts (az/ru), data safety and rating answers, icon, feature graphic, screenshots.
- Step-by-step closed testing guide (docs/CLOSED_TESTING.md), static privacy page (docs/privacy.html).
- Android: prompt for exact alarms on Android 12+ so azans are on time; unused foreground-service permissions removed.

## 2026-11-29 (2)

- Three recorded azans (Krasivyy, Prekrasnyy, short) with in-app preview; default azan sound.
- Custom MP3/WAV azan picked by the user (Android: full length via FileProvider; iOS: first 30 s converted to .caf).
- Qibla: info button with magnetic declination (WMM-2025), distance to the Kaaba, bearing.
- Qibla fix: Android compass reports magnetic north, now corrected by the declination.
- Server: privacy policy page at /privacy.

## 2026-11-29

- New cross-platform app (Flutter, Android + iOS) in `mobile/`.
- Azan page (001): single / individual mode, sound selector, reminder before prayer, azan offset.
- Location page (002): automatic location, refresh, last known location, copy coordinates, country flag.
- Prayer times, Qibla compass, Quran (Arabic + Azerbaijani + Russian) with per-ayah audio, bookmarks.
- Statistics server (`backend/`) and admin panel (`admin/`).
- Spec moved to `docs/`; root Gradle files of the old native project removed.

## 2026-07-30

- Git initialized.
- Stable version saved.
- UI redesign branch created.
- Azan page approved.
- Location page approved.