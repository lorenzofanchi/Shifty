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


/// Knows when to say that Night Shift's schedule is off, and which schedule to
/// offer back. Without one, Night Shift never starts by itself, so off is worth
/// saying whatever caused it, until the person chooses to keep it that way.
struct ScheduleMemory: Equatable {
    init() {}

    private var last: SavedSchedule?
    private var isKeptOff = false
    private var isOff = false

    var isNoticeDue: Bool { isOff && !isKeptOff }
    var toRestore: SavedSchedule { last ?? .solar }

    mutating func read(_ schedule: SavedSchedule?) {
        isOff = schedule == nil
        if let schedule {
            last = schedule
            isKeptOff = false
        }
    }

    mutating func keepOff() {
        isKeptOff = true
    }
}


extension ScheduleMemory {
    private static let lastKey = "lastSchedule"
    private static let keptOffKey = "isScheduleKeptOff"

    init(from defaults: UserDefaults) {
        last = defaults.string(forKey: Self.lastKey).flatMap(SavedSchedule.init)
        isKeptOff = defaults.bool(forKey: Self.keptOffKey)
    }

    func save(to defaults: UserDefaults) {
        defaults.set(last?.rawValue, forKey: Self.lastKey)
        defaults.set(isKeptOff, forKey: Self.keptOffKey)
    }
}
