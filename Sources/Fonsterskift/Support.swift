import AppKit
import ServiceManagement

private let swedish = Bundle.main.preferredLocalizations.first?.hasPrefix("sv") == true

func tr(_ english: String, _ swedishText: String) -> String {
    swedish ? swedishText : english
}

func menuMark(_ name: String, fallback: String) -> NSImage? {
    guard let url = Bundle.main.url(forResource: "Mark", withExtension: "svg"),
          let vector = NSImage(contentsOf: url) else {
        return NSImage(systemSymbolName: fallback, accessibilityDescription: name)
    }
    let image = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { rect in
        let box = NSRect(origin: .zero, size: vector.size)
        vector.draw(in: rect, from: box.insetBy(dx: box.width * 0.17, dy: box.height * 0.17),
                    operation: .sourceOver, fraction: 1)
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = name
    return image
}

final class MenuCommand: NSMenuItem {
    private let perform: () -> Void

    init(_ title: String, key: String, perform: @escaping () -> Void) {
        self.perform = perform
        super.init(title: title, action: #selector(trigger), keyEquivalent: key)
        target = self
    }

    required init(coder: NSCoder) { fatalError("Programmatic menu") }
    @objc private func trigger() { perform() }
}

extension NSMenu {
    @discardableResult
    func command(_ title: String, symbol: String? = nil, key: String = "",
                 _ action: @escaping () -> Void) -> NSMenuItem {
        let item = MenuCommand(title, key: key, perform: action)
        if let symbol { item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        addItem(item)
        return item
    }

    func note(_ text: String) {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        addItem(item)
    }

    func addFooter(_ name: String) {
        addItem(.separator())
        let status = SMAppService.mainApp.status
        let login = command(tr("Open at Login", "Öppna vid inloggning")) {
            do {
                switch SMAppService.mainApp.status {
                case .enabled: try SMAppService.mainApp.unregister()
                case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
                default: try SMAppService.mainApp.register()
                }
                if SMAppService.mainApp.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            } catch {
                NSAlert(error: error).runModal()
            }
        }
        login.state = status == .enabled ? .on : status == .requiresApproval ? .mixed : .off
        command(tr("About ", "Om ") + name) {
            NSApp.activate()
            NSApp.orderFrontStandardAboutPanel(nil)
        }
        command(tr("Quit ", "Avsluta ") + name, key: "q") { NSApp.terminate(nil) }
    }
}
