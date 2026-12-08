import Foundation

/// Le réseau de push où une Activité a été créée : le jeton n'est valable que là.
public enum EnvironnementAPNs: String, Codable, Sendable { case development, production }

/// L'état de contenu de l'Activité en direct : ce que la Jalons du Mac calcule, envoie par push, et que l'app iPhone
/// décode. Règle du format : un cas ajouté à `Etape` ou un champ retiré casse les apps déjà installées ; un champ
/// facultatif ajouté ne le fait pas. Aucune `Date` : l'heure du calcul est un `Double` de secondes depuis 1970, pour que
/// les codeurs par défaut (celui d'APNs, celui d'ActivityKit) s'accordent sans stratégie.
public struct EtatSuivi: Codable, Hashable, Sendable {
    public enum Etape: String, Codable, Sendable { case enCours, attend, fini, introuvable, arrete }

    public var etape: Etape
    public var phase: Int
    public var plan: String?
    public var tache: Int
    public var taches: Int
    public var titreTache: String
    public var cochees: Int
    public var cases: Int
    public var calculeLe: Double

    public init(etape: Etape, phase: Int, plan: String?, tache: Int, taches: Int, titreTache: String,
                cochees: Int, cases: Int, calculeLe: Double) {
        self.etape = etape
        self.phase = phase
        self.plan = plan
        self.tache = tache
        self.taches = taches
        self.titreTache = titreTache
        self.cochees = cochees
        self.cases = cases
        self.calculeLe = calculeLe
    }
}

/// La demande d'Activité déposée par l'iPhone : jeton, feuille, Mac, plan, début, environnement et identifiant.
public struct DemandeSuivi: Sendable, Equatable, CustomStringConvertible, CustomReflectable {
    public var jeton: String
    public var feuille: String
    public var mac: String
    public var plan: String
    public var debut: Date
    public var environnement: EnvironnementAPNs
    public var activite: String

    public init(jeton: String, feuille: String, mac: String, plan: String, debut: Date,
                environnement: EnvironnementAPNs, activite: String) {
        self.jeton = jeton
        self.feuille = feuille
        self.mac = mac
        self.plan = plan
        self.debut = debut
        self.environnement = environnement
        self.activite = activite
    }

    /// Le jeton ne sort ni par `print`, ni par l'interpolation, ni par `dump`.
    public var description: String { "DemandeSuivi" }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }

    /// La demande lue dans un enregistrement, ou nil si un champ manque ou est mal formé : jeton hexadécimal minuscule de
    /// longueur paire (16 à 400), feuille préfixée `feuille-`, plan `.md` sans barre, bornes de longueur, environnement connu.
    public static func valide(jeton: String?, feuille: String?, mac: String?, plan: String?, debut: Date?,
                              environnement: String?, activite: String?) -> DemandeSuivi? {
        guard let jeton, let feuille, let mac, let plan, let debut, let environnement, let activite,
              let reseau = EnvironnementAPNs(rawValue: environnement),
              jeton.utf8.count >= 16, jeton.utf8.count <= 400, jeton.utf8.count.isMultiple(of: 2),
              jeton.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x66) }),
              feuille.hasPrefix("feuille-"), feuille.count <= 200,
              !mac.isEmpty, mac.count <= 100,
              plan.hasSuffix(".md"), !plan.contains("/"), plan.count <= 200,
              !activite.isEmpty, activite.count <= 100 else { return nil }
        return DemandeSuivi(jeton: jeton, feuille: feuille, mac: mac, plan: plan, debut: debut, environnement: reseau,
                            activite: activite)
    }
}
