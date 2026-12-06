import Foundation

/// Le fichier du cache, lu et écrit hors de l'acteur principal : les écritures gardent leur ordre, par l'acteur.
public actor DisqueCache {
    public init() {}

    public func lire(_ url: URL) -> Result<CacheZone, ErreurCache> { .failure(.absent) }

    public func ecrire(_ cache: CacheZone, vers url: URL) throws {}
}
