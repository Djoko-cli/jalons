import Foundation

/// Ce que l'app garde sur disque entre deux lancements : l'état de la zone et le jeton qui y mène.
public struct CacheZone: Codable, Sendable, Equatable {
    public static let versionActuelle = 1
    public var version: Int
    public var etat: EtatZone
    public var jeton: Data?
    public var luLe: Date?
    public init(etat: EtatZone, jeton: Data?, luLe: Date?, version: Int = CacheZone.versionActuelle) {
        self.version = version
        self.etat = etat
        self.jeton = jeton
        self.luLe = luLe
    }
}

public enum ErreurCache: Error, Sendable, Equatable { case absent, illisible, autreVersion(Int) }

public enum FichierCache {
    public static func lire(_ url: URL) -> Result<CacheZone, ErreurCache> {
        .failure(.absent)
    }

    public static func ecrire(_ cache: CacheZone, vers url: URL) throws {
    }
}
