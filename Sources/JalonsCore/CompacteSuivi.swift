import Foundation
import JalonsSnapshot

extension Suivi {
    /// Ce que montre la Dynamic Island compacte, à droite. La dépliée garde le signe de la ligne pour une attente ancienne : elle dit
    /// l'ancienneté par l'heure.
    public enum Compacte: Sendable, Equatable {
        /// Le signe de la ligne de l'état (attente, fin, plan introuvable).
        case signeDeLigne
        /// Le triangle d'avertissement seul, à la place du signe : une attente ancienne.
        case triangle
        /// Le compteur « 5/9 », précédé du triangle et en orange quand l'Activité est ancienne.
        case compteur(triangle: Bool, orange: Bool)
    }

    /// L'heure du Mac d'une Activité : celle de l'état, avec sa date un autre jour (la forme commune, `Wording.heureDatee`).
    public static func heureDuMac(_ etat: EtatSuivi, maintenant: Date, fuseau: TimeZone) -> String {
        Wording.heureDatee(Date(timeIntervalSince1970: etat.calculeLe), maintenant: maintenant, fuseau: fuseau)
    }

    /// Une attente ancienne ne se dit pas par le signe violet seul : le triangle le remplace (même largeur), comme dans la
    /// minimale. Les autres états gardent leur signe ; le compteur porte le triangle et l'orange.
    public static func compacte(etape: EtatSuivi.Etape, ancienne: Bool) -> Compacte {
        switch etape {
        case .enCours, .arrete: .compteur(triangle: ancienne, orange: ancienne)
        case .attend: ancienne ? .triangle : .signeDeLigne
        case .fini, .introuvable: .signeDeLigne
        }
    }
}
