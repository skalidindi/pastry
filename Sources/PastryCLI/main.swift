import Foundation

let loadHistory: () throws -> History = { try History.load(from: History.directory()) }
// The switch lives in Pastry's own preferences, so turning it off in Settings stops this command too.
// Read fresh each time, so the MCP server notices when it changes.
let isAllowed: () -> Bool = {
    CFPreferencesAppSynchronize("dev.pastry.Pastry" as CFString)
    return UserDefaults(suiteName: "dev.pastry.Pastry")?.bool(forKey: "allowHistoryAccess") == true
}
let images: () -> URL = { History.directory().appendingPathComponent("images", isDirectory: true) }

if CommandLine.arguments.dropFirst().first == "mcp" {
    MCPServer(history: loadHistory, allowed: isAllowed, imagesDirectory: images).serve()
    exit(0)
}

let command = Command(
    arguments: Array(CommandLine.arguments.dropFirst()),
    history: loadHistory, allowed: isAllowed, imagesDirectory: images)

do {
    print(try command.run())
} catch let failure as Command.Failure {
    FileHandle.standardError.write(Data((failure.message + "\n").utf8))
    exit(failure == .notAllowed ? 77 : 64)
} catch {
    FileHandle.standardError.write(Data("pastry: \(error.localizedDescription)\n".utf8))
    exit(1)
}
