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

        // Lost across an update
        var m = ScheduleMemory()
        m.launched(schedule: .solar, macOS: "27.2")
        expect(m.lost == nil, "a schedule that's on is not lost")
        m.launched(schedule: nil, macOS: "27.3")
        expect(m.lost == .solar, "off after an update is lost")
        m.scheduleRead(nil)
        expect(m.lost == .solar, "a notification with the schedule still off keeps the notice")
        m.launched(schedule: nil, macOS: "27.3")
        m.launched(schedule: nil, macOS: "27.3.1")
        expect(m.lost == .solar, "restarts and further updates keep the notice")
        m.scheduleRead(custom)
        expect(m.lost == nil, "setting any schedule clears the notice")
        m.launched(schedule: nil, macOS: "27.4")
        expect(m.lost == custom, "the most recent schedule is the one restored")

        // Keep off
        m.keepOff()
        expect(m.lost == nil, "keep off clears the notice")
        m.launched(schedule: nil, macOS: "27.5")
        expect(m.lost == nil, "keep off holds across later updates")

        // Turned off by the person
        m = ScheduleMemory()
        m.launched(schedule: .solar, macOS: "27.2")
        m.scheduleRead(nil)
        m.launched(schedule: nil, macOS: "27.3")
        expect(m.lost == nil, "turned off while Shifty ran is not lost")
        m = ScheduleMemory()
        m.launched(schedule: .solar, macOS: "27.2")
        m.launched(schedule: nil, macOS: "27.2")
        expect(m.lost == nil, "off without an update is not lost")

        // First run
        m = ScheduleMemory()
        m.launched(schedule: nil, macOS: "27.3")
        expect(m.lost == nil, "first run has nothing to have lost")

        // Storage
        expect(SavedSchedule(rawValue: custom.rawValue) == custom, "custom times survive saving")
        expect(SavedSchedule(rawValue: "solar") == .solar, "solar survives saving")
        for bad in ["", "off", "custom", "custom 22:00", "custom 25:00 07:00", "custom 22:00 07:61", "custom a:b c:d"] {
            expect(SavedSchedule(rawValue: bad) == nil, "damaged value is ignored: \(bad)")
        }
        let suite = "ScheduleMemoryTests-\(ProcessInfo.processInfo.processIdentifier)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        m = ScheduleMemory(last: custom, macOS: "27.3", lost: .solar)
        m.save(to: defaults)
        expect(ScheduleMemory(from: defaults) == m, "memory survives a restart")
        m.keepOff(); m.save(to: defaults)
        expect(ScheduleMemory(from: defaults).lost == nil, "a cleared notice stays cleared after a restart")

        print(failures == 0 ? "All tests passed" : "\(failures) failed")
        defaults.removePersistentDomain(forName: suite)
        exit(failures == 0 ? 0 : 1)
    }
}
