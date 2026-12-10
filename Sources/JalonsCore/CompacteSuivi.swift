import Foundation
import JalonsSnapshot

extension Suivi {
    /// Ce que montre la Dynamic Island compacte, à droite.
    public enum Compacte: Sendable, Equatable {
        /// Le signe de la ligne de l'état (attente, fin, plan introuvable).
        case signeDeLigne
        /// Le triangle d'avertissement seul, à la place du signe : une attente ancienne.
        case triangle
        /// Le compteur « 5/9 », précédé du triangle et en orange quand l'Activité est ancienne.
        case compteur(triangle: Bool, orange: Bool)
    }

    public static func compacte(etape: EtatSuivi.Etape, ancienne: Bool) -> Compacte {
        switch etape {
        case .enCours, .arrete: .compteur(triangle: ancienne, orange: ancienne)
        case .attend, .fini, .introuvable: .signeDeLigne
        }
    }
}
