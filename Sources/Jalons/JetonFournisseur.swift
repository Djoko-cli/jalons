import CryptoKit
import Foundation

/// Le jeton d'authentification d'APNs (JWT ES256) : réutilisé 50 min, refait ensuite ; après un refus d'APNs
/// (`invalider()`), refait seulement s'il a 20 min ou plus, car APNs refuse un jeton renouvelé trop souvent.
@MainActor
final class JetonFournisseur: CustomStringConvertible, CustomReflectable {
    private static let duree: TimeInterval = 3_000
    private static let ageMinimal: TimeInterval = 1_200

    private let cle: CleAPNs
    private let equipe: String
    private var courant: (texte: String, emisLe: Date)?
    private var invalide = false

    init(cle: CleAPNs, equipe: String) {
        self.cle = cle
        self.equipe = equipe
    }

    func jeton(maintenant: Date) throws -> String {
        if let courant {
            let age = maintenant.timeIntervalSince(courant.emisLe)
            let seuil = invalide ? Self.ageMinimal : Self.duree
            if age >= 0, age < seuil { return courant.texte }
        }
        let texte = try fabriquer(maintenant: maintenant)
        courant = (texte, maintenant)
        invalide = false
        return texte
    }

    /// Ni le jeton ni l'équipe ne sortent par `print`, l'interpolation ou `dump`.
    nonisolated var description: String { "JetonFournisseur" }
    nonisolated var customMirror: Mirror { Mirror(self, children: [], displayStyle: .class) }

    /// APNs a refusé le jeton : le prochain appel en refait un, sans jamais en refaire un avant 20 min.
    func invalider() { invalide = true }

    private func fabriquer(maintenant: Date) throws -> String {
        let entete = try Self.json(["alg": "ES256", "kid": cle.idCle])
        let secondes = Int(maintenant.timeIntervalSince1970.rounded(.down))
        let corps = try Self.json(["iat": secondes, "iss": equipe])
        let entree = "\(Self.base64URL(entete)).\(Self.base64URL(corps))"
        let signature = try cle.privee.signature(for: Data(entree.utf8)).rawRepresentation
        return "\(entree).\(Self.base64URL(signature))"
    }

    private static func json(_ objet: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: objet, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    private static func base64URL(_ donnees: Data) -> String {
        donnees.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
