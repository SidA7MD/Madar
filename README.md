# Madar · مدار

Offline, Arabic-first prayer times you set yourself, reliable alarms, and adhkar with counters. No backend, no accounts, no network.

The full spec is in [`Madar Flutter build documentation/`](Madar%20Flutter%20build%20documentation/Madar%20Flutter%20build%20documentation.md).

## Run

```sh
flutter pub get
flutter run            # on a real Android phone or an iOS device/simulator
flutter test
flutter analyze
```

## Layout

```
lib/
  main.dart                 loads prefs + Arabic date symbols before the first frame
  app/                      theme tokens, router (3 tabs + settings), shared widgets
  core/                     storage wrapper, time helpers
  features/
    today/                  next-prayer logic, clock, day arc, home screen
    times/                  PrayerTime model, PrayerRepository, controller, editor, add sheet
    adhkar/                 browser with search, reader with ring counter, daily counters
    alarms/                 AlarmScheduler, alarm plan, alarm screen, permission banner
    settings/               AppSettings + screen
assets/
  adhkar/adhkar.json        all of Hisn al-Muslim, built by tool/build_adhkar.py;
                            "reviewed": false until a qualified reviewer signs off
  fonts/                    Readex Pro, Amiri (OFL, bundled)
  icon/                     icon and splash art (tool/make_icon.py)
android/app/src/main/kotlin/mr/madar/madar/alarm/
                            native alarm engine: setAlarmClock + a foreground service
                            that plays on the alarm stream (rings locked, on silent,
                            in battery saver); restores alarms after reboot
```

## Adhkar content

`tool/build_adhkar.py` builds `assets/adhkar/adhkar.json` from the Hisn al-Muslim API
(hisnmuslim.com). Download the chapter files, then run:

```sh
python -I tool/build_adhkar.py <chapter dir> assets/adhkar/adhkar.json
python -I tool/build_adhkar.py <chapter dir> /dev/null --report   # what to look at
```

- Only the words to say go in `text`; instructions, counts and notes are separated.
- Morning and evening are curated in `tool/adhkar_morning_evening.py` with the evening
  wording the book gives; hand fixes live in `tool/adhkar_overrides.py`.
- The build fails if any word in a text is not in that item's source text.

## Performance test

```sh
flutter drive -d <device> --profile --no-dds   --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart
```

Warning: this reinstalls the app and erases its data (prayer times, settings,
permissions). Do not run it on a phone whose alarms someone relies on.

## Rules the code follows

- Times are stored as minutes after midnight, never as text.
- Screens never touch storage or notifications. Every change goes through `PrayerRepository`, which saves and then calls `AlarmScheduler.sync()`.
- Sample times never ring: alarms sync only after the user confirms their times.
- One timer drives the countdown; everything else rebuilds once a minute.

## Progress

| Phase | Status |
| --- | --- |
| 0 Setup | Done. Needs a run on a real phone to close the exit check |
| 1 Design system and shell | Done |
| 2 Data and times screen | Done (F2, F3, F4 apart from alarm behaviour) |
| 3 Today screen | Done (F1, with midnight and after-العشاء tests) |
| 4 Alarms | Done on a Samsung A56 (Android 17): rings locked, on silent, in battery saver |
| 5 Adhkar | Code done (F7, F8): all of Hisn al-Muslim, morning and evening separate. Waiting on the content review and a check of hisnmuslim.com reuse terms |
| 6 Settings and polish | Done: alarm tone picker (F10), text size (F9), icon and splash, every screen checked at 200% text |
| 7 Hardening | Next: profiling and a three-day alarm soak test |
