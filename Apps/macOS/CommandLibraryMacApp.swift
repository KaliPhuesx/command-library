import SwiftUI

@main
struct CommandLibraryMacApp: App {
    @StateObject private var model = LibraryModel()

    var body: some Scene {
        WindowGroup {
            LibraryView().frame(minWidth: 720, minHeight: 480)
        }
        .environmentObject(model)

        // Separate window so you can keep it open next to your editor.
        Window("Generate Code", id: "generator") {
            GeneratorView()
        }
        .environmentObject(model)
        .defaultSize(width: 640, height: 600)
        .keyboardShortcut("g", modifiers: [.command, .shift])
    }
}
