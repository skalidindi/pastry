import Foundation

/// `pastry mcp`: an MCP server over stdio. The AI app starts it, sends one JSON-RPC message per line on stdin, and
/// reads replies on stdout. Nothing listens on the network.
///
/// Speaks both MCP eras: the stateless 2026-07-28 protocol (`server/discover`, version in each request's `_meta`) and
/// the older `initialize` handshake that most apps still use. Every tool is read-only.
struct MCPServer {
    static let modernVersions = ["2026-07-28"]
    static let legacyVersions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    // Immutable JSON constants. `Any` isn't Sendable, but nothing writes to these.
    nonisolated(unsafe) static let serverInfo: [String: Any] = [
        "name": "pastry", "title": "Pastry", "version": "1.0.0",
    ]
    static let instructions = """
        Read-only access to the user's Mac clipboard history in Pastry. Use search_clipboard or list_recent to find \
        clips (short previews), then get_clip for the full content of the ones you need. Clipboard history is \
        private: quote only what the task needs.
        """

    var history: () throws -> History
    var allowed: () -> Bool
    var imagesDirectory: () -> URL
    var now: () -> Date = Date.init

    // MARK: Messages

    /// Handles one line of input. Returns the reply line, or nil for notifications.
    func handle(line: String) -> String? {
        guard let data = line.data(using: .utf8),
            let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return Self.encode(Self.error(id: NSNull(), code: -32700, message: "Parse error"))
        }
        return handle(message).map(Self.encode)
    }

    func handle(_ message: [String: Any]) -> [String: Any]? {
        guard let method = message["method"] as? String else {
            // A response to something we never sent; nothing to do.
            return nil
        }
        guard let id = message["id"], !(id is NSNull) else { return nil }  // Notifications get no reply.
        let params = message["params"] as? [String: Any] ?? [:]
        let meta = params["_meta"] as? [String: Any]
        let requested = meta?["io.modelcontextprotocol/protocolVersion"] as? String
        if let requested, method != "initialize", !Self.modernVersions.contains(requested),
            !Self.legacyVersions.contains(requested)
        {
            return Self.error(
                id: id, code: -32022, message: "Unsupported protocol version",
                data: ["supported": Self.modernVersions + Self.legacyVersions, "requested": requested])
        }
        let modern = requested.map(Self.modernVersions.contains) ?? false

        let result: [String: Any]
        switch method {
        case "initialize":
            let asked = params["protocolVersion"] as? String ?? ""
            result = [
                "protocolVersion": Self.legacyVersions.contains(asked) ? asked : Self.legacyVersions[0],
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": Self.serverInfo,
                "instructions": Self.instructions,
            ]
        case "server/discover":
            result = [
                "supportedVersions": Self.modernVersions + Self.legacyVersions,
                "capabilities": ["tools": [String: Any]()],
                "instructions": Self.instructions,
                "ttlMs": 3_600_000,
                "cacheScope": "public",
            ]
        case "ping":
            result = [:]
        case "tools/list":
            result = ["tools": Self.tools, "ttlMs": 3_600_000, "cacheScope": "public"]
        case "tools/call":
            guard let name = params["name"] as? String,
                Self.toolNames.contains(name) || Self.legacyToolNames.contains(name)
            else {
                return Self.error(id: id, code: -32602, message: "Unknown tool")
            }
            result = callTool(name, arguments: params["arguments"] as? [String: Any] ?? [:])
        default:
            return Self.error(id: id, code: -32601, message: "Method not found: \(method)")
        }
        return [
            "jsonrpc": "2.0", "id": id, "result": Self.stamp(result, modern: modern || method == "server/discover"),
        ]
    }

    /// Modern results say they're complete and who answered; older clients ignore the extra fields.
    private static func stamp(_ result: [String: Any], modern: Bool) -> [String: Any] {
        guard modern else { return result }
        var stamped = result
        stamped["resultType"] = "complete"
        var meta = stamped["_meta"] as? [String: Any] ?? [:]
        meta["io.modelcontextprotocol/serverInfo"] = serverInfo
        stamped["_meta"] = meta
        return stamped
    }

    // MARK: Tools

    static let toolNames: Set<String> = ["search_clipboard", "list_recent", "get_clip", "list_shelves"]

    /// Names from before shelves were called pinboards. Still answered, no longer listed.
    static let legacyToolNames: Set<String> = ["list_pinboards"]

    nonisolated(unsafe) static let tools: [[String: Any]] = {
        let readOnly: [String: Any] = ["readOnlyHint": true, "openWorldHint": false]
        let limit: [String: Any] = [
            "type": "integer", "minimum": 1, "maximum": 50, "description": "Most results to return. Default 20.",
        ]
        return [
            [
                "name": "search_clipboard",
                "title": "Search clipboard history",
                "description":
                    "Find clips the user copied, newest first. Matches clips containing every word in `query`, "
                    + "including text recognized in images and the page a clip was copied from. Returns short "
                    + "previews; call get_clip for full content.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "query": ["type": "string", "description": "Words to find. Can be empty if a filter is set."],
                        "kind": [
                            "type": "string", "enum": ["text", "link", "image", "file", "color"],
                            "description": "Only this kind of clip.",
                        ],
                        "app": ["type": "string", "description": "App it was copied from, like Safari or Slack."],
                        "shelf": ["type": "string", "description": "Only clips on this shelf."],
                        "since": [
                            "type": "string",
                            "description": "today, yesterday, 30m, 2h, 3d, 1w, or a date like 2026-12-20.",
                        ],
                        "limit": limit,
                    ],
                ] as [String: Any],
                "annotations": readOnly,
            ],
            [
                "name": "list_recent",
                "title": "Recent clips",
                "description": "The user's most recent clips, newest first, as short previews.",
                "inputSchema": ["type": "object", "properties": ["limit": limit]] as [String: Any],
                "annotations": readOnly,
            ],
            [
                "name": "get_clip",
                "title": "Get a clip",
                "description":
                    "Full content of one clip: text, link, or file paths. Images return their file path and any "
                    + "text recognized in them.",
                "inputSchema": [
                    "type": "object",
                    "properties": [
                        "id": [
                            "type": "string",
                            "description": "Clip id from search results; the first 8 characters work.",
                        ]
                    ],
                    "required": ["id"],
                ] as [String: Any],
                "annotations": readOnly,
            ],
            [
                "name": "list_shelves",
                "title": "List shelves",
                "description": "Names of the user's shelves, for the search_clipboard shelf filter.",
                "inputSchema": ["type": "object", "properties": [String: Any]()] as [String: Any],
                "annotations": readOnly,
            ],
        ]
    }()

    /// Tool problems come back as results with `isError`, so the model can read them and adjust.
    func callTool(_ name: String, arguments: [String: Any]) -> [String: Any] {
        guard allowed() else { return Self.toolError(Command.Failure.notAllowed.message) }
        do {
            switch name {
            case "search_clipboard", "list_recent":
                var query = History.Query()
                query.limit = min(max(arguments["limit"] as? Int ?? 20, 1), 50)
                if name == "search_clipboard" {
                    query.words = (arguments["query"] as? String ?? "").split(separator: " ").map(String.init)
                    query.kind = arguments["kind"] as? String
                    query.app = arguments["app"] as? String
                    query.pinboard = (arguments["shelf"] ?? arguments["pinboard"]) as? String
                    if let since = arguments["since"] as? String {
                        guard let date = SinceParser.parse(since, now: now()) else {
                            return Self.toolError("Can't read since: \(since). Try today, 2h, 3d, or 2026-12-20.")
                        }
                        query.since = date
                    }
                    if query.words.isEmpty, query.kind == nil, query.app == nil, query.pinboard == nil,
                        query.since == nil
                    {
                        return Self.toolError("Give a query or at least one filter.")
                    }
                }
                let items = try history().search(query)
                return Self.text(items.isEmpty ? "No matching clips." : Command.json(items.map(\.summary)))
            case "get_clip":
                guard let id = arguments["id"] as? String else { return Self.toolError("get_clip needs an id.") }
                guard let clip = try history().clip(idPrefix: id) else {
                    return Self.toolError("No clip with id \(id). Use an id from search results.")
                }
                return Self.text(clip.content(imagesDirectory: imagesDirectory()))
            default:  // list_shelves, or the older list_pinboards
                let names = try history().pinboards.map(\.name)
                return Self.text(names.isEmpty ? "No shelves." : names.joined(separator: "\n"))
            }
        } catch let failure as Command.Failure {
            return Self.toolError(failure.message)
        } catch {
            return Self.toolError("Couldn't read Pastry history: \(error.localizedDescription)")
        }
    }

    private static func text(_ text: String) -> [String: Any] {
        ["content": [["type": "text", "text": text]], "isError": false]
    }

    private static func toolError(_ text: String) -> [String: Any] {
        ["content": [["type": "text", "text": text]], "isError": true]
    }

    // MARK: JSON-RPC

    static func error(id: Any, code: Int, message: String, data: [String: Any]? = nil) -> [String: Any] {
        var error: [String: Any] = ["code": code, "message": message]
        if let data { error["data"] = data }
        return ["jsonrpc": "2.0", "id": id, "error": error]
    }

    /// One line of JSON. JSONSerialization never emits raw newlines, so each message stays on its own line.
    static func encode(_ object: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    /// Reads stdin until the client closes it.
    func serve() {
        while let line = readLine(strippingNewline: true) {
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty, let reply = handle(line: line) else { continue }
            FileHandle.standardOutput.write(Data((reply + "\n").utf8))
        }
    }
}
