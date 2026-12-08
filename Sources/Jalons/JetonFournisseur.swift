import CryptoKit
import Foundation

/// Le jeton d'authentification d'APNs (JWT ES256), réutilisé tant qu'il est récent.
@MainActor
final class JetonFournisseur {
    init(cle: CleAPNs, equipe: String) {}

    func jeton(maintenant: Date) throws -> String { "" }

    func invalider() {}
}
