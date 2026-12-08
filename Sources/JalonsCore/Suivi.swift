import Foundation
import JalonsSnapshot

/// Le suivi d'un plan par l'Activité en direct : constantes et fonctions pures, communes au Mac et à l'iPhone.
public enum Suivi {
    /// 7 h 50 : le Mac termine l'Activité avant la limite d'iOS.
    public static let dureeMaximale: TimeInterval = 28_200
    /// 8 h : la limite d'iOS pour une Activité.
    public static let limiteIOS: TimeInterval = 28_800
    /// Une attente met fin au suivi au bout de 2 minutes.
    public static let attenteMaximale: TimeInterval = 120
    /// Une Activité qui n'a rien reçu depuis une heure se dit ancienne.
    public static let peremption: TimeInterval = 3_600
    /// Une fin reste 15 minutes sur l'écran.
    public static let retrait: TimeInterval = 900
    /// Un état inchangé se renvoie toutes les 20 minutes.
    public static let battement: TimeInterval = 1_200
    public static let longueurTitre = 80
    public static let octetsTitre = 240

    public static func libellePlan(_ nomFichier: String) -> String? { nil }

    public static func etat(_ instantane: RoadmapSnapshot?, plan: String, calculeLe: Date) -> EtatSuivi {
        EtatSuivi(etape: .introuvable, phase: 0, plan: nil, tache: 0, taches: 0, titreTache: "", cochees: 0, cases: 0,
                  calculeLe: 0)
    }

    public static func attenteDepuis(_ instantane: RoadmapSnapshot?, plan: String) -> Date? { nil }

    public static func ligne(_ etat: EtatSuivi) -> String { "" }

    public static func titre(_ texte: String) -> String { "" }

    public static func feuille(_ nom: String, parmi: [RoadmapSnapshot], mac: String) -> RoadmapSnapshot? { nil }
}
