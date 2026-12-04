import CryptoKit
import Foundation

/// L'identité de ce Mac dans iCloud : stable, distincte d'un Mac à l'autre, sans jamais montrer l'UUID matériel.
enum MacIdentity {
    static func identifier(hostUUID: [UInt8]) -> String { "mac-à écrire" }

    static func current() -> String? { nil }
}
