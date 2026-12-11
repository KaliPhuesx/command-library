# Command Library

Personal command/snippet library: macOS app, iPhone app, VS Code extension, Xcode extension.
One JSON file is the source of truth; iCloud Drive syncs it.

## Layout
- `Sources/CommandLibraryKit` – model, search/ranking, merge, file store (Swift package). `swift test`
- `vscode-extension/` – plain JS, no build step. `npm test`; run via F5 in VS Code, or `vsce package`.
- `Apps/` – SwiftUI macOS + iOS apps (shared views), Xcode Source Editor extension, `project.yml` (XcodeGen).

## Sync
`library.json` lives in the iCloud container `iCloud.com.commandlibrary/Documents/`. Every writer
(Swift or JS) re-reads the file, merges per item (newest `updatedAt` wins, deletes are tombstones),
then writes atomically. Without iCloud the apps use Application Support and the CLI/VS Code use
`~/.commandlibrary/library.json`; set `COMMANDLIBRARY_PATH` or the `commandLibrary.libraryPath`
setting to point everything at one file. Caveats: sandboxed Mac apps see iCloud at
`~/Library/Mobile Documents/iCloud~com~commandlibrary/Documents`, which is where VS Code looks.
Simultaneous edits to *different fields of the same item* resolve to the newest whole item.

## VS Code vs Xcode
| | VS Code | Xcode |
|---|---|---|
| Search UI | Quick pick, live search | None; extensions get no custom UI |
| Insert | Cursor/selection | Replaces selection via text buffer |
| Terminal | Copy, optionally paste into terminal | N/A (copy in the Mac app) |
| Save selection | Yes (command + context menu) | No (buffer is read via invocation only; capture on Mac/iPhone) |
| Access to library | Reads file directly | Sandboxed; needs iCloud entitlement |
| Menu entries | Static | Dynamic top-15 snippets, read at Xcode launch (restart Xcode to refresh) |

## Setup
1. VS Code: open `vscode-extension/` and press F5, or `npx @vscode/vsce package` and install the .vsix. Cmd+Alt+L searches.
2. Apple apps: install Xcode, `brew install xcodegen`, set your team in `Apps/project.yml`, `cd Apps && xcodegen`, open `CommandLibrary.xcodeproj`.
   Enable the extension in System Settings ▸ Privacy & Security ▸ Extensions ▸ Xcode Source Editor.

## Status
Verified: Swift core tests, VS Code logic tests, Swift↔JS file compatibility, SwiftUI typecheck (macOS, macro-plugin errors aside).
Unverified (no Xcode on the build machine): app/extension builds, iOS target, XcodeKit code, iCloud sync on devices.
