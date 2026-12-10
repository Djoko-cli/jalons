import Foundation

/// Une page de changements de la zone : ce qui a changé depuis un jeton, et le jeton à garder.
public struct PageZone: Sendable, Equatable {
    public var modifies: [EnregistrementZone]
    public var supprimes: [String]
    public var ignores: Int
    public var jeton: Data
    public var encore: Bool
    public init(modifies: [EnregistrementZone], supprimes: [String], ignores: Int, jeton: Data, encore: Bool) {
        self.modifies = modifies
        self.supprimes = supprimes
        self.ignores = ignores
        self.jeton = jeton
        self.encore = encore
    }
}

/// Les seules erreurs qu'une source laisse passer. Le texte de `passagere` et de `definitive` est un code d'erreur
/// (jamais un titre, une question ni un chemin) : le modèle l'écrit tel quel au journal.
public enum ErreurLecture: Error, Sendable, Equatable {
    case jetonPerime, zoneAbsente, compteAbsent, passagere(String), definitive(String)
}

/// Le lecteur de la zone. Ne lève que des `ErreurLecture`.
public protocol SourceZone: Sendable {
    func changements(depuis jeton: Data?) async throws -> PageZone
    /// Un compte rendu pour le journal, sans titre ni question.
    func abonner() async throws -> String
    /// Enregistre l'abonnement aux alertes (une notification visible à chaque alerte créée) ; même forme de compte rendu.
    func abonnerAlertes() async throws -> String
    /// Retire l'abonnement aux alertes ; un abonnement déjà absent est un retrait réussi.
    func desabonnerAlertes() async throws -> String
    /// Retire l'ancien abonnement `jalons-attentes` (d'avant les alertes) ; un abonnement déjà absent est un retrait réussi.
    func desabonnerAttentes() async throws -> String
}
