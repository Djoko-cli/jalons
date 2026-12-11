import Foundation

/// La présence de Djoko devant le Mac : absent si la session est verrouillée ou après `seuilAbsence` secondes sans entrée.
public enum Presence: Sendable, Equatable, Codable {
    case devant
    case absent

    public static func evaluer(inactivite: TimeInterval, verrouillee: Bool) -> Presence {
        if verrouillee || inactivite >= DecideurAlertes.seuilAbsence { return .absent }
        return .devant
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

    /// Les règles, dans l'ordre : 1 lecture incomplète, 2 mémoire réduite, 3 aucune attente due, 4 devant (l'alerte en
    /// place se retire ; le dernier son et les attentes annoncées restent), 5 attente neuve, 6 compte qui baisse,
    /// 6 bis aucune alerte en place et des attentes annoncées : réannonce silencieuse, 7 rien. La nouvelle mémoire
    /// porte l'alerte voulue dans `courante`.
    public static func decider(attentes: [AttenteVue], presence: Presence, lectureComplete: Bool,
                               memoire: MemoireAlertes, maintenant: Date) -> MemoireAlertes {
        guard lectureComplete else { return memoire }
        var suivante = memoire
        suivante.annoncees = memoire.annoncees.intersection(attentes.map(\.nom))
        let dues = attentes.filter { estDue($0, maintenant: maintenant) }
        guard let recente = dues.max(by: { ($0.depuis, $0.nom) < ($1.depuis, $1.nom) }) else {
            suivante.courante = nil
            return suivante
        }
        guard presence == .absent else {
            suivante.courante = nil
            return suivante
        }
        let neuves = dues.filter { !suivante.annoncees.contains($0.nom) }
        if !neuves.isEmpty {
            let sonore = suivante.derniereSonore.map { maintenant.timeIntervalSince($0) >= intervalleSonore } ?? true
            suivante.courante = alerte(recente, nombre: dues.count, niveau: sonore ? .actif : .passif,
                                       maintenant: maintenant)
            suivante.annoncees.formUnion(dues.map(\.nom))
            if sonore { suivante.derniereSonore = maintenant }
        } else if let courante = suivante.courante, courante.nombre != dues.count || !courante.designe(recente) {
            suivante.courante = alerte(recente, nombre: dues.count, niveau: .passif, maintenant: maintenant)
        } else if suivante.courante == nil {
            // Repartie après un retour : ce qui attend encore, déjà annoncé, se réannonce en silence (D10).
            suivante.courante = alerte(recente, nombre: dues.count, niveau: .passif, maintenant: maintenant)
        }
        return suivante
    }

    /// Absent, le plus proche instant où une attente encore jeune devient due ; nil sinon. Aucun rappel n'est minuté.
    public static func prochainInstant(attentes: [AttenteVue], presence: Presence, memoire: MemoireAlertes,
                                       maintenant: Date) -> Date? {
        guard presence == .absent else { return nil }
        return attentes.filter { !estDue($0, maintenant: maintenant) }.map { $0.depuis.addingTimeInterval(dureeMinimale) }.min()
    }

    private static func estDue(_ attente: AttenteVue, maintenant: Date) -> Bool {
        maintenant.timeIntervalSince(attente.depuis) >= dureeMinimale
    }

    private static func alerte(_ attente: AttenteVue, nombre: Int, niveau: NiveauAlerte, maintenant: Date) -> AlerteVoulue {
        AlerteVoulue(nom: RecordNaming.alerte(creeeLe: maintenant), niveau: niveau, nombre: nombre,
                     feuille: attente.feuille, titreFeuille: attente.titreFeuille, question: attente.question,
                     depuis: attente.depuis)
    }
}

extension AlerteVoulue {
    /// Vrai quand l'alerte parle de cette attente : même moment, même feuille, même question.
    fileprivate func designe(_ attente: AttenteVue) -> Bool {
        depuis == attente.depuis && feuille == attente.feuille && titreFeuille == attente.titreFeuille
            && question == attente.question
    }
}
