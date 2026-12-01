import Foundation

/// An entry of the contents the user may switch off (#1015, draft A), in the contents' order.
/// "Start" (Mac and the wide iPad, ⌘1) is none of them: it always stands. The raw value is the stored form.
enum IndexEntry: String, CaseIterable, Sendable {
    case next, due, quick, old, waiting, repeating, parked, tags, projects, open, done

    /// The entry a line of the contents opens; nil for Start, a single tag or project, a task.
    init?(selection: ViewSelection) {
        switch selection {
        case .system(let kind): self.init(rawValue: kind.rawValue)
        case .catalog(.tags): self = .tags
        case .catalog(.projects): self = .projects
        default: return nil
        }
    }

    /// The switch's name: the line's own name in the contents.
    var titleKey: String.LocalizationValue {
        switch self {
        case .tags: "Tags"
        case .projects: "Projects"
        default: ViewKind(rawValue: rawValue)?.titleKey ?? "Completed"
        }
    }
}

/// Which entries of the contents are hidden under "N more" (#1015). Nothing hidden is the standard;
/// kept as the list of hidden raw values, an unknown name (a later version) is ignored.
struct IndexSettings: Equatable, Sendable {
    var hidden: Set<IndexEntry>

    static let standard = IndexSettings(stored: nil)

    init(stored: [String]?) {
        hidden = Set((stored ?? []).compactMap(IndexEntry.init(rawValue:)))
    }

    /// The stored form, in the contents' order.
    var stored: [String] { IndexEntry.allCases.filter(hidden.contains).map(\.rawValue) }

    func isHidden(_ entry: IndexEntry) -> Bool { hidden.contains(entry) }

    func setting(_ entry: IndexEntry, visible: Bool) -> IndexSettings {
        var next = self
        if visible { next.hidden.remove(entry) } else { next.hidden.insert(entry) }
        return next
    }

    /// Splits a group's entries into the shown and the hidden ones, both in the given order; `keep`
    /// (the open view) stays shown and is not counted.
    func split(_ entries: [IndexEntry], keep: IndexEntry?) -> (visible: [IndexEntry], hidden: [IndexEntry]) {
        let isHidden = { (entry: IndexEntry) in entry != keep && self.isHidden(entry) }
        return (entries.filter { !isHidden($0) }, entries.filter(isHidden))
    }
}
