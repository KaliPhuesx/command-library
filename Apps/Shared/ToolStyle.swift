import SwiftUI

/// Visual identity for a language/tool: display name, glyph and two-tone gradient.
struct ToolStyle {
    enum Glyph { case symbol(String), text(String) }
    let key: String
    let name: String
    let glyph: Glyph
    let colors: [Color]
    var textColor: Color = .white

    static let known: [ToolStyle] = [
        .init(key: "git", name: "Git", glyph: .symbol("arrow.triangle.branch"), colors: [hex(0xF4511E), hex(0xC62828)]),
        .init(key: "swift", name: "Swift", glyph: .symbol("swift"), colors: [hex(0xFF8A3D), hex(0xF0512E)]),
        .init(key: "docker", name: "Docker", glyph: .symbol("shippingbox.fill"), colors: [hex(0x2496ED), hex(0x0B5FA8)]),
        .init(key: "python", name: "Python", glyph: .text("Py"), colors: [hex(0x3776AB), hex(0xFFD43B)]),
        .init(key: "c", name: "C", glyph: .text("C"), colors: [hex(0x5C6BC0), hex(0x283593)]),
        .init(key: "cpp", name: "C++", glyph: .text("C++"), colors: [hex(0x659AD2), hex(0x00599C)]),
        .init(key: "csharp", name: "C#", glyph: .text("C#"), colors: [hex(0x9B4F96), hex(0x68217A)]),
        .init(key: "arduino", name: "Arduino", glyph: .symbol("cpu.fill"), colors: [hex(0x00979D), hex(0x005C5F)]),
        .init(key: "html", name: "HTML", glyph: .text("</>"), colors: [hex(0xF16529), hex(0xE34C26)]),
        .init(key: "css", name: "CSS", glyph: .text("{ }"), colors: [hex(0x33A9DC), hex(0x1572B6)]),
        .init(key: "javascript", name: "JavaScript", glyph: .text("JS"), colors: [hex(0xFFE873), hex(0xF0DB4F)], textColor: hex(0x323330)),
        .init(key: "php", name: "PHP", glyph: .text("php"), colors: [hex(0x8892BF), hex(0x4F5B93)]),
        .init(key: "sql", name: "SQL", glyph: .symbol("cylinder.split.1x2.fill"), colors: [hex(0x26C6DA), hex(0x00838F)]),
    ]
    private static let byKey = Dictionary(uniqueKeysWithValues: known.map { ($0.key, $0) })

    static func of(_ key: String) -> ToolStyle {
        if let s = byKey[key] { return s }
        // Custom tool: stable color from its name, first two letters as glyph.
        let palette: [Color] = [.indigo, .pink, .mint, .brown, .purple, .teal, .orange]
        let c = palette[abs(key.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % palette.count]
        return .init(key: key, name: key.capitalized, glyph: .text(String(key.prefix(2)).capitalized), colors: [c.opacity(0.85), c])
    }

    /// Known tools first in a fixed order, then custom ones alphabetically.
    static func ordered(_ keys: [String]) -> [String] {
        let order = Dictionary(uniqueKeysWithValues: known.enumerated().map { ($1.key, $0) })
        return keys.sorted { (order[$0] ?? .max, $0) < (order[$1] ?? .max, $1) }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// Rounded gradient tile with the tool's glyph. Scales with `size`.
struct ToolBadge: View {
    let tool: String
    var size: CGFloat = 28
    var body: some View {
        let s = ToolStyle.of(tool)
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(s.gradient)
            .overlay {
                switch s.glyph {
                case .symbol(let n): Image(systemName: n).font(.system(size: size * 0.48, weight: .semibold))
                case .text(let t): Text(t).font(.system(size: size * (t.count > 2 ? 0.34 : 0.44), weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.5).padding(.horizontal, size * 0.08)
                }
            }
            .foregroundStyle(s.textColor)
            .frame(width: size, height: size)
            .shadow(color: s.colors.last!.opacity(0.35), radius: size * 0.08, y: size * 0.04)
    }
}
