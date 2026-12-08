import Foundation
import JalonsSnapshot

/// L'écriture de la demande d'Activité dans la zone iCloud : un seul enregistrement `suivi`, que l'iPhone dépose et retire.
/// Séparé de `SourceZone`, qui reste en lecture seule. Ne lève que des `ErreurLecture` (texte `clé=valeur`, jamais le jeton).
public protocol DepotZone: Sendable {
    /// Écrit la demande ; une écriture idempotente.
    func deposerSuivi(_ demande: DemandeSuivi) async throws
    /// Efface la demande ; une demande déjà absente est un retrait réussi.
    func retirerSuivi() async throws
}
