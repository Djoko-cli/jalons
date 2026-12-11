import Foundation

/// Ce que l'app garde sur disque entre deux lancements : l'état de la zone et le jeton qui y mène.
public struct CacheZone: Codable, Sendable, Equatable {
    /// 2 : l'état porte les alertes en place. Un cache de la version 1 s'écarte (zone relue depuis zéro) : son jeton ne rapporterait
    /// jamais les alertes déjà publiées.
    public static let versionActuelle = 2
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
    private struct EnTete: Decodable { let version: Int }

    /// La version se lit d'abord : un cache d'une autre version peut avoir une forme que ce code ne sait plus décoder.
    public static func lire(_ url: URL) -> Result<CacheZone, ErreurCache> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .failure(.absent) }
        guard let donnees = try? Data(contentsOf: url) else { return .failure(.illisible) }
        guard let entete = try? JSONDecoder().decode(EnTete.self, from: donnees) else { return .failure(.illisible) }
        guard entete.version == CacheZone.versionActuelle else { return .failure(.autreVersion(entete.version)) }
        guard let cache = try? JSONDecoder().decode(CacheZone.self, from: donnees) else { return .failure(.illisible) }
        return .success(cache)
    }

    /// Écriture atomique : un fichier provisoire, puis un renommage. Le dossier est créé au besoin.
    public static func ecrire(_ cache: CacheZone, vers url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encodeur = JSONEncoder()
        encodeur.outputFormatting = [.sortedKeys]
        try encodeur.encode(cache).write(to: url, options: .atomic)
    }
}
