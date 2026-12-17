import Foundation

/// A cycle starts on the focused window, before the first Tab advances it.
struct Cycle {
    private(set) var displacement = 0

    mutating func advance(reverse: Bool) { displacement += reverse ? -1 : 1 }

    func index(count: Int) -> Int? {
        guard count > 0 else { return nil }
        return (displacement % count + count) % count
    }

    /// Keep the selection across removed rows. A removed selection moves to the row that takes its place.
    mutating func retain(_ kept: [Bool]) {
        guard let selected = index(count: kept.count) else { return }
        let remaining = kept.filter { $0 }.count
        displacement = max(0, min(kept[..<selected].filter { $0 }.count, remaining - 1))
    }

    static func visibleRange(selected: Int, count: Int, capacity: Int) -> Range<Int> {
        let size = min(count, max(1, capacity))
        let first = min(max(selected - size / 2, 0), count - size)
        return first..<(first + size)
    }
}

/// Keep global shortcut matching independent of AppKit and permission checks.
struct KeySequence {
    enum Key { case tab, escape, quit, close, modifier, other }
    enum Response: Equatable { case pass, swallow, advance(Bool), quit, close, cancel, finish, abort }

    private(set) var cycling = false
    private var swallowTabUp = false
    private var swallowEscapeUp = false
    private var heldActions = Set<Key>()
    var needsKey: Bool { cycling || !heldActions.isEmpty }

    mutating func handle(_ key: Key, down: Bool, command: Bool, shift: Bool,
                         extraModifier: Bool = false) -> Response {
        if key == .modifier {
            guard cycling && !command else { return .pass }
            cycling = false
            return .finish
        }
        if !down {
            if key == .tab && swallowTabUp { swallowTabUp = false; return .swallow }
            if key == .escape && swallowEscapeUp { swallowEscapeUp = false; return .swallow }
            if heldActions.remove(key) != nil { return .swallow }
            return .pass
        }
        if key == .tab && command && !extraModifier {
            cycling = true
            swallowTabUp = true
            return .advance(shift)
        }
        if key == .escape && cycling {
            cycling = false
            swallowEscapeUp = true
            return .cancel
        }
        // Key repeat must not quit or close the next row.
        if heldActions.contains(key) { return .swallow }
        if (key == .quit || key == .close) && cycling && command && !extraModifier {
            heldActions.insert(key)
            return key == .quit ? .quit : .close
        }
        if cycling {
            cycling = false
            return .abort
        }
        return .pass
    }
}

struct RowText {
    static func labels(_ entries: [(app: String, title: String)]) -> [String] {
        let titles = entries.map { item -> String in
            let text = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? item.app : text
        }
        let counts = Dictionary(grouping: titles, by: { $0 })
        var seen = [String: Int]()
        return titles.map { text in
            guard (counts[text]?.count ?? 0) > 1 else { return text }
            seen[text, default: 0] += 1
            return "\(text)  ·  \(seen[text]!)"
        }
    }
}
