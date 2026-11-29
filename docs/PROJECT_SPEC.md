# AlAsr Project Specification

## Vision

AlAsr is designed to be the simplest and most reliable Islamic prayer application.

## Design Principles

- Automatic whenever possible.
- No Save button.
- One or two taps for common actions.
- Material Design 3.
- No emoji in UI.
- Material Icons and Vector Drawables only.
- Light gray theme with green accent.
- Advanced settings stay hidden by default.
- All settings save automatically.

---

## Page 001 — Azan

Status: ✅ Approved

Features:
- Single Azan mode
- Individual Azan mode
- Built-in sounds
- Custom MP3
- Bottom Sheet selector
- Advanced settings
- Reminder
- Azan Offset

Implementation notes (Flutter, `mobile/lib/screens/azan_screen.dart`):
- Built-in sounds: system sound, vibrate only, silent. Recorded azans are
  added as files, see `mobile/lib/services/azan_sounds.dart`.
- Custom MP3: not implemented yet (needs native code for notification
  sounds on Android and conversion to .caf on iOS).

---

## Page 002 — Location

Status: ✅ Approved

Features:
- Automatic location
- Refresh location
- Last known location
- Copy coordinates by tap
- SVG country flag
- No manual city selection

Implementation notes: `mobile/lib/screens/location_screen.dart`. The location
is refreshed automatically on start when older than 6 hours.

---

## Page 003 — Prayer Calculation

Status: Implemented (Settings → Advanced)

- 12 calculation methods (Diyanet by default, changeable from the admin panel)
- Madhab for Asr: Hanafi / Shafi
- High-latitude rule applied automatically

---

## Page 004 — Qibla

Status: Implemented

- Compass with Kaaba needle, alignment hint, degrees from north
- Static dial when the device has no compass sensor

---

## Page 005 — Language

Status: Implemented

- Interface: Azerbaijani, Russian (follows the phone language on first start)

---

## Page 006 — Theme

Status: Implemented

- System / Light / Dark; light gray with green accent

---

## Page 007 — About

Status: Implemented (bottom of Settings)