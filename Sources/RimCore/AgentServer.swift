import Foundation

/// Answers an AI agent over MCP (Model Context Protocol), one line of JSON at a time.
/// Speaks the 2026-07-28 version, where every message says its own version, and the older ones that start with a handshake.
public struct AgentServer {
    public struct Answer: Codable, Equatable, Sendable {
        public var text: String
        public var isError: Bool

        public init(_ text: String, isError: Bool = false) {
            self.text = text
            self.isError = isError
        }
    }

    static let modern = "2026-07-28"
    static let older = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    private static let prefix = "io.modelcontextprotocol/"

    /// What the agent calls itself, such as "claude-code".
    public private(set) var client: String?
    private let version: String

    private let icon: Data?

    /// - Parameter icon: a small PNG, for AI apps that show one next to the name.
    public init(version: String, icon: Data? = nil) {
        self.version = version
        self.icon = icon
    }

    /// - Parameter call: runs a tool with its arguments as JSON.
    /// - Returns: the line to send back, or nothing if the message needs no answer.
    public mutating func reply(to line: Data, call: (_ tool: String, _ arguments: Data) -> Answer) -> Data? {
        guard let parsed = try? JSONSerialization.jsonObject(with: line) else { return error(-32700, "That isn't JSON.", id: NSNull()) }
        guard let message = parsed as? [String: Any], let method = message["method"] as? String else {
            return error(-32600, "That isn't a request.", id: (parsed as? [String: Any])?["id"] ?? NSNull())
        }
        // Without an id it's a notification, which never gets an answer.
        guard let id = message["id"] else { return nil }
        let params = message["params"] as? [String: Any] ?? [:]
        let meta = params["_meta"] as? [String: Any] ?? [:]
        let asked = meta[Self.prefix + "protocolVersion"] as? String
        if let asked, asked != Self.modern {
            return error(-32022, "Unsupported protocol version", id: id, data: ["supported": [Self.modern] + Self.older, "requested": asked])
        }
        let info = (meta[Self.prefix + "clientInfo"] ?? params["clientInfo"]) as? [String: Any]
        if let name = (info?["title"] ?? info?["name"]) as? String { client = String(name.prefix(60)) }

        var result: [String: Any]
        switch method {
        case "initialize":
            let wanted = params["protocolVersion"] as? String ?? ""
            result = [
                "protocolVersion": Self.older.contains(wanted) ? wanted : Self.older[0],
                "capabilities": ["tools": [String: Any]()], "serverInfo": serverInfo, "instructions": AgentTools.instructions,
            ]
        case "server/discover":
            result = [
                "resultType": "complete", "supportedVersions": [Self.modern], "capabilities": ["tools": [String: Any]()],
                "_meta": [Self.prefix + "serverInfo": serverInfo], "instructions": AgentTools.instructions,
                "ttlMs": 300_000, "cacheScope": "public",
            ]
        case "ping":
            result = [:]
        case "tools/list":
            result = ["tools": AgentTools.list]
            if asked != nil { result.merge(["ttlMs": 300_000, "cacheScope": "public"]) { $1 } }
        case "tools/call":
            guard let name = params["name"] as? String, AgentTools.names.contains(name) else {
                return error(-32602, "Unknown tool: \(params["name"] as? String ?? "none")", id: id)
            }
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            let answer = call(name, (try? JSONSerialization.data(withJSONObject: arguments)) ?? Data("{}".utf8))
            result = ["content": [["type": "text", "text": answer.text]], "isError": answer.isError]
        default:
            return error(-32601, "Unknown method: \(method)", id: id)
        }
        if asked != nil { result["resultType"] = "complete" }
        return send(["jsonrpc": "2.0", "id": id, "result": result])
    }

    private var serverInfo: [String: Any] {
        var info: [String: Any] = ["name": "rim", "title": "Rim", "version": version, "description": "Set up the edges of your trackpad for any app."]
        if let icon { info["icons"] = [["src": "data:image/png;base64," + icon.base64EncodedString(), "mimeType": "image/png", "sizes": ["64x64"]] as [String: Any]] }
        return info
    }

    private func error(_ code: Int, _ text: String, id: Any, data: [String: Any]? = nil) -> Data? {
        var error: [String: Any] = ["code": code, "message": text]
        error["data"] = data
        return send(["jsonrpc": "2.0", "id": id, "error": error])
    }

    /// Without pretty printing there are no line breaks, which would end the message.
    private func send(_ message: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: message, options: [.sortedKeys, .withoutEscapingSlashes])
    }
}
