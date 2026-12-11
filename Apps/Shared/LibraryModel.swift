import SwiftUI
import CommandLibraryKit

enum SidebarSection: Hashable {
    case all, favorites, recent
    case tool(String)
}

@MainActor
final class LibraryModel: ObservableObject {
    @Published var library = Library()
    @Published var query = ""
    @Published var section: SidebarSection? = .all
    @Published var kind: ItemKind? = nil
    @Published var error: String?
    @Published var lastCopied: String?
    private let store: LibraryStore

    init(store: LibraryStore = LibraryStore(url: LibraryStore.appURL())) {
        self.store = store
        reload()
    }

    var tools: [String] { ToolStyle.ordered(library.tools) }
    func count(_ tool: String) -> Int { library.live.filter { $0.tool == tool }.count }
    var favoriteCount: Int { library.live.filter(\.isFavorite).count }

    var results: [Item] {
        switch section ?? .all {
        case .all: return library.search(query, kind: kind)
        case .favorites: return library.search(query, kind: kind).filter(\.isFavorite)
        case .recent: return library.search(query, kind: kind).filter { $0.lastUsedAt != nil }
                .sorted { $0.lastUsedAt! > $1.lastUsedAt! }
        case .tool(let t):
            // Empty query: the "top 10" ranking (favorites, then most used). Typing searches everything in that tool.
            return query.isEmpty ? library.search("", tool: t, kind: kind) : library.search(query, tool: t, kind: kind)
        }
    }

    func reload() {
        do {
            try store.loadSeeding(Seed.starter)
            library = store.library
        } catch { self.error = error.localizedDescription }
    }

    func apply(_ change: @escaping (inout Library) -> Void) {
        do { try store.mutate(change); library = store.library } catch { self.error = error.localizedDescription }
    }

    func copy(_ item: Item) {
        #if os(macOS)
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(item.text, forType: .string)
        #else
        UIPasteboard.general.string = item.text
        #endif
        apply { $0.recordUse(id: item.id) }
        withAnimation { lastCopied = item.title }
        Task { try? await Task.sleep(nanoseconds: 1_600_000_000); withAnimation { if lastCopied == item.title { lastCopied = nil } } }
    }
}
