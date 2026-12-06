import CloudKit
import Foundation
import JalonsSnapshot

/// Ce que la charge d'une notification d'attente de CloudKit porte : le nom de l'enregistrement `Attente` et les champs
/// demandés par `desiredKeys`.
public struct NotificationAttente: Sendable, Equatable {
    public var nomAttente: String
    public var feuille: String?
    public var titreFeuille: String?
    public var question: String?
    public init(nomAttente: String, feuille: String?, titreFeuille: String?, question: String?) {
        self.nomAttente = nomAttente
        self.feuille = feuille
        self.titreFeuille = titreFeuille
        self.question = question
    }
}

/// Une notification déjà livrée au centre de notifications : son identifiant, l'attente qu'elle annonce et sa date.
public struct NotificationLivree: Sendable, Equatable {
    public var identifiant: String
    public var nomAttente: String?
    public var date: Date
    public init(identifiant: String, nomAttente: String?, date: Date) {
        self.identifiant = identifiant
        self.nomAttente = nomAttente
        self.date = date
    }
}

public enum NotificationsAttente {
    public static let ageMinimal: TimeInterval = 60

    public static func lire(_ userInfo: [AnyHashable: Any]) -> NotificationAttente? {
        nil
    }

    public static func aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String] {
        []
    }
}

public enum TexteNotification {
    public static let cle = "ATTENTE_ALERTE"

    public static func attente(titreFeuille: String, question: String) -> String {
        ""
    }
}

public enum TraitementNotification {
    /// Le texte à montrer (nil : garder celui de CloudKit), après lecture, retrait et rechargement, dans cet ordre.
    public static func traiter(_ notification: NotificationAttente?,
                               rafraichir: @escaping @Sendable () async -> RafraichisseurPartage.Resultat,
                               livrees: @escaping @Sendable () async -> [NotificationLivree],
                               retirer: @escaping @Sendable ([String]) async -> Void,
                               rechargerWidgets: @escaping @Sendable () -> Void,
                               horloge: @escaping @Sendable () -> Date,
                               journal: @escaping @Sendable (String, String) -> Void) async -> String? {
        nil
    }
}
