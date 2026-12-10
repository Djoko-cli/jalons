import Foundation
import Testing
@testable import JalonsLecture

/// Un journal qui garde ses lignes (catégorie, message).
final class JournalTemoin: @unchecked Sendable {
    private let verrou = NSLock()
    private var toutes: [(String, String)] = []
    func ecrire(_ categorie: String, _ message: String) {
        verrou.lock(); defer { verrou.unlock() }
        toutes.append((categorie, message))
    }
    var lignes: [(String, String)] { verrou.lock(); defer { verrou.unlock() }; return toutes }
    func messages(_ categorie: String) -> [String] { lignes.filter { $0.0 == categorie }.map(\.1) }
}

/// Une horloge que le test fait avancer.
final class HorlogeTemoin: @unchecked Sendable {
    private let verrou = NSLock()
    private var instant: Date
    init(_ depart: Date) { instant = depart }
    func lire() -> Date { verrou.lock(); defer { verrou.unlock() }; return instant }
    func avancer(minutes: Double) { verrou.lock(); defer { verrou.unlock() }; instant = instant.addingTimeInterval(minutes * 60) }
}

@MainActor final class Publications { var listes: [Liste] = [] }

@MainActor struct Banc {
    let modele: ModeleZone
    let source: SourceFactice
    let journal = JournalTemoin()
    let horloge: HorlogeTemoin
    let publications = Publications()

    init(_ source: SourceFactice, fichier: URL?, depart: Date = ModeleZoneTests.depart) {
        let journal = self.journal
        let horloge = HorlogeTemoin(depart)
        let publications = self.publications
        let modele = ModeleZone(source: source, fichierCache: fichier, journal: { journal.ecrire($0, $1) },
                                horloge: { horloge.lire() }, fuseau: Temoin.fuseau)
        modele.surPublication = { publications.listes.append($0) }
        self.modele = modele
        self.source = source
        self.horloge = horloge
    }

    var titres: [String] { modele.liste.groupes.first?.lignes.map(\.titre) ?? [] }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct ModeleZoneTests {
    /// Dix minutes après la publication des feuilles témoins : rien n'est ancien au départ.
    static let depart = Temoin.date(12, 4, 16, 15)
    static let luCache = Temoin.date(12, 4, 16, 10)

    static func feuille(_ nom: String, _ titre: String) -> FeuilleLue {
        Temoin.feuille(nom, publieLe: Temoin.date(12, 4, 16, 5), instantane: Temoin.instantane(cle: nom, titre: titre))
    }

    static func page(_ feuilles: [FeuilleLue], jeton: String, encore: Bool = false, supprimes: [String] = []) -> SourceFactice.Reponse {
        .page(PageZone(modifies: feuilles.map(EnregistrementZone.feuille), supprimes: supprimes, ignores: 0,
                       jeton: Data(jeton.utf8), encore: encore))
    }

    static func jeton(_ texte: String) -> Data { Data(texte.utf8) }

    static let a = feuille("F-A", "Feuille A")
    static let aModifiee = feuille("F-A", "Feuille A bis")
    static let b = feuille("F-B", "Feuille B")

    func avecDossier(_ corps: (URL) async throws -> Void) async throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-modele-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        try await corps(dossier)
    }

    /// Écrit un cache dans le dossier du test et rend son chemin.
    @discardableResult
    func semer(_ dossier: URL, _ etat: EtatZone, jeton: String?) throws -> URL {
        let url = dossier.appendingPathComponent("cache.json")
        try FichierCache.ecrire(CacheZone(etat: etat, jeton: jeton.map { Self.jeton($0) }, luLe: Self.luCache), vers: url)
        return url
    }

    /// Laisse la main aux tâches déjà posées sur l'acteur principal, jusqu'à ce que la condition tienne.
    /// Tout se passe sur l'acteur principal, dans l'ordre d'arrivée : le nombre de passages est borné, pas chronométré.
    func laisserPasser(jusqu condition: () -> Bool) async {
        var passages = 0
        while !condition() && passages < 100 {
            await Task.yield()
            passages += 1
        }
    }

    // MARK: - Lecture

    @Test func aFirstReadAppliesEveryPageAndKeepsTheLastToken() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("cache.json")
            let source = SourceFactice([Self.page([Self.a], jeton: "J1", encore: true), Self.page([Self.b], jeton: "J2")])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.lancement)
            #expect(resultat == .changee)
            #expect(Set(banc.modele.etat.feuilles.keys) == ["F-A", "F-B"])
            let depuis = await source.depuisRecus
            #expect(depuis == [nil, Self.jeton("J1")])
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.jeton == Self.jeton("J2"))
            #expect(cache.etat == banc.modele.etat)
            #expect(banc.modele.jetonCourant == Self.jeton("J2"))
        }
    }

    @Test func anExpiredTokenRereadsEverythingWithoutAnEmptyList() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([.erreur(.jetonPerime), Self.page([Self.aModifiee], jeton: "J9")])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.premierPlan)
            #expect(resultat == .changee)
            // Rien n'est publié entre le jeton périmé et la fin de la relecture : jamais une liste vide.
            let videsPubliees = banc.publications.listes.filter { $0.groupes.isEmpty || $0.vide != nil }.count
            #expect(videsPubliees == 0)
            #expect(!banc.publications.listes.isEmpty)
            #expect(banc.modele.etat.feuilles["F-A"] == Self.aModifiee)
            #expect(banc.modele.etat.feuilles.count == 1)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J0"), nil])
            #expect(banc.modele.jetonCourant == Self.jeton("J9"))
        }
    }

    @Test func anExpiredTokenThenAFailureKeepsTheCachedList() async throws {
        try await avecDossier { dossier in
            let etatCache = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etatCache, jeton: "J0")
            let source = SourceFactice([.erreur(.jetonPerime), Self.page([Self.aModifiee, Self.b], jeton: "J1", encore: true),
                                        .erreur(.passagere("coupure"))])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.premierPlan)
            #expect(resultat == .echec)
            #expect(banc.titres == ["Feuille A"])
            #expect(banc.modele.etat == etatCache)
            #expect(banc.modele.jetonCourant == Self.jeton("J0"))
            #expect(banc.modele.liste.pied.texte.contains("iCloud injoignable"))
            #expect(banc.modele.liste.pied.avertit)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J0"), nil, Self.jeton("J1")])
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.jeton == Self.jeton("J0"))
            #expect(cache.etat == etatCache)
        }
    }

    @Test func aReadFromNilDropsTheRecordsItDoesNotReturn() async throws {
        try await avecDossier { dossier in
            let w = Self.feuille("F-W", "Feuille W")
            let fichier = try semer(dossier, Temoin.etat([Self.a, w]), jeton: nil)
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: fichier)
            _ = await banc.modele.rafraichir(.lancement)
            #expect(Set(banc.modele.etat.feuilles.keys) == ["F-A"])
            let depuis = await source.depuisRecus
            #expect(depuis == [nil])
        }
    }

    @Test func aMissingZoneEmptiesAndSaysNothingPublished() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([.erreur(.zoneAbsente)])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.lancement)
            #expect(resultat == .changee)
            #expect(banc.modele.etat == EtatZone())
            #expect(banc.modele.jetonCourant == nil)
            #expect(banc.modele.lien == .zoneAbsente)
            #expect(banc.modele.liste.vide == .rienPublie)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.etat == EtatZone())
            #expect(cache.jeton == nil)
        }
    }

    @Test(arguments: [ErreurLecture.passagere("coupure"), ErreurLecture.definitive("refus")])
    func aFailedReadKeepsTheCachedStateAndSaysUnreachable(erreur: ErreurLecture) async throws {
        try await avecDossier { dossier in
            let etatCache = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etatCache, jeton: "J0")
            let source = SourceFactice([.erreur(erreur), .erreur(erreur)])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.lancement)
            #expect(resultat == .echec)
            #expect(banc.titres == ["Feuille A"])
            #expect(banc.modele.etat == etatCache)
            #expect(banc.modele.jetonCourant == Self.jeton("J0"))
            #expect(banc.modele.liste.pied.texte.contains("iCloud injoignable"))
            #expect(banc.modele.liste.pied.avertit)
            // L'heure du premier échec de la série ne bouge pas à l'échec suivant.
            #expect(banc.modele.lien == .injoignable(depuis: Self.depart))
            banc.horloge.avancer(minutes: 5)
            _ = await banc.modele.rafraichir(.notification)
            #expect(banc.modele.lien == .injoignable(depuis: Self.depart))
        }
    }

    @Test(arguments: [true, false])
    func aMissingAccountKeepsTheCacheAndSaysIt(avecCache: Bool) async throws {
        try await avecDossier { dossier in
            let fichier = avecCache ? try semer(dossier, Temoin.etat([Self.a]), jeton: "J0") : dossier.appendingPathComponent("cache.json")
            let source = SourceFactice([.erreur(.compteAbsent)])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.lancement)
            #expect(resultat == .echec)
            #expect(banc.modele.lien == .compteAbsent)
            if avecCache {
                #expect(banc.titres == ["Feuille A"])
                #expect(banc.modele.liste.vide == nil)
                #expect(banc.modele.liste.pied.texte.contains("compte iCloud absent"))
                #expect(banc.modele.jetonCourant == Self.jeton("J0"))
            } else {
                #expect(banc.modele.liste.vide == .compteAbsent)
            }
        }
    }

    /// Une lecture partielle puis une panne, partie d'un jeton non périmé : rien de la page 1 n'entre dans l'état ni le jeton.
    @Test func aPartialReadFromATokenThenAFailureKeepsStateAndToken() async throws {
        try await avecDossier { dossier in
            let etatCache = Temoin.etat([Self.a])
            let fichier = try semer(dossier, etatCache, jeton: "T1")
            let avant = try Data(contentsOf: fichier)
            let source = SourceFactice([Self.page([Self.b], jeton: "T2", encore: true), .erreur(.passagere("ck=4"))])
            let banc = Banc(source, fichier: fichier)
            let resultat = await banc.modele.rafraichir(.premierPlan)
            #expect(resultat == .echec)
            #expect(banc.modele.etat == etatCache)
            #expect(banc.titres == ["Feuille A"])
            #expect(banc.modele.jetonCourant == Self.jeton("T1"))
            if case .injoignable = banc.modele.lien {} else { Issue.record("le lien devait être injoignable") }
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("T1"), Self.jeton("T2")])
            #expect(try Data(contentsOf: fichier) == avant)
        }
    }

    /// `.changee` dit que l'état de la zone a changé, pas que la liste a vieilli : une lecture sans donnée neuve,
    /// une heure plus tard, rend `.inchangee` bien que le pied de la liste publiée ait changé.
    @Test func aReadWithoutNewDataAnHourLaterIsUnchanged() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("cache.json")
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")])
            let banc = Banc(source, fichier: fichier)
            let premier = await banc.modele.rafraichir(.lancement)
            #expect(premier == .changee)
            #expect(!banc.modele.liste.pied.avertit)
            banc.horloge.avancer(minutes: 61)
            let second = await banc.modele.rafraichir(.notification)
            #expect(second == .inchangee)
            #expect(banc.modele.liste.pied.avertit)
            let cache = try #require(try? FichierCache.lire(fichier).get())
            #expect(cache.jeton == Self.jeton("J2"))
            #expect(banc.modele.jetonCourant == Self.jeton("J2"))
        }
    }

    // MARK: - Concurrence

    /// Comment la course se voit : la porte de la source retient la première lecture ; `attendreAppels(1)` se réveille
    /// exactement quand elle y est entrée ; les trois réveils sont posés sur l'acteur principal, qui les exécute dans
    /// l'ordre avant de rendre la main au test (`passagersEnAttente` le prouve avant l'ouverture). Après l'ouverture,
    /// les compteurs de la source disent le reste : appels, maximum en vol, lectures terminées au retour de chaque appel.
    @Test func aWakeDuringAReadGivesOneMoreReadAfterIt() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([Self.aModifiee], jeton: "J2")], porteFermee: true)
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            let modele = banc.modele
            let premiere = Task { () -> (ResultatLecture, Int) in
                let r = await modele.rafraichir(.lancement)
                return (r, await source.termines)
            }
            await source.attendreAppels(1)
            let reveils = (0..<3).map { _ in
                Task { () -> (ResultatLecture, Int) in
                    let r = await modele.rafraichir(.notification)
                    return (r, await source.termines)
                }
            }
            await laisserPasser { modele.passagersEnAttente == 3 }
            #expect(modele.passagersEnAttente == 3)
            await source.ouvrirPorte()

            let (_, terminesPremiere) = await premiere.value
            #expect(terminesPremiere >= 1)
            for reveil in reveils {
                let (resultat, termines) = await reveil.value
                #expect(termines == 2)
                #expect(resultat == .changee)
            }
            let appels = await source.appels
            let maxEnVol = await source.maxEnVol
            #expect(appels == 2)
            #expect(maxEnVol == 1)
            let depuis = await source.depuisRecus
            #expect(depuis == [nil, Self.jeton("J1")])
            #expect(modele.passagersEnAttente == 0)
        }
    }

    /// Comment la course se voit : le cache est écrit avant la demande, et aucun `demarrer` n'a chargé quoi que ce soit.
    /// La porte retient l'unique appel à la source : à ce moment, `depuisRecus` dit d'où la lecture est partie, et la
    /// liste dit si le cache était déjà là.
    @Test func aWakeBeforeTheCacheIsLoadedIsServedAfterIt() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([Self.page([Self.aModifiee], jeton: "J1")], porteFermee: true)
            let banc = Banc(source, fichier: fichier)
            #expect(banc.modele.liste.groupes.isEmpty)
            let modele = banc.modele
            let reveil = Task { await modele.rafraichir(.notification) }
            await source.attendreAppels(1)
            let depuis = await source.depuisRecus
            #expect(depuis == [Self.jeton("J0")])
            #expect(banc.titres == ["Feuille A"])
            await source.ouvrirPorte()
            let resultat = await reveil.value
            #expect(resultat == .changee)
            #expect(banc.titres == ["Feuille A bis"])
        }
    }

    @Test func theCacheIsShownBeforeTheFirstRead() async throws {
        try await avecDossier { dossier in
            let fichier = try semer(dossier, Temoin.etat([Self.a]), jeton: "J0")
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")], porteFermee: true)
            let banc = Banc(source, fichier: fichier)
            let modele = banc.modele
            let demarrage = Task { await modele.demarrer(notifications: false) }
            // Comment la course se voit : la porte retient la lecture ; quand elle y entre, le cache doit déjà être publié.
            await source.attendreAppels(1)
            #expect(banc.titres == ["Feuille A"])
            #expect(modele.lien == .lu(Self.luCache))
            await source.ouvrirPorte()
            await demarrage.value
            let abonnements = await source.abonnements
            #expect(abonnements == 1)
            #expect(modele.lien == .lu(Self.depart))
        }
    }

    // MARK: - L'heure

    @Test func theListAgesWithTheClockWithoutReading() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            _ = await banc.modele.rafraichir(.lancement)
            #expect(!banc.modele.liste.pied.avertit)
            banc.horloge.avancer(minutes: 61)
            banc.modele.recalculer()
            #expect(banc.modele.liste.pied.avertit)
            #expect(banc.modele.liste.pied.texte.hasPrefix("Le Mac n'a rien publié"))
            let appels = await source.appels
            #expect(appels == 1)
        }
    }

    @Test func everyPublicationWritesARenduLine() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            let premier = await banc.modele.rafraichir(.lancement)
            let second = await banc.modele.rafraichir(.premierPlan)
            banc.horloge.avancer(minutes: 61)
            banc.modele.recalculer()
            #expect(premier == .changee)
            #expect(second == .inchangee)
            let rendus = banc.journal.messages("rendu")
            #expect(rendus.count == 4)
            guard rendus.count == 4 else { return }
            #expect(rendus[0].contains("source=depart"))
            #expect(rendus[1].contains("source=icloud") && rendus[1].contains("change=oui") && rendus[1].contains("lignes=1"))
            #expect(rendus[2].contains("source=icloud") && rendus[2].contains("change=non"))
            #expect(rendus[3].contains("source=horloge") && rendus[3].contains("change=oui"))
            #expect(rendus[0].contains("vide=premiereLecture") && rendus[1].contains("vide=-"))
            #expect(banc.publications.listes.count == 4)
        }
    }

    // MARK: - Le cache

    @Test func anUnreadableCacheIsIgnoredAndSaid() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("cache.json")
            try Data("pas du json".utf8).write(to: fichier)
            let source = SourceFactice([Self.page([Self.b], jeton: "J1")])
            let banc = Banc(source, fichier: fichier)
            _ = await banc.modele.rafraichir(.lancement)
            let cache = banc.journal.messages("cache")
            #expect(cache.contains { $0.contains("illisible") })
            #expect(Set(banc.modele.etat.feuilles.keys) == ["F-B"])
            let depuis = await source.depuisRecus
            #expect(depuis == [nil])
            // Le fichier illisible est remplacé par la lecture réussie.
            #expect((try? FichierCache.lire(fichier).get())?.jeton == Self.jeton("J1"))
        }
    }

    @Test func aCacheOfAnotherVersionIsIgnored() async throws {
        try await avecDossier { dossier in
            let fichier = dossier.appendingPathComponent("cache.json")
            try FichierCache.ecrire(CacheZone(etat: Temoin.etat([Self.a]), jeton: Self.jeton("J0"), luLe: Self.luCache, version: 99), vers: fichier)
            let source = SourceFactice([Self.page([Self.b], jeton: "J1")])
            let banc = Banc(source, fichier: fichier)
            _ = await banc.modele.rafraichir(.lancement)
            #expect(banc.journal.messages("cache").contains { $0.contains("autreVersion=99") })
            #expect(Set(banc.modele.etat.feuilles.keys) == ["F-B"])
            let depuis = await source.depuisRecus
            #expect(depuis == [nil])
        }
    }

    // MARK: - Le journal

    @Test func theJournalNeverCarriesATitleOrAQuestion() async throws {
        try await avecDossier { dossier in
            let marqueur = "ZQX"
            let titree = Self.feuille("F-T", "Titre inventé \(marqueur)")
            let orpheline = AttenteLue(nom: "A-1", feuille: "F-absente", titreFeuille: "Titre inventé \(marqueur)",
                                       question: "Question inventée \(marqueur)", depuis: Temoin.date(12, 4, 14, 0), mac: "MAC-1")
            let source = SourceFactice([.page(PageZone(modifies: [.feuille(titree), .attente(orpheline)], supprimes: [], ignores: 0,
                                                       jeton: Self.jeton("J1"), encore: false))])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            _ = await banc.modele.rafraichir(.lancement)
            // Le test n'est pas vide : la liste montre bien le titre et la question.
            let titreVisible = banc.titres.contains { $0.contains(marqueur) }
            let questionVisible = banc.modele.liste.attentesSansFrise.contains { $0.question.contains(marqueur) }
            #expect(titreVisible)
            #expect(questionVisible)
            let lignes = banc.journal.lignes
            #expect(!lignes.isEmpty)
            // Un compte, jamais la valeur : le message d'échec ne recopie rien.
            let fuites = lignes.filter { $0.0.contains(marqueur) || $0.1.contains(marqueur) }.count
            #expect(fuites == 0, "des lignes du journal portent un titre ou une question")
        }
    }

    /// Rien de la source n'entre au journal sans passer par le filtre : un texte libre devient `texte=masque`, la forme
    /// `clé=valeur` passe. Le marqueur n'est jamais recopié dans un message d'assertion.
    @Test(arguments: [ErreurLecture.passagere("coupure ZQX"), ErreurLecture.definitive("refus ZQX")])
    func aSourceErrorTextNeverReachesTheJournalUnfiltered(erreur: ErreurLecture) async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([.erreur(erreur)], abonnement: .success("compte rendu ZQX"))
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            let echecs = banc.journal.messages("echec")
            #expect(echecs.count == 1)
            #expect(echecs.first?.contains("texte=masque") == true)
            let abonnements = banc.journal.messages("abonnement")
            #expect(abonnements == ["texte=masque"])
            let fuites = banc.journal.lignes.filter { $0.0.contains("ZQX") || $0.1.contains("ZQX") }.count
            #expect(fuites == 0, "des lignes du journal portent un texte venu de la source")
        }
    }

    @Test func aSubscriptionFailureTextNeverReachesTheJournalUnfiltered() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")], abonnement: .failure(.passagere("abonnement coupé ZQX")))
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            let abonnements = banc.journal.messages("abonnement")
            #expect(abonnements.count == 1)
            #expect(abonnements.first?.contains("texte=masque") == true)
            let fuites = banc.journal.lignes.filter { $0.0.contains("ZQX") || $0.1.contains("ZQX") }.count
            #expect(fuites == 0, "des lignes du journal portent un texte venu de la source")
        }
    }

    @Test func textsInTheKeyValueFormArriveIntact() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([.erreur(.definitive("ck=3 nom=networkFailure"))], abonnement: .success("abonnement=jalons-zone etat=ok"))
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            #expect(banc.journal.messages("echec").first?.contains("erreur=definitive(ck=3 nom=networkFailure)") == true)
            #expect(banc.journal.messages("abonnement") == ["abonnement=jalons-zone etat=ok"])
        }
    }

    @Test func aFailedSubscriptionBlocksNothing() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")], abonnement: .failure(.definitive("refus")))
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            #expect(banc.titres == ["Feuille A"])
            let appels = await source.appels
            let abonnements = await source.abonnements
            #expect(appels == 1)
            #expect(abonnements == 1)
            let lignes = banc.journal.messages("abonnement")
            #expect(lignes.count == 1)
            #expect(lignes.first?.contains("definitive") == true)
        }
    }

    // MARK: - Les abonnements et le rattrapage

    static let echecPassager = Result<String, ErreurLecture>.failure(.passagere("ck=4"))

    @Test func startingWithNotificationsSubscribesToWaits() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            #expect(await source.appelsAbonnement == ["zone", "+"])
            #expect(banc.journal.messages("abonnement-alertes") == ["abonnement=jalons-alertes etat=enregistre"])
            #expect(!banc.modele.abonnementAlertesEnAttente)
        }
    }

    @Test func startingWithoutNotificationsUnsubscribes() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            #expect(await source.appelsAbonnement == ["zone", "-"])
            #expect(!banc.modele.abonnementAlertesEnAttente)
        }
    }

    @Test func theLegacySubscriptionIsRemovedAndRetried() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2"), Self.page([], jeton: "J3")],
                                       heritage: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            // Le premier retrait échoue : il se dit au journal, et ne bloque ni la lecture ni les alertes.
            #expect(await source.retraitsHeritage == 1)
            #expect(banc.journal.messages("abonnement-attentes").count == 1)
            #expect(banc.journal.messages("abonnement-attentes").first?.hasPrefix("echec") == true)
            #expect(await source.appelsAbonnement == ["zone", "+"])
            // Une lecture qui trouve la zone le refait, une fois.
            _ = await banc.modele.rafraichir(.premierPlan)
            #expect(await source.retraitsHeritage == 2)
            #expect(banc.journal.messages("abonnement-attentes").last == "abonnement=jalons-attentes etat=retire")
            _ = await banc.modele.rafraichir(.premierPlan)
            #expect(await source.retraitsHeritage == 2)
        }
    }

    @Test func theLegacySubscriptionIsRemovedWhateverTheSetting() async throws {
        for actives in [true, false] {
            try await avecDossier { dossier in
                let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
                let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
                await banc.modele.demarrer(notifications: actives)
                #expect(await source.retraitsHeritage == 1, "réglage \(actives)")
                // Un réglage qui change ne le refait pas.
                await banc.modele.reglerNotifications(!actives)
                #expect(await source.retraitsHeritage == 1)
            }
        }
    }

    @Test func turningOffUnsubscribesFromAlerts() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            await banc.modele.reglerNotifications(false)
            #expect(await source.appelsAbonnement == ["zone", "+", "-"])
            #expect(await source.desabonnementsAlertes == 1)
            #expect(banc.journal.messages("abonnement-alertes").last == "abonnement=jalons-alertes etat=retire")
        }
    }

    @Test func turningNotificationsOnRegistersAtOnce() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1")])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            await banc.modele.reglerNotifications(true)
            #expect(await source.appelsAbonnement == ["zone", "-", "+"])
            await banc.modele.reglerNotifications(false)
            #expect(await source.appelsAbonnement == ["zone", "-", "+", "-"])
        }
    }

    @Test func aZoneSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")],
                                       abonnementsZone: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: false)
            #expect(await source.appelsAbonnement == ["zone", "-"])
            _ = await banc.modele.rafraichir(.premierPlan)
            // Le rattrapage de la zone ; l'abonnement aux attentes, enregistré, n'est pas refait.
            #expect(await source.appelsAbonnement == ["zone", "-", "zone"])
        }
    }

    @Test func aWaitSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")],
                                       abonnerAlertes: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            #expect(await source.appelsAbonnement == ["zone", "+"])
            #expect(banc.journal.messages("abonnement-alertes").first?.contains("echec") == true)
            _ = await banc.modele.rafraichir(.premierPlan)
            #expect(await source.appelsAbonnement == ["zone", "+", "+"])
        }
    }

    @Test func aRetryWaitsForASuccessfulRead() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), .erreur(.passagere("ck=4")), Self.page([], jeton: "J2")],
                                       abonnementsZone: [Self.echecPassager], abonnerAlertes: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            #expect(await source.appelsAbonnement == ["zone", "+"])
            let echec = await banc.modele.rafraichir(.premierPlan)
            #expect(echec == .echec)
            #expect(await source.appelsAbonnement == ["zone", "+"], "une lecture en échec ne rattrape rien")
            let reussite = await banc.modele.rafraichir(.premierPlan)
            #expect(reussite != .echec)
            #expect(await source.appelsAbonnement == ["zone", "+", "zone", "+"])
        }
    }

    @Test func aSubscriptionThatSucceededIsNotRepeatedAtEachRead() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2"), Self.page([], jeton: "J3"),
                                        Self.page([], jeton: "J4")],
                                       abonnementsZone: [Self.echecPassager], abonnerAlertes: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            #expect(await source.appelsAbonnement == ["zone", "+"])
            // La première lecture réussie rattrape les deux échecs ; les suivantes ne refont rien.
            for _ in 1...3 { _ = await banc.modele.rafraichir(.premierPlan) }
            #expect(await source.appelsAbonnement == ["zone", "+", "zone", "+"])
            #expect(!banc.modele.abonnementAlertesEnAttente)
        }
    }

    @Test func turningOffBeforeTheRetryUnsubscribesInstead() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")],
                                       abonnerAlertes: [Self.echecPassager], desabonnerAlertes: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            await banc.modele.demarrer(notifications: true)
            #expect(banc.modele.abonnementAlertesEnAttente)
            // Le retrait immédiat échoue lui aussi : il reste à faire.
            await banc.modele.reglerNotifications(false)
            #expect(await source.appelsAbonnement == ["zone", "+", "-"])
            #expect(!banc.modele.abonnementAlertesEnAttente)
            _ = await banc.modele.rafraichir(.premierPlan)
            #expect(await source.appelsAbonnement == ["zone", "+", "-", "-"])
        }
    }

    @Test func theHookRunsAfterEachReadWithItsResult() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), .erreur(.passagere("ck=4"))])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            let recus = Appels()
            banc.modele.apresLecture = { etat, lien, resultat in recus.liste.append((etat, lien, resultat)) }
            _ = await banc.modele.rafraichir(.lancement)
            _ = await banc.modele.rafraichir(.premierPlan)
            let appels = recus.liste
            #expect(appels.count == 2)
            let premier = try #require(appels.first)
            #expect(premier.0.feuilles.count == 1)
            #expect(premier.1 == .lu(Self.depart))
            #expect(premier.2 == .changee)
            let second = try #require(appels.last)
            #expect(second.0.feuilles.count == 1)
            if case .injoignable = second.1 {} else { Issue.record("le lien du second appel n'est pas injoignable") }
            #expect(second.2 == .echec)
        }
    }

    @Test func thePendingFlagFollowsTheWaitSubscription() async throws {
        try await avecDossier { dossier in
            let source = SourceFactice([Self.page([Self.a], jeton: "J1"), Self.page([], jeton: "J2")],
                                       abonnerAlertes: [Self.echecPassager])
            let banc = Banc(source, fichier: dossier.appendingPathComponent("cache.json"))
            #expect(!banc.modele.abonnementAlertesEnAttente)
            await banc.modele.demarrer(notifications: true)
            #expect(banc.modele.abonnementAlertesEnAttente)
            _ = await banc.modele.rafraichir(.premierPlan)
            #expect(!banc.modele.abonnementAlertesEnAttente)
        }
    }
}

@MainActor final class Appels { var liste: [(EtatZone, Lien, ResultatLecture)] = [] }
