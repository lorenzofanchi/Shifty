// Run with Scripts/test.sh.
import Foundation

@main
enum ScheduleMemoryTests {
    static var failures = 0

    static func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        if !condition { failures += 1; print("FAILED line \(line): \(message)") }
    }

    static func main() {
        let custom = SavedSchedule.custom(startHour: 22, startMinute: 5, endHour: 7, endMinute: 30)

        // Off, with nothing remembered
        var m = ScheduleMemory()
        expect(!m.isNoticeDue, "nothing to say before the schedule has been read")
        m.read(nil)
        expect(m.isNoticeDue, "off shows the notice, even on the first run")
        expect(m.toRestore == .solar, "with nothing remembered, offer sunset to sunrise")

        // On, then off
        m.read(custom)
        expect(!m.isNoticeDue, "setting any schedule clears the notice")
        m.read(nil)
        expect(m.isNoticeDue, "going off while Shifty runs shows the notice")
        expect(m.toRestore == custom, "the last schedule is the one restored")
        m.read(nil)
        expect(m.isNoticeDue && m.toRestore == custom, "reading off again changes nothing")

        // Keep off
        m.keepOff()
        expect(!m.isNoticeDue, "keep off clears the notice")
        m.read(nil)
        expect(!m.isNoticeDue, "keep off holds while the schedule stays off")
        m.read(.solar)
        m.read(nil)
        expect(m.isNoticeDue, "after a schedule is set again, going off shows the notice again")

        // Turned off in Shifty's settings, which says keep off before off is read
        m.read(.solar)
        m.keepOff()
        m.read(nil)
        expect(!m.isNoticeDue, "turning it off in Shifty's settings shows no notice")

        // Storage
        expect(SavedSchedule(rawValue: custom.rawValue) == custom, "custom times survive saving")
        expect(SavedSchedule(rawValue: "solar") == .solar, "solar survives saving")
        for bad in ["", "off", "custom", "custom 22:00", "custom 25:00 07:00", "custom 22:00 07:61", "custom a:b c:d"] {
            expect(SavedSchedule(rawValue: bad) == nil, "damaged value is ignored: \(bad)")
        }
        let suite = "ScheduleMemoryTests-\(ProcessInfo.processInfo.processIdentifier)"
        let defaults = UserDefaults(suiteName: suite)!
        m = ScheduleMemory()
        m.read(custom)
        m.read(nil)
        m.save(to: defaults)
        m = ScheduleMemory(from: defaults)
        m.read(nil)
        expect(m.isNoticeDue && m.toRestore == custom, "the notice and the schedule survive a restart")
        m.keepOff()
        m.save(to: defaults)
        m = ScheduleMemory(from: defaults)
        m.read(nil)
        expect(!m.isNoticeDue, "keep off survives a restart")

        print(failures == 0 ? "All tests passed" : "\(failures) failed")
        defaults.removePersistentDomain(forName: suite)
        exit(failures == 0 ? 0 : 1)
    }
}
