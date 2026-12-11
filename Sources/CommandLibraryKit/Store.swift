import Foundation

/// File-backed store. Reads/writes one JSON file; merges with disk before saving
/// so edits from another device or the VS Code extension aren't clobbered.
public final class LibraryStore {
    public let url: URL
    public private(set) var library = Library()

    public init(url: URL) { self.url = url }

    /// iCloud Drive container if available, else ~/.commandlibrary/library.json.
    /// Override with COMMANDLIBRARY_PATH.
    public static func defaultURL(containerID: String = "iCloud.com.commandlibrary") -> URL {
        if let p = ProcessInfo.processInfo.environment["COMMANDLIBRARY_PATH"] { return URL(fileURLWithPath: p) }
        if let c = FileManager.default.url(forUbiquityContainerIdentifier: containerID) {
            return c.appendingPathComponent("Documents/library.json")
        }
        return URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".commandlibrary/library.json")
    }

    static var encoder: JSONEncoder {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]; return e
    }
    static var decoder: JSONDecoder {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }

    private func readDisk() throws -> Library {
        guard FileManager.default.fileExists(atPath: url.path) else { return Library() }
        return try Self.decoder.decode(Library.self, from: Data(contentsOf: url))
    }

    public func load() throws { library = try readDisk() }

    /// Load, then add any starter items that are missing (see Library.addMissing). Writes only if something changed.
    public func loadSeeding(_ seeds: [Item]) throws {
        try load()
        var copy = library
        if copy.addMissing(seeds) { try mutate { $0 = copy } }
    }

    /// Apply a mutation, merge with whatever is on disk now, write atomically.
    public func mutate(_ change: (inout Library) -> Void) throws {
        change(&library)
        library = library.merged(with: try readDisk())
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(library).write(to: url, options: .atomic)
    }
}
