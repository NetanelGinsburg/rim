import Foundation
import Testing
@testable import RimCore

private var tools: AgentTools { AgentTools(
    apps: [.init(id: "com.apple.Notes", name: "Notes"), .init(id: "com.google.Chrome", name: "Google Chrome", isOpen: true),
           .init(id: "com.apple.FinalCut", name: "Final Cut Pro"), .init(id: "com.anthropic.claudefordesktop", name: "Claude")],
    holdKey: "right ⌘", isSymbol: { $0 != "nonsense" }, symbol: { _ in "command" }) }

private func set(_ json: String, _ library: inout PadLibrary) throws -> String { try tools.setControls(Data(json.utf8), in: &library).text }

private func problem(_ json: String, shape: Bool = false) -> String {
    var library = PadLibrary.standard
    do {
        if shape { _ = try tools.setShape(Data(json.utf8), in: &library) } else { _ = try set(json, &library) }
        return ""
    } catch {
        #expect(library == .standard, "a mistake must change nothing")
        return (error as? AgentProblem)?.text ?? "\(error)"
    }
}

private func ask(_ json: String, _ server: inout AgentServer) throws -> [String: Any] {
    let data = try #require(server.reply(to: Data(json.utf8)) { tool, arguments in .init("\(tool) \(String(decoding: arguments, as: UTF8.self))") })
    #expect(!data.contains(10))
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func `an agent makes a pad for a new app`() throws {
    var library = PadLibrary.standard
    let text = try set("""
        {"app":"Final Cut","buttons":[{"name":"Blade","keys":"B"},{"keys":["⌘L","Cmd+C"],"name":"Two"},{"open_app":"claude"},{"type_text":"hi 👋"}],
        "left":{"preset":"none"},"bottom":{"name":"Frames","back":{"keys":"←"},"forward":{"keys":"→"},"step_mm":99}}
        """, &library)
    let pad = library.pad(for: "com.apple.FinalCut")
    #expect(text.contains("new pad"))
    #expect(pad.buttons.map(\.title) == ["Blade", "Two", "Claude", "Type “hi 👋”"])
    #expect(pad.buttons[1].action == .keys([KeyStroke(label: "⌘L")!, KeyStroke(label: "⌘C")!]))
    #expect(pad.buttons[2].action == .openApp(bundleID: "com.anthropic.claudefordesktop"))
    #expect(pad.left == .off)
    #expect(pad.right == library.everyday.right)
    guard case .steps(let steps) = pad.bottom else { Issue.record("no steps"); return }
    #expect(steps.spacing == 14)
}

@Test func `an agent changes the pad an app already has`() throws {
    var library = PadLibrary.standard
    let count = library.pads.count
    #expect(try set(#"{"app":"Google Chrome","right":{"preset":"tabs"}}"#, &library).contains("shared"))
    #expect(try set(#"{"app":"everyday","right":{"preset":"video"}}"#, &library).contains("Everyday"))
    #expect(library.pads.count == count)
    #expect(library["browser"]?.right == .tabs)
    #expect(library["browser"]?.buttons == Pad.browser.buttons)
    #expect(library.everyday.right == .video)
}

@Test func `what an agent reads can be sent back unchanged`() throws {
    var library = PadLibrary.standard
    let all = try #require(JSONSerialization.jsonObject(with: Data(tools.describe(library).utf8)) as? [String: Any])
    for pad in try #require(all["pads"] as? [[String: Any]]) {
        var change = pad
        change["app"] = change.removeValue(forKey: "pad")
        change["apps"] = nil
        _ = try tools.setControls(JSONSerialization.data(withJSONObject: change), in: &library)
    }
    #expect(library == .standard)
}

@Test func `mistakes are explained and change nothing`() {
    #expect(problem(#"{"app":"Nope","left":{"preset":"zoom"}}"#).contains("No installed app"))
    #expect(problem(#"{"app":"Notes"}"#).contains("Nothing to change"))
    #expect(problem(#"{"left":{"preset":"zoom"}}"#).contains("app"))
    #expect(problem(#"{"app":"Notes","left":{"preset":"spin"}}"#).contains("one of"))
    #expect(problem(#"{"app":"Notes","buttons":[{"name":"A","keys":"⌘ banana"}]}"#).contains("no shortcut"))
    #expect(problem(#"{"app":"Notes","buttons":[{"name":"A"}]}"#).contains("exactly one"))
    #expect(problem(#"{"app":"Notes","buttons":[{"name":"A","keys":"A","icon":"nonsense"}]}"#).contains("SF Symbol"))
    #expect(problem(#"{"app":"Notes","buttons":[{"type_text":"ls\n"}]}"#).contains("one line"))
    #expect(problem(#"{"app":"Notes","buttons":[{"keys":"1"},{"keys":"2"},{"keys":"3"},{"keys":"4"},{"keys":"5"}]}"#).contains("room"))
    #expect(problem(#"{"app":"Notes","left":{"back":{"open_app":"Claude"},"forward":{"keys":"A"}}}"#).contains("safe to repeat"))
}

@Test func `risky commands need the user's word`() throws {
    #expect(problem(#"{"app":"Notes","buttons":[{"name":"Tidy","keys":"⌘Q"}]}"#).contains("Ask the user"))
    #expect(problem(#"{"app":"Notes","buttons":[{"name":"Delete note","keys":"⌘D"}]}"#).contains("Ask the user"))
    var library = PadLibrary.standard
    _ = try set(#"{"app":"Notes","buttons":[{"name":"Quit","keys":"⌘Q","asked_by_user":true}]}"#, &library)
    #expect(library.pad(for: "com.apple.Notes").buttons.count == 1)
}

@Test func `an agent changes and makes shapes`() throws {
    var library = PadLibrary.standard
    _ = try tools.setShape(Data(#"{"name":"heart","does":{"open_app":"Claude"}}"#.utf8), in: &library)
    #expect(library.shapes[0].command.action == .openApp(bundleID: "com.anthropic.claudefordesktop"))
    _ = try tools.setShape(Data(#"{"name":"L","points":[[0,0],[0,10],[7,10]],"does":{"keys":"⌘L"}}"#.utf8), in: &library)
    // Down and then right, with up being positive on the trackpad.
    let drawn = [CGPoint(x: 10, y: 50), CGPoint(x: 10, y: 20), CGPoint(x: 31, y: 20)]
    #expect(ShapeMatcher.match(drawn, among: library.shapes)?.name == "L")
    #expect(problem(#"{"name":"Box","points":[[0,0],[1,0],[1,1],[0,1],[0,0]],"does":{"keys":"A"}}"#, shape: true).contains("too much like"))
    #expect(problem(#"{"name":"Line","points":[[0,0],[9,1]],"does":{"keys":"A"}}"#, shape: true).contains("straight"))
    #expect(problem(#"{"name":"Star","does":{"keys":"A"}}"#, shape: true).contains("points"))
}

@Test func `older agents start with a handshake`() throws {
    var server = AgentServer(version: "1")
    let hello = try ask(#"{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"cursor","version":"1"}}}"#, &server)
    #expect((hello["result"] as? [String: Any])?["protocolVersion"] as? String == "2025-06-18")
    #expect(server.client == "cursor")
    #expect(server.reply(to: Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)) { _, _ in .init("") } == nil)
    let list = try ask(#"{"jsonrpc":"2.0","id":"a","method":"tools/list"}"#, &server)
    #expect(list["id"] as? String == "a")
    let found = try #require((list["result"] as? [String: Any])?["tools"] as? [[String: Any]])
    #expect(found.count == 7)
    #expect(found.allSatisfy { ($0["inputSchema"] as? [String: Any])?["type"] as? String == "object" })
}

@Test func `newer agents name the version every time`() throws {
    var server = AgentServer(version: "1")
    func meta(_ version: String) -> String { #""_meta":{"io.modelcontextprotocol/protocolVersion":"\#(version)","io.modelcontextprotocol/clientInfo":{"name":"new","version":"1"},"io.modelcontextprotocol/clientCapabilities":{}}"# }
    let found = try ask(#"{"jsonrpc":"2.0","id":1,"method":"server/discover","params":{\#(meta("2026-07-28"))}}"#, &server)
    #expect((found["result"] as? [String: Any])?["supportedVersions"] as? [String] == ["2026-07-28"])
    #expect(server.client == "new")
    let called = try ask(#"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"list_apps","arguments":{"search":"x"},\#(meta("2026-07-28"))}}"#, &server)
    let result = try #require(called["result"] as? [String: Any])
    #expect(result["resultType"] as? String == "complete")
    #expect((result["content"] as? [[String: Any]])?.first?["text"] as? String == #"list_apps {"search":"x"}"#)
    let refused = try ask(#"{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{\#(meta("1900-01-01"))}}"#, &server)
    #expect((refused["error"] as? [String: Any])?["code"] as? Int == -32022)
}

@Test func `nonsense gets an error instead of a crash`() throws {
    var server = AgentServer(version: "1")
    #expect((try ask("hello", &server)["error"] as? [String: Any])?["code"] as? Int == -32700)
    #expect((try ask("[1]", &server)["error"] as? [String: Any])?["code"] as? Int == -32600)
    #expect((try ask(#"{"id":1,"method":"dance"}"#, &server)["error"] as? [String: Any])?["code"] as? Int == -32601)
    #expect((try ask(#"{"id":1,"method":"tools/call","params":{"name":"rm"}}"#, &server)["error"] as? [String: Any])?["code"] as? Int == -32602)
}

@Test func `an agent can change the settings, within limits`() throws {
    #expect(try tools.settings(Data(#"{"hold_key":"fn","edge_mm":14}"#.utf8)) == .init(hold_key: "fn", edge_mm: 14))
    for wrong in ["{}", #"{"hold_key":"space"}"#, #"{"vibration":"huge"}"#, #"{"edge_mm":40}"#, #"{"edge_mm":"wide"}"#, #"{"slide_speed":"warp"}"#, #"{"leave_alone_apps":["No Such App"]}"#] {
        #expect(throws: AgentProblem.self) { try tools.settings(Data(wrong.utf8)) }
    }
    #expect(tools.describe(.standard, settings: .init(vibration: "light")).contains("light"))
}

@Test func `apps to leave alone are found by name and read back by name`() throws {
    let change = try tools.settings(Data(#"{"leave_alone_apps":["notes","Google Chrome","Notes"],"slide_speed":"fast"}"#.utf8))
    #expect(change == .init(slide_speed: "fast", leave_alone_apps: ["com.apple.Notes", "com.google.Chrome"]))
    #expect(try tools.settings(Data(#"{"leave_alone_apps":[]}"#.utf8)).leave_alone_apps == [])
    let text = tools.describe(.standard, settings: change)
    #expect(text.contains("Google Chrome") && !text.contains("com.apple.Notes"))
}
