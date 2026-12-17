import AppKit
import SwiftUI

struct WindowRow: Identifiable {
    let id: Int
    let icon: NSImage
    let application: String
    let label: String
}

struct WindowList: View {
    let rows: [WindowRow]
    let selected: Int

    var body: some View {
        VStack(spacing: 4) {
            ForEach(rows) { row in
                let current = row.id == selected
                HStack(spacing: 11) {
                    Image(nsImage: row.icon).resizable().frame(width: 30, height: 30)
                    Text(verbatim: row.label).font(.system(size: 15, weight: .medium))
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 4)
                    if current {
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                }
                .foregroundStyle(current ? Color.white : Color.primary)
                .padding(.horizontal, 12).frame(height: 46)
                .background(current ? Color(red: 0.08, green: 0.36, blue: 0.73) : Color.primary.opacity(0.055),
                            in: RoundedRectangle(cornerRadius: 11))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.application + ", " + row.label)
                .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.primary.opacity(0.14)))
    }
}

final class SwitchPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        isOpaque = false
        hasShadow = true
        backgroundColor = .clear
        level = .popUpMenu
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    func display(_ rows: [WindowRow], selected: Int, on screen: NSScreen) {
        let area = screen.visibleFrame
        let capacity = max(1, Int((area.height * 0.77 - 20) / 50))
        let range = Cycle.visibleRange(selected: selected, count: rows.count, capacity: capacity)
        let size = CGSize(width: min(area.width - 30, max(386, min(580, area.width * 0.36))),
                          height: CGFloat(range.count * 50 + 16))
        let list = WindowList(rows: Array(rows[range]), selected: selected)
        if let host = contentView as? NSHostingView<WindowList> {
            host.rootView = list
        } else {
            let host = NSHostingView(rootView: list)
            host.sizingOptions = []
            contentView = host
        }
        setFrame(CGRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(),
                        width: size.width.rounded(), height: size.height), display: true)
        orderFrontRegardless()
        if NSWorkspace.shared.isVoiceOverEnabled {
            NSAccessibility.post(element: self, notification: .announcementRequested, userInfo: [
                .announcement: rows[selected].application + ", " + rows[selected].label,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ])
        }
    }

    func dismiss() {
        orderOut(nil)
        contentView = nil
    }
}

final class Switcher {
    private final class Session {
        var navigation = Cycle()
        var windows: [WindowTarget]?
        var rows: [WindowRow] = []
        var show = false
        var released = false
        var display: NSScreen?
        var watched = Set<pid_t>()
    }

    private let catalog = WindowCatalog()
    private let panel = SwitchPanel()
    private var current: Session?

    func handle(_ action: KeySequence.Response) {
        switch action {
        case .advance(let backwards):
            if current?.released == true { cancel() }
            if current == nil { begin() }
            current?.navigation.advance(reverse: backwards)
            update()
        case .quit:
            act { [catalog] in catalog.quit($0) }
        case .close:
            act { [catalog] in catalog.close($0) }
        case .finish:
            current?.released = true
            update()
        case .cancel, .abort: cancel()
        case .swallow, .pass: break
        }
    }

    func observeFrontApp() { catalog.observeFrontApp() }

    func cancel() {
        current = nil
        panel.dismiss()
    }

    func stop() {
        cancel()
        catalog.clear()
    }

    private func begin() {
        let session = Session()
        current = session
        catalog.collect { [weak self, weak session] windows in
            guard let self, let session, current === session else { return }
            session.windows = windows
            if !windows.contains(where: \.isFocused), session.navigation.displacement > 0 {
                session.navigation.advance(reverse: true)
            }
            session.display = Self.screen(for: windows.first(where: \.isFocused)?.bounds)
            update()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self, weak session] in
            guard let self, let session, current === session else { return }
            session.show = true
            update()
        }
    }

    /// Act only on a row the user can see.
    private func act(_ action: (WindowTarget) -> Void) {
        guard let session = current, session.show, !session.released, let windows = session.windows,
              let index = session.navigation.index(count: windows.count) else { return }
        let target = windows[index]
        action(target)
        if session.watched.insert(target.app.processIdentifier).inserted { watch(target.app, in: session) }
    }

    /// The app may ask about unsaved changes, so remove rows only once their windows are gone.
    private func watch(_ app: NSRunningApplication, in session: Session) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self, weak session] in
            guard let self, let session, current === session else { return }
            catalog.openWindows(in: app) { [weak self, weak session] open in
                guard let self, let session, current === session, let windows = session.windows else { return }
                if let open {
                    let kept = windows.map { window in
                        window.app != app || open.contains { CFEqual($0, window.element) }
                    }
                    if kept.contains(false) {
                        session.navigation.retain(kept)
                        session.windows = zip(windows, kept).filter(\.1).map(\.0)
                        session.rows = []
                        update()
                    }
                }
                if session.windows?.contains(where: { $0.app == app }) == true { watch(app, in: session) }
            }
        }
    }

    private func update() {
        guard let session = current, let windows = session.windows else { return }
        guard let index = session.navigation.index(count: windows.count) else { cancel(); return }
        if session.released {
            cancel()
            catalog.focus(windows[index])
        } else if session.show, let display = session.display {
            if session.rows.isEmpty {
                let labels = RowText.labels(windows.map { ($0.name, $0.title) })
                session.rows = windows.enumerated().map { n, window in
                    WindowRow(id: n, icon: window.app.icon ?? NSImage(size: .zero),
                              application: window.name, label: labels[n])
                }
            }
            panel.display(session.rows, selected: index, on: display)
        }
    }

    private static func screen(for bounds: CGRect?) -> NSScreen? {
        guard let bounds, let first = NSScreen.screens.first else { return NSScreen.main }
        let point = CGPoint(x: bounds.midX, y: first.frame.maxY - bounds.midY)
        return NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
    }
}
