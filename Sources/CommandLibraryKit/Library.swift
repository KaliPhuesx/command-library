import Foundation

/// In-memory library with search, ranking and merge. Pure value logic; no I/O.
public struct Library: Codable, Equatable, Sendable {
    public var version = 1
    public var items: [Item] = []
    public init(items: [Item] = []) { self.items = items }

    public var live: [Item] { items.filter { !$0.deleted } }
    public var tools: [String] { Array(Set(live.map(\.tool))).sorted() }

    public mutating func add(_ item: Item) { items.append(item) }

    public mutating func update(_ item: Item) {
        guard let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        var n = item; n.updatedAt = Date(); items[i] = n
    }

    public mutating func delete(id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].deleted = true; items[i].updatedAt = Date()
    }

    public mutating func toggleFavorite(id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].isFavorite.toggle(); items[i].updatedAt = Date()
    }

    public mutating func recordUse(id: String, at date: Date = Date()) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].useCount += 1; items[i].lastUsedAt = date; items[i].updatedAt = date
    }

    /// Adds starter items that aren't present yet. Matches by id or tool+title, and counts
    /// tombstones, so items the user deleted or already created never come back. Returns true if changed.
    @discardableResult
    public mutating func addMissing(_ seeds: [Item]) -> Bool {
        var ids = Set(items.map(\.id)), keys = Set(items.map { "\($0.tool)|\($0.title.lowercased())" })
        var changed = false
        for s in seeds where !ids.contains(s.id) && !keys.contains("\(s.tool)|\(s.title.lowercased())") {
            items.append(s); ids.insert(s.id); keys.insert("\(s.tool)|\(s.title.lowercased())"); changed = true
        }
        return changed
    }

    /// Ranking used for "top 10 per tool": favorites first, then usage, then recency.
    static func rank(_ a: Item, _ b: Item) -> Bool {
        if a.isFavorite != b.isFavorite { return a.isFavorite }
        if a.useCount != b.useCount { return a.useCount > b.useCount }
        return (a.lastUsedAt ?? a.updatedAt) > (b.lastUsedAt ?? b.updatedAt)
    }

    public func top(tool: String, limit: Int = 10) -> [Item] {
        live.filter { $0.tool == tool.lowercased() }.sorted(by: Library.rank).prefix(limit).map { $0 }
    }

    /// Fuzzy-ish search: every whitespace-separated term must match somewhere.
    /// Title matches outrank tool, text, notes. Ties fall back to usage ranking.
    public func search(_ query: String, tool: String? = nil, kind: ItemKind? = nil) -> [Item] {
        let terms = query.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        var pool = live
        if let tool { pool = pool.filter { $0.tool == tool.lowercased() } }
        if let kind { pool = pool.filter { $0.kind == kind } }
        if terms.isEmpty { return pool.sorted(by: Library.rank) }
        let scored: [(Item, Int)] = pool.compactMap { item in
            var total = 0
            for t in terms {
                var s = 0
                if item.title.lowercased().contains(t) { s += 10 }
                if item.tool.contains(t) { s += 6 }
                if item.text.lowercased().contains(t) { s += 3 }
                if item.notes.lowercased().contains(t) { s += 1 }
                if s == 0 { return nil }
                total += s
            }
            return (item, total)
        }
        return scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : Library.rank($0.0, $1.0) }.map(\.0)
    }

    /// Per-item last-writer-wins merge. Tombstones win only if newer.
    public func merged(with other: Library) -> Library {
        var byID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        for o in other.items {
            if let mine = byID[o.id] { if o.updatedAt > mine.updatedAt { byID[o.id] = o } }
            else { byID[o.id] = o }
        }
        return Library(items: byID.values.sorted { $0.title.lowercased() < $1.title.lowercased() })
    }
}
