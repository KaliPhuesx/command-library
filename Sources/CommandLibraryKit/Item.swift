import Foundation

public enum ItemKind: String, Codable, CaseIterable, Sendable {
    case snippet   // inserted into an editor
    case terminal  // copied / sent to a shell
}

/// One saved command. JSON field names are shared with the VS Code extension.
public struct Item: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var text: String
    public var kind: ItemKind
    public var tool: String          // "git", "swift", "docker", ...
    public var notes: String
    public var isFavorite: Bool
    public var useCount: Int
    public var lastUsedAt: Date?
    public var updatedAt: Date
    public var deleted: Bool         // tombstone so deletions sync

    public init(id: String = UUID().uuidString, title: String, text: String,
                kind: ItemKind = .terminal, tool: String, notes: String = "",
                isFavorite: Bool = false, useCount: Int = 0, lastUsedAt: Date? = nil,
                updatedAt: Date = Date(), deleted: Bool = false) {
        self.id = id; self.title = title; self.text = text; self.kind = kind
        self.tool = tool.lowercased(); self.notes = notes; self.isFavorite = isFavorite
        self.useCount = useCount; self.lastUsedAt = lastUsedAt
        self.updatedAt = updatedAt; self.deleted = deleted
    }
}
