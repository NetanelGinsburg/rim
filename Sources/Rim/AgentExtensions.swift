import AppKit
import RimCore

/// How an AI app takes Rim in.
enum AgentDoor {
    /// Claude opens an extension file.
    case claude
    /// ChatGPT opens a plugin's page.
    case chatGPT
    /// Everything else reads a message and connects itself.
    case message
}

/// The AIs people talk to.
struct ChatAI: Identifiable, Hashable {
    let name: String
    /// Its Mac app, if Rim can tell whether it's there.
    var app: String?
    var download: URL?
    let door: AgentDoor
    /// What to do with the message.
    var hint = ""
    /// Words in the name it connects with.
    var words: [String] = []
    var id: String { name }

    static let all = [
        ChatAI(
            name: "ChatGPT", app: "com.openai.codex", download: URL(string: "https://chatgpt.com/download"), door: .chatGPT,
            words: ["chatgpt", "codex", "openai"]),
        ChatAI(
            name: "Claude", app: "com.anthropic.claudefordesktop", download: URL(string: "https://claude.com/download"), door: .claude,
            words: ["claude"]),
        ChatAI(
            name: "Gemini", app: "com.google.GeminiMacOS", download: URL(string: "https://gemini.google/desktop/"), door: .message,
            hint: "Switch Gemini to Task, paste the message and send it. Gemini connects itself.", words: ["gemini"]),
        ChatAI(
            name: "Grok", door: .message, hint: "Paste it into Grok Bot on this Mac and send it. Grok connects itself.", words: ["grok"]),
    ]
    static let other = ChatAI(name: "Another AI", door: .message, hint: "Paste it into your AI's Mac app and send it. It connects itself.")

    var installed: URL? { app.flatMap(InstalledApp.url) }
    var isMissing: Bool { app != nil && installed == nil }

    /// Whether this is the AI that came by under that name.
    func isClient(_ client: String) -> Bool {
        let client = client.lowercased()
        guard !words.isEmpty else { return !Self.all.contains { $0.isClient(client) } }
        return words.contains { client.contains($0) }
    }
}

extension AgentSetup {
    private static var version: String { (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0") + ".0" }
    private static let summary = "Set up the edges of your trackpad for any app, just by asking."
    private static let story = "Rim turns the edges of your Mac's trackpad into sliders and buttons. With this, your AI can read your controls and set them up for the apps you use. Rim has to be open."

    /// Writes Rim's plugin next to the pads, where ChatGPT can keep finding it, and returns the link to its page. Nothing of ChatGPT's
    /// own is changed: the person installs the plugin there.
    static func chatGPTLink() throws -> URL {
        let folder = URL.applicationSupportDirectory.appending(path: "Rim/ChatGPT plugin")
        return try chatGPTLink(in: folder)
    }

    static func chatGPTLink(in folder: URL) throws -> URL {
        let plugin = folder.appending(path: "plugins/rim")
        let list = folder.appending(path: ".agents/plugins/marketplace.json")
        try write(["name": "rim", "interface": ["displayName": "Rim"], "plugins": [[
            "name": "rim", "source": ["source": "local", "path": "./plugins/rim"],
            "policy": ["installation": "AVAILABLE", "authentication": "ON_INSTALL"], "category": "Productivity",
        ] as [String: Any]]], to: list)
        try write([
            "name": "rim", "version": version, "description": summary, "author": ["name": "Rim"], "mcpServers": "./.mcp.json",
            "interface": [
                "displayName": "Rim", "shortDescription": "Your trackpad's edges, set up by asking", "longDescription": story,
                "developerName": "Rim", "category": "Productivity", "logo": "./assets/icon.png", "composerIcon": "./assets/icon.png",
                "defaultPrompt": [firstWish],
            ] as [String: Any],
        ], to: plugin.appending(path: ".codex-plugin/plugin.json"))
        try write(["mcpServers": ["rim": ["command": command, "args": ["--mcp"]] as [String: Any]]], to: plugin.appending(path: ".mcp.json"))
        try FileManager.default.createDirectory(at: plugin.appending(path: "assets"), withIntermediateDirectories: true)
        try icon(512).write(to: plugin.appending(path: "assets/icon.png"), options: .atomic)

        var link = URLComponents()
        link.scheme = "codex"
        link.host = "plugins"
        link.path = "/rim"
        link.queryItems = [URLQueryItem(name: "marketplacePath", value: list.path(percentEncoded: false))]
        guard let url = link.url else { throw CocoaError(.fileWriteUnknown) }
        return url
    }

    /// Claude's desktop app installs this file by itself and then lists Rim, with its icon, under its connectors.
    /// The format is described at github.com/modelcontextprotocol/mcpb.
    static func claudeExtension() throws -> URL {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: "Rim-\(UUID().uuidString)")
        let content = folder.appending(path: "content")
        try write([
            "manifest_version": "0.3", "name": "rim", "display_name": "Rim", "version": version, "description": summary, "long_description": story,
            "author": ["name": "Rim"], "icon": "icon.png",
            "server": [
                "type": "binary", "entry_point": "server/rim",
                "mcp_config": ["command": command, "args": ["--mcp"], "env": [String: String]()] as [String: Any],
            ] as [String: Any],
            "tools": AgentTools.list.map { ["name": $0["name"] ?? "", "description": $0["description"] ?? ""] },
            "compatibility": ["platforms": ["darwin"]],
        ], to: content.appending(path: "manifest.json"))
        // The server itself is Rim. The format wants a file here as well.
        let start = content.appending(path: "server/rim")
        try files.createDirectory(at: content.appending(path: "server"), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexec \"\(command)\" --mcp\n".utf8).write(to: start)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: start.path)
        try icon(512).write(to: content.appending(path: "icon.png"))

        let file = folder.appending(path: "Rim.mcpb")
        let zip = Process()
        zip.executableURL = URL(filePath: "/usr/bin/zip")
        zip.currentDirectoryURL = content
        zip.arguments = ["-q", "-r", "-X", file.path, "."]
        try zip.run()
        zip.waitUntilExit()
        guard zip.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
        return file
    }

    private static func data(_ json: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static func write(_ json: [String: Any], to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data(json).write(to: file, options: .atomic)
    }
}
