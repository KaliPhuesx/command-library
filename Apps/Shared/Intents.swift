import AppIntents
import CommandLibraryKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// "Hey Siri, generate code in Command Library" – also usable from Shortcuts and Spotlight.
/// Uses Apple Intelligence on-device, or Claude if that's the engine picked in the app.
struct GenerateCodeIntent: AppIntent {
    static let title: LocalizedStringResource = "Generate Code"
    static let description = IntentDescription("Generates a minimal snippet or command and copies it to the clipboard.")

    @Parameter(title: "What do you need?", requestValueDialog: "What code do you need?")
    var request: String

    @Parameter(title: "Language or tool", default: "")
    var tool: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let raw = UserDefaults.standard.string(forKey: "generatorEngine") ?? GeneratorEngine.apple.rawValue
        let engine = GeneratorEngine(rawValue: raw) ?? .apple
        let result = try await Generator.generate(request, tool: tool.lowercased(), engine: engine)
        await MainActor.run { Clipboard.copy(result.text) }
        return .result(value: result.text, dialog: "Copied to your clipboard:\n\(result.text)")
    }
}

/// "Hey Siri, find a command in Command Library" – searches your library and copies the best match.
struct FindCommandIntent: AppIntent {
    static let title: LocalizedStringResource = "Find Command"
    static let description = IntentDescription("Searches your command library and copies the best match.")

    @Parameter(title: "Search", requestValueDialog: "Which command?")
    var query: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let store = LibraryStore(url: LibraryStore.appURL())
        try store.load()
        guard let item = store.library.search(query).first else {
            return .result(value: "", dialog: "Nothing in your library matches “\(query)”.")
        }
        try store.mutate { $0.recordUse(id: item.id) }
        await MainActor.run { Clipboard.copy(item.text) }
        return .result(value: item.text, dialog: "Copied \(item.title):\n\(item.text)")
    }
}

struct CommandLibraryShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: GenerateCodeIntent(),
                    phrases: ["Generate code in \(.applicationName)", "Write code with \(.applicationName)"],
                    shortTitle: "Generate Code", systemImageName: "wand.and.sparkles")
        AppShortcut(intent: FindCommandIntent(),
                    phrases: ["Find a command in \(.applicationName)", "Search \(.applicationName)"],
                    shortTitle: "Find Command", systemImageName: "magnifyingglass")
    }
}

enum Clipboard {
    @MainActor static func copy(_ s: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
        #else
        UIPasteboard.general.string = s
        #endif
    }
}
