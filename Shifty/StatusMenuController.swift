//
//  StatusMenuController.swift
//  Shifty
//
//  Created by Nate Thompson on 5/3/17.
//
//

import Cocoa
import MASShortcut
import AXSwift
import SwiftLog

class StatusMenuController: NSObject, NSMenuDelegate {

    @IBOutlet weak var statusMenu: NSMenu!
    @IBOutlet weak var powerMenuItem: NSMenuItem!
    @IBOutlet weak var trueToneMenuItem: NSMenuItem!
    @IBOutlet weak var trueToneSeparator: NSMenuItem!
    @IBOutlet weak var sliderMenuItem: NSMenuItem!
    @IBOutlet weak var descriptionMenuItem: NSMenuItem!
    @IBOutlet weak var disableCurrentAppMenuItem: NSMenuItem!
    @IBOutlet weak var disableRunningAppMenuItem: NSMenuItem!
    @IBOutlet weak var disableDomainMenuItem: NSMenuItem!
    @IBOutlet weak var disableSubdomainMenuItem: NSMenuItem!
    @IBOutlet weak var enableBrowserAutomationMenuItem: NSMenuItem!
    @IBOutlet weak var allowAccessibilityMenuItem: NSMenuItem!
    @IBOutlet weak var disableHourMenuItem: NSMenuItem!
    @IBOutlet weak var disableCustomMenuItem: NSMenuItem!
    @IBOutlet weak var settingsMenuItem: NSMenuItem!
    @IBOutlet weak var quitMenuItem: NSMenuItem!
    @IBOutlet weak var sliderView: SliderView!
    @IBOutlet weak var sunIcon: NSImageView! {
        didSet {
            sunIcon.image?.isTemplate = true
        }
    }
    @IBOutlet weak var moonIcon: NSImageView! {
        didSet {
            moonIcon.image?.isTemplate = true
        }
    }

    var preferencesWindow: NSWindowController!
    var customTimeWindow: CustomTimeWindow!
    
    var nightShiftSwitchView: NSView?
    var trueToneSwitchView: NSView?
    private let scheduleNoticeMenuItem = NSMenuItem()
    
    let calendar = NSCalendar(identifier: .gregorian)!
    

    //MARK: Menu life cycle

    override func awakeFromNib() {
        Log.logger.directory = "~/Library/Logs/Shifty"
        #if DEBUG
            Log.logger.name = "Shifty-debug"
        #else
            Log.logger.name = "Shifty"
        #endif
        //Edit printToConsole parameter in Edit Scheme > Run > Arguments > Environment Variables
        Log.logger.printToConsole = ProcessInfo.processInfo.environment["print_log"] == "true"

        
        
        statusMenu.delegate = self
        customTimeWindow = CustomTimeWindow()
        
        

        descriptionMenuItem.isEnabled = false
        sliderMenuItem.view = sliderView
        
        nightShiftSwitchView = SwitchView(title: "Night Shift", onSwitchToggle: { isSwitchEnabled in
            NightShiftManager.shared.isNightShiftEnabled = isSwitchEnabled
            self.updateMenuItems()
        })
        guard let nightShiftSwitchView = nightShiftSwitchView else { return }
        
        nightShiftSwitchView.frame = CGRect(
            x: 0, y: 0,
            width: statusMenu.size.width,
            height: nightShiftSwitchView.fittingSize.height)
        // The menu gets wider when an app name is long, and the width captured
        // here is from before those titles are set. The slider view does the
        // same thing via its nib.
        nightShiftSwitchView.autoresizingMask = [.width]
        powerMenuItem.view = nightShiftSwitchView
        
        trueToneSwitchView = SwitchView(title: "True Tone", onSwitchToggle: { isSwitchEnabled in
            CBTrueToneClient.shared.isTrueToneEnabled = isSwitchEnabled
            self.updateMenuItems()
        })
        guard let trueToneSwitchView = trueToneSwitchView else { return }
        
        trueToneSwitchView.frame = CGRect(
            x: 0, y: 0,
            width: statusMenu.size.width,
            height: trueToneSwitchView.fittingSize.height)
        trueToneSwitchView.autoresizingMask = [.width]

        let noticeView = ScheduleNoticeView {
            (NSApp.delegate as? AppDelegate)?.updateMenuBarIcon()
        }
        noticeView.frame = CGRect(
            x: 0, y: 0,
            width: max(statusMenu.size.width, noticeView.fittingSize.width),
            height: noticeView.fittingSize.height)
        noticeView.autoresizingMask = [.width]
        scheduleNoticeMenuItem.view = noticeView
        scheduleNoticeMenuItem.isHidden = true
        statusMenu.insertItem(scheduleNoticeMenuItem, at: 0)

        disableHourMenuItem.title = NSLocalizedString("menu.disable_hour", comment: "Disable for an hour")
        disableCustomMenuItem.title = NSLocalizedString("menu.disable_custom", comment: "Disable for custom time...")
        settingsMenuItem.title = NSLocalizedString("menu.preferences", comment: "Settings...")
        quitMenuItem.title = NSLocalizedString("menu.quit", comment: "Quit Shifty")
        

        (NSApp.delegate as? AppDelegate)?.statusItemClicked = {
            NightShiftManager.shared.isNightShiftEnabled.toggle()
        }

        bindShortcuts()
    }
    
    
    

    func menuWillOpen(_: NSMenu) {
        updateMenuItems()
        setDescriptionText()
        
        assignKeyboardShortcutToMenuItem(powerMenuItem, userDefaultsKey: Keys.toggleNightShiftShortcut)
        assignKeyboardShortcutToMenuItem(disableCurrentAppMenuItem, userDefaultsKey: Keys.disableAppShortcut)
        assignKeyboardShortcutToMenuItem(disableDomainMenuItem, userDefaultsKey: Keys.disableDomainShortcut)
        assignKeyboardShortcutToMenuItem(disableSubdomainMenuItem, userDefaultsKey: Keys.disableSubdomainShortcut)
        assignKeyboardShortcutToMenuItem(disableHourMenuItem, userDefaultsKey: Keys.disableHourShortcut)
        assignKeyboardShortcutToMenuItem(disableCustomMenuItem, userDefaultsKey: Keys.disableCustomShortcut)
        assignKeyboardShortcutToMenuItem(trueToneMenuItem, userDefaultsKey: Keys.toggleTrueToneShortcut)

    }
    
    
    
    
    func updateMenuItems() {
        var currentAppName = RuleManager.shared.currentApp?.localizedName ?? ""
        var currentDomain = BrowserManager.shared.currentDomain
        var currentSubdomain = BrowserManager.shared.currentSubdomain
        
        setDescriptionText(keepVisible: true)
        scheduleNoticeMenuItem.isHidden = !ScheduleNotice.shared.isShowing
        
        // In languages that don't use spaces, we need to add spaces around app name if it's in Latin-script letters.
        // These languages should not include spaces around the "%@" in its Localizable.strings file.
        if Bundle.main.preferredLocalizations.first == "zh-Hans" {
            var normalizedName = currentAppName as NSString
            if normalizedName.length > 0 {
                let startingCharacter = normalizedName.character(at: 0)
                let endingCharacter = normalizedName.character(at: normalizedName.length - 1)
                if 0x4E00 > startingCharacter || startingCharacter > 0x9FA5 {
                    normalizedName = " \(normalizedName)" as NSString
                }
                if 0x4E00 > endingCharacter || endingCharacter > 0x9FA5 {
                    normalizedName = "\(normalizedName) " as NSString
                }
                currentAppName = normalizedName as String
            }
            
            currentDomain = " \(currentDomain ?? "") "
            currentSubdomain = " \(currentSubdomain ?? "") "
        }
        
        sliderView.shiftSlider.floatValue = NightShiftManager.shared.colorTemperature * 100
        
        
        // MARK: toggle Night Shift
        if NightShiftManager.shared.isNightShiftEnabled {
            powerMenuItem.title = NSLocalizedString("menu.toggle_off", comment: "Turn off Night Shift")
            sliderView.shiftSlider.isEnabled = true
        } else {
            powerMenuItem.title = NSLocalizedString("menu.toggle_on", comment: "Turn on Night Shift")
            sliderView.shiftSlider.isEnabled = false
        }
        
        if let nightShiftSwitchView = nightShiftSwitchView as? SwitchView {
            nightShiftSwitchView.switchState = NightShiftManager.shared.isNightShiftEnabled
        }
        if CBTrueToneClient.shared.isTrueToneSupported && CBTrueToneClient.shared.isTrueToneAvailable {
            trueToneMenuItem.view = trueToneSwitchView
            if let trueToneSwitchView = trueToneSwitchView as? SwitchView {
                trueToneSwitchView.switchState = CBTrueToneClient.shared.isTrueToneEnabled
            }
        } else {
            trueToneMenuItem.view = nil
        }
        
        
        //MARK: disable for app
        if RuleManager.shared.isDisabledForCurrentApp {
            disableCurrentAppMenuItem.state = .on
            disableCurrentAppMenuItem.title = String(format: NSLocalizedString("menu.disabled_while_using", comment: "Disabled while using %@"), currentAppName)
        } else {
            disableCurrentAppMenuItem.state = .off
            disableCurrentAppMenuItem.title = String(format: NSLocalizedString("menu.disable_while_using", comment: "Disable while using %@"), currentAppName)
        }
        
        if let currentApp = RuleManager.shared.currentApp,
           RuleManager.shared.isDisabledWhenRunningApp(currentApp)
        {
            disableRunningAppMenuItem.state = .on
            disableRunningAppMenuItem.title = String(format: NSLocalizedString(
                "menu.disabled_for_running_app",
                comment: "Disabled when %@ is running"), currentAppName)
        } else {
            disableRunningAppMenuItem.state = .off
            disableRunningAppMenuItem.title = String(format: NSLocalizedString(
                "menu.disable_for_running_app",
                comment: "Disable when %@ is running"), currentAppName)
        }
        
        
        // MARK: disable for domain
        if BrowserManager.shared.hasValidDomain {
            disableDomainMenuItem.isHidden = false
            if RuleManager.shared.isDisabledForDomain {
                disableDomainMenuItem.state = .on
                disableDomainMenuItem.title = String(format: NSLocalizedString("menu.disabled_for", comment: "Disabled for %@"), currentDomain ?? "")
            } else {
                disableDomainMenuItem.state = .off
                disableDomainMenuItem.title = String(format: NSLocalizedString("menu.disable_for", comment: "Disable for %@"), currentDomain ?? "")
            }
        } else {
            disableDomainMenuItem.isHidden = true
        }
        
        
        // MARK: disable for subdomain
        if BrowserManager.shared.hasValidSubdomain {
            disableSubdomainMenuItem.isHidden = false
            if RuleManager.shared.ruleForCurrentSubdomain == .enabled {
                disableSubdomainMenuItem.state = .on
                disableSubdomainMenuItem.title = String(format: NSLocalizedString("menu.enabled_for", comment: "Enabled for %@"), currentSubdomain ?? "")
            } else if RuleManager.shared.ruleForCurrentSubdomain == .disabled {
                disableSubdomainMenuItem.state = .on
                disableSubdomainMenuItem.title = String(format: NSLocalizedString("menu.disabled_for", comment: "Disabled for %@"), currentSubdomain ?? "")
            } else if RuleManager.shared.isDisabledForDomain {
                disableSubdomainMenuItem.state = .off
                disableSubdomainMenuItem.title = String(format: NSLocalizedString("menu.enable_for", comment: "Enable for %@"), currentSubdomain ?? "")
            } else {
                disableSubdomainMenuItem.state = .off
                disableSubdomainMenuItem.title = String(format: NSLocalizedString("menu.disable_for", comment: "Disable for %@"), currentSubdomain ?? "")
            }
        } else {
            disableSubdomainMenuItem.isHidden = true
        }
        
        
        // MARK: allow accessibility
        // Same shape as the automation row below: an indented nudge that shows
        // only while something the feature needs is missing.
        if UserDefaults.standard.bool(forKey: Keys.isWebsiteControlEnabled)
            && !UIElement.isProcessTrusted() {
            allowAccessibilityMenuItem.isHidden = false
            allowAccessibilityMenuItem.title = NSLocalizedString("menu.allow_accessibility",
                                                                 comment: "Allow Website Shifting...")
        } else {
            allowAccessibilityMenuItem.isHidden = true
        }


        // MARK: enable browser automation
        if BrowserManager.shared.currentAppIsSupportedBrowser &&
            BrowserManager.shared.permissionToAutomateCurrentApp == .denied {
            
            enableBrowserAutomationMenuItem.isHidden = false
            enableBrowserAutomationMenuItem.title = String(format: NSLocalizedString("menu.allow_browser_automation",
                                                                                     comment: "Allow Website Shifting with Browser"), currentAppName)
        } else {
            enableBrowserAutomationMenuItem.isHidden = true
        }
        
        
        // MARK: disable timer
        switch NightShiftManager.shared.nightShiftDisableTimerState {
        case .off:
            disableHourMenuItem.state = .off
            disableHourMenuItem.isEnabled = true
            disableHourMenuItem.title = NSLocalizedString("menu.disable_hour", comment: "Disable for an hour")
            
            disableCustomMenuItem.state = .off
            disableCustomMenuItem.isEnabled = true
            disableCustomMenuItem.title = NSLocalizedString("menu.disable_custom", comment: "Disable for custom time...")
        case .hour:
            disableHourMenuItem.state = .on
            disableHourMenuItem.isEnabled = true
            disableHourMenuItem.title = NSLocalizedString("menu.disabled_hour", comment: "Disabled for an hour")
            
            disableCustomMenuItem.state = .off
            disableCustomMenuItem.isEnabled = false
            disableCustomMenuItem.title = NSLocalizedString("menu.disable_custom", comment: "Disable for custom time...")
        case .custom:
            disableHourMenuItem.state = .off
            disableHourMenuItem.isEnabled = false
            disableHourMenuItem.title = NSLocalizedString("menu.disable_hour", comment: "Disable for an hour")
            
            disableCustomMenuItem.state = .on
            disableCustomMenuItem.isEnabled = true
            disableCustomMenuItem.title = NSLocalizedString("menu.disabled_custom", comment: "Disabled for custom time")
        }
        
        
        // MARK: toggle True Tone
        trueToneMenuItem.isHidden = false
        trueToneMenuItem.isEnabled = true
        
        switch CBTrueToneClient.shared.state {
        case .unsupported:
            trueToneMenuItem.isHidden = true
        case .unavailable:
            trueToneMenuItem.isEnabled = false
            trueToneMenuItem.title = NSLocalizedString("menu.true_tone_unavailable", comment: "True Tone is not available")
        case .enabled:
            trueToneMenuItem.title = NSLocalizedString("menu.true_tone_off", comment: "Turn off True Tone")
        case .disabled:
            if NightShiftManager.shared.isDisableRuleActive {
                trueToneMenuItem.isEnabled = false
                if RuleManager.shared.isDisabledForDomain {
                    trueToneMenuItem.title = String(format: NSLocalizedString("menu.true_tone_disabled_for", comment: "True Tone is disabled for %@"), currentDomain ?? "")
                } else if RuleManager.shared.ruleForCurrentSubdomain == .disabled {
                    trueToneMenuItem.title = String(format: NSLocalizedString("menu.true_tone_disabled_for", comment: "True Tone is disabled for %@"), currentSubdomain ?? "")
                } else {
                    trueToneMenuItem.title = String(format: NSLocalizedString("menu.true_tone_disabled_for", comment: "True Tone is disabled for %@"), currentAppName)
                }
            } else {
                trueToneMenuItem.title = NSLocalizedString("menu.true_tone_on", comment: "Turn on True Tone")
            }
        }

        // Without this the menu shows two dividers in a row on a Mac that has
        // no True Tone.
        trueToneSeparator.isHidden = trueToneMenuItem.isHidden
    }
    
    
    
    
    func setDescriptionText(keepVisible: Bool = false) {
        if NightShiftManager.shared.isDisabledWithTimer {
            var disabledUntilDate: Date
            
            switch NightShiftManager.shared.nightShiftDisableTimerState {
            case .hour(endDate: let date), .custom(endDate: let date):
                disabledUntilDate = date
            case .off:
                return
            }
            
            let nowDate = Date()
            let dateComponentsFormatter = DateComponentsFormatter()
            dateComponentsFormatter.allowedUnits = [.second]
            let disabledTimeLeftComponents = calendar.components([.second], from: nowDate, to: disabledUntilDate, options: [])
            var disabledHoursLeft = (Double(disabledTimeLeftComponents.second!) / 3600.0).rounded(.down)
            var disabledMinutesLeft = (Double(disabledTimeLeftComponents.second!) / 60.0).truncatingRemainder(dividingBy: 60.0).rounded(.toNearestOrEven)
            
            if disabledMinutesLeft == 60.0 {
                disabledMinutesLeft = 0.0
                disabledHoursLeft += 1.0
            }
            
            if disabledHoursLeft > 0 {
                descriptionMenuItem.title = String(format: NSLocalizedString("description.disabled_hours_minutes", comment: "Disabled for %02d:%02d"), Int(disabledHoursLeft), Int(disabledMinutesLeft))
            } else {
                descriptionMenuItem.title = localizedPlural("menu.disabled_time", count: Int(disabledMinutesLeft), comment: "The number of minutes left when disabled for a set amount of time.")
            }
            descriptionMenuItem.isHidden = false
            return
        }
        
        switch NightShiftManager.shared.schedule {
        case .off:
            if keepVisible {
                descriptionMenuItem.title = NSLocalizedString("description.enabled", comment: "Enabled")
            } else {
                descriptionMenuItem.isHidden = true
            }
        case .solar:
            if !keepVisible {
                descriptionMenuItem.isHidden = !NightShiftManager.shared.isNightShiftEnabled
            }
            if NightShiftManager.shared.isNightShiftEnabled {
                descriptionMenuItem.title = NSLocalizedString("description.enabled_sunrise", comment: "Enabled until sunrise")
            } else {
                descriptionMenuItem.title = NSLocalizedString("description.disabled", comment: "Disabled")
            }
        case .custom(_, let endTime):
            if !keepVisible {
                descriptionMenuItem.isHidden = !NightShiftManager.shared.isNightShiftEnabled
            }
            if NightShiftManager.shared.isNightShiftEnabled {
                let dateFormatter = DateFormatter()
                
                if Bundle.main.preferredLocalizations.first == "zh-Hans" {
                    dateFormatter.dateFormat = "a hh:mm "
                } else {
                    dateFormatter.dateStyle = .none
                    dateFormatter.timeStyle = .short
                }
                
                let date = dateFormatter.string(from: Date(endTime))
                
                descriptionMenuItem.title = String(format: NSLocalizedString("description.enabled_time", comment: "Enabled until %@"), date)
            } else {
                descriptionMenuItem.title = NSLocalizedString("description.disabled", comment: "Disabled")
            }
        }
    }
    
    
    
    
    
    func localizedPlural(_ key: String, count: Int, comment: String) -> String {
        let format = NSLocalizedString(key, comment: comment)
        return String(format: format, locale: .current, arguments: [count])
    }
    
    
    
    
    
    func assignKeyboardShortcutToMenuItem(_ menuItem: NSMenuItem, userDefaultsKey: String) {
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
            let shortcut = try? NSKeyedUnarchiver.unarchivedObject(ofClass: MASShortcut.self, from: data) {
            let flags = shortcut.modifierFlags
            menuItem.keyEquivalentModifierMask = flags
            menuItem.keyEquivalent = shortcut.keyCodeString.lowercased()
        } else {
            menuItem.keyEquivalentModifierMask = []
            menuItem.keyEquivalent = ""
        }
    }
    
    

    // MARK: User Interaction

    @IBAction func power(_ sender: Any) {
        NightShiftManager.shared.isNightShiftEnabled.toggle()
    }
    
    
    
    @IBAction func disableForCurrentApp(_ sender: Any) {
        guard let currentApp = RuleManager.shared.currentApp else { return }
        
        if RuleManager.shared.isDisabledForCurrentApp {
            RuleManager.shared.removeCurrentAppDisableRule(forApp: currentApp)
        } else {
            RuleManager.shared.addCurrentAppDisableRule(forApp: currentApp)
        }
    }
    
    @IBAction func disableForRunningApp(_ sender: Any) {
        guard let currentApp = RuleManager.shared.currentApp else { return }
        
        if RuleManager.shared.isDisabledForRunningApp {
            RuleManager.shared.removeRunningAppDisableRule(forApp: currentApp)
        } else {
            RuleManager.shared.addRunningAppDisableRule(forApp: currentApp)
        }
    }

    @IBAction func disableForDomain(_ sender: Any) {
        guard let currentDomain = BrowserManager.shared.currentDomain else { return }
        
        if RuleManager.shared.isDisabledForDomain {
            RuleManager.shared.removeDomainDisableRule(forDomain: currentDomain)
        } else {
            RuleManager.shared.addDomainDisableRule(forDomain: currentDomain)
        }
    }
    
    

    @IBAction func disableForSubdomain(_ sender: Any) {
        guard let currentSubdomain = BrowserManager.shared.currentSubdomain else { return }
        
        if RuleManager.shared.ruleForCurrentSubdomain == .none {
            if RuleManager.shared.isDisabledForDomain {
                RuleManager.shared.setSubdomainRule(.enabled, forSubdomain: currentSubdomain)
            } else {
                RuleManager.shared.setSubdomainRule(.disabled, forSubdomain: currentSubdomain)
            }
        } else {
            RuleManager.shared.setSubdomainRule(.none, forSubdomain: currentSubdomain)
        }
    }
    
    
    
    @IBAction func allowAccessibility(_ sender: Any) {
        _ = UIElement.isProcessTrusted(withPrompt: true)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    
    
    
    @IBAction func enableBrowserAutomation(_ sender: Any) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
    }
    
    
    
    @IBAction func disableHour(_ sender: Any) {
        if disableHourMenuItem.state == .off {
            NightShiftManager.shared.setDisableTimer(forTimeInterval: 3600)
        } else {
            NightShiftManager.shared.invalidateDisableTimer()
        }
    }
    
    

    @IBAction func disableCustomTime(_ sender: Any) {
        if disableCustomMenuItem.state == .off {
            NSApp.activate(ignoringOtherApps: true)
            
            customTimeWindow.showWindow(nil)
            customTimeWindow.window?.orderFrontRegardless()
            
            customTimeWindow.disableCustomTime = { seconds in
                NightShiftManager.shared.setDisableTimer(forTimeInterval: TimeInterval(seconds))
            }
        } else {
            NightShiftManager.shared.invalidateDisableTimer()
        }
    }
    
    
    
    @IBAction func toggleTrueTone(_ sender: Any) {
        CBTrueToneClient.shared.isTrueToneEnabled = !CBTrueToneClient.shared.isTrueToneEnabled
    }
    
    

    @IBAction func settingsClicked(_ sender: NSMenuItem) {
        guard let controller = (NSApp.delegate as? AppDelegate)?.settingsWindowController else { return }

        // ponytail: timing workaround, and it needs to stay one. The menu is
        // shown by a synchronous performClick whose nested tracking run loop
        // also services the main queue, so ordering the window from here races
        // the menu closing. A short delay clears it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            // Focus first, and the window once it has arrived. Shown while
            // Shifty is still in the background, the window lays its sidebar
            // out for an inactive window, then shifts it 10pt when focus lands.
            self.whenActive {
                controller.showWindow(sender)
                controller.window?.makeKeyAndOrderFront(sender)
                controller.window?.orderFrontRegardless()
            }
            self.takeFocusFromFrontmostApp()
        }
    }

    /// Runs `action` once Shifty is the active app, or after half a second if
    /// it never becomes it, so the window still opens.
    private func whenActive(_ action: @escaping () -> Void) {
        if NSApp.isActive {
            action()
            return
        }
        var hasRun = false
        var observer: NSObjectProtocol?
        let runOnce = {
            guard !hasRun else { return }
            hasRun = true
            observer.map(NotificationCenter.default.removeObserver)
            action()
        }
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in runOnce() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: runOnce)
    }
    
    

    /// NSApp.activate() does not work for this app. Called at the status item
    /// click, during menu tracking, after the menu closed, before and after the
    /// window was on screen, as .accessory and as .regular, it left the log
    /// reading "frontmost: Code" every time.
    ///
    /// activate(from:) is the cooperative activation API for naming the app
    /// whose focus you are taking, rather than asking for focus in the
    /// abstract, and it reports whether it was granted.
    private func takeFocusFromFrontmostApp() {
        NSApp.activate()

        guard let frontmost = NSWorkspace.shared.frontmostApplication,
              frontmost != NSRunningApplication.current else { return }

        let granted = NSRunningApplication.current.activate(
            from: frontmost, options: [.activateAllWindows])

        if !granted {
            logw("Error: could not take focus from \(frontmost.localizedName ?? "unknown app")")
        }
    }
    
    

    @IBAction func quitClicked(_ sender: NSMenuItem) {
        NightShiftManager.shared.respond(to: .nightShiftDisableTimerEnded)
        NightShiftManager.shared.respond(to: .nightShiftDisableRuleDeactivated)

        NotificationCenter.default.post(name: .terminateApp, object: self)
        
        NSApp.terminate(self)
    }
}


// MARK: shortcuts
extension StatusMenuController {
    func bindShortcuts() {
        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.toggleNightShiftShortcut) {
            if !self.powerMenuItem.isHidden && self.powerMenuItem.isEnabled {
                self.power(self)
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.incrementColorTempShortcut) {
            if NightShiftManager.shared.isNightShiftEnabled {
                if NightShiftManager.shared.colorTemperature == 1.0 {
                    NSSound.beep()
                }
                NightShiftManager.shared.colorTemperature += 0.1
            } else {
                NightShiftManager.shared.respond(to: .userEnabledNightShift)
                NightShiftManager.shared.colorTemperature = 0.1
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.decrementColorTempShortcut) {
            if NightShiftManager.shared.isNightShiftEnabled {
                NightShiftManager.shared.colorTemperature -= 0.1
                if NightShiftManager.shared.colorTemperature == 0.0 {
                    NSSound.beep()
                }
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.disableAppShortcut) {
            if !self.disableCurrentAppMenuItem.isHidden && self.disableCurrentAppMenuItem.isEnabled {
                self.disableForCurrentApp(self)
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.disableDomainShortcut) {
            if !self.disableDomainMenuItem.isHidden && self.disableDomainMenuItem.isEnabled {
                self.disableForDomain(self)
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.disableSubdomainShortcut) {
            if !self.disableSubdomainMenuItem.isHidden && self.disableSubdomainMenuItem.isEnabled {
                self.disableForSubdomain(self)
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.disableHourShortcut) {
            if !self.disableHourMenuItem.isHidden && self.disableHourMenuItem.isEnabled {
                self.disableHour(self)
            } else {
                NSSound.beep()
            }
        }

        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.disableCustomShortcut) {
            if !self.disableCustomMenuItem.isHidden && self.disableCustomMenuItem.isEnabled {
                self.disableCustomTime(self)
            } else {
                NSSound.beep()
            }
        }
        
        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.toggleTrueToneShortcut) {
            if !self.trueToneMenuItem.isHidden && self.trueToneMenuItem.isEnabled {
                self.toggleTrueTone(self)
            } else {
                NSSound.beep()
            }
        }
        
        MASShortcutBinder.shared().bindShortcut(withDefaultsKey: Keys.toggleDarkModeShortcut, toAction: {
            SLSSetAppearanceThemeLegacy(!SLSGetAppearanceThemeLegacy())
        })
    }
}
