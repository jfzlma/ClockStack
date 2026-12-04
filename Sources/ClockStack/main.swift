import AppKit
import SwiftUI
import ClockStackCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = Store()
    private let statusItem: NSStatusItem = {
        // New items start leftmost, which is behind the notch on a full menu bar. Start at the
        // right instead; macOS remembers the place if the user Command-drags the item.
        let key = "NSStatusItem Preferred Position ClockStack"
        if UserDefaults.standard.object(forKey: key) == nil || !UserDefaults.standard.bool(forKey: "placed") {
            UserDefaults.standard.set(0, forKey: key)
            UserDefaults.standard.set(true, forKey: "placed")
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "ClockStack"
        return item
    }()
    private let menu = NSMenu()
    private var timer: Timer?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.delegate = self
        statusItem.menu = menu
        NSApp.mainMenu = makeMainMenu()
        store.onChange = { [weak self] in self?.tick() }

        // The timer is wrong after sleep, a clock change or a zone change, so restart it then.
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(tick), name: NSWorkspace.didWakeNotification, object: nil)
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(clockChanged), name: name, object: nil)
        }
        tick()
        if store.isFirstLaunch { openSettings() }
    }

    /// Opening the app again is the way in if the menu bar has no room for the clocks.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    @objc private func clockChanged() {
        DispatchQueue.main.async {
            NSTimeZone.resetSystemTimeZone()
            self.tick()
        }
    }

    // MARK: Menu bar

    @objc private func tick() {
        refreshTitle()
        checkVisibility()
        timer?.invalidate()
        let delay = ClockFormat.delayToNextTick(after: Date(), showSeconds: store.prefs.showSeconds)
        // A hair late, so the displayed minute has definitely rolled over.
        let next = Timer(timeInterval: delay + 0.01, repeats: false) { [weak self] _ in self?.tick() }
        next.tolerance = store.prefs.showSeconds ? 0.02 : 0.2
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    private func refreshTitle() {
        guard let button = statusItem.button else { return }
        let now = Date()
        let shown = store.prefs.clocks.filter(\.showInBar)
        guard !shown.isEmpty else {
            button.attributedTitle = NSAttributedString()
            button.image = NSImage(systemSymbolName: "clock", accessibilityDescription: "ClockStack")
            button.setAccessibilityLabel("ClockStack")
            return
        }
        let items = shown.map {
            (label: store.prefs.showLabels ? $0.label : "",
             time: ClockFormat.barTime(now, clock: $0, prefs: store.prefs))
        }
        button.setAccessibilityLabel(items.map { "\($0.label) \($0.time)" }.joined(separator: ", "))
        if store.prefs.stacked, store.prefs.showLabels {
            button.attributedTitle = NSAttributedString()
            button.image = stackedImage(items)
            return
        }
        button.image = nil

        let size = NSFont.menuBarFont(ofSize: 0).pointSize - 1
        let labelFont = NSFont.systemFont(ofSize: size, weight: .regular)
        let timeFont = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .semibold)
        let title = NSMutableAttributedString()
        for (i, item) in items.enumerated() {
            if i > 0 { title.append(NSAttributedString(string: "   ", attributes: [.font: labelFont])) }
            if !item.label.isEmpty {
                title.append(NSAttributedString(string: item.label + " ", attributes: [.font: labelFont]))
            }
            title.append(NSAttributedString(string: item.time,
                                            attributes: [.font: timeFont]))
        }
        if button.attributedTitle != title { button.attributedTitle = title }
    }

    /// A template image, so macOS tints it to suit the menu bar.
    private func stackedImage(_ items: [(label: String, time: String)]) -> NSImage {
        let columns = items.map { item in
            (NSAttributedString(string: item.label, attributes: [.font: NSFont.systemFont(ofSize: 8.5, weight: .medium)]),
             NSAttributedString(string: item.time, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)]))
        }
        let widths = columns.map { ceil(max($0.0.size().width, $0.1.size().width)) }
        let gap: CGFloat = 8, height: CGFloat = 22
        let total = widths.reduce(0, +) + gap * CGFloat(columns.count - 1)
        let image = NSImage(size: NSSize(width: total, height: height), flipped: false) { _ in
            var x: CGFloat = 0
            for (column, width) in zip(columns, widths) {
                column.0.draw(at: NSPoint(x: x + (width - column.0.size().width) / 2, y: 11.5))
                column.1.draw(at: NSPoint(x: x + (width - column.1.size().width) / 2, y: 0))
                x += width + gap
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The window server needs a moment to lay the item out before its position is meaningful.
    private func checkVisibility() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, let window = self.statusItem.button?.window else { return }
            var hidden = !window.occlusionState.contains(.visible)
            if let screen = window.screen ?? NSScreen.main, let right = screen.auxiliaryTopRightArea {
                // Notched displays only show status items to the right of the notch.
                hidden = hidden || window.frame.minX < right.minX
            }
            // Full-screen apps and sleep also hide the menu bar; only judge while Settings is open.
            if self.settingsWindow?.isVisible == true, self.store.hiddenByMacOS != hidden {
                self.store.hiddenByMacOS = hidden
            }
        }
    }

    // MARK: Drop-down

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let now = Date()
        for clock in store.prefs.clocks {
            let item = NSMenuItem(title: "", action: #selector(openSettings), keyEquivalent: "")
            item.target = self
            let name = clock.label.isEmpty ? clock.zoneID : clock.label
            let text = NSMutableAttributedString(
                string: "\(ClockFormat.time(now, zone: clock.timeZone, prefs: store.prefs))  \(name)\n",
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)])
            text.append(NSAttributedString(
                string: "\(ClockFormat.day(now, zone: clock.timeZone)), \(ClockFormat.offset(now, zone: clock.timeZone))",
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]))
            item.attributedTitle = text
            menu.addItem(item)
        }
        if !store.prefs.clocks.isEmpty { menu.addItem(.separator()) }
        let settings = menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(withTitle: "Quit ClockStack", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    // MARK: Settings

    @objc private func openSettings() {
        store.refreshLoginStatus()
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 460),
                                  styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = "ClockStack Settings"
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: SettingsView(store: store))
            window.setContentSize(NSSize(width: 540, height: 460))
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        checkVisibility()
    }

    /// Never visible for a menu bar app, but it makes the usual shortcuts work in Settings.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        func submenu(_ title: String, _ items: [(String, Selector, String)]) {
            let sub = NSMenu(title: title)
            items.forEach { sub.addItem(withTitle: $0.0, action: $0.1, keyEquivalent: $0.2) }
            let holder = NSMenuItem()
            holder.submenu = sub
            main.addItem(holder)
        }
        submenu("ClockStack", [("Close", #selector(NSWindow.performClose(_:)), "w"),
                            ("Quit ClockStack", #selector(NSApplication.terminate(_:)), "q")])
        submenu("Edit", [("Undo", Selector(("undo:")), "z"), ("Cut", #selector(NSText.cut(_:)), "x"),
                         ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"),
                         ("Select All", #selector(NSText.selectAll(_:)), "a")])
        return main
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
