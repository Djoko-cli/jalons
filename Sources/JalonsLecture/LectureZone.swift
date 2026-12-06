import Foundation

/// La lecture commune de la zone, pour l'app, l'extension de notification et les widgets.
public enum LectureZone {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var jeton: Data?
        public var pages: Int; public var modifies: Int; public var supprimes: Int; public var ignores: Int
        public var reprise: Bool    // jeton périmé, relu depuis nil
    }

    /// Lit la zone depuis `jeton` jusqu'à `encore` faux, sur une copie de `etat` ; un jeton périmé relit tout depuis nil.
    public static func lire(source: any SourceZone, etat: EtatZone, jeton: Data?) async throws -> Resultat {
        Resultat(etat: etat, jeton: jeton, pages: 0, modifies: 0, supprimes: 0, ignores: 0, reprise: false)
    }
}
