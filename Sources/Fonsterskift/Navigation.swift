import Foundation

/// A cycle starts on the focused window, before the first Tab advances it.
struct Cycle {
    private(set) var displacement = 0

    mutating func advance(reverse: Bool) { displacement += reverse ? -1 : 1 }

    func index(count: Int) -> Int? {
        guard count > 0 else { return nil }
        return (displacement % count + count) % count
    }

    static func visibleRange(selected: Int, count: Int, capacity: Int) -> Range<Int> {
        let size = min(count, max(1, capacity))
        let first = min(max(selected - size / 2, 0), count - size)
        return first..<(first + size)
    }
}

/// Keep global shortcut matching independent of AppKit and permission checks.
struct KeySequence {
    enum Key { case tab, escape, modifier, other }
    enum Response: Equatable { case pass, swallow, advance(Bool), cancel, finish, abort }

    private(set) var cycling = false
    private var swallowTabUp = false
    private var swallowEscapeUp = false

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
