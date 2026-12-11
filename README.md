# Command Library

A personal library of the commands and code snippets you reach for every day: Git, Docker, build
commands, SQL joins, boilerplate. Save them once, then find, insert or copy them in seconds from a
Mac app, an iPhone app, VS Code, Xcode or Siri.

It's built for fast capture and retrieval of *your* top commands per language. It isn't a public
snippet marketplace and has no accounts or social features.

| Surface | What it does |
|---|---|
| **macOS app** | Browse by language, search, copy, edit, favorite; generate code with Apple Intelligence or Claude |
| **iPhone app** | Same library and generator, built for quick browsing, copying and capture |
| **VS Code extension** | Search and insert snippets, copy terminal commands, save the current selection |
| **Xcode extension** | Insert your top snippets from the Editor menu (bindable to keys) |
| **Siri / Shortcuts** | "Generate code in Command Library", "Find a command in Command Library" |

---

## Features

### Library
- **Each item** has a title, the command or code, a kind (**snippet** to insert into an editor, or **terminal**
  command to copy), a language/tool, optional notes, a favorite flag and usage tracking (use count, last used).
- **Top 10 per language:** each language page ranks favorites first, then most used, then most recent.
- **Search** needs every word you type to match somewhere. Title matches rank above tool, code and notes.
  Press **Return** in the search box to copy the top hit.
- **Starter commands:** about 110 ready-made entries across Git, Swift, Docker, Python, C, C++, C#, Arduino,
  HTML, CSS, JavaScript, PHP and SQL (including inner, left, right, full outer and self joins, top-N per group,
  CTEs and upsert). Starters are only added if missing, and ones you delete never come back.
- **Custom tools:** type any name (e.g. `kubectl`) and it gets its own color and badge.

### macOS and iPhone apps (SwiftUI)
- **Sidebar:** All Commands, Favorites, Recently Used, then every language with a colored badge and a count.
- **Home screen:** a grid of language tiles plus your most-used commands.
- **Command cards:** monospaced code, star and copy buttons, double-click to copy, right-click to edit or delete.
  A "Copied" message confirms each copy.
- **Filter:** Snippets / Terminal toggle on every list.
- **Editor:** pick a language from colored chips or type a custom one.

### Code generator (⌘G)
Describe what you need and get just the code, without opening a browser or a chat.

- **Reuse first:** while you type, it shows matching commands already in your library.
- **Two engines:**
  - **Apple Intelligence:** on-device, private, offline and free. Good for short snippets; check its output.
  - **Claude** (`claude-opus-5-5`): stronger for anything non-trivial. Needs an API key and is billed to your
    Anthropic account at roughly a cent per snippet. It runs at low effort for speed, and if Claude declines a
    request the API automatically retries it on another model.
- **Result:** Copy, **Save to Library** (fills in the language and kind for you) or Retry.
- **On Mac** it's its own window (⌘⇧G) you can keep next to your editor. On iPhone it's a sheet.
- **API key:** stored in your Keychain and never synced. `ANTHROPIC_API_KEY` is used as a fallback.

### Siri and Shortcuts
- **"Generate code in Command Library"** asks what you need, generates it with the engine selected in the app
  and copies it to the clipboard.
- **"Find a command in Command Library"** searches your library, copies the best match and counts it as a use.
- **Shortcuts and Spotlight** also offer both actions.

### VS Code / Cursor extension
Works in VS Code and in Cursor (a VS Code fork, 1.147 base). Install the `.vsix` with
`cursor --install-extension command-library-0.1.0.vsix` or Extensions ▸ … ▸ Install from VSIX.

| Command | Default key | What it does |
|---|---|---|
| Command Library: Search | ⌘⌥L | Live search with the current file's language first. Snippets insert at the cursor; terminal commands are copied |
| Command Library: Search Terminal Commands | | The same, limited to terminal commands |
| Command Library: Save Selection | right-click menu | Saves the selected code with a title, language and kind |

- **Settings:**
  - `commandLibrary.libraryPath` overrides the library file location.
  - `commandLibrary.sendToTerminal` also pastes terminal commands into the active terminal. It never presses Enter.

### Xcode Source Editor extension
Xcode extensions can't show their own windows or search boxes, so your top 15 snippets (favorites first) appear
as **Editor ▸ Command Library ▸ 1…15**. The snippet replaces the current selection and keeps the line's
indentation. Bind keys to the entries in Xcode ▸ Settings ▸ Key Bindings. The list updates when Xcode restarts.

#### VS Code vs Xcode
| | VS Code | Xcode |
|---|---|---|
| Search UI | Live quick pick | None (Apple allows no custom UI) |
| Insert at cursor | Yes | Yes (replaces the selection) |
| Terminal commands | Copy, optionally paste into terminal | Not supported (copy from the Mac app) |
| Save selection | Yes | Not supported (capture in the Mac or iPhone app) |
| Menu entries | Fixed | Top 15 snippets, refreshed when Xcode restarts |

---

## Sync and storage

Everything is one JSON file, `library.json`, kept in the iCloud Drive container
`iCloud.com.commandlibrary`. Every app and the VS Code extension merge with the file before writing:

- **Conflicts:** per item, the newest `updatedAt` wins.
- **Deletes:** kept as markers so they sync instead of reappearing.
- **Writes:** atomic, so a crash never leaves a half-written file.

| Who | Where it reads/writes |
|---|---|
| Mac / iPhone apps | the iCloud container, or Application Support if iCloud isn't available |
| VS Code | `~/Library/Mobile Documents/iCloud~com~commandlibrary/Documents/library.json`, or `~/.commandlibrary/library.json` |
| Override | `COMMANDLIBRARY_PATH` environment variable, or the `commandLibrary.libraryPath` setting |

If two devices change the same item at the same time, the newer version of the whole item wins.

---

## Project layout

```
Package.swift                     Swift package: CommandLibraryKit
Sources/CommandLibraryKit/        Item model, Library (search, ranking, merge), file store, starter commands
Tests/CommandLibraryKitTests/     Swift Testing suite
Apps/project.yml                  XcodeGen spec for every Apple target
Apps/Shared/                      SwiftUI views, language styles, generator, Siri intents (Mac + iPhone)
Apps/macOS/  Apps/iOS/            App entry points
Apps/XcodeExtension/              Xcode Source Editor extension
vscode-extension/                 Plain JavaScript, no build step
```

## Build and run

Requirements: Xcode 26 or later, XcodeGen (`brew install xcodegen`) and Node 18 or later.
The apps run on macOS 14+ and iOS 17+. The Apple Intelligence engine needs macOS or iOS 26+ with
Apple Intelligence turned on.

```bash
# Shared library tests
swift test

# Apple apps
cd Apps
xcodegen                          # creates CommandLibrary.xcodeproj
open CommandLibrary.xcodeproj     # run the CommandLibraryMac or CommandLibraryiOS scheme

# VS Code extension
cd vscode-extension
npm test                          # logic tests
# then open the folder in VS Code and press F5, or: npx @vscode/vsce package
```

- **iCloud sync and installing on iPhone:** set `DEVELOPMENT_TEAM` in `Apps/project.yml` and run `xcodegen`
  again. The iCloud container needs a paid Apple Developer account.
- **Xcode extension:** enable it in System Settings ▸ Privacy & Security ▸ Extensions ▸ Xcode Source Editor.
- **Claude engine:** paste an API key into the generator window. You create one at platform.claude.com ▸ API keys.

## Status

- **Tested:**
  - Swift library tests (search, ranking, merge, seeding, Swift/JavaScript file compatibility).
  - VS Code logic tests.
  - macOS and iOS builds with Xcode 27.
  - The Apple Intelligence engine on macOS 27, and the Siri actions.
- **Not yet tested:**
  - Signed builds and iCloud sync between devices.
  - The Xcode extension inside Xcode.
  - The VS Code extension inside VS Code.
  - The Claude engine with a real key.
