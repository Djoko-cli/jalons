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

    /// Une notification de requête de l'abonnement aux attentes, avec son enregistrement ; toute autre charge rend nil.
    /// Les champs viennent de `recordFields` (les `desiredKeys` de l'abonnement) : un champ absent ou d'un autre type est nil.
    public static func lire(_ userInfo: [AnyHashable: Any]) -> NotificationAttente? {
        guard let requete = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKQueryNotification,
              requete.subscriptionID == CloudKitSourceZone.abonnementAttentesID,
              let enregistrement = requete.recordID else { return nil }
        let champs = requete.recordFields ?? [:]
        return NotificationAttente(nomAttente: enregistrement.recordName,
                                   feuille: champs[CloudSchema.Attente.feuille] as? String,
                                   titreFeuille: champs[CloudSchema.Attente.titreFeuille] as? String,
                                   question: champs[CloudSchema.Attente.question] as? String)
    }

    /// Les identifiants des notifications livrées dont l'attente est résolue. Seulement après une lecture réussie : une
    /// lecture en échec ne retire rien. Une notification de moins d'`ageMinimal` secondes reste, car l'attente qu'elle
    /// annonce peut ne pas être encore dans la lecture qui précède.
    public static func aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String] {
        guard case .lu = lien else { return [] }
        return livrees.filter { livree in
            guard let nom = livree.nomAttente else { return false }
            return etat.attentes[nom] == nil && maintenant.timeIntervalSince(livree.date) > ageMinimal
        }.map(\.identifiant)
    }
}

public enum TexteNotification {
    public static let cle = "ATTENTE_ALERTE"

    /// La forme de `ATTENTE_ALERTE` dans `Localizable.strings` de l'app : le texte que montre l'extension.
    public static func attente(titreFeuille: String, question: String) -> String {
        "Un plan t'attend — \(titreFeuille) : \(question)"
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
        // Sans notification d'attente, seuls les widgets se rechargent.
        guard let notification else {
            rechargerWidgets()
            journal("notification", "widgets=recharges")
            return nil
        }
        var texte: String?
        if let titre = notification.titreFeuille, let question = notification.question {
            texte = TexteNotification.attente(titreFeuille: titre, question: question)
        }
        journal("notification", "attente=\(notification.nomAttente) champs=\(texte == nil ? "non" : "oui")")
        let lu = await rafraichir()
        let presentes = await livrees()
        let retraits = NotificationsAttente.aRetirer(presentes, etat: lu.etat, lien: lu.lien, maintenant: horloge())
        await retirer(retraits)
        journal("retrait", "nombre=\(retraits.count)")
        rechargerWidgets()
        journal("notification", "widgets=recharges")
        return texte
    }
}
