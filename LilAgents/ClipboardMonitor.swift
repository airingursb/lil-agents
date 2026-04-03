import AppKit

class ClipboardMonitor {
    private var timer: Timer?
    private var lastChangeCount: Int
    private var lastNotifiedContent: String?
    var onChange: ((String) -> Void)?

    init() {
        lastChangeCount = NSPasteboard.general.changeCount
    }

    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.check()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func check() {
        let pb = NSPasteboard.general
        let current = pb.changeCount
        guard current != lastChangeCount else { return }
        lastChangeCount = current

        guard let text = pb.string(forType: .string),
              isRelevantContent(text) else { return }

        // Don't re-trigger on the same content
        if text == lastNotifiedContent { return }
        lastNotifiedContent = text

        onChange?(text)
    }

    // MARK: - Content Heuristics

    private func isRelevantContent(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 20, trimmed.count <= 10000 else { return false }
        // Skip single-word copies
        if !trimmed.contains(" ") && !trimmed.contains("\n") { return false }

        return looksLikeCode(trimmed) || looksLikeError(trimmed) || looksLikeURL(trimmed)
    }

    private func looksLikeCode(_ text: String) -> Bool {
        let codePatterns = [
            "func ", "def ", "class ", "import ", "from ", "var ", "let ", "const ",
            "return ", "if (", "if let", "guard ", "switch ", "case ", "struct ",
            "enum ", "protocol ", "interface ", "public ", "private ", "package ",
            "async ", "await ", "try ", "catch ", "throw ",
            "=>", "->", "===", "!==", "&&", "||",
            "println", "print(", "console.log", "System.out",
        ]
        let lower = text.lowercased()
        let patternCount = codePatterns.filter { lower.contains($0.lowercased()) }.count
        if patternCount >= 2 { return true }

        // Check for braces / indentation patterns
        if text.contains("{") && text.contains("}") { return true }
        let lines = text.components(separatedBy: "\n")
        let indentedLines = lines.filter { $0.hasPrefix("    ") || $0.hasPrefix("\t") }
        if indentedLines.count >= 2 { return true }

        return false
    }

    private func looksLikeError(_ text: String) -> Bool {
        let lower = text.lowercased()
        let errorPatterns = [
            "error:", "error[", "exception", "traceback", "stack trace",
            "fatal", "panic:", "failed:", "failure:", "segfault",
            "at line", "syntaxerror", "typeerror", "referenceerror",
            "nameerror", "valueerror", "indexerror", "keyerror",
            "nullpointerexception", "classnotfound",
            "cannot find", "no such file", "permission denied",
            "compilation failed", "build failed", "exit code",
        ]
        let matchCount = errorPatterns.filter { lower.contains($0) }.count
        return matchCount >= 1
    }

    private func looksLikeURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Only match if the whole content is essentially a URL (with optional surrounding text)
        let lines = trimmed.components(separatedBy: "\n")
        guard lines.count <= 3 else { return false }
        return lines.contains { line in
            let l = line.trimmingCharacters(in: .whitespaces)
            return l.hasPrefix("http://") || l.hasPrefix("https://")
        }
    }
}
