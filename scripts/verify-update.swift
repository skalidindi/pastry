import CryptoKit
import Foundation

// A valid signing key can still be the wrong key for the app.
let args = CommandLine.arguments
guard args.count == 4,
    let publicKey = Data(base64Encoded: args[2]),
    let signature = Data(base64Encoded: args[3]),
    let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
    let archive = try? Data(contentsOf: URL(fileURLWithPath: args[1]), options: .mappedIfSafe),
    key.isValidSignature(signature, for: archive)
else {
    FileHandle.standardError.write(
        Data("Update signature does not match the packaged app. Check the Sparkle key.\n".utf8))
    exit(1)
}
