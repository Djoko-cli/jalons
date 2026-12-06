import Foundation
import Testing
@testable import JalonsLecture

@Suite struct CacheZoneTests {
    func avecDossier(_ corps: (URL) throws -> Void) throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-cache-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        try corps(dossier)
    }

    @Test func theCacheIsWrittenAtomicallyAndReadBack() throws {
        try avecDossier { dossier in
            let url = dossier.appendingPathComponent("sous/dossier/cache.json")
            let feuille = Temoin.feuille("F-A")
            let premier = CacheZone(etat: Temoin.etat([feuille], attentes: [Temoin.attenteLue("A-1", feuille: "F-A")]),
                                    jeton: Data("J1".utf8), luLe: Temoin.date(12, 4, 16, 5))
            try FichierCache.ecrire(premier, vers: url)
            #expect(FichierCache.lire(url) == .success(premier))

            let second = CacheZone(etat: Temoin.etat([Temoin.feuille("F-B")]), jeton: nil, luLe: nil)
            try FichierCache.ecrire(second, vers: url)
            #expect(FichierCache.lire(url) == .success(second))
            // Une écriture atomique ne laisse aucun fichier provisoire à côté du cache.
            let restes = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
            #expect(restes == ["cache.json"])
        }
    }

    @Test func aMissingFileIsAbsent() throws {
        try avecDossier { dossier in
            #expect(FichierCache.lire(dossier.appendingPathComponent("rien.json")) == .failure(.absent))
        }
    }

    @Test func garbageIsUnreadableAndAnotherVersionIsNamed() throws {
        try avecDossier { dossier in
            let url = dossier.appendingPathComponent("cache.json")
            try Data("pas du json".utf8).write(to: url)
            #expect(FichierCache.lire(url) == .failure(.illisible))
            // Une version future peut avoir une forme que nous ne savons plus lire : la version se lit d'abord.
            try Data(#"{"version": 99, "autre": true}"#.utf8).write(to: url)
            #expect(FichierCache.lire(url) == .failure(.autreVersion(99)))
            try Data(#"{"version": 1}"#.utf8).write(to: url)
            #expect(FichierCache.lire(url) == .failure(.illisible))
        }
    }
}
