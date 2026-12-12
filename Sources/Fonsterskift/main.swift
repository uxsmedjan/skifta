import AppKit
import SwiftUI
import ServiceManagement

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = SwitchSettings()
    private let shortcut = Shortcut()
    private let switcher = Switcher()
    private var window: NSWindow?
    private var status: NSStatusItem?
    private var timer: Timer?
    private let preferences = UserDefaults.standard
    private var enabled: Bool {
        get { preferences.bool(forKey: "switchWindows") }
        set { preferences.set(newValue, forKey: "switchWindows") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        shortcut.onAction = { [weak self] action in
            guard let self, self.shortcut.running else { return }
            self.switcher.handle(action)
        }
        model.enable = { [weak self] value in
            self?.enabled = value
            self?.refresh()
        }
        model.setIcon = { [weak self] value in
            self?.preferences.set(value, forKey: "alwaysShowIcon")
            self?.refresh()
        }
        model.grant = {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
        model.setLogin = { [weak self] value in
            do {
                if value {
                    if SMAppService.mainApp.status != .requiresApproval { try SMAppService.mainApp.register() }
                    if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
                } else { try SMAppService.mainApp.unregister() }
            } catch { NSAlert(error: error).runModal() }
            self?.refresh()
        }
        refresh()
        if !model.listening { showSettings() }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 0.4
        let events = NSWorkspace.shared.notificationCenter
        events.addObserver(self, selector: #selector(refresh), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        events.addObserver(self, selector: #selector(refresh), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        events.addObserver(self, selector: #selector(activated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        events.addObserver(self, selector: #selector(activated), name: NSWorkspace.didWakeNotification, object: nil)
        events.addObserver(self, selector: #selector(activated), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        events.addObserver(self, selector: #selector(reset), name: NSWorkspace.willSleepNotification, object: nil)
        events.addObserver(self, selector: #selector(reset), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
    }

    @objc private func reset() { switcher.stop() }

    @objc private func activated() {
        guard shortcut.running else { return }
        switcher.observeFrontApp()
    }

    @objc private func refresh() {
        let allowed = AXIsProcessTrusted()
        let blocked = !NSRunningApplication.runningApplications(withBundleIdentifier: "se.carl.alttab-local").isEmpty
        if allowed && !blocked && enabled {
            if !shortcut.running {
                switcher.stop()
                if shortcut.start() { switcher.observeFrontApp() }
                else { enabled = false; model.failed = true }
            }
        } else if model.listening || shortcut.running {
            shortcut.stop()
            switcher.stop()
        }
        if model.allowed != allowed { model.allowed = allowed }
        if model.blocked != blocked { model.blocked = blocked }
        if model.listening != shortcut.running { model.listening = shortcut.running }
        if model.listening && model.failed { model.failed = false }
        let icon = preferences.bool(forKey: "alwaysShowIcon")
        if model.showIcon != icon { model.showIcon = icon }
        let login = SMAppService.mainApp.status == .enabled
        if model.login != login { model.login = login }
        if !icon && model.listening {
            if let status { NSStatusBar.system.removeStatusItem(status); self.status = nil }
        } else if status == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = menuMark("Fönsterskift", fallback: "macwindow.on.rectangle")
            let menu = NSMenu()
            menu.delegate = self
            menu.autoenablesItems = false
            item.menu = menu
            status = item
        }
        status?.button?.toolTip = "Fönsterskift · " + model.message
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.note(model.message)
        if model.listening {
            menu.command(tr("Pause", "Pausa"), symbol: "pause") { [weak self] in self?.model.enable(false) }
        }
        menu.command(tr("Settings…", "Inställningar…"), symbol: "gearshape", key: ",") { [weak self] in self?.showSettings() }
        menu.addFooter("Fönsterskift")
    }

    private func showSettings() {
        if window == nil {
            let panel = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            panel.title = "Fönsterskift"
            panel.styleMask = [.titled, .closable]
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        refresh()
        showSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        shortcut.stop()
        switcher.stop()
    }
}

let app = NSApplication.shared
let delegate = Controller()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
