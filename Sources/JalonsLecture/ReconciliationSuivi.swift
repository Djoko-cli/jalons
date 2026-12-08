import Foundation
import JalonsSnapshot

/// Une Activité en cours, vue par la réconciliation.
public struct ActiviteVue: Sendable, Equatable {
    public var id: String
    public var feuille: String
    public var plan: String
    public var aUnJeton: Bool
    public var debut: Date
    public var etatPublie: EtatSuivi?

    public init(id: String, feuille: String, plan: String, aUnJeton: Bool, debut: Date, etatPublie: EtatSuivi?) {
        self.id = id
        self.feuille = feuille
        self.plan = plan
        self.aUnJeton = aUnJeton
        self.debut = debut
        self.etatPublie = etatPublie
    }
}

public enum ActionSuivi: Sendable, Equatable {
    case terminer(id: String, immediate: Bool), deposer(id: String), retirer
}

public enum ReconciliationSuivi {
    public static func reglageActif(_ valeur: Any?) -> Bool { true }

    public static func actions(reglage: Bool, activites: [ActiviteVue], depot: String?, maintenant: Date) -> [ActionSuivi] { [] }

    public static func surFin(_ finie: String, enCours: [ActiviteVue]) -> ActionSuivi? { nil }
}
