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
    public var feuille: String? {
        switch self {
        case .attente(let attente): attente.feuille
        case .alerte(let alerte): alerte.feuille
        }
    }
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
    /// Une attente de cet âge ou plus garde l'alerte (strict en dessous : 119 s ne la garde pas).
    public static let ageAttenteDue: TimeInterval = 120

    /// Une notification de requête de l'abonnement `abonnement`, avec son enregistrement ; toute autre charge rend nil.
    private static func requete(_ userInfo: [AnyHashable: Any], abonnement: String) -> CKQueryNotification? {
        guard let requete = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKQueryNotification,
              requete.subscriptionID == abonnement, requete.recordID != nil else { return nil }
        return requete
    }

    /// Une notification de requête de l'ancien abonnement aux attentes, avec son enregistrement ; toute autre charge rend nil.
    /// Les champs viennent de `recordFields` (les `desiredKeys` de l'abonnement) : un champ absent ou d'un autre type est nil.
    public static func lire(_ userInfo: [AnyHashable: Any]) -> NotificationAttente? {
        guard let requete = requete(userInfo, abonnement: CloudKitSourceZone.abonnementAttentesID),
              let enregistrement = requete.recordID else { return nil }
        let champs = requete.recordFields ?? [:]
        return NotificationAttente(nomAttente: enregistrement.recordName,
                                   feuille: champs[CloudSchema.Attente.feuille] as? String,
                                   titreFeuille: champs[CloudSchema.Attente.titreFeuille] as? String,
                                   question: champs[CloudSchema.Attente.question] as? String)
    }

    /// Une notification de requête de l'abonnement aux alertes, avec son enregistrement ; toute autre charge rend nil.
    /// Un champ absent ou d'un autre type est nil, comme pour une attente ; un niveau inconnu aussi.
    public static func lireAlerte(_ userInfo: [AnyHashable: Any]) -> NotificationAlerte? {
        guard let requete = requete(userInfo, abonnement: CloudKitSourceZone.abonnementAlertesID),
              let enregistrement = requete.recordID else { return nil }
        let champs = requete.recordFields ?? [:]
        return NotificationAlerte(nom: enregistrement.recordName,
                                  niveau: (champs[CloudSchema.Alerte.niveau] as? String).flatMap(NiveauAlerte.init(rawValue:)),
                                  nombre: champs[CloudSchema.Alerte.nombre] as? Int,
                                  feuille: champs[CloudSchema.Alerte.feuille] as? String,
                                  titreFeuille: champs[CloudSchema.Alerte.titreFeuille] as? String,
                                  question: champs[CloudSchema.Alerte.question] as? String)
    }

    /// Une attente d'abord (l'ancien abonnement), puis une alerte.
    public static func lireEntrante(_ userInfo: [AnyHashable: Any]) -> NotificationEntrante? {
        if let attente = lire(userInfo) { return .attente(attente) }
        if let alerte = lireAlerte(userInfo) { return .alerte(alerte) }
        return nil
    }

    /// Le genre d'une notification livrée, d'après sa charge.
    public static func genre(_ userInfo: [AnyHashable: Any]) -> GenreNotification {
        switch lireEntrante(userInfo) {
        case .attente(let attente)?: .attente(attente.nomAttente)
        case .alerte(let alerte)?: .alerte(alerte.nom)
        case nil: .autre
        }
    }

    /// L'instant de création d'une alerte livrée, d'après son nom ; nil pour une autre notification ou un nom illisible.
    static func creation(_ livree: NotificationLivree) -> Date? {
        guard case .alerte(let nom) = livree.genre else { return nil }
        return RecordNaming.instantCreation(alerte: nom)
    }

    /// Les identifiants des notifications livrées à retirer. Seulement après une lecture réussie : une lecture en échec ne
    /// retire rien.
    /// - Une attente (l'ancien abonnement) se retire quand elle est résolue, et que la notification a plus d'`ageMinimal`
    ///   secondes : l'attente qu'elle annonce peut ne pas être encore dans la lecture qui précède.
    /// - Une alerte se retire quand une plus récente est livrée, ou quand son enregistrement n'est plus dans la zone (le Mac
    ///   l'a effacée, par exemple au retour devant lui) et qu'elle a été créée il y a plus d'`ageMinimal` secondes (l'instant que
    ///   porte son nom, sinon sa date de livraison) : une alerte neuve peut arriver avant que la lecture la voie. La plus
    ///   récente, présente dans la zone, se retire encore quand aucune attente n'a `ageAttenteDue` secondes ou plus, et qu'elle
    ///   a plus d'`ageMinimal` secondes.
    /// - Une notification d'un autre genre reste.
    public static func aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String] {
        guard case .lu = lien else { return [] }
        // La plus récente se juge à l'instant de création que porte le nom ; la date de livraison ne sert que si un nom ne se lit pas.
        let alertes = livrees.filter { if case .alerte = $0.genre { true } else { false } }
        let parCreation = alertes.allSatisfy { creation($0) != nil }
        let plusRecente = alertes.max(by: { parCreation ? creation($0)! < creation($1)! : $0.date < $1.date })?.identifiant
        let uneAttenteDure = etat.attentes.values.contains { maintenant.timeIntervalSince($0.depuis) >= ageAttenteDue }
        return livrees.filter { livree in
            let ancienne = maintenant.timeIntervalSince(livree.date) > ageMinimal
            switch livree.genre {
            case .attente(let nom): return etat.attentes[nom] == nil && ancienne
            case .alerte(let nom):
                let creee = RecordNaming.instantCreation(alerte: nom) ?? livree.date
                let effacee = etat.alertes[nom] == nil && maintenant.timeIntervalSince(creee) > ageMinimal
                return livree.identifiant != plusRecente || effacee || (!uneAttenteDure && ancienne)
            case .autre: return false
            }
        }.map(\.identifiant)
    }
}

public enum TexteNotification {
    public static let cle = "ATTENTE_ALERTE"
    public static let cleAlerte = "ALERTE"

    /// La forme de `ATTENTE_ALERTE` dans `Localizable.strings` de l'app : le texte que montre l'extension.
    public static func attente(titreFeuille: String, question: String) -> String {
        "Un plan vous attend — \(titreFeuille) : \(question)"
    }

    /// Le texte d'une alerte : celui d'une attente pour une seule, « N plans vous attendent — … » au-delà.
    public static func alerte(nombre: Int, titreFeuille: String, question: String) -> String {
        nombre <= 1 ? attente(titreFeuille: titreFeuille, question: question)
            : "\(nombre) plans vous attendent — \(titreFeuille) : \(question)"
    }
}

public enum TraitementNotification {
    /// Le contenu pour l'expiration : pure, sans lecture de la zone. Le texte vient des champs lus (nil : celui de CloudKit
    /// reste) ; le niveau, d'une alerte seulement (nil : celui de CloudKit reste).
    public static func deSecours(_ notification: NotificationEntrante?) -> ContenuNotification {
        switch notification {
        case .attente(let attente)?:
            guard let titre = attente.titreFeuille, let question = attente.question else {
                return ContenuNotification(texte: nil, niveau: nil)
            }
            return ContenuNotification(texte: TexteNotification.attente(titreFeuille: titre, question: question), niveau: nil)
        case .alerte(let alerte)?:
            guard let nombre = alerte.nombre, let titre = alerte.titreFeuille, let question = alerte.question else {
                return ContenuNotification(texte: nil, niveau: alerte.niveau)
            }
            return ContenuNotification(texte: TexteNotification.alerte(nombre: nombre, titreFeuille: titre, question: question),
                                       niveau: alerte.niveau)
        case nil:
            return ContenuNotification(texte: nil, niveau: nil)
        }
    }

    /// Le contenu à montrer, après lecture, retrait et rechargement, dans cet ordre. Une alerte entrante retire les alertes déjà
    /// livrées qui ont été créées avant elle (toutes, si un nom ne se lit pas), après une lecture réussie seulement.
    public static func traiter(_ entrante: NotificationEntrante?,
                               rafraichir: @escaping @Sendable () async -> RafraichisseurPartage.Resultat,
                               livrees: @escaping @Sendable () async -> [NotificationLivree],
                               retirer: @escaping @Sendable ([String]) async -> Void,
                               rechargerWidgets: @escaping @Sendable () -> Void,
                               horloge: @escaping @Sendable () -> Date,
                               journal: @escaping @Sendable (String, String) -> Void) async -> ContenuNotification {
        // Sans notification d'attente ni d'alerte, seuls les widgets se rechargent.
        guard let entrante else {
            rechargerWidgets()
            journal("notification", "widgets=recharges")
            return deSecours(nil)
        }
        let contenu = deSecours(entrante)
        let champs = contenu.texte == nil ? "non" : "oui"
        switch entrante {
        case .attente(let attente): journal("notification", "attente=\(attente.nomAttente) champs=\(champs)")
        case .alerte(let alerte):
            journal("notification", "alerte=\(alerte.nom) niveau=\(alerte.niveau?.rawValue ?? "inconnu") champs=\(champs)")
        }
        let lu = await rafraichir()
        let presentes = await livrees()
        var retraits = NotificationsAttente.aRetirer(presentes, etat: lu.etat, lien: lu.lien, maintenant: horloge())
        // L'entrante ne retire que les alertes créées avant elle : deux passages qui se chevauchent ne retirent pas la plus récente.
        if case .alerte(let alerte) = entrante, case .lu = lu.lien {
            let instantEntrant = RecordNaming.instantCreation(alerte: alerte.nom)
            for livree in presentes where !retraits.contains(livree.identifiant) {
                guard case .alerte = livree.genre else { continue }
                if let entrant = instantEntrant, let creee = NotificationsAttente.creation(livree), creee >= entrant { continue }
                retraits.append(livree.identifiant)
            }
        }
        await retirer(retraits)
        journal("retrait", "nombre=\(retraits.count)")
        rechargerWidgets()
        journal("notification", "widgets=recharges")
        return contenu
    }
}
