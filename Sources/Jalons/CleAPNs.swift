import CryptoKit
import Foundation
import Security

/// La clé d'authentification d'APNs. Elle ne se montre ni par `description` ni par `dump`.
struct CleAPNs: Sendable, CustomStringConvertible, CustomReflectable {
    let idCle: String
    let privee: P256.Signing.PrivateKey
    let empreinteFichier: Date?

    init(idCle: String, privee: P256.Signing.PrivateKey, empreinteFichier: Date? = nil) {
        self.idCle = idCle
        self.privee = privee
        self.empreinteFichier = empreinteFichier
    }

    static let dossierStandard: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Jalons/APNs", isDirectory: true)

    static func charger(dossier: URL) -> Result<CleAPNs, ProblemeCle> {
        .failure(.absente)
    }

    var description: String { "" }
    var customMirror: Mirror { Mirror(self, children: ["idCle": idCle]) }
}

enum ProblemeCle: Error, Equatable, Sendable { case absente, plusieurs(Int), droits, illisible }

enum EquipeSignature {
    static func lire() -> String? { nil }
    static func equipe(infos: [String: Any]) -> String? { nil }
}
