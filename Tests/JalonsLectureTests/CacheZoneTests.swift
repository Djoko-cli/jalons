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

    /// La forme que l'app écrivait avant les alertes : ni clé `alertes` dans l'état, version 1.
    static let ancienEtat = #"{"feuilles":{},"attentes":{"A-1":{"nom":"A-1","feuille":"F-1","titreFeuille":"Feuille inventée","question":"Question inventée ?","depuis":0,"mac":"MAC-1"}}}"#

    @Test func anOldStateWithoutAlertsStillDecodes() throws {
        let etat = try JSONDecoder().decode(EtatZone.self, from: Data(Self.ancienEtat.utf8))
        #expect(etat.alertes.isEmpty)
        #expect(etat.attentes["A-1"]?.titreFeuille == "Feuille inventée")
        // La nouvelle forme se relit à l'identique, alertes comprises.
        var neuf = etat
        neuf.appliquer(modifies: [.alerte(AlerteLue(nom: "alerte-1"))], supprimes: [])
        let encodeur = JSONEncoder()
        #expect(try JSONDecoder().decode(EtatZone.self, from: encodeur.encode(neuf)) == neuf)
    }

    /// Un cache d'avant les alertes ne dit rien des alertes en place, et son jeton ne les rapporterait jamais : il s'écarte,
    /// la zone se relit depuis zéro (sinon toute notification d'alerte serait prise pour effacée).
    @Test func anOldCacheIsSetAsideSoTheZoneIsReadFromScratch() throws {
        try avecDossier { dossier in
            let url = dossier.appendingPathComponent("cache.json")
            let ancien = #"{"version":1,"jeton":"SjE=","luLe":0,"etat":"# + Self.ancienEtat + "}"
            try Data(ancien.utf8).write(to: url)
            #expect(FichierCache.lire(url) == .failure(.autreVersion(1)))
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
