import Foundation

/// La réponse d'APNs à une push, rangée en sept classes. La raison est toujours réduite à `[A-Za-z]`, 40 caractères.
public enum ReponseAPNs: Sendable, Equatable {
    case acceptee
    case jetonInvalide(String)
    case authentification(String)
    case cle(String)
    case passagere(String)
    case definitive(String)
    case transport(Int)

    public static func classer(statut: Int, raison: String?) -> ReponseAPNs {
        .definitive("")
    }

    public var texteJournal: String { "" }
}
