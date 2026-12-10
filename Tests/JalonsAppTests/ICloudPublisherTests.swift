import Foundation
import JalonsCore
import Observation
import Testing
@testable import Jalons

// L'éditeur sur un magasin factice. Chemins, noms, titres et questions sont inventés ; le journal des tests vit dans
// un dossier temporaire, jamais sous ~/Library.

private let home = "/maison-fictive/anna"
private let macOne = "mac-0000000000000001"
private let macTwo = "mac-0000000000000002"

/// Les entrées de l'éditeur passent par un objet observable, pour que l'observation marche.
@MainActor @Observable
private final class TestFeed {
    var input: PublicationInput?
}

/// Une horloge qu'on avance à la main, pour le battement.
private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var offset: TimeInterval = 0

    func advance(_ seconds: TimeInterval) { lock.withLock { offset += seconds } }
    func date() -> Date {
        let shift = lock.withLock { offset }
        return Date().addingTimeInterval(shift)
    }
}

/// Une horloge à date fixée, déplacée à la main : le fuseau et le jour d'un test ne dépendent pas de l'heure réelle.
private final class FixedClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    init(_ date: Date) { current = date }
    func set(_ date: Date) { lock.withLock { current = date } }
    func date() -> Date { lock.withLock { current } }
}

private func source(_ stem: String, watchUnavailable: Bool = false) -> PublicationSource {
    PublicationSource(path: "\(home)/Dev/depot-\(stem)/\(stem).md", state: .failed(.noSpecChosen),
                      place: WaitPlace(repository: "/depot-fictif-\(stem)", copyRoots: ["/depot-fictif-\(stem)"],
                                       plansByCopy: [:]),
                      watchUnavailable: watchUnavailable)
}

private func question(_ text: String, session: String = "session-1", title: String = "Session fictive") -> Wait {
    Wait(sessionID: session, sessionTitle: title, kind: .question(text), since: Date(timeIntervalSince1970: 1_000),
         plan: nil, turn: "tour-1")
}

private func inputOf(_ sources: [PublicationSource], waits: [String: [Wait]] = [:], complete: Bool = true,
                     notices: [String] = []) -> PublicationInput {
    PublicationInput(sources: sources, layout: WaitBoard.Layout(waits: waits, pointers: [:]), sessionsNotices: notices,
                     sessionsComplete: complete, now: Date(timeIntervalSince1970: 1_700_000_000))
}

private func wanted(_ input: PublicationInput, mac: String = macOne) throws -> [DesiredRecord] {
    try PublicationPlanner.desired(input, home: home, mac: mac)
}

private func storedFeuille(_ name: String, mac: String) -> StoredRecord {
    StoredRecord(name: name, kind: .feuille, mac: mac, publishedAt: Date(timeIntervalSince1970: 5),
                 createdAt: Date(timeIntervalSince1970: 5), format: 1, instantane: Data("ancien".utf8))
}

private func storedWait(_ name: String, mac: String) -> StoredRecord {
    StoredRecord(name: name, kind: .attente, mac: mac, publishedAt: nil, createdAt: Date(timeIntervalSince1970: 5),
                 format: nil, instantane: nil)
}

/// Attend une condition, au plus `timeout` ; faux au bout, jamais une attente sans fin.
@MainActor
private func eventually(_ timeout: Duration = .seconds(3), _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}

@MainActor
private func isUpToDate(_ publisher: ICloudPublisher) -> Bool {
    if case .upToDate = publisher.status { return true }
    return false
}

@MainActor
private func isFailing(_ publisher: ICloudPublisher) -> Bool {
    if case .failing = publisher.status { return true }
    return false
}

/// Le banc d'un test : entrées, faux magasin, journal temporaire.
@MainActor
private final class Rig {
    let feed = TestFeed()
    let store = FakePublicationStore()
    let folder: URL
    let journalURL: URL
    let journal: PublicationJournal
    private(set) var publishers: [ICloudPublisher] = []

    init() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-editeur-\(UUID().uuidString)",
                                                                               isDirectory: true)
        journalURL = folder.appendingPathComponent("publication.log")
        journal = PublicationJournal(url: journalURL)
    }

    func make(mac: String = macOne, window: Duration = .milliseconds(50), heartbeat: Duration = .seconds(3600),
              retryBase: Duration = .milliseconds(100), retryCap: Duration = .seconds(300),
              limit: (records: Int, bytes: Int) = (400, 1_500_000),
              now: @escaping () -> Date = Date.init, fuseau: TimeZone = .current) -> ICloudPublisher {
        let feed = self.feed
        let publisher = ICloudPublisher(store: store, mac: mac, home: home, input: { feed.input }, journal: journal,
                                        window: window, heartbeatCheck: heartbeat, retryBase: retryBase,
                                        retryCap: retryCap, requestLimit: limit, now: now, fuseau: fuseau)
        publishers.append(publisher)
        return publisher
    }

    var log: String { (try? String(contentsOf: journalURL, encoding: .utf8)) ?? "" }
    /// Les lignes du journal d'un événement, sans l'horodatage.
    func lines(of event: String) -> [String] {
        log.split(separator: "\n").map(String.init).compactMap { line in
            let parts = line.components(separatedBy: " | ")
            return parts.count == 3 && parts[1] == event ? parts[2] : nil
        }
    }
    var rotatedLog: String { (try? String(contentsOf: URL(fileURLWithPath: journalURL.path + ".1"), encoding: .utf8)) ?? "" }

    func tearDown() {
        publishers.forEach { $0.stop() }
        store.openGate()
        store.openFetchGate()
        try? FileManager.default.removeItem(at: folder)
    }
}

@MainActor @Suite(.serialized) struct ICloudPublisherTests {
    // MARK: - Départ et reprise

    @Test func nothingIsPublishedBeforeTheFirstSessionsRead() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let publisher = rig.make()
        publisher.start()
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.applyCount == 0)
        #expect(rig.store.prepareCount == 0)
        #expect(rig.store.fetchAllCount == 0)
        // La première lecture arrive : l'observation la voit, et la publication part.
        rig.feed.input = inputOf([source("a")])
        try #require(await eventually { rig.store.applyCount == 1 })
        #expect(rig.store.fetchAllCount == 1)
    }

    @Test func theFirstPublicationReadsTheZoneThenRewritesWhatIsOwned() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let input = inputOf([source("a")], waits: [source("a").path: [question("Une question ?")]])
        let foreign = storedFeuille("feuille-00000000000000bb", mac: macTwo)
        rig.store.seed([storedFeuille("feuille-00000000000000aa", mac: macOne),
                        storedWait("attente-ancienne-1", mac: macOne), foreign])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { isUpToDate(publisher) })
        #expect(rig.store.prepareCount == 1)
        #expect(rig.store.fetchAllCount == 1)
        #expect(rig.store.applyCount == 1)
        let desired = try wanted(input)
        let batch = try #require(rig.store.batches.first)
        #expect(batch == FakePublicationStore.Batch(saves: desired.map(\.name),
                                                     deletes: ["attente-ancienne-1", "feuille-00000000000000aa"]))
        let zone = rig.store.records
        #expect(zone["feuille-00000000000000aa"] == nil)
        #expect(zone["attente-ancienne-1"] == nil)
        #expect(zone["feuille-00000000000000bb"] == foreign)
        #expect(Set(zone.keys) == Set(desired.map(\.name)).union(["feuille-00000000000000bb"]))
        for record in desired {
            #expect(zone[record.name]?.mac == macOne)
        }
    }

    @Test func aFeuilleUnfollowedWhileQuitDisappearsAtLaunch() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let both = inputOf([source("a"), source("b")])
        rig.feed.input = both
        let first = rig.make()
        first.start()
        try #require(await eventually { isUpToDate(first) })
        let bothNames = Set(try wanted(both).map(\.name))
        #expect(Set(rig.store.records.keys) == bothNames)
        first.stop()
        // Jalons quittée, la feuille « b » n'est plus suivie ; au lancement suivant, elle disparaît d'iCloud.
        let onlyA = inputOf([source("a")])
        rig.feed.input = onlyA
        let second = rig.make()
        second.start()
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(second) })
        #expect(Set(rig.store.records.keys) == Set(try wanted(onlyA).map(\.name)))
        #expect(rig.store.batches.last?.deletes.count == 1)
    }

    @Test func aRestartRewritesWaitsAsUpdatesNeverCreations() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let input = inputOf([source("a")], waits: [source("a").path: [question("Une question ?")]])
        rig.feed.input = input
        let first = rig.make()
        first.start()
        try #require(await eventually { isUpToDate(first) })
        let desired = try wanted(input)
        let waitName = try #require(desired.first { $0.kind == .attente }?.name)
        #expect(rig.store.creations.sorted() == desired.map(\.name).sorted())
        first.stop()
        let second = rig.make()
        second.start()
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(second) })
        let batch = try #require(rig.store.batches.last)
        #expect(batch.saves.contains(waitName))
        // Écrite de nouveau, la même attente reste une mise à jour : aucune création de plus.
        #expect(rig.store.creations.sorted() == desired.map(\.name).sorted())
        #expect(rig.store.records[waitName]?.createdAt != nil)
    }

    // MARK: - Regroupement et une publication à la fois

    @Test func changesWithinTheWindowMakeOnePublication() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        rig.feed.input = inputOf([source("a", watchUnavailable: true)])
        await Task.yield()
        rig.feed.input = inputOf([source("a"), source("b")])
        await Task.yield()
        let last = inputOf([source("a"), source("b"), source("c")])
        rig.feed.input = last
        try #require(await eventually { rig.store.applyCount >= 1 })
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.applyCount == 1)
        #expect(Set(rig.store.records.keys) == Set(try wanted(last).map(\.name)))
        #expect(rig.log.components(separatedBy: " | publication | ").count == 2)
    }

    @Test func aChangeDuringAPublicationIsPublishedAfterItNeverAlongside() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.closeGate()
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.inFlight == 1 })
        let changed = inputOf([source("a", watchUnavailable: true)])
        rig.feed.input = changed
        // Assez pour que la fenêtre s'écoule plusieurs fois : aucune seconde écriture ne part, la porte est fermée.
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.applyCount == 1)
        #expect(rig.store.maxInFlight == 1)
        rig.store.openGate()
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.maxInFlight == 1)
        let desired = try #require(try wanted(changed).first)
        guard case .feuille(_, let instantane, _) = desired.payload else {
            Issue.record("la charge utile n'est pas une feuille")
            return
        }
        #expect(rig.store.records[desired.name]?.instantane == instantane)
    }

    // MARK: - Échecs

    @Test func aTransientFailureIsRetriedAfterTheBackoffNotInALoop() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setScript(Array(repeating: .thrown(.transient(retryAfter: nil)), count: 3))
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make(retryBase: .milliseconds(250))
        var sawFailing = false
        var failingLine: String?
        var failingStatus: ICloudPublisher.Status?
        publisher.start()
        try #require(await eventually(.seconds(5)) {
            if isFailing(publisher), !sawFailing {
                sawFailing = true
                failingLine = publisher.menuLine
                failingStatus = publisher.status
            }
            return rig.store.applyCount == 4 && isUpToDate(publisher)
        })
        #expect(sawFailing)
        if case .failing(let since, let reason)? = failingStatus {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "HH:mm"
            #expect(!reason.isEmpty)
            #expect(failingLine == "Publication iCloud en échec depuis \(formatter.string(from: since)) : \(reason)")
        } else {
            Issue.record("le statut n'est pas « en échec »")
        }
        let times = rig.store.applyTimes
        try #require(times.count == 4)
        #expect(times[0].duration(to: times[1]) >= .milliseconds(250))
        #expect(times[1].duration(to: times[2]) >= .milliseconds(500))
        #expect(times[2].duration(to: times[3]) >= .milliseconds(1000))
        // Après la réussite, le décompte repart de zéro : le nouvel échec attend le délai de base (250 ms), pas huit fois
        // plus (2 000 ms). La borne haute, à 1 250 ms, est à 1 000 ms de l'attendu et à 750 ms de la valeur fautive.
        rig.store.setScript([.thrown(.transient(retryAfter: nil))])
        rig.feed.input = inputOf([source("a", watchUnavailable: true)])
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 6 && isUpToDate(publisher) })
        let again = rig.store.applyTimes
        #expect(again[4].duration(to: again[5]) >= .milliseconds(250))
        #expect(again[4].duration(to: again[5]) < .milliseconds(1250))
    }

    @Test func aRetryAfterLongerThanTheBackoffIsWaitedFor() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setScript([.thrown(.transient(retryAfter: 0.6))])
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 2 && isUpToDate(publisher) })
        let times = rig.store.applyTimes
        // Le délai de base est de 100 ms : seule la demande du serveur fait attendre 600 ms.
        #expect(times[0].duration(to: times[1]) >= .milliseconds(600))
        #expect(rig.lines(of: "echec") == ["code=transient detail=- nouvel_essai_s=0.6"])
    }

    @Test func theRetryDelayNeverExceedsTheCap() async throws {
        // Le doublement seul : 100, 200, puis 400 ms plafonnés à 250.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.store.setScript(Array(repeating: .thrown(.transient(retryAfter: nil)), count: 3))
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make(retryCap: .milliseconds(250))
            publisher.start()
            try #require(await eventually(.seconds(5)) { rig.store.applyCount == 4 && isUpToDate(publisher) })
            #expect(rig.lines(of: "echec").map { $0.components(separatedBy: " ").last }
                    == ["nouvel_essai_s=0.1", "nouvel_essai_s=0.2", "nouvel_essai_s=0.25"])
            let times = rig.store.applyTimes
            #expect(times[2].duration(to: times[3]) >= .milliseconds(250))
            #expect(times[2].duration(to: times[3]) < .milliseconds(1500))
        }
        // La demande du serveur, démesurée, est plafonnée elle aussi.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.store.setScript([.thrown(.transient(retryAfter: 100_000))])
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make(retryCap: .milliseconds(300))
            publisher.start()
            try #require(await eventually(.seconds(5)) { rig.store.applyCount == 2 && isUpToDate(publisher) })
            #expect(rig.lines(of: "echec") == ["code=transient detail=- nouvel_essai_s=0.3"])
        }
    }

    @Test func aTransientFailureJournalsItsCloudKitCode() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        // 7 : une limite de débit ; sans code, le détail reste « - ».
        rig.store.setScript([.thrown(.transient(retryAfter: nil, code: 7)), .thrown(.transient(retryAfter: nil))])
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 3 && isUpToDate(publisher) })
        #expect(rig.lines(of: "echec").map { $0.components(separatedBy: " ").prefix(2).joined(separator: " ") }
                == ["code=transient detail=7", "code=transient detail=-"])
    }

    @Test func aZoneLostTwiceInARowIsPreparedAgainAtTheNextTry() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setScript([.thrown(.zoneMissing), .thrown(.zoneMissing)])
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 3 && isUpToDate(publisher) })
        // Départ, nouvel essai immédiat après le premier échec, puis la zone préparée de nouveau après le délai.
        #expect(rig.store.prepareCount == 3)
        let times = rig.store.applyTimes
        #expect(times[1].duration(to: times[2]) >= .milliseconds(100))
        #expect(rig.lines(of: "echec").count == 2)
    }

    @Test func aMissingZoneIsPreparedAgain() async throws {
        for rendered in [false, true] {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make()
            publisher.start()
            try #require(await eventually { isUpToDate(publisher) })
            #expect(rig.store.prepareCount == 1)
            if rendered {
                rig.store.setScript([.forOne(.zoneMissing)])
            } else {
                rig.store.dropZone()
            }
            // « a » ne change pas : seul un miroir vidé la réécrit dans la zone recréée.
            let latest = inputOf([source("a"), source("b")])
            rig.feed.input = latest
            try #require(await eventually { rig.store.applyCount == 3 && isUpToDate(publisher) })
            #expect(rig.store.prepareCount == 2)
            #expect(rig.store.fetchAllCount == 2)
            #expect(Set(rig.store.records.keys) == Set(try wanted(latest).map(\.name)))
            for record in try wanted(latest) {
                guard case .feuille(_, let instantane, _) = record.payload else { continue }
                #expect(rig.store.records[record.name]?.instantane == instantane)
            }
        }
    }

    @Test func noAccountTurnsPublishingOffAndSaysIt() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setAccount(false)
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { publisher.status == .off("aucun compte iCloud sur ce Mac") })
        #expect(publisher.menuLine == "iCloud indisponible, rien n'est publié : aucun compte iCloud sur ce Mac")
        #expect(rig.store.applyCount == 0)
        // Rien ne repart de soi-même : ni changement ni battement ne font sortir de « off ».
        rig.feed.input = inputOf([source("a", watchUnavailable: true)])
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.prepareCount == 1)
    }

    @Test func aSignInAfterNoAccountPublishesAgain() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setAccount(false)
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { if case .off = publisher.status { true } else { false } })
        rig.store.setAccount(true)
        publisher.accountChanged()
        try #require(await eventually { isUpToDate(publisher) })
        #expect(publisher.menuLine == nil)
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    @Test func aDeletedZoneStopsUntilAnAccountChange() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setScript([.thrown(.zoneDeletedByUser)])
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make(heartbeat: .milliseconds(20))
        publisher.start()
        let reason = "données iCloud de Jalons effacées dans les réglages"
        try #require(await eventually { publisher.status == .off(reason) })
        #expect(publisher.menuLine == "iCloud indisponible, rien n'est publié : \(reason)")
        // Le battement tourne, et ne recrée rien.
        try await Task.sleep(for: .milliseconds(400))
        #expect(rig.store.applyCount == 1)
        #expect(rig.store.prepareCount == 1)
        #expect(rig.store.records.isEmpty)
        publisher.accountChanged()
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.prepareCount == 2)
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    @Test func aFailedRecordIsRetriedAtTheNextPublication() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let input = inputOf([source("a"), source("b")])
        let desired = try wanted(input)
        let failedName = try #require(desired.first?.name)
        rig.store.setScript([.forOne(.transient(retryAfter: nil))])
        rig.feed.input = input
        let publisher = rig.make()
        var sawFailing = false
        publisher.start()
        try #require(await eventually(.seconds(5)) {
            if isFailing(publisher) { sawFailing = true }
            return rig.store.applyCount == 2 && isUpToDate(publisher)
        })
        #expect(sawFailing)
        // La seconde écriture ne reprend que l'enregistrement en échec : l'autre est au miroir.
        #expect(rig.store.batches.count == 2)
        #expect(rig.store.batches.last == FakePublicationStore.Batch(saves: [failedName], deletes: []))
        #expect(Set(rig.store.records.keys) == Set(desired.map(\.name)))
    }

    @Test func aSingleRecordRefusedAsTooLargeIsSaidInFrenchNotByItsCode() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setRecordLimit(0)
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make(retryBase: .seconds(60))
        publisher.start()
        try #require(await eventually { isFailing(publisher) })
        let line = try #require(publisher.menuLine)
        #expect(line.hasSuffix(" : un enregistrement est trop gros pour iCloud"), "ligne : \(line)")
        #expect(rig.lines(of: "echec").contains { $0.contains("detail=enregistrement_trop_gros") })
        #expect(!rig.lines(of: "echec").contains { $0.contains("detail=requestTooLarge") })
    }

    @Test func theFailingLineCarriesTheDateOfAnOlderFailure() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        // 15 nov. 2023, 07:13 à Tokyo.
        let debut = Date(timeIntervalSince1970: 1_700_000_000)
        let clock = FixedClock(debut)
        rig.store.setScript([.thrown(.transient(retryAfter: nil))])
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make(retryBase: .seconds(60), now: clock.date, fuseau: tokyo)
        publisher.start()
        try #require(await eventually { isFailing(publisher) })
        #expect(publisher.menuLine == "Publication iCloud en échec depuis 07:13 : iCloud ne répond pas")
        clock.set(debut.addingTimeInterval(86_400))
        #expect(publisher.menuLine == "Publication iCloud en échec depuis 15 nov. à 07:13 : iCloud ne répond pas")
    }

    // MARK: - Battement

    @Test func theHeartbeatRewritesFeuillesButNotWaits() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let clock = TestClock()
        let input = inputOf([source("a")], waits: [source("a").path: [question("Une question ?")]])
        rig.feed.input = input
        let publisher = rig.make(heartbeat: .milliseconds(30), now: clock.date)
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        let desired = try wanted(input)
        let feuilleName = try #require(desired.first { $0.kind == .feuille }?.name)
        // Sans changement et avant l'heure, les battements n'écrivent rien.
        try await Task.sleep(for: .milliseconds(200))
        #expect(rig.store.applyCount == 1)
        clock.advance(1300)
        try #require(await eventually { rig.store.applyCount == 2 })
        #expect(rig.store.batches.last == FakePublicationStore.Batch(saves: [feuilleName], deletes: []))
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.applyCount == 2)
        #expect(rig.log.contains("raison=battement"))
    }

    @Test func anIdleMacDoesNotRereadTheZoneEachMinute() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.feed.input = inputOf([])
        let publisher = rig.make(heartbeat: .milliseconds(20))
        publisher.start()
        try #require(await eventually { rig.store.fetchAllCount == 1 })
        // Dix passes du battement au moins, et la zone n'est pas relue.
        try await Task.sleep(for: .milliseconds(500))
        #expect(rig.store.fetchAllCount == 1)
        #expect(rig.store.prepareCount == 1)
        #expect(rig.store.applyCount == 0)
        #expect(!rig.log.contains(" | publication | "))
    }

    // MARK: - Fiches incomplètes

    @Test func incompleteSessionsDeleteNoPublishedWait() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let path = source("a").path
        let withWait = inputOf([source("a")], waits: [path: [question("Une question ?")]])
        rig.feed.input = withWait
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { isUpToDate(publisher) })
        let waitName = try #require(try wanted(withWait).first { $0.kind == .attente }?.name)
        #expect(rig.store.records[waitName] != nil)
        // Les fiches deviennent illisibles : l'attente n'est plus vue, mais elle reste publiée.
        rig.feed.input = inputOf([source("a")], complete: false)
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.records[waitName] != nil)
        #expect(rig.store.batches.last?.deletes == [])
        #expect(rig.log.contains("gardees=1"))
        // La lecture redevient complète : l'attente absente est enfin effacée.
        rig.feed.input = inputOf([source("a")])
        try #require(await eventually { rig.store.applyCount == 3 && isUpToDate(publisher) })
        #expect(rig.store.records[waitName] == nil)
        #expect(rig.store.batches.last?.deletes == [waitName])
    }

    // MARK: - Compte

    @Test func accountChangeRereadsTheZone() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { isUpToDate(publisher) })
        #expect(rig.store.fetchAllCount == 1)
        publisher.accountChanged()
        try #require(await eventually { rig.store.fetchAllCount == 2 && rig.store.applyCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.prepareCount == 2)
        #expect(rig.log.contains("raison=compte"))
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    @Test func anAccountChangeDuringAPublicationRereadsTheZone() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.closeGate()
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.inFlight == 1 })
        // Un autre compte : sa zone est vide. L'écriture en vol appartient à l'ancien compte.
        rig.store.wipeZone()
        publisher.accountChanged()
        rig.store.openGate()
        try #require(await eventually { rig.store.fetchAllCount == 2 && rig.store.applyCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.maxInFlight == 1)
        // Si les résultats de l'ancienne écriture étaient entrés dans le miroir, la feuille serait crue publiée.
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    @Test func aZoneMissingAgainIsNotRetriedInALoop() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        // La zone rend `zoneMissing` aux deux premières écritures : une reprise aussitôt, puis l'attente du délai.
        rig.store.setScript([.thrown(.zoneMissing), .thrown(.zoneMissing)])
        rig.feed.input = inputOf([source("a")])
        let publisher = rig.make(retryBase: .seconds(1))
        var sawFailing = false
        publisher.start()
        try #require(await eventually(.seconds(5)) {
            if isFailing(publisher) { sawFailing = true }
            return rig.store.applyCount == 3 && isUpToDate(publisher)
        })
        #expect(sawFailing)
        let times = rig.store.applyTimes
        try #require(times.count == 3)
        // Une seule reprise sans délai : la deuxième écriture suit la première de près, la troisième attend `retryBase`
        // (1 s). La borne haute, à 500 ms, est à 500 ms de l'attendu (une reprise immédiate) et à 500 ms de la valeur
        // fautive (une reprise qui attendrait `retryBase`).
        #expect(times[0].duration(to: times[1]) < .milliseconds(500))
        #expect(times[1].duration(to: times[2]) >= .seconds(1))
        // Départ, reprise immédiate, puis la zone préparée de nouveau au nouvel essai.
        #expect(rig.store.prepareCount == 3)
    }

    @Test func anAccountChangeRewritesUnchangedFeuillesToTheNewZone() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        // Un autre compte, une zone vide ; la feuille, elle, n'a pas changé.
        rig.store.wipeZone()
        publisher.accountChanged()
        try #require(await eventually { rig.store.fetchAllCount == 2 && isUpToDate(publisher) })
        #expect(rig.store.applyCount == 2)
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    @Test func anAccountChangeDuringTheZoneReadKeepsTheOldStateOut() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        // Dans l'ancienne zone, une feuille de ce Mac que la nouvelle n'a pas.
        rig.store.seed([storedFeuille("feuille-00000000000000aa", mac: macOne)])
        rig.store.closeFetchGate()
        let input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.fetchSuspended == 1 })
        // La lecture de l'ancienne zone est suspendue : le compte change, la zone est celle du nouveau compte.
        rig.store.wipeZone()
        publisher.accountChanged()
        rig.store.openFetchGate()
        try #require(await eventually { rig.store.applyCount >= 1 && isUpToDate(publisher) })
        // Le résultat de l'ancienne lecture est jeté : la zone est relue, et rien n'est effacé dans la nouvelle.
        #expect(rig.store.fetchAllCount == 2)
        #expect(rig.store.batches == [FakePublicationStore.Batch(saves: try wanted(input).map(\.name), deletes: [])])
        #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
    }

    // MARK: - Lots

    @Test func aLargeStartIsSplitIntoRequestsTheServerAccepts() async throws {
        let stems = ["a", "b", "c", "d", "e"]
        let input = inputOf(stems.map { source($0) })
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.store.setRecordLimit(2)
            rig.feed.input = input
            let publisher = rig.make()
            publisher.start()
            try #require(await eventually { rig.store.records.count == 5 && isUpToDate(publisher) })
            #expect(rig.store.rejectedCount >= 1)
            #expect(rig.store.batches.allSatisfy { $0.count <= 2 })
            #expect(Set(rig.store.records.keys) == Set(try wanted(input).map(\.name)))
        }
        do {
            // La limite de l'éditeur lui-même : aucun refus du serveur n'est nécessaire.
            let rig = Rig()
            defer { rig.tearDown() }
            rig.feed.input = input
            let publisher = rig.make(limit: (2, 1_500_000))
            publisher.start()
            try #require(await eventually { rig.store.records.count == 5 && isUpToDate(publisher) })
            #expect(rig.store.rejectedCount == 0)
            #expect(rig.store.batches.count == 3)
            #expect(rig.store.batches.allSatisfy { $0.count <= 2 })
        }
    }

    // MARK: - Arrêt

    @Test func stopEndsEveryTimer() async throws {
        // La fenêtre : une demande suivie aussitôt d'un arrêt n'écrit rien.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make()
            publisher.start()
            publisher.stop()
            try await Task.sleep(for: .milliseconds(300))
            #expect(rig.store.applyCount == 0)
            #expect(rig.store.prepareCount == 0)
        }
        // Le nouvel essai : un arrêt pendant l'attente supprime l'essai suivant.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.store.setScript([.thrown(.transient(retryAfter: nil))])
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make()
            publisher.start()
            try #require(await eventually { isFailing(publisher) })
            publisher.stop()
            try await Task.sleep(for: .milliseconds(400))
            #expect(rig.store.applyCount == 1)
        }
        // Le battement et les changements : plus rien après l'arrêt.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            let clock = TestClock()
            rig.feed.input = inputOf([source("a")])
            let publisher = rig.make(heartbeat: .milliseconds(20), now: clock.date)
            publisher.start()
            try #require(await eventually { isUpToDate(publisher) })
            publisher.stop()
            let applies = rig.store.applyCount
            let fetches = rig.store.fetchAllCount
            clock.advance(5000)
            rig.feed.input = inputOf([source("a", watchUnavailable: true)])
            publisher.requestPublication(reason: "essai")
            try await Task.sleep(for: .milliseconds(400))
            #expect(rig.store.applyCount == applies)
            #expect(rig.store.fetchAllCount == fetches)
            #expect(rig.log.contains(" | arret"))
        }
        // Un lot en vol à l'arrêt : le lot suivant ne part pas.
        do {
            let rig = Rig()
            defer { rig.tearDown() }
            rig.store.closeGate()
            rig.feed.input = inputOf([source("a"), source("b")])
            let publisher = rig.make(limit: (1, 1_500_000))
            publisher.start()
            try #require(await eventually { rig.store.inFlight == 1 })
            publisher.stop()
            rig.store.openGate()
            try await Task.sleep(for: .milliseconds(300))
            #expect(rig.store.applyCount == 1)
        }
    }

    // MARK: - Journal

    @Test func theJournalSpeaksTheClosedVocabulary() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        rig.store.setScript([.thrown(.transient(retryAfter: nil))])
        rig.feed.input = inputOf([source("a")], waits: [source("a").path: [question("Une question ?")]])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 2 && isUpToDate(publisher) })
        rig.feed.input = inputOf([source("a", watchUnavailable: true)])
        try #require(await eventually(.seconds(5)) { rig.store.applyCount == 3 && isUpToDate(publisher) })
        // Une feuille devenue trop grande : le journal le dit, sans publication.
        let huge = inputOf([source("a", watchUnavailable: true)], notices: [String(repeating: "x", count: 900_000)])
        rig.feed.input = huge
        try #require(await eventually(.seconds(5)) { !rig.lines(of: "taille").isEmpty })
        publisher.stop()
        rig.journal.write("refus", "raison=option-de-mise-au-point")

        let expected: [String: [String]] = [
            "depart": ["mac", "fenetre_s", "battement_s"],
            "zone": ["enregistrements", "de_ce_mac"],
            "changement": ["feuilles", "attentes", "alertes"],
            "publication": ["raison", "enregistrees", "effacees", "octets", "duree_ms", "lots"],
            "taille": ["feuille", "octets"],
            "echec": ["code", "detail", "nouvel_essai_s"],
            "refus": ["raison"],
            "arret": [],
        ]
        let reasons: Set<String> = ["depart", "changement", "battement", "compte", "nouvel-essai", "zone"]
        let stamp = try Regex(#"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}(Z|[+-]\d{2}:\d{2})$"#)
        var seen = Set<String>()
        let lines = rig.log.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        #expect(!lines.isEmpty)
        for line in lines {
            let parts = line.components(separatedBy: " | ")
            try #require(parts.count == 3, "ligne mal formée")
            #expect(parts[0].wholeMatch(of: stamp) != nil)
            let event = parts[1]
            let keys = parts[2].split(separator: " ").map { String($0.split(separator: "=", maxSplits: 1)[0]) }
            guard let shape = expected[event] else {
                Issue.record("événement hors de la liste fermée : \(event)")
                continue
            }
            seen.insert(event)
            let allowed = event == "publication" ? [shape, shape + ["gardees"]] : [shape]
            #expect(allowed.contains(keys), "champs inattendus pour \(event)")
            for pair in parts[2].split(separator: " ") {
                #expect(pair.contains("="))
                if event == "taille", pair.hasPrefix("feuille=") {
                    #expect(pair.hasPrefix("feuille=feuille-"))
                }
                if event == "taille", pair.hasPrefix("octets=") {
                    #expect(Int(pair.dropFirst("octets=".count)) != nil)
                }
                if event == "publication", pair.hasPrefix("raison=") {
                    #expect(reasons.contains(String(pair.dropFirst("raison=".count))))
                }
            }
        }
        #expect(seen == Set(expected.keys))
    }

    @Test func theJournalCarriesCountsNeverTitlesOrQuestions() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let titled = source("Titre-ESSAI-7f3a")
        let waiting = question("Question-ESSAI-91c2", title: "Titre-ESSAI-7f3a")
        rig.feed.input = inputOf([titled], waits: [titled.path: [waiting]])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        // Un changement, pour que la ligne « changement » existe aussi.
        rig.feed.input = inputOf([source("Titre-ESSAI-7f3a", watchUnavailable: true)],
                                 waits: [titled.path: [question("Question-ESSAI-91c2", title: "Titre-ESSAI-7f3a")]])
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        publisher.stop()
        let text = rig.log + rig.rotatedLog
        #expect(text.contains(" | changement | "))
        #expect(text.contains(" | publication | "))
        #expect(!text.contains("Titre-ESSAI-7f3a"))
        #expect(!text.contains("Question-ESSAI-91c2"))
    }

    @Test func theJournalTurnsOverAtItsLimit() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-journal-\(UUID().uuidString)",
                                                                                   isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("publication.log")
        let small = PublicationJournal(url: url, limit: 400)
        for index in 1...30 {
            small.write("zone", "enregistrements=\(index) de_ce_mac=0")
        }
        let current = try String(contentsOf: url, encoding: .utf8)
        let rotated = try String(contentsOf: URL(fileURLWithPath: url.path + ".1"), encoding: .utf8)
        #expect(current.utf8.count <= 400)
        #expect(!rotated.isEmpty)
        #expect(rotated.utf8.count <= 400)
        #expect(current.contains("enregistrements=30 "))
        #expect(!current.contains("enregistrements=1 "))
        // Plus d'une génération : seule la précédente reste.
        #expect(!rotated.contains("enregistrements=1 "))

        // Écrit de plusieurs fils à la fois, le journal garde chaque ligne entière.
        let shared = folder.appendingPathComponent("partage.log")
        let busy = PublicationJournal(url: shared, limit: 1_000_000)
        DispatchQueue.concurrentPerform(iterations: 200) { index in
            busy.write("zone", "enregistrements=\(index) de_ce_mac=0")
        }
        let lines = try String(contentsOf: shared, encoding: .utf8).split(separator: "\n")
        #expect(lines.count == 200)
        #expect(lines.allSatisfy { $0.components(separatedBy: " | ").count == 3 })
    }

    // MARK: - Ligne du menu

    @Test func aTooLargeFeuilleIsSaidInTheMenu() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let huge = inputOf([source("grosse")], notices: [String(repeating: "x", count: 900_000)])
        let desired = try #require(try wanted(huge).first)
        guard case .feuille(_, let instantane, let specName) = desired.payload else {
            Issue.record("la charge utile n'est pas une feuille")
            return
        }
        #expect(instantane.count > PublicationPlanner.sizeLimit)
        rig.feed.input = huge
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { isUpToDate(publisher) })
        #expect(publisher.menuLine == "Feuille trop grande pour iCloud, non publiée : \(specName) (\(instantane.count / 1000) Ko)")
        #expect(rig.store.applyCount == 0)
        // Une feuille redevenue assez petite est publiée, et la ligne disparaît.
        rig.feed.input = inputOf([source("grosse")])
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        #expect(publisher.menuLine == nil)
    }

    @Test func aTooLargeFeuilleIsSaidInTheJournalOnce() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let huge = inputOf([source("grosse")], notices: [String(repeating: "x", count: 900_000)])
        let desired = try #require(try wanted(huge).first)
        guard case .feuille(_, let instantane, _) = desired.payload else {
            Issue.record("la charge utile n'est pas une feuille")
            return
        }
        rig.feed.input = huge
        let publisher = rig.make(heartbeat: .milliseconds(20))
        publisher.start()
        try #require(await eventually { isUpToDate(publisher) })
        // Plusieurs passes du battement, et rien de plus dans le journal.
        try await Task.sleep(for: .milliseconds(400))
        #expect(rig.lines(of: "taille") == ["feuille=\(desired.name) octets=\(instantane.count)"])
        #expect(rig.lines(of: "publication").isEmpty)
        #expect(rig.store.applyCount == 0)
    }

    @Test func theKeptCountIsTheKeptWaitsAloneWhenAFeuilleIsTooLarge() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        let path = source("a").path
        rig.feed.input = inputOf([source("a"), source("b")], waits: [path: [question("Une question ?")]])
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        // Les fiches deviennent illisibles (l'attente est gardée), « b » n'est plus suivie (son effacement est écrit),
        // et « a » devient trop grande (jamais comptée parmi les attentes gardées).
        rig.feed.input = inputOf([source("a")], complete: false, notices: [String(repeating: "x", count: 900_000)])
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        let published = rig.lines(of: "publication")
        try #require(published.count == 2)
        #expect(published[1].contains(" effacees=1 "))
        #expect(published[1].hasSuffix(" gardees=1"))
        #expect(rig.lines(of: "taille").count == 1)
    }

    // MARK: - Les alertes

    private func voulue(_ name: String, count: Int = 1) -> AlerteVoulue {
        AlerteVoulue(nom: name, niveau: .actif, nombre: count, feuille: "feuille-0000000000000001",
                     titreFeuille: "Titre-ESSAI-7f3a", question: "Question-ESSAI-91c2",
                     depuis: Date(timeIntervalSince1970: 1_000))
    }

    @Test func anAlertIsWrittenCountedAndReplaced() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        var input = inputOf([source("a")])
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        #expect(rig.lines(of: "changement").isEmpty)
        // Une alerte voulue : écrite, et comptée dans la ligne « changement ».
        input.alerte = voulue("alerte-1700000000000")
        rig.feed.input = input
        try #require(await eventually { rig.store.applyCount == 2 && isUpToDate(publisher) })
        let first = try #require(rig.store.records["alerte-1700000000000"])
        #expect(first.kind == .alerte)
        #expect(first.mac == macOne)
        #expect(rig.lines(of: "changement") == ["feuilles=0 attentes=0 alertes=1"])
        // Les octets de l'alerte comptent son titre et sa question : 16 + 19.
        #expect(rig.lines(of: "publication").last?.contains(" octets=35 ") == true)
        // Une plus récente : l'ancienne s'efface (un enregistrement ajouté, un retiré).
        input.alerte = voulue("alerte-1700000900000", count: 2)
        rig.feed.input = input
        try #require(await eventually { rig.store.applyCount == 3 && isUpToDate(publisher) })
        #expect(rig.store.records["alerte-1700000000000"] == nil)
        #expect(rig.store.records["alerte-1700000900000"]?.kind == .alerte)
        #expect(rig.lines(of: "changement").last == "feuilles=0 attentes=0 alertes=2")
        // Plus aucune : la dernière s'efface.
        input.alerte = nil
        rig.feed.input = input
        try #require(await eventually { rig.store.applyCount == 4 && isUpToDate(publisher) })
        #expect(rig.store.records.values.filter { $0.kind == .alerte }.isEmpty)
        #expect(rig.lines(of: "changement").last == "feuilles=0 attentes=0 alertes=1")
        // Le journal ne dit ni le titre ni la question de l'alerte.
        #expect(!rig.log.contains("Titre-ESSAI-7f3a"))
        #expect(!rig.log.contains("Question-ESSAI-91c2"))
        publisher.stop()
    }

    @Test func anAlertSurvivesAnIncompleteReadingAndARestart() async throws {
        let rig = Rig()
        defer { rig.tearDown() }
        var input = inputOf([source("a")])
        input.alerte = voulue("alerte-1700000000000")
        rig.feed.input = input
        let publisher = rig.make()
        publisher.start()
        try #require(await eventually { rig.store.applyCount == 1 && isUpToDate(publisher) })
        // Les fiches deviennent illisibles et l'alerte n'est plus voulue : elle reste dans la zone.
        var unread = inputOf([source("a")], complete: false)
        unread.alerte = nil
        rig.feed.input = unread
        try await Task.sleep(for: .milliseconds(400))
        #expect(rig.store.records["alerte-1700000000000"]?.kind == .alerte)
        publisher.stop()
        // Un redémarrage : la zone relue, la même alerte voulue, aucune réécriture.
        let creations = rig.store.creations.count
        let applies = rig.store.applyCount
        rig.feed.input = input
        let restarted = rig.make()
        restarted.start()
        try #require(await eventually { rig.store.fetchAllCount == 2 && isUpToDate(restarted) })
        try await Task.sleep(for: .milliseconds(300))
        #expect(rig.store.applyCount == applies + 1)
        #expect(rig.store.creations.count == creations)
        #expect(rig.store.batches.last?.saves.contains("alerte-1700000000000") == false)
    }
}
