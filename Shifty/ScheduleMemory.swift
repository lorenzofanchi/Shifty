//
//  ScheduleMemory.swift
//  Shifty
//

import Foundation

/// A Night Shift schedule in a form that can be saved. Off is nil.
enum SavedSchedule: RawRepresentable, Equatable {
    case solar
    case custom(startHour: Int, startMinute: Int, endHour: Int, endMinute: Int)

    init?(rawValue: String) {
        if rawValue == "solar" {
            self = .solar
            return
        }
        // "custom 22:00 07:00"
        let n = rawValue.split(whereSeparator: { " :".contains($0) }).dropFirst().compactMap { Int($0) }
        guard rawValue.hasPrefix("custom "), n.count == 4,
              (0..<24).contains(n[0]), (0..<60).contains(n[1]),
              (0..<24).contains(n[2]), (0..<60).contains(n[3]) else { return nil }
        self = .custom(startHour: n[0], startMinute: n[1], endHour: n[2], endMinute: n[3])
    }

    var rawValue: String {
        switch self {
        case .solar:
            return "solar"
        case let .custom(startHour, startMinute, endHour, endMinute):
            return String(format: "custom %02d:%02d %02d:%02d", startHour, startMinute, endHour, endMinute)
        }
    }
}


/// Notices when a macOS update has turned Night Shift's schedule off, as 27.3
/// appears to have done. Only compares across launches on different versions of
/// macOS, so turning the schedule off yourself isn't mistaken for it.
struct ScheduleMemory: Equatable {
    private(set) var last: SavedSchedule?
    private(set) var macOS: String?
    /// The schedule to offer back, while there's something to say.
    private(set) var lost: SavedSchedule?

    init(last: SavedSchedule? = nil, macOS: String? = nil, lost: SavedSchedule? = nil) {
        self.last = last
        self.macOS = macOS
        self.lost = lost
    }

    mutating func launched(schedule: SavedSchedule?, macOS: String) {
        if schedule == nil, let last, let previous = self.macOS, previous != macOS {
            lost = last
        }
        self.macOS = macOS
        scheduleRead(schedule)
    }

    /// Off says nothing about a lost schedule, since macOS reports every Night
    /// Shift change this way. A schedule that's on means it's been dealt with.
    mutating func scheduleRead(_ schedule: SavedSchedule?) {
        last = schedule
        if schedule != nil {
            lost = nil
        }
    }

    mutating func keepOff() {
        lost = nil
    }
}


extension ScheduleMemory {
    private static let lastKey = "lastSchedule"
    private static let macOSKey = "lastMacOSVersion"
    private static let lostKey = "lostSchedule"

    init(from defaults: UserDefaults) {
        self.init(
            last: defaults.string(forKey: Self.lastKey).flatMap(SavedSchedule.init),
            macOS: defaults.string(forKey: Self.macOSKey),
            lost: defaults.string(forKey: Self.lostKey).flatMap(SavedSchedule.init))
    }

    func save(to defaults: UserDefaults) {
        defaults.set(last?.rawValue, forKey: Self.lastKey)
        defaults.set(macOS, forKey: Self.macOSKey)
        defaults.set(lost?.rawValue, forKey: Self.lostKey)
    }
}
