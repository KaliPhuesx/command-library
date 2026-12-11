import SwiftUI
import CommandLibraryKit

// MARK: - Root

struct LibraryView: View {
    @EnvironmentObject private var model: LibraryModel
    @State private var editing: Item?
    @State private var showGenerator = false
    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    var body: some View {
        NavigationSplitView {
            Sidebar(model: model)
                .navigationTitle("Commands")
                #if os(macOS)
                .navigationSplitViewColumnWidth(min: 200, ideal: 230)
                #endif
        } detail: {
            NavigationStack {
                DetailView(model: model, editing: $editing)
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                #if os(macOS)
                                openWindow(id: "generator")
                                #else
                                showGenerator = true
                                #endif
                            } label: { Label("Generate", systemImage: "wand.and.sparkles") }
                            .keyboardShortcut("g")
                            .help("Generate code with Apple Intelligence or Claude (⌘G)")
                        }
                    }
            }
        }
        .sheet(isPresented: $showGenerator) {
            NavigationStack {
                GeneratorView()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showGenerator = false } } }
            }
        }
        .sheet(item: $editing) { item in
            EditView(item: item, knownTools: model.tools) { saved in
                model.apply { lib in
                    if lib.items.contains(where: { $0.id == saved.id }) { lib.update(saved) } else { lib.add(saved) }
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let t = model.lastCopied {
                Label("Copied “\(t)”", systemImage: "checkmark.circle.fill")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(radius: 6, y: 2)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .alert("Error", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") {}
        } message: { Text(model.error ?? "") }
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @ObservedObject var model: LibraryModel

    var body: some View {
        List(selection: $model.section) {
            Section {
                row(.all, "All Commands", "square.stack.3d.up.fill", .blue, model.library.live.count)
                row(.favorites, "Favorites", "star.fill", .yellow, model.favoriteCount)
                row(.recent, "Recently Used", "clock.fill", .gray, nil)
            }
            Section("Languages & Tools") {
                ForEach(model.tools, id: \.self) { tool in
                    HStack(spacing: 10) {
                        ToolBadge(tool: tool, size: 22)
                        Text(ToolStyle.of(tool).name)
                        Spacer()
                        CountPill(n: model.count(tool))
                    }
                    .tag(SidebarSection.tool(tool))
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func row(_ s: SidebarSection, _ title: String, _ icon: String, _ color: Color, _ n: Int?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            Text(title)
            Spacer()
            if let n { CountPill(n: n) }
        }
        .tag(s)
    }
}

struct CountPill: View {
    let n: Int
    var body: some View {
        Text("\(n)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            .padding(.horizontal, 7).padding(.vertical, 1)
            .background(.quaternary.opacity(0.6), in: Capsule())
    }
}

// MARK: - Detail

struct DetailView: View {
    @ObservedObject var model: LibraryModel
    @Binding var editing: Item?

    private var currentTool: String? {
        if case .tool(let t) = model.section { return t }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if model.section == .all && model.query.isEmpty {
                    LanguageGrid(model: model)
                    Text("Most Used").font(.title3.weight(.semibold)).padding(.top, 4)
                }
                kindPicker
                let items = model.section == .all && model.query.isEmpty ? Array(model.results.prefix(10)) : model.results
                if items.isEmpty {
                    ContentUnavailableView(model.query.isEmpty ? "Nothing here yet" : "No matches",
                                           systemImage: model.query.isEmpty ? "tray" : "magnifyingglass",
                                           description: Text(model.query.isEmpty ? "Add a command with +." : "Try another search."))
                        .padding(.top, 30)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(items) { item in
                            CommandCard(item: item, showTool: currentTool == nil,
                                        copy: { model.copy(item) },
                                        edit: { editing = item },
                                        favorite: { model.apply { $0.toggleFavorite(id: item.id) } },
                                        delete: { model.apply { $0.delete(id: item.id) } })
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .searchable(text: $model.query, prompt: currentTool.map { "Search \(ToolStyle.of($0).name)" } ?? "Search all commands")
        .onSubmit(of: .search) { if let f = model.results.first { model.copy(f) } } // Return copies the top hit
        .refreshable { model.reload() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { editing = Item(title: "", text: "", kind: .terminal, tool: currentTool ?? "") } label: {
                    Label("New Command", systemImage: "plus")
                }
                .keyboardShortcut("n")
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 14) {
            switch model.section ?? .all {
            case .tool(let t):
                ToolBadge(tool: t, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ToolStyle.of(t).name).font(.largeTitle.weight(.bold))
                    Text("\(model.count(t)) commands · favorites and most used first").foregroundStyle(.secondary)
                }
            case .favorites: headerText("Favorites", "Starred commands across every language")
            case .recent: headerText("Recently Used", "Newest first")
            case .all: headerText("Command Library", "Pick a language, or just start typing")
            }
        }
    }

    private func headerText(_ t: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.largeTitle.weight(.bold))
            Text(sub).foregroundStyle(.secondary)
        }
    }

    private var kindPicker: some View {
        Picker("Kind", selection: $model.kind) {
            Text("All").tag(ItemKind?.none)
            Label("Snippets", systemImage: "curlybraces").tag(ItemKind?.some(.snippet))
            Label("Terminal", systemImage: "terminal").tag(ItemKind?.some(.terminal))
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: 320)
    }
}

// MARK: - Language grid

struct LanguageGrid: View {
    @ObservedObject var model: LibraryModel
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132, maximum: 180), spacing: 12)], spacing: 12) {
            ForEach(model.tools, id: \.self) { tool in
                LanguageTile(tool: tool, count: model.count(tool)) {
                    withAnimation(.snappy) { model.section = .tool(tool) }
                }
            }
        }
    }
}

struct LanguageTile: View {
    let tool: String
    let count: Int
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        let s = ToolStyle.of(tool)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ToolBadge(tool: tool, size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.name).font(.headline).foregroundStyle(.primary)
                    Text("\(count) command\(count == 1 ? "" : "s")").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.background.secondary)
                    .overlay(alignment: .topTrailing) {
                        // soft color wash in the corner, picks up the tool's brand color
                        Circle().fill(s.gradient).frame(width: 90).blur(radius: 30).opacity(hover ? 0.45 : 0.25)
                            .offset(x: 30, y: -30)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(hover ? s.colors[0].opacity(0.6) : Color.primary.opacity(0.08)))
            .scaleEffect(hover ? 1.02 : 1)
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
    }
}

// MARK: - Command card

struct CommandCard: View {
    let item: Item
    var showTool: Bool
    let copy: () -> Void, edit: () -> Void, favorite: () -> Void, delete: () -> Void
    @State private var hover = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if showTool { ToolBadge(tool: item.tool, size: 20) }
                Text(item.title).font(.headline)
                Image(systemName: item.kind == .snippet ? "curlybraces" : "terminal")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if item.useCount > 0 {
                    Text("used \(item.useCount)×").font(.caption).foregroundStyle(.secondary)
                }
                Button(action: favorite) {
                    Image(systemName: item.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(item.isFavorite ? .yellow : .secondary)
                }
                .buttonStyle(.borderless).help("Favorite")
                Button(action: copy) { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.borderless).help("Copy")
            }
            Text(item.text)
                .font(.system(.callout, design: .monospaced))
                .lineLimit(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .textSelection(.enabled)
            if !item.notes.isEmpty {
                Text(item.notes).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(hover ? ToolStyle.of(item.tool).colors[0].opacity(0.5) : Color.primary.opacity(0.06)))
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: copy)
        .onHover { hover = $0 }
        .contextMenu {
            Button("Copy", action: copy)
            Button("Edit…", action: edit)
            Button(item.isFavorite ? "Unfavorite" : "Favorite", action: favorite)
            Divider()
            Button("Delete", role: .destructive, action: delete)
        }
    }
}

// MARK: - Editor

struct EditView: View {
    @State var item: Item
    var knownTools: [String]
    var onSave: (Item) -> Void
    @Environment(\.dismiss) private var dismiss


    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $item.title)
                Section("Language / Tool") {
                    ToolPicker(selection: $item.tool, tools: knownTools)
                    TextField("Or type a custom tool (e.g. kubectl)", text: $item.tool)
                }
                Picker("Kind", selection: $item.kind) {
                    Label("Terminal", systemImage: "terminal").tag(ItemKind.terminal)
                    Label("Snippet", systemImage: "curlybraces").tag(ItemKind.snippet)
                }
                .pickerStyle(.segmented)
                Section("Command") {
                    TextEditor(text: $item.text).font(.system(.body, design: .monospaced)).frame(minHeight: 110)
                }
                Section("Notes") { TextField("Optional", text: $item.notes, axis: .vertical) }
                Toggle("Favorite", isOn: $item.isFavorite)
            }
            .formStyle(.grouped)
            .navigationTitle(item.title.isEmpty ? "New Command" : item.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        item.tool = item.tool.trimmingCharacters(in: .whitespaces).lowercased()
                        onSave(item); dismiss()
                    }
                    .disabled(item.title.isEmpty || item.text.isEmpty || item.tool.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }
}
