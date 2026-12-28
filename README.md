<div align="center">

<img src="assets/icon/icon.png" width="96" alt="Madar icon" />

# Madar · مدار

**Prayer times you set yourself, alarms that really ring, and the complete Hisn al-Muslim adhkar.**
Arabic-first, right-to-left, and fully offline.

[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Kotlin](https://img.shields.io/badge/Kotlin-native%20alarms-7F52FF?logo=kotlin&logoColor=white)](android/app/src/main/kotlin/mr/madar/madar/alarm)
[![Riverpod](https://img.shields.io/badge/State-Riverpod%203-0E7C86)](https://riverpod.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-3DDC84?logo=android&logoColor=white)](#getting-started)
[![Offline](https://img.shields.io/badge/Network-none-172033)](#privacy)
[![Tests](https://img.shields.io/badge/tests-98%20passing-2EA44F)](test)
[![License: MIT](https://img.shields.io/badge/License-MIT-E9B763.svg)](LICENSE)

</div>

<p align="center">
  <img src="docs/screenshots/today.png" width="22%" alt="Today: day arc and countdown" />
  <img src="docs/screenshots/times.png" width="22%" alt="Times: editable prayer times" />
  <img src="docs/screenshots/adhkar.png" width="22%" alt="Adhkar browser" />
  <img src="docs/screenshots/reader.png" width="22%" alt="Adhkar reader with counter" />
</p>

## Features

- **Today** – the next prayer with a live countdown, a day arc from الفجر to العشاء, and every prayer with its alarm bell.
- **Your own times** – set each prayer, add up to 20 custom times (قيام الليل، الضحى…), choose an early alert of 0, 5, 10 or 15 minutes.
- **Alarms that ring like a clock** – locked phone, silent mode, battery saver, app closed, after a reboot. A native Android engine wakes with `AlarmManager.setAlarmClock` and plays the tone itself on the alarm stream, with a full-screen alarm over the lock screen.
- **Your alarm tone** – pick any tone from the system picker, with a preview before saving.
- **The full Hisn al-Muslim** – 281 adhkar in 127 categories, with separate morning and evening lists that use the evening wording. Only the words to say are shown; instructions, repeat counts and virtues are kept apart.
- **Counter** – tap the ring, feel a light vibration, a stronger one when done, and it moves on by itself. Counts reset every day.
- **Search** across every category and text, ignoring diacritics.
- **Built for reading** – Amiri for the adhkar with adjustable size, Readex Pro for the interface, and every screen checked at 200% system text.

## Tech stack

| Area | Choice |
| --- | --- |
| UI | Flutter 3.47, Material 3, custom design system (night, sand, gold) |
| Language | Dart 3.13, Kotlin for the Android alarm engine, Python for the content build |
| State | [Riverpod 3](https://riverpod.dev) |
| Navigation | [go_router](https://pub.dev/packages/go_router) with a stateful shell for the three tabs |
| Storage | [shared_preferences](https://pub.dev/packages/shared_preferences), versioned and migration-ready |
| Alarms | Android: `AlarmManager.setAlarmClock` + foreground `Service` + `MediaPlayer` on `USAGE_ALARM` · iOS: [flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications) |
| Fonts | [Readex Pro](https://fonts.google.com/specimen/Readex+Pro) and [Amiri](https://www.amirifont.org), bundled (OFL) |
| Testing | flutter_test (unit, widget, 200% text accessibility), integration_test for on-device performance |

## Architecture

Everything runs on the phone. Screens never touch storage or the OS directly.

```mermaid
flowchart TD
    UI["Screens<br/>Today · Times · Adhkar · Settings · Alarm"] --> C["Controllers (Riverpod)<br/>next prayer · clock · counters · settings"]
    C --> S["Services<br/>PrayerRepository · AlarmScheduler · AdhkarContent"]
    S --> D["Device<br/>shared_preferences · bundled JSON · native alarm engine"]
    S -- "save, then sync()" --> A["Android alarm engine (Kotlin)<br/>setAlarmClock → Receiver → Service → alarm stream"]
```

- Every change to a prayer time goes through `PrayerRepository`, which saves and then rebuilds all alarms.
- Sample times never ring: alarms are scheduled only after the user confirms their times.
- One timer drives the countdown; everything else rebuilds once a minute.

## Project structure

```
lib/
  app/                 theme tokens, router, shared widgets
  core/                storage, time helpers
  features/
    today/             next-prayer logic, clock, day arc, home
    times/             PrayerTime model, repository, editor, add sheet
    alarms/            scheduler interface, alarm plan, alarm screen, permissions
    adhkar/            content model, browser, reader, counters
    settings/          settings model and screen
android/app/src/main/kotlin/mr/madar/madar/alarm/
                       native alarm engine (store, scheduler, receivers, ringing service)
assets/
  adhkar/adhkar.json   generated from Hisn al-Muslim
  fonts/  icon/
tool/                  content build and icon art (Python)
test/                  unit, widget and accessibility tests
integration_test/      on-device performance test
docs/                  build documentation and screenshots
```

## Getting started

```sh
flutter pub get
flutter run                 # a real phone is best: alarms need real hardware
flutter test                # 98 tests
flutter analyze
flutter build apk --release
```

Requires Flutter 3.47+, Android SDK 37 (Android Gradle Plugin 9.5, Gradle 9.6).

### Performance test

```sh
flutter drive -d <device> --profile --no-dds \
  --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart
```

> [!WARNING]
> This reinstalls the app and erases its data (prayer times, settings, permissions). Do not run it on a phone whose alarms someone relies on.

Measured on a Samsung Galaxy A56 (Android 17), profile mode: cold start 0.75–0.87 s; average frame build 2.1 ms and raster 5.2 ms.

## Adhkar content

`tool/build_adhkar.py` builds `assets/adhkar/adhkar.json` from the [Hisn al-Muslim](https://www.hisnmuslim.com) API:

```sh
python -I tool/build_adhkar.py <chapter dir> assets/adhkar/adhkar.json
python -I tool/build_adhkar.py <chapter dir> /dev/null --report   # what to review
```

- The words to say, inside `(( ))` in the book, become the text. Instructions, counts and notes move to their own fields.
- Morning and evening are curated in `tool/adhkar_morning_evening.py` using only the evening wording the book gives.
- Hand fixes live in `tool/adhkar_overrides.py`.
- **The build fails if any word of any text is not in that item's source.**

The file is marked `"reviewed": false`: a person with religious knowledge should check every text, count and source before wider distribution.

## Privacy

No account, no analytics, no location and no network access. All data stays on the phone and is removed with the app.

## Documentation

The original plan, requirements and design decisions are in [docs/build-documentation.md](docs/build-documentation.md).

## Credits and license

- Code: [MIT](LICENSE) © 2026 SidA7MD.
- Adhkar text: *حصن المسلم من أذكار الكتاب والسنة* by Saʿīd ibn ʿAlī ibn Wahf al-Qaḥṭānī, via hisnmuslim.com. The text belongs to its author and is not covered by the MIT license.
- Fonts: Readex Pro and Amiri under the [SIL Open Font License](assets/fonts).
