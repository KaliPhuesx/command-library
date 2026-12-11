import Foundation
import CommandLibraryKit

extension LibraryStore {
    /// iCloud container if signed in, else Application Support (sandbox-safe fallback).
    static func appURL() -> URL {
        if let c = FileManager.default.url(forUbiquityContainerIdentifier: "iCloud.com.commandlibrary") {
            return c.appendingPathComponent("Documents/library.json")
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CommandLibrary/library.json")
    }
}
