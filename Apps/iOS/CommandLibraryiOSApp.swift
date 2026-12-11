import SwiftUI

@main
struct CommandLibraryiOSApp: App {
    @StateObject private var model = LibraryModel()
    var body: some Scene {
        WindowGroup { LibraryView() }
            .environmentObject(model)
    }
}
