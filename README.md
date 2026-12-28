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
    adhkar/                 content model, daily counters, reader with ring counter
    alarms/                 AlarmScheduler, alarm plan, alarm screen, permission banner
    settings/               AppSettings + screen
assets/
  adhkar/adhkar.json        verbatim from Hisn al-Muslim (tool/import_hisn_almuslim.py);
                            "reviewed": false until a qualified reviewer signs off
  fonts/                    Readex Pro, Amiri (OFL, bundled)
  sounds/                   bundled alarm sounds (later)
android/app/src/main/kotlin/mr/madar/madar/alarm/
                            native alarm engine: setAlarmClock + a foreground service
                            that plays on the alarm stream (rings locked, on silent,
                            in battery saver); restores alarms after reboot
```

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
| 4 Alarms | Done on a Samsung A56 (Android 17): rings locked, on silent, in battery saver. Sound choice (F10) moves to Phase 6 |
| 5 Adhkar | Code done (F7, F8). Waiting on the content review and a check of hisnmuslim.com reuse terms |
| 6 Settings and polish | Next |
| 7 Hardening | Not started |
