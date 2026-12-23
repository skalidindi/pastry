import Foundation
import Testing

@testable import PastryCLI

@Suite("pastry mcp")
struct MCPServerTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func server(allowed: Bool = true) -> MCPServer {
        let data = Fixture.historyJSON(now: now)
        return MCPServer(
            history: { try History.decode(data) }, allowed: { allowed },
            imagesDirectory: { URL(fileURLWithPath: "/tmp/pastry-images") }, now: { now })
    }

    /// Sends one JSON-RPC line and decodes the reply line.
    private func send(_ json: String, to server: MCPServer? = nil) throws -> [String: Any] {
        let reply = try #require((server ?? self.server()).handle(line: json))
        #expect(!reply.contains("\n"))
        return try #require(try JSONSerialization.jsonObject(with: Data(reply.utf8)) as? [String: Any])
    }

    private func result(_ reply: [String: Any]) -> [String: Any] { reply["result"] as? [String: Any] ?? [:] }

    private func toolText(_ reply: [String: Any]) -> (text: String, isError: Bool) {
        let r = result(reply)
        let text = (r["content"] as? [[String: Any]])?.first?["text"] as? String ?? ""
        return (text, r["isError"] as? Bool ?? false)
    }

    private func call(_ tool: String, _ args: String = "{}", allowed: Bool = true) throws -> (
        text: String, isError: Bool
    ) {
        let line = #"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"\#(tool)","arguments":\#(args)}}"#
        return toolText(try send(line, to: server(allowed: allowed)))
    }

    @Test("Older apps: initialize echoes a supported version and offers tools")
    func legacyInitialize() throws {
        let reply = try send(
            #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}"#
        )
        #expect(reply["id"] as? Int == 1)
        #expect(result(reply)["protocolVersion"] as? String == "2025-06-18")
        #expect((result(reply)["serverInfo"] as? [String: Any])?["name"] as? String == "pastry")
        #expect(result(reply)["capabilities"] is [String: Any])
        let unknown = try send(
            #"{"jsonrpc":"2.0","id":2,"method":"initialize","params":{"protocolVersion":"2099-01-01"}}"#)
        #expect(result(unknown)["protocolVersion"] as? String == MCPServer.legacyVersions[0])
    }

    @Test("Notifications get no reply")
    func notifications() {
        #expect(server().handle(line: #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#) == nil)
    }

    @Test("New apps: server/discover lists versions; results are stamped")
    func modernDiscover() throws {
        let meta =
            #""_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}"#
        let discover = try send(#"{"jsonrpc":"2.0","id":"d","method":"server/discover","params":{\#(meta)}}"#)
        #expect((result(discover)["supportedVersions"] as? [String])?.first == "2026-07-28")
        #expect(result(discover)["resultType"] as? String == "complete")
        let list = try send(#"{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{\#(meta)}}"#)
        let meta2 = result(list)["_meta"] as? [String: Any]
        #expect((meta2?["io.modelcontextprotocol/serverInfo"] as? [String: Any])?["name"] as? String == "pastry")
        #expect(result(list)["cacheScope"] as? String == "public")
    }

    @Test("Unknown protocol versions get the versions we support")
    func unsupportedVersion() throws {
        let reply = try send(
            #"{"jsonrpc":"2.0","id":4,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"1900-01-01"}}}"#
        )
        let error = reply["error"] as? [String: Any]
        #expect(error?["code"] as? Int == -32022)
        #expect(((error?["data"] as? [String: Any])?["supported"] as? [String])?.contains("2026-07-28") == true)
    }

    @Test("Lists four read-only tools")
    func listsTools() throws {
        let tools =
            result(try send(#"{"jsonrpc":"2.0","id":5,"method":"tools/list"}"#))["tools"] as? [[String: Any]] ?? []
        #expect(Set(tools.compactMap { $0["name"] as? String }) == MCPServer.toolNames)
        #expect(tools.allSatisfy { ($0["annotations"] as? [String: Any])?["readOnlyHint"] as? Bool == true })
        #expect(tools.allSatisfy { ($0["inputSchema"] as? [String: Any])?["type"] as? String == "object" })
    }

    @Test("Search, recent, get, and shelves return the same data as the command")
    func toolsWork() throws {
        let search = try call("search_clipboard", #"{"query":"select orders"}"#)
        #expect(!search.isError && search.text.contains("aaaaaaaa-0000-0000-0000-000000000001"))
        #expect(try call("search_clipboard", #"{"kind":"link","limit":5}"#).text.contains("Swift"))
        #expect(try call("search_clipboard", #"{"query":"nothing-matches"}"#).text == "No matching clips.")
        let recent = try call("list_recent", #"{"limit":2}"#)
        let items = try JSONSerialization.jsonObject(with: Data(recent.text.utf8)) as? [[String: Any]]
        #expect(items?.count == 2)
        #expect(!recent.text.contains("123456"))
        #expect(try call("get_clip", #"{"id":"aaaaaaaa"}"#).text == "SELECT u.id FROM users u\nJOIN orders o")
        #expect(try call("list_shelves").text == "Work")
        #expect(try call("list_pinboards").text == "Work")
    }

    @Test("Tool problems come back as readable errors")
    func toolErrors() throws {
        #expect(try call("get_clip", #"{"id":"cccccccc"}"#).isError)
        #expect(try call("search_clipboard", "{}").isError)
        #expect(try call("search_clipboard", #"{"query":"x","since":"someday"}"#).isError)
        let off = try call("list_recent", allowed: false)
        #expect(off.isError && off.text.contains("Allow AI tools"))
        let unknown = try send(#"{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"delete_everything"}}"#)
        #expect((unknown["error"] as? [String: Any])?["code"] as? Int == -32602)
    }

    @Test("Bad JSON and unknown methods get JSON-RPC errors")
    func protocolErrors() throws {
        #expect((try send("not json")["error"] as? [String: Any])?["code"] as? Int == -32700)
        let unknown = try send(#"{"jsonrpc":"2.0","id":9,"method":"resources/list"}"#)
        #expect((unknown["error"] as? [String: Any])?["code"] as? Int == -32601)
    }
}
