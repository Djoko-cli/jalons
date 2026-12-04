import CryptoKit
import Darwin
import Foundation

/// L'identité de ce Mac dans iCloud : `mac-` et les 16 premiers chiffres hexadécimaux du SHA-256 de `jalons-mac\n` et
/// de l'UUID matériel. Elle est stable, distincte d'un Mac à l'autre, et ne montre jamais l'UUID.
enum MacIdentity {
    static func identifier(hostUUID: [UInt8]) -> String {
        let digest = SHA256.hash(data: Data("jalons-mac\n".utf8) + Data(hostUUID))
        return "mac-" + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// L'UUID matériel lu par `gethostuuid`, attendu 1 s au plus ; nil en cas d'échec.
    static func current() -> String? {
        var uuid = [UInt8](repeating: 0, count: 16)
        var wait = timespec(tv_sec: 1, tv_nsec: 0)
        guard gethostuuid(&uuid, &wait) == 0 else { return nil }
        return identifier(hostUUID: uuid)
    }
}
