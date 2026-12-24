//
//  ScheduleNotice.swift
//  Shifty
//

import Cocoa
import SwiftLog

/// Offers Night Shift's schedule back when a macOS update has turned it off:
/// a card at the top of the menu, and a dot on the menu bar icon.
/// Main thread only.
final class ScheduleNotice {
    static let shared = ScheduleNotice()

    static var title: String {
        NSLocalizedString("notice.schedule_off", comment: "Night Shift’s schedule is off")
    }

    private var memory = ScheduleMemory(from: .standard) {
        didSet {
            if memory != oldValue { memory.save(to: .standard) }
        }
    }

    var isShowing: Bool { memory.lost != nil }

    func appLaunched() {
        // Not operatingSystemVersionString, which changes with the language.
        let v = ProcessInfo.processInfo.operatingSystemVersion
        memory.launched(schedule: SavedSchedule(NightShiftManager.shared.schedule),
                        macOS: "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)")
        if let lost = memory.lost {
            logw("Night Shift's schedule is off, and was \(lost.rawValue) before macOS was updated")
        }
        NightShiftManager.shared.onNightShiftChange {
            self.memory.scheduleRead(SavedSchedule(NightShiftManager.shared.schedule))
        }
    }

    func turnOn() {
        guard let lost = memory.lost else { return }
        NightShiftManager.shared.schedule = ScheduleType(lost)
        // Read back rather than assumed, so the notice stays if it didn't take.
        memory.scheduleRead(SavedSchedule(NightShiftManager.shared.schedule))
        logw("Set Night Shift's schedule back to \(lost.rawValue)")
    }

    func keepOff() {
        memory.keepOff()
        logw("Kept Night Shift's schedule off")
    }
}


extension SavedSchedule {
    init?(_ schedule: ScheduleType) {
        switch schedule {
        case .off: return nil
        case .solar: self = .solar
        case let .custom(start, end):
            self = .custom(startHour: Int(start.hour), startMinute: Int(start.minute),
                           endHour: Int(end.hour), endMinute: Int(end.minute))
        }
    }
}

extension ScheduleType {
    init(_ saved: SavedSchedule) {
        switch saved {
        case .solar: self = .solar
        case let .custom(startHour, startMinute, endHour, endMinute):
            self = .custom(start: Time(hour: Int32(startHour), minute: Int32(startMinute)),
                           end: Time(hour: Int32(endHour), minute: Int32(endMinute)))
        }
    }
}


/// The card at the top of the menu.
final class ScheduleNoticeView: NSView {
    private let onChoice: () -> Void

    init(onChoice: @escaping () -> Void) {
        self.onChoice = onChoice
        super.init(frame: .zero)

        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        icon.contentTintColor = .systemOrange
        icon.setAccessibilityElement(false)

        let label = NSTextField(labelWithString: ScheduleNotice.title)
        label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        let heading = NSStackView(views: [icon, label])
        heading.spacing = 7

        let turnOn = MenuPillButton(
            title: NSLocalizedString("notice.turn_on", comment: "Turn on"),
            isProminent: true, target: self, action: #selector(turnOnClicked))
        let keepOff = MenuPillButton(
            title: NSLocalizedString("notice.keep_off", comment: "Keep off"),
            isProminent: false, target: self, action: #selector(keepOffClicked))
        let buttons = NSStackView(views: [turnOn, keepOff])

        let content = NSStackView(views: [heading, buttons])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10

        addSubviewAndConstrainToEqualSize(
            content, withInsets: NSEdgeInsets(top: 13, left: 18, bottom: 17, right: 18))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.systemOrange.withAlphaComponent(0.13).setFill()
        let card = NSRect(x: 7, y: 6, width: bounds.width - 14, height: bounds.height - 9)
        NSBezierPath(roundedRect: card, xRadius: 9, yRadius: 9).fill()
    }

    @objc private func turnOnClicked() {
        ScheduleNotice.shared.turnOn()
        close()
    }

    @objc private func keepOffClicked() {
        ScheduleNotice.shared.keepOff()
        close()
    }

    private func close() {
        enclosingMenuItem?.menu?.cancelTracking()
        onChoice()
    }
}


/// Drawn from scratch for the same reason as MenuSwitch: a menu's window is
/// never key, so a standard button never gets its accent colour there.
private final class MenuPillButton: NSButton {
    private let isProminent: Bool

    init(title: String, isProminent: Bool, target: AnyObject, action: Selector) {
        self.isProminent = isProminent
        super.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        font = .systemFont(ofSize: 12, weight: .medium)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var label: NSAttributedString {
        NSAttributedString(string: title, attributes: [
            .font: font!,
            .foregroundColor: isProminent ? NSColor.white : NSColor.labelColor,
        ])
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: ceil(label.size().width) + 22, height: 23)
    }

    override func draw(_ dirtyRect: NSRect) {
        let pill = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        (isProminent ? NSColor.controlAccentColor : NSColor.quaternaryLabelColor).setFill()
        pill.fill()
        if isHighlighted {
            NSColor.black.withAlphaComponent(0.15).setFill()
            pill.fill()
        }
        let size = label.size()
        label.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2))
    }
}


/// The dot on the menu bar icon. A view over the button rather than part of
/// the image, so the icon stays a template and macOS keeps tinting it to suit
/// the menu bar.
final class MenuBarBadge: NSView {
    static let diameter: CGFloat = 6.5
    /// Where the dot sits, from the middle of the 18pt icon.
    static let offset = CGPoint(x: 7.75, y: 6.25)

    init(on button: NSView) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(self)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.diameter),
            heightAnchor.constraint(equalToConstant: Self.diameter),
            centerXAnchor.constraint(equalTo: button.centerXAnchor, constant: Self.offset.x),
            centerYAnchor.constraint(equalTo: button.centerYAnchor, constant: -Self.offset.y),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.systemOrange.setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }

    // Clicks belong to the menu bar button underneath.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// The icon with a gap cut out around where the dot goes.
    static func cutOut(of icon: NSImage) -> NSImage {
        let image = NSImage(size: icon.size, flipped: false) { rect in
            icon.draw(in: rect)
            let gap = diameter + 3
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: rect.midX + offset.x - gap / 2, y: rect.midY + offset.y - gap / 2,
                                        width: gap, height: gap)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
