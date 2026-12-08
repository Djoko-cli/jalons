import Foundation

/// La réponse d'APNs à une push, rangée en sept classes. La raison est toujours réduite à `[A-Za-z]`, 40 caractères :
/// aucun texte d'APNs ni aucun jeton n'entre dans un journal.
public enum ReponseAPNs: Sendable, Equatable {
    case acceptee
    case jetonInvalide(String)
    case authentification(String)
    case cle(String)
    case passagere(String)
    case definitive(String)
    case transport(Int)

    /// Le couple (statut, raison) d'APNs rangé dans sa classe ; tout couple inconnu est définitif.
    public static func classer(statut: Int, raison: String?) -> ReponseAPNs {
        let raison = reduire(raison)
        switch (statut, raison) {
        case (200, _):
            return .acceptee
        case (410, _), (400, "BadDeviceToken"), (400, "DeviceTokenNotForTopic"):
            return .jetonInvalide(raison)
        case (403, "ExpiredProviderToken"):
            return .authentification(raison)
        case (403, ""), (403, "InvalidProviderToken"), (403, "BadEnvironmentKeyIdInToken"),
             (403, "MissingProviderToken"), (403, "Forbidden"), (403, "UnrelatedKeyIdInToken"),
             (400, "TopicDisallowed"), (400, "BadTopic"):
            return .cle(raison)
        case (429, _), (500..<600, _), (400, "IdleTimeout"):
            return .passagere(raison)
        default:
            return .definitive(raison)
        }
    }

    /// `classe=jeton raison=Unregistered`, `classe=transport code=-1004` : seulement des lettres, des chiffres et des signes
    /// fixes, jamais le texte brut d'une réponse.
    public var texteJournal: String {
        switch self {
        case .acceptee: return "classe=acceptee"
        case .jetonInvalide(let raison): return Self.ligne("jeton", raison)
        case .authentification(let raison): return Self.ligne("authentification", raison)
        case .cle(let raison): return Self.ligne("cle", raison)
        case .passagere(let raison): return Self.ligne("passagere", raison)
        case .definitive(let raison): return Self.ligne("definitive", raison)
        case .transport(let code): return "classe=transport code=\(code)"
        }
    }

    private static func ligne(_ classe: String, _ raison: String) -> String {
        let propre = reduire(raison)
        return propre.isEmpty ? "classe=\(classe)" : "classe=\(classe) raison=\(propre)"
    }

    /// Les lettres ASCII de la raison, 40 au plus.
    private static func reduire(_ raison: String?) -> String {
        guard let raison else { return "" }
        let lettres = raison.unicodeScalars.filter {
            ($0.value >= 0x41 && $0.value <= 0x5A) || ($0.value >= 0x61 && $0.value <= 0x7A)
        }
        var texte = String.UnicodeScalarView()
        texte.append(contentsOf: lettres.prefix(40))
        return String(texte)
    }
}
