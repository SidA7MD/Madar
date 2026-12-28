# Madar Flutter build documentation

Dec 28, 2026 · @SidA7MD

## Overview

Madar is an offline Arabic-first mobile app: prayer times the user sets, reliable alarms, and adhkar with counters. It has no backend, no accounts and no network calls. The approved screens are in the [Madar design canvas](https://claude.ai/artifact/Vncx4TF4qjCZCtYaVYF5Rw).

| Goal | Target |
| --- | --- |
| Alarm reliability | Rings on time with the app closed and after a reboot |
| Speed | Cold start under 2 seconds on a mid-range Android phone |
| Smoothness | No dropped frames while scrolling or counting |
| Simplicity | Three tabs: today, adhkar, times |

**In scope:** Android and iOS, manual prayer times, custom times, alerts, adhkar, settings, testing.

**Out of scope:** deployment and store release, backend, accounts, cloud sync, qibla compass, automatic time calculation.

## Requirements

The app must work fully offline, and every setting must survive a restart.

| ID | As a user I can | Accepted when | Priority |
| --- | --- | --- | --- |
| F1 | See the next prayer and a countdown | The countdown is correct to the minute and rolls over after العشاء to الفجر | Must |
| F2 | Set the time of each prayer | Saved at once; alarms are rescheduled | Must |
| F3 | Add and delete my own prayer times | A custom time appears on home, sorted, with its alarm | Must |
| F4 | Turn each alarm on or off | No alert fires for a disabled prayer | Must |
| F5 | Be alerted 0, 5, 10 or 15 minutes early | Alert fires at the chosen offset | Must |
| F6 | Hear the alarm with the app closed | Rings on a locked phone and after reboot | Must |
| F7 | Read every adhkar category | Full text, repeat count and source shown | Must |
| F8 | Count repetitions | Haptic on tap; auto-advance; resets daily | Must |
| F9 | Change text size | Applies to all adhkar and is remembered | Should |
| F10 | Choose the alarm sound | Preview before saving | Should |

The fixed times الفجر، الظهر، العصر، المغرب، العشاء cannot be deleted. الشروق is shown with them, is editable, and its alarm is off by default.

## Architecture and stack

A small layered app is enough: screens never touch storage or notifications directly.

![Diagram: Everything runs on the phone, in four layers (app architecture · 4 layers)](images/chart-d27b284a10ae61c4.png)

+ Screens · Today, Adhkar, Times, Settings, Alarm ringing
+ Controllers (Riverpod) · Next prayer, countdown, counters, settings
+ Services (highlighted) · PrayerRepository, AlarmScheduler, AdhkarRepository
+ Device · Local storage, bundled JSON and sounds, OS notifications
+ Screens → Controllers (Riverpod)
+ Controllers (Riverpod) → Services
+ Services → Device

| Need | Package | Why |
| --- | --- | --- |
| State | flutter\_riverpod | Testable, rebuilds only what changed |
| Navigation | go\_router | Three tabs plus a route for a tapped alarm |
| Storage | shared\_preferences | The data is tiny |
| Alerts | flutter\_local\_notifications | Daily repeats that survive reboot |
| Time zones | timezone, flutter\_timezone | Correct local scheduling |
| Permissions | permission\_handler | Notification and settings prompts |
| Sound preview | just\_audio | Plays bundled sounds |

Use the current stable Flutter. Add packages with `flutter pub add` and commit `pubspec.lock`.

```
lib/
  main.dart
  app/            theme, router, localization
  core/           time utils, storage, constants
  features/
    today/        home screen, day arc
    times/        list, editor, add sheet
    adhkar/       reader, counter, categories
    alarms/       scheduler, permissions, sounds
    settings/
assets/
  adhkar/adhkar.json
  fonts/          Readex Pro, Amiri
  sounds/
test/
```

Bundle the fonts as assets so that nothing is downloaded at runtime.

## Data and storage

All user data is a few small records stored on the phone; adhkar ship with the app as read-only JSON.

```dart
class PrayerTime {
  final int id;          // fixed: 1-6, custom: 100+
  final String name;
  final int minutes;     // minutes after midnight, 0-1439
  final bool enabled;
  final int earlyMin;    // 0, 5, 10 or 15
  final String sound;
  final bool custom;
}
```

| Key | Holds |
| --- | --- |
| schema\_version | Number used to migrate old data |
| prayers | JSON list of PrayerTime |
| counters | Counts by dhikr id, plus the date they belong to |
| settings | Text size, default sound, haptics, onboarding done |

Rules:

- Store times as minutes after midnight, never as formatted text.
- On first launch, ask the user to confirm every time. Sample times must not ring as real ones.
- The next prayer is the first enabled or disabled time after now; after the last one, it is tomorrow’s الفجر.
- Reset counters when the stored date differs from today.
- Every change goes through `PrayerRepository`, which saves and then calls `AlarmScheduler.sync()`.

## Design system and screens

Night blue, sand and one gold accent; gold always means “next” or “act here”. Match the [design canvas](https://claude.ai/artifact/Vncx4TF4qjCZCtYaVYF5Rw).

| Token | Value | Use |
| --- | --- | --- |
| night | #0D1420 | Dark background |
| sand | #F4EEE2 | Light sheets, text on dark |
| gold | #E9B763 | Next prayer, primary action, progress |
| ink | #172033 | Text on light, selected tab |
| card | #FFFBF3 | Rows and cards |
| muted | #5B6274 on light, #9DA9BF on dark | Secondary text |
| border | #E3D9C6 on light, #27334A on dark | Outlines |

| Prayer | Icon colour |
| --- | --- |
| الفجر | #4B4F93 |
| الشروق | #A8561C |
| الظهر | #1F6F9C |
| العصر | #8F5420 |
| المغرب | #96304F |
| العشاء | #2C3A78 |
| Custom | #1F6B5F |

```dart
class AppColors {
  static const night = Color(0xFF0D1420);
  static const sand  = Color(0xFFF4EEE2);
  static const gold  = Color(0xFFE9B763);
  static const ink   = Color(0xFF172033);
  static const card  = Color(0xFFFFFBF3);
}
```

**Type:** Readex Pro for the interface (title 22/600, body 16/500, caption 12, countdown 60/300 with tabular figures). Amiri for adhkar (22 to 34, line height 1.9).

**Shape and motion:** spacing in steps of 4; sheet radius 28, row radius 18 to 22; touch targets at least 44; transitions 200 to 300 ms.

**Layout:** right-to-left first. Set the locale to `ar`, and use `EdgeInsetsDirectional`. Keep times left-to-right inside Arabic text.

| Screen | Contents | States to build |
| --- | --- | --- |
| Onboarding | Permissions, confirm times | Permission denied |
| Today | Day arc, countdown, prayer list with bells | Before الفجر, after العشاء |
| Times | Expandable rows, time picker, switch, early chips, add sheet | Empty name, duplicate time |
| Adhkar | Category chips, text, ring counter, previous/next, list | Item done, category done, long text |
| Alarm | Prayer name, time, stop button | Opened from a locked phone |
| Settings | Sound, text size, haptics, test alarm | Missing permission warning |

**Day arc:** draw it with `CustomPainter`. Map the time from الفجر to العشاء onto a half ellipse running right to left, and clamp the now-dot to the ends overnight.

## Alarms and alerts

Let the operating system own the alarms: schedule one daily repeating notification per enabled prayer, plus one for its early alert. This stays well under the [iOS limit of 64 pending notifications](https://github.com/MaikuB/flutter_local_notifications/blob/master/flutter_local_notifications/README.md). Cap custom prayers at 20 (at most 52 pending).

![Diagram: Every change rebuilds the alarms from saved data (alarm scheduling flow)](images/chart-b40f86941f54246a.png)

+ Trigger · Edit, app open, zone change
+ Cancel all · Removes stale alerts
+ Schedule daily repeats (highlighted) · At time, plus early alert
+ OS fires the alert · App may be closed
+ User taps or stops · Opens the alarm screen
+ Trigger → Cancel all
+ Cancel all → Schedule daily repeats
+ Schedule daily repeats → OS fires the alert
+ OS fires the alert → User taps or stops

**Why not the `alarm` package:** it rings more like a clock, but [on iOS it needs the app to stay alive](https://pub.dev/packages/alarm), and its alarms are one-off.

**Android manifest**

| Entry | Purpose |
| --- | --- |
| POST\_NOTIFICATIONS | Ask at runtime on Android 13+ |
| USE\_EXACT\_ALARM | Exact alarms on Android 13+, [for alarm and calendar apps](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms) |
| SCHEDULE\_EXACT\_ALARM, maxSdkVersion 32 | Exact alarms on Android 12 |
| USE\_FULL\_SCREEN\_INTENT | Alarm screen over the lock screen; [limited to alarm and calling apps](https://support.google.com/googleplay/android-developer/answer/13392821?hl=en) |
| RECEIVE\_BOOT\_COMPLETED | Restore alarms after reboot |
| VIBRATE | Vibration |

Also declare the plugin’s `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver` as its README shows.

**Scheduling core** (check names against the version you install):

```dart
tz.TZDateTime nextAt(int minutes) {
  final now = tz.TZDateTime.now(tz.local);
  var t = tz.TZDateTime(tz.local, now.year, now.month, now.day,
      minutes ~/ 60, minutes % 60);
  if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
  return t;
}

Future<void> sync(List<PrayerTime> prayers) async {
  await plugin.cancelAll();
  for (final p in prayers.where((p) => p.enabled)) {
    await _daily(p.id * 10, p, p.minutes, early: false);
    if (p.earlyMin > 0) {
      final m = (p.minutes - p.earlyMin + 1440) % 1440;
      await _daily(p.id * 10 + 1, p, m, early: true);
    }
  }
}

Future<void> _daily(int id, PrayerTime p, int minutes,
        {required bool early}) =>
    plugin.zonedSchedule(
      id: id,
      title: p.name,
      body: early ? 'بعد ${p.earlyMin} دقائق' : 'حان الآن وقت الصلاة',
      scheduledDate: nextAt(minutes),
      notificationDetails: detailsFor(p, early),
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      matchDateTimeComponents: DateTimeComponents.time,
    );
```

**Alert behaviour**

|  | At prayer time | Early alert |
| --- | --- | --- |
| Android | Alarm category, alarm audio stream, full screen, sound loops until stopped | Normal high-priority notification |
| iOS | Time-sensitive notification, custom sound under 30 s | Normal notification |

- Android fixes a channel’s sound when it is created, so make one channel per sound, such as `adhan_classic_v1`.
- Put Android sounds in `res/raw`; add iOS sounds to the Runner target.
- To loop the sound, set the insistent flag (value 4) in `additionalFlags`.
- iOS silent mode or Focus can mute the sound. Say so in the app. Test AlarmKit (through a plugin) as a later upgrade.

**Permissions flow:** explain why, then ask. If refused, show a warning banner with a button to system settings. Add “Test alarm in 1 minute” in Settings, and a help page for phones whose battery saver blocks alarms.

## Adhkar content

The text is the part that must never be wrong, so it lives in one reviewed JSON file, apart from the code.

```json
{
  "version": 1,
  "categories": [{
    "id": "evening",
    "title": "أذكار المساء",
    "items": [{
      "id": "evening_tasbih",
      "label": "التسبيح",
      "text": "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ",
      "repeat": 100,
      "source": "reference to verify"
    }]
  }]
}
```

- **Categories at launch:** الصباح، المساء، بعد الصلاة، النوم، الاستيقاظ، المسجد، الطعام، السفر. Add more (the wudu, home, illness and others) by editing the file.
- **Sources:** copy Quran text from a verified digital mushaf. Take hadith adhkar from a trusted collection such as حصن المسلم, and check its reuse terms.
- **Review:** a person with religious knowledge checks every text, count and source. The canvas text was typed from memory and is only a placeholder.
- **Tests:** unique ids, no empty text, repeat at least 1, every item has a source.
- **Counter:** tap to count, light haptic each time, stronger when done, then move to the next item. Allow reset and swipe between items.

## Speed, accessibility and privacy

The app stays fast by doing little at startup and rebuilding only what changes.

**Speed**

- Load settings and prayers before the first frame; load adhkar when the tab first opens.
- Sync alarms after the first frame.
- Run one timer for the countdown and rebuild only that widget.
- Wrap the day arc in `RepaintBoundary`, and repaint it once a minute.
- Use `const` widgets and `ListView.builder`.
- Measure in profile mode on a low-cost Android phone, not on an emulator.

**Accessibility**

- Label every icon button and the counter for screen readers.
- Support system text scaling up to 200% without clipping.
- Never show state by colour alone: keep the bell icon and the tick.
- Respect the reduce-motion setting.

**Privacy:** no account, no analytics, no location and no network access in the release build. All data stays on the phone and is removed with the app.

## Build phases

Build in eight phases, and start a phase only when the one before passes its exit check. Alarms come early enough to leave time for device testing.

### Phase 0: Setup

- [ ] Create the project, Git repository and folder structure
- [ ] Add packages, lint rules, fonts and `ar` localization

Exit: an empty app runs on a real Android phone and an iOS device or simulator.

### Phase 1: Design system and shell

- [ ] Colours, type, spacing and shared widgets
- [ ] Three tabs and routing, right-to-left

Exit: the three empty screens match the canvas colours and fonts.

### Phase 2: Data and times screen

- [ ] PrayerTime model, repository and migration version
- [ ] Expandable rows, time picker, switch, early chips
- [ ] Add and delete custom times with validation

Exit: F2, F3 and F4 pass, apart from alarm behaviour.

### Phase 3: Today screen

- [ ] Next-prayer logic with unit tests
- [ ] Countdown, day arc and list

Exit: F1 passes at the midnight and after-العشاء edges.

### Phase 4: Alarms

- [ ] Permissions flow and onboarding
- [ ] AlarmScheduler, channels, sounds
- [ ] Alarm screen, test alarm, warning banner

Exit: F5, F6 and F10 pass on real devices, closed app and reboot included.

### Phase 5: Adhkar

- [ ] JSON file and repository
- [ ] Reader, ring counter, categories, daily reset
- [ ] Content review

Exit: F7 and F8 pass, and the reviewer signs off the text.

### Phase 6: Settings and polish

- [ ] Text size, haptics, sound choice, app icon, splash
- [ ] Animations, empty and error states, accessibility

Exit: F9 and the accessibility list pass.

### Phase 7: Hardening

- [ ] Full test pass and performance profiling
- [ ] Three-day alarm soak test on real phones

Exit: no missed alarm and no open serious bug.

## Testing and risks

Alarms can only be trusted after testing on real phones.

| Level | What to test |
| --- | --- |
| Unit | Next prayer, early offset across midnight, counter reset, JSON validity |
| Widget | Add sheet validation, row editing, counter, right-to-left layout |
| Integration | Edit a time and check the pending notifications |
| Device | The alarm checklist below |

**Alarm checklist**

- [ ] App open, in background, and swiped away
- [ ] Screen locked
- [ ] After reboot and after app update
- [ ] Battery saver on
- [ ] Silent mode and Do Not Disturb (record what happens)
- [ ] Time zone or clock changed
- [ ] Permission refused, then granted
- [ ] Android 12, 13, 14 or newer; a current iPhone

| Risk | Response |
| --- | --- |
| Phone maker kills background work | Help page, test alarm, test several brands |
| iOS cannot ring like a clock | State the limit; try AlarmKit later |
| User types a wrong time | Confirm at onboarding; show all times on home |
| Times drift through the year, since they are manual | Remind the user to review them; consider offline calculation later |
| Wrong religious text | Reviewer sign-off before Phase 5 closes |
| Store rejects alarm permissions | Keep the app’s core purpose clearly alarms |

**Sources**, checked December 2026:

- [flutter\_local\_notifications README](https://github.com/MaikuB/flutter_local_notifications/blob/master/flutter_local_notifications/README.md)
- [alarm package](https://pub.dev/packages/alarm)
- [Android: exact alarms](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms)
- [Google Play: full-screen intent](https://support.google.com/googleplay/android-developer/answer/13392821?hl=en)
