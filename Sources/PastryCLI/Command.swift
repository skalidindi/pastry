import Foundation

/// The `pastry` command: read-only access to Pastry's clipboard history for Terminal, scripts, and AI tools.
struct Command {
    static let usage = """
        pastry: search your Pastry clipboard history (read-only)

        Usage:
          pastry search <words…> [--kind text|link|image|file|color] [--app NAME]
                                 [--shelf NAME] [--since today|yesterday|2h|3d|2026-12-20]
                                 [--limit N] [--json]
          pastry recent [--limit N] [--json]
          pastry get <id>            Full text, link, or file paths. <id> can be the first 8 characters.
          pastry shelves [--json]
          pastry mcp                 Run as an MCP server over stdio, for Claude Desktop, Cursor, and others.

        Turn on Settings → Integrations → "Allow AI tools to read history" first.
        """

    enum Failure: Error, Equatable {
        case usage(String)
        case notAllowed
        case noHistory
        case notFound(String)

        var message: String {
            switch self {
            case .usage(let detail): detail.isEmpty ? Command.usage : "\(detail)\n\n\(Command.usage)"
            case .notAllowed:
                "Pastry history access is off. Turn on Settings → Integrations → "
                    + "\"Allow AI tools to read history\"."
            case .noHistory: "No Pastry history found. Is Pastry installed and running?"
            case .notFound(let id): "No clip with id \(id)."
            }
        }
    }

    var arguments: [String]
    var history: () throws -> History
    var allowed: () -> Bool
    var imagesDirectory: () -> URL
    var now = Date()

    /// Runs the command and returns what to print.
    func run() throws -> String {
        guard let name = arguments.first else { throw Failure.usage("") }
        if ["-h", "--help", "help"].contains(name) { return Self.usage }
        guard allowed() else { throw Failure.notAllowed }
        var options = try Options(Array(arguments.dropFirst()))
        switch name {
        case "search":
            guard !options.words.isEmpty || options.hasFilter else {
                throw Failure.usage("search needs words or a filter.")
            }
            return render(try history().search(options.query(now: now)), json: options.json)
        case "recent":
            options.words = []
            return render(try history().search(options.query(now: now)), json: options.json)
        case "get":
            guard let id = options.words.first else { throw Failure.usage("get needs an id.") }
            guard let clip = try history().clip(idPrefix: id) else { throw Failure.notFound(id) }
            return clip.content(imagesDirectory: imagesDirectory())
        case "shelves", "pinboards":  // "pinboards" is the name from before shelves
            let boards = try history().pinboards.map(\.name)
            return options.json ? Self.json(boards) : boards.joined(separator: "\n")
        default:
            throw Failure.usage("Unknown command \(name).")
        }
    }

    private func render(_ items: [History.Item], json asJSON: Bool) -> String {
        if asJSON {
            return Self.json(items.map(\.summary))
        }
        let relative = RelativeDateTimeFormatter()
        relative.unitsStyle = .abbreviated
        return items.map { item in
            let id = item.id.uuidString.prefix(8).lowercased()
            let when = relative.localizedString(for: item.date, relativeTo: now)
            let app = item.sourceAppName.map { " · \($0)" } ?? ""
            return
                "\(id)  \(item.kind.padding(toLength: 5, withPad: " ", startingAt: 0))  \(item.preview())  (\(when)\(app))"
        }
        .joined(separator: "\n")
    }

    static func json<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }

    struct Options {
        var words: [String] = []
        var kind: String?
        var app: String?
        var pinboard: String?
        var since: String?
        var limit = 20
        var json = false

        var hasFilter: Bool { kind != nil || app != nil || pinboard != nil || since != nil }

        init(_ args: [String]) throws {
            var i = 0
            func value(_ flag: String) throws -> String {
                i += 1
                guard i < args.count else { throw Failure.usage("\(flag) needs a value.") }
                return args[i]
            }
            while i < args.count {
                switch args[i] {
                case "--kind": kind = try value("--kind")
                case "--app": app = try value("--app")
                case "--shelf", "--pinboard": pinboard = try value(args[i])
                case "--since": since = try value("--since")
                case "--limit":
                    guard let n = Int(try value("--limit")), n > 0 else {
                        throw Failure.usage("--limit needs a number.")
                    }
                    limit = min(n, 500)
                case "--json": json = true
                case let flag where flag.hasPrefix("--"): throw Failure.usage("Unknown option \(flag).")
                default: words.append(args[i])
                }
                i += 1
            }
        }

        func query(now: Date) throws -> History.Query {
            var since: Date?
            if let text = self.since {
                guard let date = SinceParser.parse(text, now: now) else {
                    throw Failure.usage("Can't read --since \(text).")
                }
                since = date
            }
            return History.Query(words: words, kind: kind, app: app, pinboard: pinboard, since: since, limit: limit)
        }
    }
}
