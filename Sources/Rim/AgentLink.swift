import AppKit
import RimCore

// An AI agent starts `Rim --mcp` and talks to it. That small process passes each request to the Rim that is running,
// through a socket only this user can open.

/// One request from the small process to the app.
struct AgentRequest: Codable, Sendable {
    /// Only says who is there.
    static let hello = "hello"
    var tool: String
    var arguments = Data("{}".utf8)
    var client: String?
}

enum AgentSocket {
    static var path: String {
        ProcessInfo.processInfo.environment["RIM_AGENT_SOCKET"] ?? URL.applicationSupportDirectory.appending(path: "Rim/agent.sock").path
    }

    static func open() -> Int32 {
        let socket = socket(AF_UNIX, SOCK_STREAM, 0)
        var on: Int32 = 1
        // Writing to an agent that has left should fail, not end Rim.
        setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        return socket
    }

    /// Runs bind or connect. False if the path is too long for a socket.
    static func with(_ path: String, _ use: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Bool {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { return false }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { use($0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        } == 0
    }

    static func setTimeout(_ seconds: Int, on socket: Int32) {
        var time = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(socket, SOL_SOCKET, SO_RCVTIMEO, &time, socklen_t(MemoryLayout<timeval>.size))
    }

    /// Messages are one line. Nothing if it never ends or is far too long.
    static func readLine(_ socket: Int32) -> Data? {
        var line = Data(), buffer = [UInt8](repeating: 0, count: 65536)
        while line.count < 1_000_000 {
            let count = read(socket, &buffer, buffer.count)
            guard count > 0 else { return nil }
            line.append(contentsOf: buffer[..<count])
            if line.last == 10 { return line.dropLast() }
        }
        return nil
    }

    static func write(_ value: some Encodable, to socket: Int32) {
        guard var data = try? JSONEncoder().encode(value) else { return }
        data.append(10)
        data.withUnsafeBytes { bytes in
            var sent = 0
            while sent < bytes.count {
                let count = Darwin.write(socket, bytes.baseAddress! + sent, bytes.count - sent)
                guard count > 0 else { return }
                sent += count
            }
        }
    }
}

/// `Rim --mcp`: what the agent starts. It shows nothing and ends when the agent does.
enum AgentRelay {
    static func run() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        var server = AgentServer(version: version, icon: AgentSetup.icon(64))
        while let line = Swift.readLine(strippingNewline: true) {
            guard !line.isEmpty else { continue }
            let known = server.client
            let reply = server.reply(to: Data(line.utf8)) { tool, arguments in ask(AgentRequest(tool: tool, arguments: arguments, client: known)) }
            if let reply { FileHandle.standardOutput.write(reply + [10]) }
            if let client = server.client, client != known { _ = ask(AgentRequest(tool: AgentRequest.hello, client: client)) }
        }
    }

    private static func ask(_ request: AgentRequest) -> AgentServer.Answer {
        let socket = AgentSocket.open()
        defer { close(socket) }
        guard AgentSocket.with(AgentSocket.path, { connect(socket, $0, $1) }) else {
            return .init("""
                Rim can't be reached. Ask the user to open Rim and turn on “Let connected AIs change Rim” in Rim's settings, then try again.
                """, isError: true)
        }
        AgentSocket.setTimeout(30, on: socket)
        AgentSocket.write(request, to: socket)
        guard let line = AgentSocket.readLine(socket), let answer = try? JSONDecoder().decode(AgentServer.Answer.self, from: line) else {
            return .init("Rim didn't answer. Check the result with get_controls before you try again.", isError: true)
        }
        return answer
    }
}

/// Listens for agents while the user allows it, and carries out what they ask.
@MainActor @Observable
final class AgentDesk {
    /// The last agent that came by, such as "Claude Code".
    private(set) var client: String?
    private(set) var hasFailed = false
    /// Everyone who came by since Rim was opened.
    private(set) var clients: Set<String> = []
    @ObservationIgnored private var source: DispatchSourceRead?
    @ObservationIgnored private var history: [(before: PadLibrary, after: PadLibrary)] = []
    private let store: PadStore
    private let researcher: PadResearcher
    private let preferences: Preferences

    init(store: PadStore, researcher: PadResearcher, preferences: Preferences) {
        self.store = store
        self.researcher = researcher
        self.preferences = preferences
    }

    var isOn: Bool {
        get { source != nil }
        set {
            guard newValue != isOn else { return }
            if newValue { start() } else { stop() }
        }
    }

    private func start() {
        let path = AgentSocket.path
        try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        // Left behind if Rim didn't quit normally.
        unlink(path)
        let socket = AgentSocket.open()
        let isReady = AgentSocket.with(path) { bind(socket, $0, $1) } && chmod(path, 0o600) == 0 && Darwin.listen(socket, 8) == 0
        hasFailed = !isReady
        guard isReady else {
            close(socket)
            return
        }
        source = Self.listen(on: socket) { [weak self] request in await self?.answer(request) ?? .init("Rim is closing.", isError: true) }
    }

    func stop() {
        guard let source else { return }
        source.cancel()
        self.source = nil
        client = nil
        clients = []
        unlink(AgentSocket.path)
    }

    /// Off the main thread, so a slow agent never holds up the trackpad.
    private nonisolated static func listen(
        on socket: Int32, answer: @escaping @Sendable (AgentRequest) async -> AgentServer.Answer
    ) -> DispatchSourceRead {
        let source = DispatchSource.makeReadSource(fileDescriptor: socket, queue: .global(qos: .userInitiated))
        source.setEventHandler {
            let visitor = accept(socket, nil, nil)
            guard visitor >= 0 else { return }
            var on: Int32 = 1
            setsockopt(visitor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
            DispatchQueue.global(qos: .userInitiated).async {
                AgentSocket.setTimeout(5, on: visitor)
                guard let line = AgentSocket.readLine(visitor), let request = try? JSONDecoder().decode(AgentRequest.self, from: line) else {
                    close(visitor)
                    return
                }
                Task {
                    AgentSocket.write(await answer(request), to: visitor)
                    close(visitor)
                }
            }
        }
        source.setCancelHandler { close(socket) }
        source.resume()
        return source
    }

    // MARK: Answering

    private func answer(_ request: AgentRequest) async -> AgentServer.Answer {
        guard isOn else { return .init("The user turned this off in Rim's settings.", isError: true) }
        do {
            return .init(try await carryOut(request))
        } catch {
            return .init((error as? AgentProblem)?.text ?? "That didn't work.", isError: true)
        }
    }

    private func carryOut(_ request: AgentRequest) async throws -> String {
        struct Named: Decodable { var app: String?, search: String? }
        if let name = request.client.map(Self.name) {
            client = name
            clients.insert(name)
        }
        let named = try? JSONDecoder().decode(Named.self, from: request.arguments)
        switch request.tool {
        case AgentRequest.hello: return ""
        case "get_controls": return tools().describe(store.library, settings: settings)
        case "list_apps": return tools().list(search: named?.search)
        case "read_app_shortcuts":
            guard let name = named?.app else { throw AgentProblem("“app” is missing.") }
            let app = try tools().app(name)
            guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: app.id).first else {
                throw AgentProblem("\(app.name) isn't open. Ask the user to open it, or look its shortcuts up in the maker's documentation.")
            }
            guard AXIsProcessTrusted() else { throw AgentProblem("Rim has no permission to read menus yet. The user can give it in Rim's window.") }
            let commands = await MenuReader.commands(of: running.processIdentifier)
            guard !commands.isEmpty else { throw AgentProblem("\(app.name) shows no shortcuts in its menus. Look them up in the maker's documentation.") }
            return commands.map { "\($0.title): \($0.action.shortcut ?? "")" }.joined(separator: "\n")
        case "set_controls":
            var library = store.library
            let (id, text) = try tools().setControls(request.arguments, in: &library)
            let old = store.library[id] ?? store.library.everyday
            try change(to: library)
            researcher.noteChange(id, before: old)
            return text
        case "set_shape":
            var library = store.library
            let text = try tools().setShape(request.arguments, in: &library)
            try change(to: library)
            return text
        case "set_settings":
            let new = try tools().settings(request.arguments), old = settings
            use(new)
            return "Changed. The user now holds \(preferences.holdKey.name). Before, it was: \((try? JSONEncoder().encode(old)).map { String(decoding: $0, as: UTF8.self) } ?? "")"
        case "undo_last_change":
            guard let last = history.last else { throw AgentProblem("You haven't changed anything since Rim was opened.") }
            guard last.after == store.library else { throw AgentProblem("The user has changed something since, so undoing would throw that away too. Use get_controls and set what should change.") }
            history.removeLast()
            store.update { $0 = last.before }
            if store.saveFailed { throw AgentProblem("Undone, but it couldn't be saved. The disk may be full.") }
            return "Undone."
        default: throw AgentProblem("Unknown tool.")
        }
    }

    private var settings: AgentTools.Settings {
        .init(
            hold_key: preferences.holdKey.rawValue, vibration: preferences.haptics.rawValue, edge_mm: preferences.edge,
            show_controls_under_notch: preferences.showsNotch, show_labels_at_screen_edges: preferences.showsEdges, slide_speed: preferences.speed.rawValue,
            draw_shapes: preferences.drawsShapes, leave_alone_apps: preferences.ignoredApps)
    }

    private func use(_ new: AgentTools.Settings) {
        if let key = new.hold_key.flatMap(HoldKey.init) { preferences.holdKey = key }
        if let strength = new.vibration.flatMap(HapticStrength.init) { preferences.haptics = strength }
        if let edge = new.edge_mm { preferences.edge = edge.rounded() }
        if let shows = new.show_controls_under_notch { preferences.showsNotch = shows }
        if let shows = new.show_labels_at_screen_edges { preferences.showsEdges = shows }
        if let speed = new.slide_speed.flatMap(SlideSpeed.init) { preferences.speed = speed }
        if let draws = new.draw_shapes { preferences.drawsShapes = draws }
        if let apps = new.leave_alone_apps { preferences.ignoredApps = apps }
    }

    private func change(to library: PadLibrary) throws {
        let before = store.library
        guard library != before else { return }
        store.update { $0 = library }
        history = history.suffix(19) + [(before, library)]
        if store.saveFailed { throw AgentProblem("The change works now, but it couldn't be saved. The disk may be full.") }
    }

    private func tools() -> AgentTools {
        let open = Set(NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.bundleIdentifier))
        // Apps outside the Applications folders count too, if they are open or have a pad.
        let known = InstalledApp.all()
        let others = open.union(store.library.pads.flatMap(\.apps)).subtracting(known).subtracting([Bundle.main.bundleIdentifier ?? ""])
        return AgentTools(
            apps: (known + others.sorted()).map { .init(id: $0, name: InstalledApp.name($0), isOpen: open.contains($0)) }, holdKey: preferences.holdKey.name,
            isSymbol: { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil }, symbol: SymbolGuess.symbol)
    }

    /// "claude-code" is a name for programs.
    private static func name(_ client: String) -> String {
        guard client == client.lowercased() else { return client }
        return client.replacing("-mcp-client", with: "").split(whereSeparator: { "-_ ".contains($0) }).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }
}

/// How to connect an agent, ready to paste.
enum AgentSetup {
    static var command: String { Bundle.main.executablePath ?? "/Applications/Rim.app/Contents/MacOS/Rim" }

    static let firstWish = "Set up Rim for the apps I use most."

    /// For any AI, so it names no app and explains what Rim is.
    static var message: String {
        """
        I use Rim, a Mac app that turns the edges of my trackpad into sliders and buttons. Each app I use can have its own. I'd like you to set them up for me, so please connect to Rim.

        Rim has a local MCP server (stdio) on this Mac:

        Name: rim
        Command: \(command)
        Arguments: --mcp

        1. If you already have Rim's tools, go to step 3.
        2. Add this server to your own MCP settings, for everything I do with you and not only this project. If you can't do that yourself, tell me step by step where to put it in this app. If I need to restart you or start a new chat, say so. If you run on a website or a phone, you can't reach my Mac: tell me which of your desktop apps can.
        3. Look at my controls, ask me which apps I use most and what I do in them, and suggest good controls. Set them once I agree.
        """
    }

    /// Rim's icon as a PNG.
    static func icon(_ size: Int) -> Data {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath).draw(in: NSRect(x: 0, y: 0, width: size, height: size))
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:]) ?? Data()
    }

    @MainActor static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
