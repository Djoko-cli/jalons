import Foundation

/// Le rafraîchissement du cache partagé, le même pour l'app, l'extension de notification et les widgets.
public enum RafraichisseurPartage {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var lien: Lien
        public var lu: Bool       // une lecture d'iCloud a été faite et réussie
        public var change: Bool   // l'état a changé
    }

    public static func rafraichir(source: any SourceZone, fichier: URL, ageMinimal: TimeInterval, delai: Double,
                                  horloge: @escaping @Sendable () -> Date,
                                  journal: @escaping @Sendable (String, String) -> Void) async -> Resultat {
        Resultat(etat: EtatZone(), lien: .jamaisLu, lu: false, change: false)
    }
}
