import Foundation

/// La présence de Djoko devant le Mac : absent si la session est verrouillée ou après `seuilAbsence` secondes sans entrée.
public enum Presence: Sendable, Equatable, Codable {
    case devant
    case absent

    public static func evaluer(inactivite: TimeInterval, verrouillee: Bool) -> Presence {
        .devant
    }
}

/// Une attente telle que la publication la porte : de quoi décider et de quoi rédiger l'alerte.
public struct AttenteVue: Sendable, Equatable {
    public let nom: String
    public let feuille: String
    public let titreFeuille: String
    public let question: String
    public let depuis: Date

    public init(nom: String, feuille: String, titreFeuille: String, question: String, depuis: Date) {
        self.nom = nom
        self.feuille = feuille
        self.titreFeuille = titreFeuille
        self.question = question
        self.depuis = depuis
    }
}

public enum NiveauAlerte: String, Sendable, Codable {
    case actif
    case passif
}

/// L'alerte que l'iPhone doit montrer : son nom est celui de l'enregistrement `Alerte`, le reste décrit la plus récente
/// des attentes dues.
public struct AlerteVoulue: Sendable, Equatable, Codable {
    public let nom: String
    public let niveau: NiveauAlerte
    public let nombre: Int
    public let feuille: String
    public let titreFeuille: String
    public let question: String
    public let depuis: Date

    public init(nom: String, niveau: NiveauAlerte, nombre: Int, feuille: String, titreFeuille: String,
                question: String, depuis: Date) {
        self.nom = nom
        self.niveau = niveau
        self.nombre = nombre
        self.feuille = feuille
        self.titreFeuille = titreFeuille
        self.question = question
        self.depuis = depuis
    }
}

/// Ce que le Mac retient d'une lecture à l'autre ; rangée dans les réglages, relue au départ.
public struct MemoireAlertes: Sendable, Equatable, Codable {
    public var annoncees: Set<String>
    public var derniereSonore: Date?
    public var courante: AlerteVoulue?

    public init(annoncees: Set<String> = [], derniereSonore: Date? = nil, courante: AlerteVoulue? = nil) {
        self.annoncees = annoncees
        self.derniereSonore = derniereSonore
        self.courante = courante
    }
}

public enum DecideurAlertes {
    /// Secondes sans entrée à partir desquelles Djoko est absent.
    public static let seuilAbsence: TimeInterval = 300
    /// Âge à partir duquel une attente est due.
    public static let dureeMinimale: TimeInterval = 120
    /// Délai minimal entre deux alertes sonores.
    public static let intervalleSonore: TimeInterval = 900

    public static func decider(attentes: [AttenteVue], presence: Presence, lectureComplete: Bool,
                               memoire: MemoireAlertes, maintenant: Date) -> MemoireAlertes {
        memoire
    }

    public static func prochainInstant(attentes: [AttenteVue], presence: Presence, memoire: MemoireAlertes,
                                       maintenant: Date) -> Date? {
        nil
    }
}
