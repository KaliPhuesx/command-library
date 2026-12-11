import Foundation
import XcodeKit
import CommandLibraryKit

/// Xcode source editor extensions cannot show custom UI or a search box.
/// Workaround: expose the top snippets (favorites first, then most used) as
/// individual Editor ▸ Command Library menu items, which can be bound to keys
/// in Xcode ▸ Settings ▸ Key Bindings. Xcode reads this list when the extension launches.
final class SourceEditorExtension: NSObject, XCSourceEditorExtension {
    static func topSnippets() -> [Item] {
        let store = LibraryStore(url: LibraryStore.appURL())
        try? store.load()
        return Array(store.library.search("", kind: .snippet).prefix(15))
    }

    var commandDefinitions: [[XCSourceEditorCommandDefinitionKey: Any]] {
        Self.topSnippets().enumerated().map { (i, item) in
            [.classNameKey: "CommandLibraryXcodeExtension.InsertCommand",
             .identifierKey: item.id,
             .nameKey: "\(i + 1). \(item.title) (\(item.tool))"]
        }
    }
}

final class InsertCommand: NSObject, XCSourceEditorCommand {
    func perform(with invocation: XCSourceEditorCommandInvocation, completionHandler: @escaping (Error?) -> Void) {
        let store = LibraryStore(url: LibraryStore.appURL())
        do {
            try store.load()
            guard let item = store.library.live.first(where: { $0.id == invocation.commandIdentifier }) else {
                return completionHandler(NSError(domain: "CommandLibrary", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Snippet no longer exists"]))
            }
            let buffer = invocation.buffer
            let sel = (buffer.selections.firstObject as? XCSourceTextRange)
                ?? XCSourceTextRange(start: XCSourceTextPosition(line: 0, column: 0), end: XCSourceTextPosition(line: 0, column: 0))
            let first = sel.start.line, last = min(sel.end.line, buffer.lines.count - 1)
            let head = first < buffer.lines.count ? String((buffer.lines[first] as! String).prefix(sel.start.column)) : ""
            let tail = last >= 0 && last < buffer.lines.count ? String((buffer.lines[last] as! String).dropFirst(sel.end.column)) : ""
            // Keep the indentation of the cursor line on continuation lines.
            let indent = String(head.prefix(while: { $0 == " " || $0 == "\t" }))
            var parts = item.text.components(separatedBy: "\n")
            for i in parts.indices.dropFirst() { parts[i] = indent + parts[i] }
            let endCol = parts.count == 1 ? head.count + parts[0].count : parts.last!.count
            parts[0] = head + parts[0]
            parts[parts.count - 1] += tail
            if first < buffer.lines.count { buffer.lines.removeObjects(in: NSRange(location: first, length: last - first + 1)) }
            for (i, p) in parts.enumerated() { buffer.lines.insert(p, at: first + i) }
            let caret = XCSourceTextPosition(line: first + parts.count - 1, column: endCol)
            buffer.selections.removeAllObjects()
            buffer.selections.add(XCSourceTextRange(start: caret, end: caret))
            try? store.mutate { $0.recordUse(id: item.id) }
            completionHandler(nil)
        } catch { completionHandler(error) }
    }
}
