import AppKit

private func attribute(_ window: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(window, key as CFString, &value) == .success else { return nil }
    return value
}

private func windowFrame(_ window: AXUIElement) -> CGRect? {
    guard let p = attribute(window, kAXPositionAttribute), let s = attribute(window, kAXSizeAttribute),
          CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard AXValueGetValue(p as! AXValue, .cgPoint, &origin),
          AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
    return CGRect(origin: origin, size: size)
}

struct WindowTarget {
    let element: AXUIElement
    let app: NSRunningApplication
    let title: String
    let bounds: CGRect?
    let isFocused: Bool
    var name: String { app.localizedName ?? tr("Window", "Fönster") }
}

/// The window server supplies order and bounds only. Accessibility supplies titles and window identity.
private struct Stacking {
    let pid: pid_t
    let bounds: CGRect

    static func snapshot() -> [Stacking] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        return ((info as? [[String: Any]]) ?? []).compactMap { item in
            guard (item[kCGWindowLayer as String] as? Int) == 0,
                  let pid = item[kCGWindowOwnerPID as String] as? Int32,
                  let data = item[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: data) else { return nil }
            return Stacking(pid: pid, bounds: frame)
        }
    }
}

final class WindowCatalog {
    private let queue = DispatchQueue(label: "Window discovery", qos: .userInteractive, attributes: .concurrent)
    private var recent = [AXUIElement]()
    private var generation = 0
    private var observer: AXObserver?
    private var observedPID: pid_t?

    // Track focus changes between windows of one app, even when their frames are identical.
    // Retain only a bounded set of window references. Read titles on demand.
    func observeFrontApp() {
        let front = NSWorkspace.shared.frontmostApplication
        let pid = front?.activationPolicy == .regular ? front?.processIdentifier : nil
        guard pid != observedPID else { return }
        detachObserver()
        guard let pid else { return }
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.06)
        var handle: AXObserver?
        let result = AXObserverCreate(pid, { _, window, _, pointer in
            guard let pointer else { return }
            let catalog = Unmanaged<WindowCatalog>.fromOpaque(pointer).takeUnretainedValue()
            catalog.remember(window)
        }, &handle)
        guard result == .success, let handle else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverAddNotification(handle, root, kAXFocusedWindowChangedNotification as CFString,
                                        context) == .success else { return }
        observedPID = pid
        observer = handle
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(handle), .commonModes)
        if let focus = attribute(root, kAXFocusedWindowAttribute), CFGetTypeID(focus) == AXUIElementGetTypeID() {
            remember(focus as! AXUIElement)
        }
    }

    private func remember(_ element: AXUIElement) {
        recent.removeAll { CFEqual($0, element) }
        recent.insert(element, at: 0)
        if recent.count > 128 { recent.removeLast() }
    }

    private func detachObserver() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        observedPID = nil
    }

    deinit { detachObserver() }

    func clear() {
        generation += 1
        recent.removeAll()
        detachObserver()
    }

    func collect(completion: @escaping ([WindowTarget]) -> Void) {
        generation += 1
        let request = generation
        let workspace = NSWorkspace.shared
        let active = workspace.frontmostApplication?.processIdentifier
        let apps = workspace.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0.processIdentifier != getpid()
        }
        let group = DispatchGroup()
        var items = [WindowTarget]()
        var delivered = false
        var order = [Stacking]()
        group.enter()
        queue.async {
            let list = Stacking.snapshot()
            DispatchQueue.main.async { order = list; group.leave() }
        }
        for app in apps {
            group.enter()
            queue.async {
                let found = Self.windows(in: app, active: app.processIdentifier == active)
                DispatchQueue.main.async {
                    items.append(contentsOf: found)
                    group.leave()
                }
            }
        }
        func deliver() {
            guard !delivered, self.generation == request else { return }
            delivered = true
            let result = self.sorted(items, order: order)
            if let first = result.first, first.isFocused { self.remember(first.element) }
            completion(result)
        }
        group.notify(queue: .main) { deliver() }
        // An unresponsive app should not hold the entire switcher open.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { deliver() }
    }

    private static func windows(in app: NSRunningApplication, active: Bool) -> [WindowTarget] {
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.09)
        guard let windows = attribute(root, kAXWindowsAttribute) as? [AXUIElement] else { return [] }
        let front = active ? attribute(root, kAXFocusedWindowAttribute) : nil
        return windows.compactMap { window in
            AXUIElementSetMessagingTimeout(window, 0.07)
            guard (attribute(window, kAXRoleAttribute) as? String) == kAXWindowRole else { return nil }
            let role = attribute(window, kAXSubroleAttribute) as? String
            if role == kAXFloatingWindowSubrole || role == kAXSystemFloatingWindowSubrole { return nil }
            let title = attribute(window, kAXTitleAttribute) as? String ?? ""
            let frame = windowFrame(window)
            guard frame != nil || !title.isEmpty else { return nil }
            return WindowTarget(element: window, app: app, title: title, bounds: frame,
                                isFocused: front.map { CFEqual($0, window) } ?? false)
        }
    }

    private func sorted(_ items: [WindowTarget], order: [Stacking]) -> [WindowTarget] {
        var ranks = [(window: WindowTarget, layer: Int, history: Int)]()
        for item in items {
            let layer = order.firstIndex { row in
                guard row.pid == item.app.processIdentifier, let b = item.bounds else { return false }
                return abs(row.bounds.minX - b.minX) < 3 && abs(row.bounds.minY - b.minY) < 3
                    && abs(row.bounds.width - b.width) < 3 && abs(row.bounds.height - b.height) < 3
            }
            let previous = recent.firstIndex { CFEqual($0, item.element) }
            ranks.append((item, layer ?? Int.max, previous ?? Int.max))
        }
        ranks.sort { a, b in
            if a.window.isFocused != b.window.isFocused { return a.window.isFocused }
            if a.history != b.history { return a.history < b.history }
            if a.layer != b.layer { return a.layer < b.layer }
            if a.window.name != b.window.name { return a.window.name < b.window.name }
            return a.window.title < b.window.title
        }
        return ranks.map(\.window)
    }

    func quit(_ target: WindowTarget) {
        // Like the system switcher, leave Finder running.
        guard target.app.bundleIdentifier != "com.apple.finder" else { return }
        target.app.terminate()
    }

    func close(_ target: WindowTarget) {
        queue.async {
            guard let button = attribute(target.element, kAXCloseButtonAttribute),
                  CFGetTypeID(button) == AXUIElementGetTypeID() else { return }
            AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
        }
    }

    /// Reports nil when the app does not answer, so a busy app keeps its rows.
    func openWindows(in app: NSRunningApplication, completion: @escaping ([AXUIElement]?) -> Void) {
        if app.isTerminated { completion([]); return }
        queue.async {
            let root = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(root, 0.09)
            let windows = attribute(root, kAXWindowsAttribute) as? [AXUIElement]
            DispatchQueue.main.async { completion(windows) }
        }
    }

    func focus(_ target: WindowTarget) {
        guard !target.app.isTerminated, AXIsProcessTrusted() else { return }
        let window = target.element
        guard attribute(window, kAXRoleAttribute) != nil else { return }
        if target.app.isHidden { target.app.unhide() }
        if attribute(window, kAXMinimizedAttribute) as? Bool == true {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        func raise() {
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        }
        raise()
        if !target.app.isActive { _ = target.app.activate(options: []) }
        raise()
        remember(window)
        let request = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard self?.generation == request, target.app.isActive,
                  let focused = attribute(AXUIElementCreateApplication(target.app.processIdentifier),
                                          kAXFocusedWindowAttribute), !CFEqual(window, focused) else { return }
            raise()
        }
    }
}
