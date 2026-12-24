# Schedule notice: design and plan

Approved 2026-12-24. Mockup: `mocks/schedule-notice.html` (local, git-ignored).

## Why
The macOS 27.3 update coincided with Night Shift's schedule going from Sunset to Sunrise to Off
(15 December 2026). Nothing said so, and it was noticed nine days later when Night Shift didn't start.

## Behaviour
- Shifty remembers the current schedule (with custom times) and the macOS version.
- **Appears** when the schedule was on when Shifty last ran, and is off when Shifty starts on a
  different macOS version. Survives restarts until it's dealt with.
- **Turn on** restores the remembered schedule. Night Shift follows it at once, unless a rule or timer
  is holding it off.
- **Keep off** removes the notice. It returns only if a schedule is set again and lost again.
- Setting any schedule, in Settings or System Settings, also removes it.
- **Menu**: a tinted card on top: warning icon, "Night Shift’s schedule is off", `Turn on`, `Keep off`.
- **Menu bar**: an orange dot on the icon while the card is there, with the title as tooltip and
  VoiceOver label.
- Text in en, de, fr, ru and zh-Hans.

Non-goals: restoring silently, noticing changes unrelated to an update, notifications.

Known limit: a schedule that goes off while Shifty is running isn't noticed, since that looks the same as
turning it off yourself. On 15 December it was still on when Shifty quit for the update, and off when
Shifty next started.

## Approaches
- Menu rows: least code, works with arrow keys. Not chosen.
- **Card**: hardest to miss. Chosen, without the "what changed" lines.
- Single row: smallest, but can't be dismissed. Not chosen.

## Plan
1. `Shifty/ScheduleMemory.swift`: pure logic, no app dependencies, tested first by
   `Scripts/test.sh` (`Tests/ScheduleMemoryTests.swift`, compiled with swiftc; no window, no app).
   Stored as three plain strings: `lastSchedule`, `lastMacOSVersion`, `lostSchedule`.
2. `NightShiftManager`: `.scheduleChanged` must respect an active rule or timer. It turned
   Night Shift on regardless.
3. `Shifty/ScheduleNotice.swift`: the card and the badge. Wire into `AppDelegate` and
   `StatusMenuController`.
4. Translations, CHANGELOG, build, off-screen render in light and dark, branch review.

## Review focus
- Status notifications arriving with the schedule still off must not clear the notice.
- A schedule read as off for a moment at launch must clear the notice once it reads as on.
- First run of this version: nothing remembered, so no notice.
- A damaged saved value is ignored.
- Long translations must not be cut off.
