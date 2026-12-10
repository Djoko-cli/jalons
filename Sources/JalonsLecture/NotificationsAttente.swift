import CloudKit
import Foundation
import JalonsCore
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

/// Ce que la charge d'une notification d'alerte de CloudKit porte : le nom de l'enregistrement `Alerte` et les champs
/// demandés par `desiredKeys` ; un champ absent ou d'un autre type est nil.
public struct NotificationAlerte: Sendable, Equatable {
    public var nom: String
    public var niveau: NiveauAlerte?
    public var nombre: Int?
    public var feuille: String?
    public var titreFeuille: String?
    public var question: String?
    public init(nom: String, niveau: NiveauAlerte?, nombre: Int?, feuille: String?, titreFeuille: String?, question: String?) {
        self.nom = nom
        self.niveau = niveau
        self.nombre = nombre
        self.feuille = feuille
        self.titreFeuille = titreFeuille
        self.question = question
    }
}

/// Ce que l'extension reçoit : une attente (l'ancien abonnement) ou une alerte.
public enum NotificationEntrante: Sendable, Equatable {
    case attente(NotificationAttente)
    case alerte(NotificationAlerte)

    /// La feuille que la notification désigne, pour le toucher.
    public var feuille: String? { nil }
}

/// Ce qu'une notification déjà livrée annonce.
public enum GenreNotification: Sendable, Equatable {
    case attente(String), alerte(String), autre
}

/// Une notification déjà livrée au centre de notifications : son identifiant, son genre et sa date.
public struct NotificationLivree: Sendable, Equatable {
    public var identifiant: String
    public var genre: GenreNotification
    public var date: Date
    public init(identifiant: String, genre: GenreNotification, date: Date) {
        self.identifiant = identifiant
        self.genre = genre
        self.date = date
    }
}

/// Le contenu que l'extension rend : le texte (nil : celui de CloudKit reste) et le niveau (nil : celui de CloudKit reste).
public struct ContenuNotification: Sendable, Equatable {
    public var texte: String?
    public var niveau: NiveauAlerte?
    public init(texte: String?, niveau: NiveauAlerte?) {
        self.texte = texte
        self.niveau = niveau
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

    /// Une notification de requête de l'abonnement aux alertes, avec son enregistrement ; toute autre charge rend nil.
    public static func lireAlerte(_ userInfo: [AnyHashable: Any]) -> NotificationAlerte? { nil }

    /// Une attente d'abord, puis une alerte.
    public static func lireEntrante(_ userInfo: [AnyHashable: Any]) -> NotificationEntrante? { nil }

    /// Le genre d'une notification livrée, d'après sa charge.
    public static func genre(_ userInfo: [AnyHashable: Any]) -> GenreNotification { .autre }

    /// Les identifiants des notifications livrées dont l'attente est résolue. Seulement après une lecture réussie : une
    /// lecture en échec ne retire rien. Une notification de moins d'`ageMinimal` secondes reste, car l'attente qu'elle
    /// annonce peut ne pas être encore dans la lecture qui précède.
    public static func aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String] {
        guard case .lu = lien else { return [] }
        return livrees.filter { livree in
            guard case .attente(let nom) = livree.genre else { return false }
            return etat.attentes[nom] == nil && maintenant.timeIntervalSince(livree.date) > ageMinimal
        }.map(\.identifiant)
    }
}

public enum TexteNotification {
    public static let cle = "ATTENTE_ALERTE"
    public static let cleAlerte = "ALERTE"

    /// Le texte d'une alerte : celui d'une attente pour une seule, « N plans t'attendent — … » au-delà.
    public static func alerte(nombre: Int, titreFeuille: String, question: String) -> String { "" }

    /// La forme de `ATTENTE_ALERTE` dans `Localizable.strings` de l'app : le texte que montre l'extension.
    public static func attente(titreFeuille: String, question: String) -> String {
        "Un plan t'attend — \(titreFeuille) : \(question)"
    }
}

public enum TraitementNotification {
    /// Le contenu pour l'expiration : pure, sans lecture de la zone.
    public static func deSecours(_ notification: NotificationEntrante?) -> ContenuNotification {
        ContenuNotification(texte: nil, niveau: nil)
    }

    /// Le contenu à montrer, après lecture, retrait et rechargement, dans cet ordre.
    public static func traiter(_ entrante: NotificationEntrante?,
                               rafraichir: @escaping @Sendable () async -> RafraichisseurPartage.Resultat,
                               livrees: @escaping @Sendable () async -> [NotificationLivree],
                               retirer: @escaping @Sendable ([String]) async -> Void,
                               rechargerWidgets: @escaping @Sendable () -> Void,
                               horloge: @escaping @Sendable () -> Date,
                               journal: @escaping @Sendable (String, String) -> Void) async -> ContenuNotification {
        // Sans notification d'attente, seuls les widgets se rechargent.
        guard let entrante, case .attente(let notification) = entrante else {
            rechargerWidgets()
            journal("notification", "widgets=recharges")
            return ContenuNotification(texte: nil, niveau: nil)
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
        return ContenuNotification(texte: texte, niveau: nil)
    }
}
