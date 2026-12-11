import SwiftUI
import CommandLibraryKit

struct GeneratorView: View {
    @EnvironmentObject var model: LibraryModel
    @AppStorage("generatorEngine") private var engine: GeneratorEngine = .apple
    @AppStorage("generatorTool") private var tool = ""
    @State private var request = ""
    @State private var result: GeneratedCode?
    @State private var running = false
    @State private var error: String?
    @State private var keyDraft = ""
    @State private var hasKey = !(Keychain.claudeKey ?? "").isEmpty
    @State private var saved = false
    @FocusState private var focused: Bool

    /// Commands you already have that match the request: reuse beats regenerate.
    private var existing: [Item] {
        let words = request.components(separatedBy: .whitespaces).filter { $0.count > 2 }.prefix(4).joined(separator: " ")
        guard !words.isEmpty else { return [] }
        return Array(model.library.search(words, tool: tool.isEmpty ? nil : tool).prefix(3))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                requestBox
                ToolPicker(selection: $tool, tools: model.tools, allowNone: true)
                engineSection
                if !existing.isEmpty && result == nil { existingSection }
                if let error { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.callout) }
                if let result { resultSection(result) }
            }
            .padding(20)
        }
        .onAppear { focused = true }
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 520)
        #endif
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "wand.and.sparkles")
                .font(.title2.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(LinearGradient(colors: [.purple, .pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Generate Code").font(.title.weight(.bold))
                Text("Describe it, get just the code. No browser, no chat.").foregroundStyle(.secondary)
            }
        }
    }

    private var requestBox: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextField("e.g. “left join orders to customers, keep customers with no orders”", text: $request, axis: .vertical)
                .lineLimit(2...6)
                .textFieldStyle(.plain)
                .font(.body)
                .padding(12)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .focused($focused)
                .onSubmit(generate)
            Button(action: generate) {
                HStack(spacing: 6) {
                    if running { ProgressView().controlSize(.small) } else { Image(systemName: "sparkles") }
                    Text(running ? "Generating…" : "Generate")
                }
                .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(request.trimmingCharacters(in: .whitespaces).isEmpty || running || !engineReady)
        }
    }

    private var engineReady: Bool { engine == .apple ? Generator.appleStatus == nil : hasKey }

    private var engineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Engine", selection: $engine) {
                ForEach(GeneratorEngine.allCases) { Label($0.label, systemImage: $0.icon).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 360)

            switch engine {
            case .apple:
                if let status = Generator.appleStatus {
                    Text(status).font(.caption).foregroundStyle(.orange)
                } else {
                    Text("On-device and private. Fast and free; best for short snippets and one-liners.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            case .claude:
                if hasKey {
                    HStack {
                        Text("Using \(Generator.claudeModel). Stronger for anything non-trivial; billed to your API account.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Remove key") { Keychain.claudeKey = nil; hasKey = false }.font(.caption).buttonStyle(.borderless)
                    }
                } else {
                    HStack {
                        SecureField("Claude API key (sk-ant-…)", text: $keyDraft).textFieldStyle(.roundedBorder).frame(maxWidth: 320)
                        Button("Save") { Keychain.claudeKey = keyDraft.trimmingCharacters(in: .whitespaces); keyDraft = ""; hasKey = true }
                            .disabled(keyDraft.isEmpty)
                    }
                    Text("Create one at platform.claude.com ▸ API keys. Stored in your Keychain, never synced.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var existingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Already in your library").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(existing) { item in
                Button { model.copy(item) } label: {
                    HStack(spacing: 8) {
                        ToolBadge(tool: item.tool, size: 18)
                        Text(item.title).font(.callout.weight(.medium))
                        Text(item.text.split(separator: "\n").first.map(String.init) ?? "")
                            .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        Image(systemName: "doc.on.doc").foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func resultSection(_ r: GeneratedCode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Result").font(.headline)
                Image(systemName: r.kind == "terminal" ? "terminal" : "curlybraces").foregroundStyle(.secondary)
                Spacer()
                Button { copy(r.text) } label: { Label("Copy", systemImage: "doc.on.doc") }
                Button { save(r) } label: { Label(saved ? "Saved" : "Save to Library", systemImage: saved ? "checkmark" : "tray.and.arrow.down") }
                    .disabled(saved)
                Button(action: generate) { Label("Retry", systemImage: "arrow.clockwise") }.disabled(running)
            }
            .buttonStyle(.bordered)
            Text(r.text)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func generate() {
        let text = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !running else { return }
        running = true; error = nil; saved = false
        Task {
            do { result = try await Generator.generate(text, tool: tool, engine: engine) }
            catch { self.error = error.localizedDescription }
            running = false
        }
    }

    private func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }

    private func save(_ r: GeneratedCode) {
        let title = String(request.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        let item = Item(title: title, text: r.text, kind: ItemKind(rawValue: r.kind) ?? .snippet,
                        tool: tool.isEmpty ? "general" : tool, notes: "Generated with \(engine.label)")
        model.apply { $0.add(item) }
        saved = true
    }
}

/// Horizontal row of language chips. Shared by the editor and the generator.
struct ToolPicker: View {
    @Binding var selection: String
    var tools: [String]
    var allowNone = false

    private var choices: [String] { ToolStyle.ordered(Array(Set(ToolStyle.known.map(\.key) + tools))) }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if allowNone { chip(nil) }
                ForEach(choices, id: \.self) { chip($0) }
            }
            .padding(.vertical, 2)
        }
    }

    private func chip(_ t: String?) -> some View {
        let selected = (t ?? "") == selection.lowercased()
        let color = t.map { ToolStyle.of($0).colors[0] } ?? .accentColor
        return Button { selection = t ?? "" } label: {
            HStack(spacing: 6) {
                if let t { ToolBadge(tool: t, size: 18) } else { Image(systemName: "wand.and.stars").font(.caption) }
                Text(t.map { ToolStyle.of($0).name } ?? "Auto").font(.callout)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(selected ? color.opacity(0.2) : Color.primary.opacity(0.05), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? color : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}
