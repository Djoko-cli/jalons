import Foundation
import JalonsCore
import JalonsSnapshot

/// Une attente affichée : l'en-tête (« T'attend depuis 3 j ») et le détail de l'instantané.
public struct AttenteAffichee: Sendable, Equatable, Identifiable {
    public var id: String
    public var type: WaitKind
    public var enTete: String
    public var detail: String
}

/// Le renvoi vers la feuille du dépôt qui porte les attentes : `nomCible` est un nom d'enregistrement, jamais une clé.
public struct Renvoi: Sendable, Equatable {
    public var texte: String
    public var type: WaitKind
    public var nomCible: String
}

public struct EtapeAffichee: Sendable, Equatable {
    public var libelle: String
    public var etat: StepState
}

public struct TacheAffichee: Sendable, Equatable {
    public var libelle: String
    public var etat: TaskState
    public var compte: String?
    public var estSuivante: Bool
    public var etapes: [EtapeAffichee]
    public var depliee: Bool
}

public struct PlanAffiche: Sendable, Equatable {
    public var titre: String
    public var copie: String?
    public var aideCopie: String?
    public var montreTitre: Bool
    public var attentes: [AttenteAffichee]
    public var taches: [TacheAffichee]
}

public struct PhaseAffichee: Sendable, Equatable, Identifiable {
    /// Le numéro de la phase.
    public var id: Int
    public var titre: String
    public var etat: PhaseState
    public var avancement: Double
    public var sousTitre: String
    public var sousTitreAvertit: Bool
    public var depliee: Bool
    public var typesAttente: [WaitKind]
    public var sessionsQuiAttendent: String?
    public var plans: [PlanAffiche]
    public var plansIllisibles: [String]
}

public struct Frise: Sendable, Equatable {
    public var titre: String
    public var avancement: Double
    public var finie: Bool
    public var resume: String
    public var lignePhases: String?
    public var attentes: [AttenteAffichee]
    public var renvoi: Renvoi?
    public var echec: String?
    public var phases: [PhaseAffichee]
    public var avis: [String]
    public var avertissements: [String]
    public var pied: Pied
}

extension Lecture {
    public static func frise(_ instantane: RoadmapSnapshot, mac: String, publieLe: Date, lien: Lien, maintenant: Date,
                             fuseau: TimeZone = .current) -> Frise {
        Frise(titre: "", avancement: 0, finie: false, resume: "", lignePhases: nil, attentes: [], renvoi: nil, echec: nil,
              phases: [], avis: [], avertissements: [], pied: Pied(texte: "", avertit: false))
    }
}
