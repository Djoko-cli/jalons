import AppKit
import CloudKit
import Foundation
import JalonsCore
import Observation
import Testing
@testable import Jalons

// Le branchement de la publication. Tout est factice : droits, identité, verrou et magasin sont des paramètres, le
// journal et le verrou vivent dans un dossier temporaire, jamais sous ~/Library, et le `CloudKitStore()` par défaut
// n'est jamais appelé (un `CKContainer` fait planter un processus sans droits iCloud).

/// Compte les appels des paramètres de `make`.
@MainActor
private final class Calls {
    var entitlements = 0
    var identity = 0
    var lock = 0
    var store = 0
    var presence = 0
    let fake = FakePublicationStore()
    var heldLock: PublicationLock?
    let envoyeur = FakeEnvoyeurAPNs()
    var presenceFaite: PresenceMac?
}

/// L'entrée que le montage lit à la place de celle du modèle : un objet observable, réglé depuis le test.
@MainActor @Observable
private final class Source {
    var input: PublicationInput?
}

/// L'inactivité que le système dirait, réglée depuis le test et lue depuis n'importe quel fil.
private final class Inactivite: @unchecked Sendable {
    private let verrou = NSLock()
    private var secondes: TimeInterval = 0
    var valeur: TimeInterval {
        get { verrou.withLock { secondes } }
        set { verrou.withLock { secondes = newValue } }
    }
}

@MainActor
private final class Bench {
    let folder: URL
    let journalURL: URL
    let journal: PublicationJournal
    let lockURL: URL
    let model: AppModel
    let calls = Calls()
    private(set) var publishers: [ICloudPublisher] = []
    private(set) var suivis: [SuiviEnDirect] = []
    private(set) var alertesFaites: [AlertesMac] = []
    let reglagesSuite = "jalons-reglages-\(UUID().uuidString)"
    lazy var reglages = UserDefaults(suiteName: reglagesSuite)!

    init() throws {
        _ = NSApplication.shared
        folder = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-branchement-\(UUID().uuidString)", isDirectory: true)
        let sessions = folder.appendingPathComponent("fiches", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        journalURL = folder.appendingPathComponent("publication.log")
        journal = PublicationJournal(url: journalURL)
        lockURL = folder.appendingPathComponent("Jalons/publication.verrou")
        let suite = "jalons-tests-\(UUID().uuidString)"
        model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite, "-noWatch",
                                                            "-sessionsDir", sessions.path]))
    }

    /// `make` avec des paramètres factices ; `entitlements`, `identity` et `lock` se règlent. `window` vaut 3 s, la
    /// valeur sur laquelle ces tests sont calés, indépendante de la fenêtre de production.
    func make(arguments: [String] = ["Jalons"], entitlements: String? = nil, identity: String? = "mac-0000000000000001",
              lockHeldElsewhere: Bool = false, lockRefus: PublicationLock.Refus? = nil, window: Duration = .seconds(3), source: Source? = nil,
              inactivite: Inactivite? = nil)
        -> (publisher: ICloudPublisher?, offLine: String?, suivi: SuiviEnDirect?, alertes: AlertesMac?) {
        let calls = self.calls
        let reglages = self.reglages
        let lockURL = self.lockURL
        let result = PublicationSetup.make(
            model: model, options: LaunchOptions(arguments: arguments),
            entitlements: { calls.entitlements += 1; return entitlements },
            identity: { calls.identity += 1; return identity },
            lock: { calls.lock += 1; if let lockRefus { return .failure(lockRefus) }
                return lockHeldElsewhere ? .failure(.tenu) : PublicationLock.essayer(at: lockURL) },
            store: { calls.store += 1; return calls.fake },
            journal: journal, window: window, cle: { .failure(.absente) }, equipe: { nil },
            envoyeur: { calls.envoyeur },
            presence: {
                calls.presence += 1
                let presence = PresenceMac(inactivite: { inactivite?.valeur ?? 400 }, verrouillee: { false },
                                           notifications: NotificationCenter(), intervalle: .seconds(3600))
                calls.presenceFaite = presence
                return presence
            },
            reglages: reglages, entree: { [source] model in source.map { $0.input } ?? model.publicationInput })
        if let publisher = result.publisher { publishers.append(publisher) }
        if let suivi = result.suivi { suivis.append(suivi) }
        if let alertes = result.alertes { alertesFaites.append(alertes) }
        return result
    }

    var journalLines: [String] {
        ((try? String(contentsOf: journalURL, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    /// Les détails des lignes d'un événement, sans l'horodatage.
    func details(of event: String) -> [String] {
        journalLines.compactMap { line in
            let parts = line.components(separatedBy: " | ")
            return parts.count == 3 && parts[1] == event ? parts[2] : nil
        }
    }

    func tearDown() {
        publishers.forEach { $0.stop() }
        suivis.forEach { $0.stop() }
        alertesFaites.forEach { $0.stop() }
        reglages.removePersistentDomain(forName: reglagesSuite)
        try? FileManager.default.removeItem(at: folder)
    }
}

@MainActor
private func eventually(_ timeout: Duration = .seconds(3), _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}

private func input(notices: [String] = []) -> PublicationInput {
    let place = WaitPlace(repository: "/depot-fictif-a", copyRoots: ["/depot-fictif-a"], plansByCopy: [:])
    let source = PublicationSource(path: "/maison-fictive/anna/Dev/depot-a/a.md", state: .failed(.noSpecChosen),
                                   place: place, watchUnavailable: false)
    return PublicationInput(sources: [source], layout: WaitBoard.Layout(waits: [:], pointers: [:]),
                            sessionsNotices: notices, sessionsComplete: true,
                            now: Date(timeIntervalSince1970: 1_700_000_000))
}

@MainActor @Suite(.serialized) struct PublicationSetupTests {
    private static let debugLines: [[String]] = [
        ["-specPath", "/fictif/spec.md"], ["-snapshotDir", "/fictif/images"], ["-sessionsDir", "/fictif/fiches"],
        ["-settingsSuite", "suite-fictive"], ["-noWatch"], ["-releveICloud", "/fictif/releve"], ["-quitAfterSnapshot"],
        ["-appearance", "dark"],
        // Une option donnée sans valeur coupe aussi la publication.
        ["-releveICloud"], ["-specPath"], ["-snapshotDir"], ["-sessionsDir"], ["-settingsSuite"], ["-appearance"],
    ]

    @Test func debugOptionsNeverPublish() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        #expect(LaunchOptions(arguments: ["Jalons"]).publishes)
        for option in Self.debugLines {
            let arguments = ["Jalons"] + option
            #expect(!LaunchOptions(arguments: arguments).publishes, "\(option)")
            let result = bench.make(arguments: arguments)
            #expect(result.publisher == nil, "\(option)")
            #expect(result.offLine == "Publication iCloud coupée : option de mise au point", "\(option)")
        }
        #expect(bench.calls.entitlements == 0)
        #expect(bench.calls.identity == 0)
        #expect(bench.calls.lock == 0)
        #expect(bench.calls.store == 0)
    }

    /// Le suivi naît après tous les gardes, avec le magasin de l'éditeur : un refus de droits, d'identité ou de verrou
    /// n'en crée aucun, et ne crée pas le magasin.
    @Test func theSuiviStartsOnlyAfterEveryGuard() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        #expect(bench.make(entitlements: "droits fictifs absents").suivi == nil)
        #expect(bench.make(identity: nil).suivi == nil)
        #expect(bench.make(lockHeldElsewhere: true).suivi == nil)
        #expect(bench.make(arguments: ["Jalons", "-noWatch"]).suivi == nil)
        #expect(bench.calls.store == 0)
        #expect(bench.suivis.isEmpty)
        // Le témoin : sans refus, le suivi existe, avec un seul magasin créé.
        let result = bench.make()
        #expect(result.publisher != nil)
        #expect(result.suivi != nil)
        #expect(bench.calls.store == 1)
        #expect(bench.journalLines.contains { $0.contains(" | activite | depart relecture_s=60") })
    }

    /// Le suivi des alertes naît après tous les gardes : un refus de droits, d'identité ou de verrou n'en crée aucun,
    /// et ne crée pas la présence.
    @Test func theAlertsStartOnlyAfterEveryGuard() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        #expect(bench.make(entitlements: "droits fictifs absents").alertes == nil)
        #expect(bench.make(identity: nil).alertes == nil)
        #expect(bench.make(lockHeldElsewhere: true).alertes == nil)
        #expect(bench.make(arguments: ["Jalons", "-noWatch"]).alertes == nil)
        #expect(bench.calls.presence == 0)
        #expect(bench.alertesFaites.isEmpty)
        #expect(bench.journalLines.allSatisfy { !$0.contains(" | alertes | ") })
        // Le témoin : sans refus, la présence et les alertes existent, une fois.
        let result = bench.make()
        #expect(result.alertes != nil)
        #expect(bench.calls.presence == 1)
    }

    /// L'alerte voulue par le Mac est celle de l'entrée de l'éditeur : elle arrive dans la zone. Les fiches illisibles
    /// gardent l'alerte rangée dans les réglages ; elle est publiée telle quelle.
    @Test func theWantedAlertReachesThePublisherInput() async throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let nom = "alerte-1700000000000"
        let rangee = AlerteVoulue(nom: nom, niveau: .actif, nombre: 1, feuille: "feuille-0000000000000001",
                                  titreFeuille: "Feuille fictive", question: "Question fictive ?",
                                  depuis: Date(timeIntervalSince1970: 1_699_999_000))
        let memoire = MemoireAlertes(annoncees: ["attente-session-1-tour-1"],
                                     derniereSonore: Date(timeIntervalSince1970: 1_700_000_000), courante: rangee)
        bench.reglages.set(try JSONEncoder().encode(memoire), forKey: "alertesMemoire")
        // Le dossier des fiches manque : la lecture est incomplète, l'alerte rangée reste voulue.
        try FileManager.default.removeItem(at: bench.folder.appendingPathComponent("fiches"))
        bench.model.start()
        defer { bench.model.sessions.stop() }
        try #require(await eventually(.seconds(5)) { bench.model.sessions.snapshot != nil })
        let result = bench.make(window: .milliseconds(50))
        let alertes = try #require(result.alertes)
        #expect(alertes.voulue == rangee)
        let publisher = try #require(result.publisher)
        try #require(await eventually(.seconds(8)) { bench.calls.fake.records[nom] != nil })
        let record = try #require(bench.calls.fake.records[nom])
        #expect(record.kind == .alerte)
        #expect(record.mac == "mac-0000000000000001")
        withExtendedLifetime(publisher) {}
    }

    /// Le montage démarre les alertes : une alerte rangée dont plus aucune attente ne dure tombe, dite au journal, et
    /// n'est pas publiée.
    @Test func theSetupStartsTheAlerts() async throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let nom = "alerte-1700000000000"
        let rangee = AlerteVoulue(nom: nom, niveau: .actif, nombre: 1, feuille: "feuille-0000000000000001",
                                  titreFeuille: "Feuille fictive", question: "Question fictive ?",
                                  depuis: Date(timeIntervalSince1970: 1_699_999_000))
        bench.reglages.set(try JSONEncoder().encode(MemoireAlertes(courante: rangee)), forKey: "alertesMemoire")
        bench.model.start()
        defer { bench.model.sessions.stop() }
        try #require(await eventually(.seconds(5)) { bench.model.sessions.snapshot != nil })
        let result = bench.make(window: .milliseconds(50))
        let alertes = try #require(result.alertes)
        try #require(await eventually(.seconds(5)) { alertes.voulue == nil })
        #expect(bench.details(of: "alertes") == ["aucune"])
        try await Task.sleep(for: .milliseconds(400))
        #expect(bench.calls.fake.records[nom] == nil)
    }

    /// Bout en bout : Djoko s'absente, une attente devient due, et l'éditeur publie l'alerte voulue ; l'attente se règle,
    /// et il la retire. Le déclencheur est le dernier fait à arriver (la présence), et la demande se lit dans le magasin.
    @Test func aWantedAlertThatChangesAsksForAPublication() async throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let source = Source()
        let inactivite = Inactivite()
        let place = WaitPlace(repository: "/depot-fictif-a", copyRoots: ["/depot-fictif-a"], plansByCopy: [:])
        let fiche = PublicationSource(path: "/maison-fictive/anna/Dev/depot-a/a.md", state: .failed(.noSpecChosen),
                                      place: place, watchUnavailable: false)
        func entree(attente: Bool) -> PublicationInput {
            // Une attente de cinq minutes : due dès que Djoko est absent.
            let depuis = Date().addingTimeInterval(-300)
            let waits = attente ? [fiche.path: [Wait(sessionID: "session-1", sessionTitle: "Session fictive",
                                                     kind: .question("Question fictive ?"), since: depuis, plan: nil,
                                                     turn: "tour-1")]] : [:]
            return PublicationInput(sources: [fiche], layout: WaitBoard.Layout(waits: waits, pointers: [:]),
                                    sessionsNotices: [], sessionsComplete: true, now: Date())
        }
        func alertesPubliees() -> [String] { bench.calls.fake.records.values.filter { $0.kind == .alerte }.map(\.name) }
        source.input = entree(attente: true)
        let result = bench.make(window: .milliseconds(50), source: source, inactivite: inactivite)
        let alertes = try #require(result.alertes)
        let publisher = try #require(result.publisher)
        let presence = try #require(bench.calls.presenceFaite)
        // Djoko est devant : la feuille se publie, aucune alerte.
        try #require(await eventually(.seconds(8)) { bench.calls.fake.applyCount >= 1 })
        #expect(alertesPubliees().isEmpty)
        #expect(alertes.voulue == nil)
        let avant = bench.calls.fake.applyCount
        // Il s'absente : c'est le dernier fait, l'attente est déjà due.
        inactivite.valeur = 400
        presence.relever()
        try #require(await eventually(.seconds(8)) { alertesPubliees().count == 1 })
        let voulue = try #require(alertes.voulue)
        #expect(alertesPubliees() == [voulue.nom])
        #expect(bench.calls.fake.applyCount > avant)
        // L'attente se règle : l'alerte tombe, et la publication suivante la retire.
        let apres = bench.calls.fake.applyCount
        source.input = entree(attente: false)
        try #require(await eventually(.seconds(8)) { alertesPubliees().isEmpty })
        #expect(alertes.voulue == nil)
        #expect(bench.calls.fake.applyCount > apres)
        withExtendedLifetime(publisher) {}
    }

    @Test func aMissingEntitlementNeverBuildsTheStore() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let result = bench.make(entitlements: "app construite sans profil")
        #expect(result.publisher == nil)
        #expect(result.offLine == "iCloud indisponible, rien n'est publié : app construite sans profil")
        #expect(bench.calls.store == 0)
        #expect(bench.calls.lock == 0)
        // Les autres refus ne construisent pas non plus le magasin.
        let noIdentity = bench.make(identity: nil)
        #expect(noIdentity.offLine == "iCloud indisponible, rien n'est publié : identité du Mac illisible")
        let locked = bench.make(lockHeldElsewhere: true)
        #expect(locked.offLine == "iCloud : une autre Jalons publie déjà, rien n'est publié ici")
        #expect(bench.calls.store == 0)
    }

    @Test func aLockFileThatCannotBeOpenedDoesNotSayAnotherJalonsPublishes() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let result = bench.make(lockRefus: .inaccessible)
        #expect(result.publisher == nil)
        #expect(result.offLine == "iCloud : le verrou de publication est impossible à ouvrir, rien n'est publié ici")
        #expect(bench.journalLines.contains { $0.contains("raison=verrou de publication impossible à ouvrir") })
        #expect(!bench.journalLines.contains { $0.contains("une autre Jalons") })
        #expect(bench.calls.store == 0)
    }

    @Test func anUnwritableFolderIsNotAHeldLock() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("jalons-verrou-ferme-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        let url = folder.appendingPathComponent("Jalons/publication.verrou")
        guard case .failure(let refus) = PublicationLock.essayer(at: url) else {
            Issue.record("le verrou est pris dans un dossier fermé")
            return
        }
        #expect(refus == .inaccessible)
        // Un verrou réellement tenu reste « tenu ».
        let ouvert = folder.deletingLastPathComponent().appendingPathComponent("jalons-verrou-tenu-\(UUID().uuidString)/x.verrou")
        defer { try? FileManager.default.removeItem(at: ouvert.deletingLastPathComponent()) }
        let premier = try #require(PublicationLock.acquire(at: ouvert))
        guard case .failure(let second) = PublicationLock.essayer(at: ouvert) else {
            Issue.record("un second verrou est pris")
            return
        }
        #expect(second == .tenu)
        withExtendedLifetime(premier) {}
    }

    @Test func theTestProcessItselfHasNoICloudEntitlement() {
        #expect(ICloudEntitlements.missingReason() != nil)
    }

    @Test func aSecondPublisherIsRefusedByTheLock() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("jalons-verrou-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Jalons/publication.verrou")
        var first = PublicationLock.acquire(at: url)
        #expect(first != nil)
        #expect(PublicationLock.acquire(at: url) == nil)
        first = nil
        let again = PublicationLock.acquire(at: url)
        #expect(again != nil)
        withExtendedLifetime(again) {}
    }

    @Test func theLockLivesAsLongAsThePublisher() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let result = bench.make()
        let publisher = try #require(result.publisher)
        #expect(result.offLine == nil)
        #expect(bench.calls.store == 1)
        #expect(PublicationLock.acquire(at: bench.lockURL) == nil)
        withExtendedLifetime(publisher) {}
    }

    @Test func aRefusalIsJournaled() throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        _ = bench.make(arguments: ["Jalons", "-releveICloud"])
        _ = bench.make(arguments: ["Jalons", "-noWatch"])
        #expect(bench.details(of: "refus").isEmpty)
        _ = bench.make(entitlements: "app construite sans profil")
        #expect(bench.details(of: "refus") == ["raison=app construite sans profil"])
        _ = bench.make(identity: nil)
        _ = bench.make(lockHeldElsewhere: true)
        #expect(bench.details(of: "refus").count == 3)
        #expect(bench.details(of: "refus").allSatisfy { $0.hasPrefix("raison=") })
        // Aucune ligne n'est écrite par un refus autre que `refus`.
        #expect(bench.journalLines.count == 3)
    }

    @Test func anAccountChangeLeavesTheOffState() async throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        // Le modèle d'essai lit ses fiches de façon asynchrone : tant qu'il n'a rien lu, rien ne se publie.
        bench.model.start()
        defer { bench.model.sessions.stop() }
        try #require(await eventually(.seconds(5)) { bench.model.sessions.snapshot != nil })
        bench.calls.fake.setAccount(false)
        let publisher = try #require(bench.make().publisher)
        try #require(await eventually(.seconds(5)) { if case .off = publisher.status { true } else { false } })
        // Un compte apparaît : seule la notification de CloudKit en sort, sans relancer l'app.
        bench.calls.fake.setAccount(true)
        NotificationCenter.default.post(name: .CKAccountChanged, object: nil)
        try #require(await eventually(.seconds(5)) { if case .upToDate = publisher.status { true } else { false } })
        #expect(bench.calls.fake.prepareCount >= 2)
    }

    @Test func theMenuShowsThePublicationLine() async throws {
        let bench = try Bench()
        defer { bench.tearDown() }
        let model = bench.model
        #expect(model.publicationLine == nil)
        model.publicationOffLine = "Publication iCloud coupée : option de mise au point"
        #expect(model.publicationLine == "Publication iCloud coupée : option de mise au point")
        model.publicationOffLine = nil

        func publisher(_ store: FakePublicationStore, _ feed: PublicationInput) -> ICloudPublisher {
            let publisher = ICloudPublisher(store: store, mac: "mac-0000000000000001", home: "/maison-fictive/anna",
                                            input: { feed }, journal: bench.journal, window: .milliseconds(20),
                                            heartbeatCheck: .seconds(3600), retryBase: .seconds(60))
            model.publisher = publisher
            publisher.start()
            return publisher
        }

        // Hors service : pas de compte.
        let noAccount = FakePublicationStore()
        noAccount.setAccount(false)
        let off = publisher(noAccount, input())
        defer { off.stop() }
        try #require(await eventually { if case .off = off.status { true } else { false } })
        #expect(model.publicationLine == "iCloud indisponible, rien n'est publié : aucun compte iCloud sur ce Mac")
        off.stop()

        // En échec : une panne passagère, nouvel essai loin.
        let flaky = FakePublicationStore()
        flaky.setScript([.thrown(.transient(retryAfter: nil))])
        let failing = publisher(flaky, input())
        defer { failing.stop() }
        try #require(await eventually { if case .failing = failing.status { true } else { false } })
        #expect(model.publicationLine?.hasPrefix("Publication iCloud en échec depuis ") == true)
        failing.stop()

        // Une feuille trop grande pour iCloud.
        let big = publisher(FakePublicationStore(), input(notices: [String(repeating: "x", count: 900_000)]))
        defer { big.stop() }
        try #require(await eventually { if case .upToDate = big.status { true } else { false } })
        #expect(model.publicationLine?.hasPrefix("Feuille trop grande pour iCloud, non publiée : ") == true)
        big.stop()

        // Tout va bien : aucune ligne.
        let fine = publisher(FakePublicationStore(), input())
        defer { fine.stop() }
        try #require(await eventually { if case .upToDate = fine.status { true } else { false } })
        #expect(model.publicationLine == nil)
    }
}
