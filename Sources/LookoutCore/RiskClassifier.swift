import Foundation

public enum RiskClassifier {
    private static let safeTools: Set<String> = [
        "read", "glob", "grep", "ls", "notebookread", "webfetch", "websearch",
        "todoread", "toolsearch", "listmcpresources", "readmcpresource",
        "askuserquestion", "skill"
    ]

    private static let writeTools: Set<String> = [
        "edit", "write", "multiedit", "notebookedit", "applypatch", "delete",
        "todowrite", "rename"
    ]

    private static let shellTools: Set<String> = [
        "bash", "shell", "powershell", "terminal", "exec", "command",
        "run_terminal_cmd", "local_shell"
    ]

    private static let destructiveShellTokens: [String] = [
        "rm -rf", "rm -fr", "sudo ", "mkfs", "dd if=", "> /dev/", "chmod 777",
        "git push --force", "git push -f", "git reset --hard", "drop table",
        "drop database", ":(){:|:&};:", "kill -9", "launchctl unload"
    ]

    public static func classify(toolName: String, preview: String) -> RiskLevel {
        let tool = normalize(toolName)
        let text = preview.lowercased()

        if shellTools.contains(tool) || tool.contains("bash") || tool.contains("shell") {
            return .shell
        }
        if writeTools.contains(tool) || tool.contains("edit") || tool.contains("write") {
            return .write
        }
        if safeTools.contains(tool) {
            return looksDestructive(text) ? .shell : .safe
        }
        if looksLikeShell(text) {
            return .shell
        }
        if looksLikeWrite(text) {
            return .write
        }
        if tool.hasPrefix("mcp") {
            return looksDestructive(text) ? .shell : .write
        }
        return .safe
    }

    public static func preview(toolName: String, input: [String: Any]) -> String {
        if let command = stringValue(input["command"]) ?? stringValue(input["cmd"]) {
            return truncate(command)
        }
        if let path = stringValue(input["file_path"])
            ?? stringValue(input["path"])
            ?? stringValue(input["filePath"])
            ?? stringValue(input["target_notebook"]) {
            if let contents = stringValue(input["contents"]) ?? stringValue(input["new_string"]) {
                return truncate("\(path) — \(contents)")
            }
            return truncate(path)
        }
        if let pattern = stringValue(input["pattern"]) ?? stringValue(input["query"]) {
            return truncate(pattern)
        }
        if let description = stringValue(input["description"]) {
            return truncate(description)
        }
        if input.isEmpty {
            return toolName
        }
        if let data = try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys]),
           let json = String(data: data, encoding: .utf8) {
            return truncate(json)
        }
        return toolName
    }

    public static func looksDestructive(_ preview: String) -> Bool {
        let text = preview.lowercased()
        return destructiveShellTokens.contains { text.contains($0) }
    }

    private static func looksLikeShell(_ preview: String) -> Bool {
        let text = preview.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return false }
        let prefixes = ["npm ", "pnpm ", "yarn ", "swift ", "git ", "rm ", "mv ", "cp ", "chmod ", "curl ", "python ", "node "]
        return prefixes.contains { text.lowercased().hasPrefix($0) } || text.contains(" && ") || text.contains(" | ")
    }

    private static func looksLikeWrite(_ preview: String) -> Bool {
        preview.contains("/") && (preview.contains(".swift") || preview.contains(".ts") || preview.contains(".json") || preview.contains(".md"))
    }

    private static func normalize(_ toolName: String) -> String {
        toolName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
    }

    private static func stringValue(_ value: Any?) -> String? {
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    private static func truncate(_ text: String, limit: Int = 180) -> String {
        let collapsed = text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if collapsed.count <= limit { return collapsed }
        let idx = collapsed.index(collapsed.startIndex, offsetBy: limit - 1)
        return String(collapsed[..<idx]) + "…"
    }
}
