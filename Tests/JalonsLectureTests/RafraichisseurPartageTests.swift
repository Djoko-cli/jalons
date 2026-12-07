import Foundation
import Testing
@testable import JalonsLecture

/// Rend le résultat de `travail`, ou nil au bout de `secondes` : le perdant n'est pas attendu, pour qu'un rafraîchissement
/// qui ne rend jamais la main fasse échouer le test au lieu de le suspendre.
func avecButoir<T: Sendable>(_ secondes: Double, _ travail: @escaping @Sendable () async -> T) async -> T? {
    let (flux, suite) = AsyncStream.makeStream(of: T?.self)
    let tache = Task { suite.yield(await travail()) }
    let butoir = Task {
        try? await Task.sleep(for: .seconds(secondes))
        suite.yield(nil)
    }
    defer { tache.cancel(); butoir.cancel() }
    for await resultat in flux { return resultat }
    return nil
}

@Suite(.timeLimit(.minutes(1))) struct RafraichisseurPartageTests {
    /// L'horloge est figée : l'âge d'un fichier se pose par rapport à elle.
    static let maintenant = Temoin.date(12, 4, 16, 15)
    static let luCache = Temoin.date(12, 4, 16, 10)

    static func jeton(_ texte: String) -> Data { Data(texte.utf8) }
    static func feuille(_ nom: String, _ titre: String) -> FeuilleLue {
        Temoin.feuille(nom, publieLe: Temoin.date(12, 4, 16, 5), instantane: Temoin.instantane(cle: nom, titre: titre))
    }

    /// Une page de changements : les feuilles modifiées et le jeton qui suit.
    static func page(_ feuilles: [FeuilleLue], jeton: String) -> SourceFactice.Reponse {
        .page(PageZone(modifies: feuilles.map(EnregistrementZone.feuille), supprimes: [], ignores: 0, jeton: Data(jeton.utf8), encore: false))
    }

    static let a = feuille("F-A", "Feuille A")
    static let aModifiee = feuille("F-A", "Feuille A bis")
    static let b = feuille("F-B", "Feuille B")

    func avecDossier(_ corps: (URL) async throws -> Void) async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-partage-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        try await corps(dossier)
    }

    /// Écrit un cache et date le fichier de `age` secondes avant l'horloge figée.
    @discardableResult
    func semer(_ dossier: URL, _ etat: EtatZone, jeton: String?, age: TimeInterval = 3600) throws -> URL {
        let url = dossier.appendingPathComponent("cache.json")
        try FichierCache.ecrire(CacheZone(etat: etat, jeton: jeton.map { Self.jeton($0) }, luLe: Self.luCache), vers: url)
        try FileManager.default.setAttributes([.modificationDate: Self.maintenant.addingTimeInterval(-age)], ofItemAtPath: url.path)
        return url
    }

    func modification(_ url: URL) throws -> Date {
        try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
    }

    func rafraichir(_ source: SourceFactice, _ fichier: URL, ageMinimal: TimeInterval = 120, delai: Double = 5,
                    journal: JournalTemoin = JournalTemoin()) async -> RafraichisseurPartage.Resultat {
        await RafraichisseurPartage.rafraichir(source: source, fichier: fichier, ageMinimal: ageMinimal, delai: delai,
                                               horloge: { Self.maintenant }, journal: { journal.ecrire($0, $1) })
    }

    // MARK: - La lecture

    @Test func aSharedRefreshReadsFromTheCachedToken() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([Self.page([Self.aModifiee], jeton: "J1")])
            let resultat = await rafraichir(source, fichier)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J0")])
            #expect(resultat.etat == Temoin.etat([Self.aModifiee]))
            #expect(resultat.lien == .lu(Self.maintenant))
            #expect(resultat.lu)
            #expect(resultat.change)
        }
    }

    @Test func aFreshCacheIsNotReadAgain() async throws {
        try await avecDossier { dossier in
            let etat = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etat, jeton: "J0", age: 30)
            let avant = try Data(contentsOf: fichier)
            let source = SourceFactice([Self.page([Self.aModifiee], jeton: "J1")])
            let resultat = await rafraichir(source, fichier, ageMinimal: 120)
            let appels = await source.appels
            #expect(appels == 0)
            #expect(resultat.etat == etat)
            #expect(resultat.lien == .lu(Self.luCache))
            #expect(!resultat.lu)
            #expect(!resultat.change)
            #expect(try Data(contentsOf: fichier) == avant)
        }
    }

    @Test func aCacheDatedInTheFutureIsReadAgain() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0", age: -3600)
            let source = SourceFactice([Self.page([Self.aModifiee], jeton: "J1")])
            let resultat = await rafraichir(source, fichier, ageMinimal: 120)
            let appels = await source.appels
            #expect(appels == 1)
            #expect(resultat.lu)
        }
    }

    @Test func aFreshFileWithoutAReadDateSaysNeverRead() async throws {
        try await avecDossier { dossier in
            let url = dossier.appendingPathComponent("cache.json")
            try FichierCache.ecrire(CacheZone(etat: Temoin.etat([Self.a]), jeton: nil, luLe: nil), vers: url)
            // Daté par rapport à l'horloge figée : le fichier vient d'être écrit à l'heure réelle, dans le futur de l'horloge figée.
            try FileManager.default.setAttributes([.modificationDate: Self.maintenant.addingTimeInterval(-30)], ofItemAtPath: url.path)
            let source = SourceFactice([])
            let resultat = await rafraichir(source, url, ageMinimal: 3600)
            let appels = await source.appels
            #expect(appels == 0)
            #expect(resultat.lien == .jamaisLu)
            #expect(resultat.etat == Temoin.etat([Self.a]))
        }
    }

    @Test func aSharedRefreshWritesTheStateAndItsTokenTogether() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([Self.page([Self.b], jeton: "J1")])
            let resultat = await rafraichir(source, fichier)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == Temoin.etat([Self.a, Self.b]))
            #expect(cache.etat == resultat.etat)
            #expect(cache.jeton == Self.jeton("J1"))
            #expect(cache.luLe == Self.maintenant)
        }
    }

    @Test func aMissingCacheIsReadFromNothingAndWritten() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("sous/cache.json")
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let resultat = await rafraichir(source, fichier)
            let depuis = await source.depuisRecus
            #expect(depuis == [nil])
            #expect(resultat.lu)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == Temoin.etat([Self.a]))
            #expect(cache.jeton == Self.jeton("J1"))
        }
    }

    @Test func aReadThatChangesNothingWritesNothing() async throws {
        try await avecDossier { dossier in
            let etat = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etat, jeton: "J0")
            let avant = try Data(contentsOf: fichier)
            let date = try modification(fichier)
            let source = SourceFactice([Self.page([], jeton: "J0")])
            let resultat = await rafraichir(source, fichier)
            #expect(resultat.lu)
            #expect(!resultat.change)
            #expect(resultat.lien == .lu(Self.maintenant))
            #expect(try Data(contentsOf: fichier) == avant)
            #expect(try modification(fichier) == date)
        }
    }

    // MARK: - Les échecs

    @Test func aSharedRefreshThatTimesOutKeepsTheCachedState() async throws {
        try await avecDossier { dossier in
            let etat = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etat, jeton: "J0")
            let avant = try Data(contentsOf: fichier)
            let date = try modification(fichier)
            let source = SourceFactice([], porteFermee: true)
            let journal = JournalTemoin()
            let debut = ContinuousClock.now
            let rendu = await avecButoir(3) { await self.rafraichir(source, fichier, delai: 0.2, journal: journal) }
            let duree = debut.duration(to: .now)
            let resultat = try #require(rendu)
            #expect(duree < .seconds(1))
            #expect(resultat.etat == etat)
            #expect(resultat.lien == .injoignable(depuis: Self.maintenant))
            #expect(!resultat.lu)
            #expect(!resultat.change)
            #expect(try Data(contentsOf: fichier) == avant)
            #expect(try modification(fichier) == date)
            #expect(journal.messages("echec").count == 1)
            await source.ouvrirPorte()
        }
    }

    @Test(arguments: [ErreurLecture.passagere("code=1"), ErreurLecture.definitive("code=2")])
    func aSharedRefreshThatFailsKeepsTheCachedState(erreur: ErreurLecture) async throws {
        try await avecDossier { dossier in
            let etat = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etat, jeton: "J0")
            let avant = try Data(contentsOf: fichier)
            let date = try modification(fichier)
            let journal = JournalTemoin()
            let resultat = await rafraichir(SourceFactice([.erreur(erreur)]), fichier, journal: journal)
            #expect(resultat.etat == etat)
            #expect(resultat.lien == .injoignable(depuis: Self.maintenant))
            #expect(!resultat.lu)
            #expect(!resultat.change)
            #expect(try Data(contentsOf: fichier) == avant)
            #expect(try modification(fichier) == date)
            let echecs = journal.messages("echec")
            #expect(echecs.count == 1)
            #expect(echecs.first?.hasPrefix("raison=partage erreur=") == true)
        }
    }

    @Test func aMissingAccountKeepsTheCachedStateAndSaysIt() async throws {
        try await avecDossier { dossier in
            let etat = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etat, jeton: "J0")
            let avant = try Data(contentsOf: fichier)
            let resultat = await rafraichir(SourceFactice([.erreur(.compteAbsent)]), fichier)
            #expect(resultat.etat == etat)
            #expect(resultat.lien == .compteAbsent)
            #expect(!resultat.lu)
            #expect(try Data(contentsOf: fichier) == avant)
        }
    }

    @Test func aMissingZoneEmptiesTheSharedCache() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let resultat = await rafraichir(SourceFactice([.erreur(.zoneAbsente)]), fichier)
            #expect(resultat.etat == EtatZone())
            #expect(resultat.lien == .zoneAbsente)
            #expect(!resultat.lu)
            #expect(resultat.change)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == EtatZone())
            #expect(cache.jeton == nil)
        }
    }

    // MARK: - Le jeton périmé et les deux écrivains

    @Test func anExpiredTokenRereadsFromNothingInTheSharedRefresh() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([.erreur(.jetonPerime), Self.page([Self.b], jeton: "J9")])
            let journal = JournalTemoin()
            let resultat = await rafraichir(source, fichier, journal: journal)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J0"), nil])
            // Partie de nil, la relecture ne garde rien de l'état du cache : la feuille A, absente de la zone, disparaît.
            #expect(resultat.etat == Temoin.etat([Self.b]))
            #expect(resultat.lu)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == Temoin.etat([Self.b]))
            #expect(cache.jeton == Self.jeton("J9"))
            #expect(journal.messages("lecture").contains { $0.contains("jeton=perime relecture=depuis-zero") })
        }
    }

    @Test func anOlderPairWrittenLastIsCaughtUpWithoutLoss() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("cache.json")
            let plusRecent = Temoin.etat([Self.a, Self.b])
            try FichierCache.ecrire(CacheZone(etat: plusRecent, jeton: Self.jeton("J2"), luLe: Self.maintenant), vers: fichier)
            // Le second écrivain, parti d'un état plus ancien, écrit son couple (S1, J1) en dernier.
            try FichierCache.ecrire(CacheZone(etat: Temoin.etat([Self.a]), jeton: Self.jeton("J1"), luLe: Self.luCache), vers: fichier)
            try FileManager.default.setAttributes([.modificationDate: Self.maintenant.addingTimeInterval(-3600)], ofItemAtPath: fichier.path)
            // La zone rejoue de J1 les changements jusqu'à S2.
            let source = SourceFactice([Self.page([Self.b], jeton: "J2")])
            let resultat = await rafraichir(source, fichier)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J1")])
            #expect(resultat.etat == plusRecent)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == plusRecent)
            #expect(cache.jeton == Self.jeton("J2"))
        }
    }
}

@Suite struct DisqueCacheTests {
    @Test func theDiskCacheWritesInOrderAndReadsBack() async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-disque-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dossier) }
        let url = dossier.appendingPathComponent("sous/cache.json")
        let disque = DisqueCache()
        #expect(await disque.lire(url) == .failure(.absent))
        let premier = CacheZone(etat: Temoin.etat([Temoin.feuille("F-A")]), jeton: Data("J1".utf8), luLe: Temoin.date(12, 4, 16, 5))
        let second = CacheZone(etat: Temoin.etat([Temoin.feuille("F-B")]), jeton: Data("J2".utf8), luLe: nil)
        try await disque.ecrire(premier, vers: url)
        #expect(await disque.lire(url) == .success(premier))
        try await disque.ecrire(second, vers: url)
        #expect(await disque.lire(url) == .success(second))
        #expect(FichierCache.lire(url) == .success(second))
    }
}
