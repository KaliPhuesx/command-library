import Foundation
import Security
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Where generated code comes from.
enum GeneratorEngine: String, CaseIterable, Identifiable, Codable {
    case apple   // Apple Intelligence on-device model (Foundation Models). Free, private, offline; small model.
    case claude  // Claude API. Needs an API key; much stronger for anything non-trivial.
    var id: String { rawValue }
    var label: String { self == .apple ? "Apple Intelligence" : "Claude" }
    var icon: String { self == .apple ? "apple.intelligence" : "sparkles" }
}

struct GeneratedCode {
    var text: String
    var kind: String   // "snippet" or "terminal"
}

enum GeneratorError: LocalizedError {
    case missingKey, unavailable(String), api(String), refused(String)
    var errorDescription: String? {
        switch self {
        case .missingKey: return "Add your Claude API key first."
        case .unavailable(let s): return s
        case .api(let s): return s
        case .refused(let s): return "Claude declined this request\(s.isEmpty ? "." : ": \(s)")"
        }
    }
}

enum Generator {
    static func instructions(tool: String) -> String {
        """
        You write minimal, correct code for a developer's personal command library.
        Language or tool: \(tool.isEmpty ? "infer it from the request" : tool).
        Reply with ONLY the code or the shell command: no explanation, no markdown fences, no comments \
        unless they are essential. Prefer the shortest idiomatic version that works. \
        If the request is for a terminal command, give a single command line.
        """
    }

    static func generate(_ request: String, tool: String, engine: GeneratorEngine) async throws -> GeneratedCode {
        let raw: String
        switch engine {
        case .apple: raw = try await apple(request, tool: tool)
        case .claude: raw = try await claude(request, tool: tool)
        }
        let text = stripFences(raw)
        return GeneratedCode(text: text, kind: looksLikeShell(text, tool: tool) ? "terminal" : "snippet")
    }

    // MARK: Apple Intelligence (on-device)

    static var appleStatus: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26, iOS 26, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return nil
            case .unavailable(let reason): return "Apple Intelligence unavailable (\(reason)). Turn it on in System Settings ▸ Apple Intelligence & Siri."
            }
        }
        return "Apple Intelligence needs macOS 26 / iOS 26 or later."
        #else
        return "Apple Intelligence isn't available on this platform."
        #endif
    }

    private static func apple(_ request: String, tool: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26, iOS 26, *) {
            if let status = appleStatus { throw GeneratorError.unavailable(status) }
            let session = LanguageModelSession(instructions: instructions(tool: tool))
            return try await session.respond(to: request).content
        }
        #endif
        throw GeneratorError.unavailable(appleStatus ?? "Unavailable")
    }

    // MARK: Claude (Messages API over HTTPS; there is no official Swift SDK)

    static let claudeModel = "claude-opus-5-5"

    private static func claude(_ request: String, tool: String) async throws -> String {
        guard let key = Keychain.claudeKey, !key.isEmpty else { throw GeneratorError.missingKey }
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        req.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        let body: [String: Any] = [
            "model": claudeModel,
            "max_tokens": 8000,
            "system": instructions(tool: tool),
            "messages": [["role": "user", "content": request]],
            // Short snippets don't need deep reasoning; low effort keeps it fast and cheap.
            "output_config": ["effort": "low"],
            // If a safety classifier declines, retry on an appropriate model in the same call.
            "fallbacks": "default",
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            let message = (json["error"] as? [String: Any])?["message"] as? String ?? "HTTP \(status)"
            throw GeneratorError.api(status == 401 ? "Invalid Claude API key." : message)
        }
        if json["stop_reason"] as? String == "refusal" {
            let explanation = (json["stop_details"] as? [String: Any])?["explanation"] as? String ?? ""
            throw GeneratorError.refused(explanation)
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw GeneratorError.api("Claude returned no text.") }
        return text
    }

    // MARK: Cleanup

    static func stripFences(_ s: String) -> String {
        var lines = s.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n")
        if lines.first?.hasPrefix("```") == true { lines.removeFirst() }
        if lines.last?.hasPrefix("```") == true { lines.removeLast() }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func looksLikeShell(_ text: String, tool: String) -> Bool {
        if ["git", "docker"].contains(tool) { return true }
        guard !text.contains("\n") else { return false }
        let first = text.split(separator: " ").first.map(String.init) ?? ""
        let shellish = ["git", "docker", "npm", "npx", "pip", "pip3", "python3", "swift", "brew", "cd", "ls", "find", "grep",
                        "curl", "ssh", "kubectl", "dotnet", "gcc", "g++", "cmake", "make", "php", "composer", "arduino-cli",
                        "sudo", "cat", "echo", "mkdir", "rm", "cp", "mv", "tar", "xcodebuild", "node", "yarn", "pnpm"]
        return shellish.contains(first)
    }
}

/// Claude API key stored in the user's Keychain (never in the synced library file).
enum Keychain {
    private static let service = "com.commandlibrary.claude"

    static var claudeKey: String? {
        get {
            let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
            var out: AnyObject?
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else {
                return ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"]
            }
            return String(data: d, encoding: .utf8)
        }
        set {
            let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
            SecItemDelete(base as CFDictionary)
            guard let v = newValue, !v.isEmpty else { return }
            var add = base; add[kSecValueData as String] = Data(v.utf8)
            SecItemAdd(add as CFDictionary, nil)
        }
    }
}
