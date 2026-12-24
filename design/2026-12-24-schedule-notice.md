# Schedule notice: design and plan

Approved 2026-12-24. Mockup: `mocks/schedule-notice.html` (local, git-ignored).

## Why
The macOS 27.3 update coincided with Night Shift's schedule going from Sunset to Sunrise to Off
(15 December 2026). Nothing said so, and it was noticed nine days later when Night Shift didn't start.

## Behaviour
Changed in 1.5.1: 1.5 showed the notice only when the schedule went off across a macOS update, which
said nothing when it was already off.

- **Appears** whenever the schedule is off, whatever turned it off.
- **Turn on** restores the last schedule Shifty saw (with custom times), or Sunset to Sunrise if it
  hasn't seen one. Night Shift follows it at once, unless a rule or timer is holding it off.
- **Keep off** removes the notice until a schedule is set again and goes off again. Choosing Off in
  Shifty's settings counts as Keep off.
- Setting any schedule, in Settings or System Settings, also removes it.
- **Menu**: a tinted card on top: warning icon, "Night Shift’s schedule is off", `Turn on`, `Keep off`.
- **Menu bar**: an orange dot on the icon while the card is there, with the title as tooltip and
  VoiceOver label.
- Text in en, de, fr, ru and zh-Hans.

Non-goals: turning the schedule on silently, notifications.

## Approaches
- Menu rows: least code, works with arrow keys. Not chosen.
- **Card**: hardest to miss. Chosen, without the "what changed" lines.
- Single row: smallest, but can't be dismissed. Not chosen.

## Plan
1. `Shifty/ScheduleMemory.swift`: pure logic, no app dependencies, tested first by
   `Scripts/test.sh` (`Tests/ScheduleMemoryTests.swift`, compiled with swiftc; no window, no app).
   Stored as `lastSchedule` and `isScheduleKeptOff`.
2. `NightShiftManager`: `.scheduleChanged` must respect an active rule or timer. It turned
   Night Shift on regardless.
3. `Shifty/ScheduleNotice.swift`: the card and the badge. Wire into `AppDelegate` and
   `StatusMenuController`.
4. Translations, CHANGELOG, build, off-screen render in light and dark, branch review.

## Review focus
- Status notifications arriving with the schedule still off must not clear the notice.
- A schedule read as off for a moment at launch must clear the notice once it reads as on.
- First run with the schedule off: nothing remembered, so offer Sunset to Sunrise.
- A damaged saved value is ignored.
- Long translations must not be cut off.
