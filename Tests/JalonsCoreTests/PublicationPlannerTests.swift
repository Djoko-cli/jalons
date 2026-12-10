import Foundation
import JalonsSnapshot
import PlanParsing
import Testing
@testable import JalonsCore

/// Ce qu'il faut écrire et effacer dans iCloud : des fonctions pures. Noms, chemins, titres et questions sont inventés.
@Suite struct PublicationPlannerTests {
    private let home = "/maison-fictive/anna"
    private let mac = "mac-0000000000000001"
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func at<T>(_ items: [T], _ index: Int) throws -> T {
        try #require(items.indices.contains(index) ? items[index] : nil)
    }

    private func digest(_ text: String) -> Data { Data(text.utf8) }

    private func feuille(_ name: String, digest text: String = "d1", bytes: Int = 10,
                         spec: String = "spec.md") -> DesiredRecord {
        DesiredRecord(name: name, payload: .feuille(format: 1, instantane: Data(repeating: 0x61, count: bytes), specName: spec),
                      digest: digest(text))
    }

    private func attente(_ name: String, digest text: String = "a1") -> DesiredRecord {
        DesiredRecord(name: name, payload: .attente(feuille: "feuille-x", titreFeuille: "Projet", question: "Une question ?",
                                                    depuis: Date(timeIntervalSince1970: 1_000)),
                      digest: digest(text))
    }

    private func plan(_ desired: [DesiredRecord], _ mirror: [String: MirrorEntry], complete: Bool = true,
                      at date: Date? = nil) -> PublicationPlan {
        PublicationPlanner.plan(desired: desired, mirror: mirror, sessionsComplete: complete, now: date ?? now)
    }

    private func entry(_ kind: RecordKind, _ text: String? = "d1", age: TimeInterval = 0) -> MirrorEntry {
        MirrorEntry(kind: kind, digest: text.map(digest), publishedAt: now.addingTimeInterval(-age))
    }

    // MARK: - Date de publication future (A8)

    @Test func aFeuilleStampedInTheFutureIsRewrittenAtTheNextBeat() {
        // Une horloge avancée puis recalée laisse une date future : elle ne doit pas bloquer le battement.
        let planned = plan([feuille("f")], ["f": entry(.feuille, age: -7_200)])
        #expect(planned.saves.map(\.name) == ["f"])
        // Une feuille récente et inchangée reste en l'état.
        #expect(plan([feuille("f")], ["f": entry(.feuille, age: 10)]).saves.isEmpty)
    }

    // MARK: - Écrire

    @Test func aNewRecordIsSaved() throws {
        let result = plan([feuille("feuille-a"), attente("attente-s-1")], [:])
        #expect(result.saves.map(\.name) == ["attente-s-1", "feuille-a"])
        #expect(result.deletes.isEmpty)
    }

    @Test func anUnchangedRecordIsNotSavedAgain() {
        let result = plan([feuille("feuille-a"), attente("attente-s-1", digest: "a1")],
                          ["feuille-a": entry(.feuille), "attente-s-1": entry(.attente, "a1")])
        #expect(result == PublicationPlan(saves: [], deletes: [], tooLarge: [], keptWaits: []))
    }

    @Test func aChangedRecordIsSaved() throws {
        let result = plan([feuille("feuille-a", digest: "d2")], ["feuille-a": entry(.feuille, "d1")])
        #expect(result.saves.map(\.name) == ["feuille-a"])
    }

    @Test func aRecordReadBackFromTheZoneIsRewritten() throws {
        let result = plan([feuille("feuille-a"), attente("attente-s-1")],
                          ["feuille-a": entry(.feuille, nil), "attente-s-1": entry(.attente, nil)])
        #expect(result.saves.map(\.name) == ["attente-s-1", "feuille-a"])
    }

    @Test func aFeuilleIsRewrittenAfterTwentyMinutes() throws {
        #expect(PublicationPlanner.heartbeat == 1200)
        let before = plan([feuille("feuille-a")], ["feuille-a": entry(.feuille, age: 1199)])
        #expect(before.saves.isEmpty)
        let edge = plan([feuille("feuille-a")], ["feuille-a": entry(.feuille, age: 1200)])
        #expect(edge.saves.map(\.name) == ["feuille-a"])
    }

    @Test func aWaitIsNeverRewrittenByTheHeartbeat() throws {
        let result = plan([attente("attente-s-1", digest: "a1")], ["attente-s-1": entry(.attente, "a1", age: 3 * 3600)])
        #expect(result.saves.isEmpty)
    }

    // MARK: - Effacer

    @Test func anOwnRecordNoLongerWantedIsDeleted() throws {
        let result = plan([], ["feuille-b": entry(.feuille), "attente-s-2": entry(.attente), "attente-s-1": entry(.attente)])
        #expect(result.deletes == ["attente-s-1", "attente-s-2", "feuille-b"])
        #expect(result.keptWaits.isEmpty)
    }

    @Test func incompleteSessionsKeepEveryPublishedWait() throws {
        let result = plan([], ["feuille-b": entry(.feuille), "attente-s-1": entry(.attente)], complete: false)
        #expect(result.keptWaits == ["attente-s-1"])
        #expect(result.deletes == ["feuille-b"])
    }

    // MARK: - Taille

    @Test func aSnapshotOverTheLimitIsNeitherSavedNorDeleted() throws {
        #expect(PublicationPlanner.sizeLimit == 800_000)
        let big = feuille("feuille-a", digest: "d2", bytes: 800_001, spec: "grosse.md")
        let over = plan([big], ["feuille-a": entry(.feuille, "d1")])
        #expect(over.saves.isEmpty)
        #expect(over.deletes.isEmpty)
        #expect(over.tooLarge == [TooLargeFeuille(name: "feuille-a", specName: "grosse.md", bytes: 800_001)])

        let edge = plan([feuille("feuille-a", digest: "d2", bytes: 800_000)], ["feuille-a": entry(.feuille, "d1")])
        #expect(edge.saves.map(\.name) == ["feuille-a"])
        #expect(edge.tooLarge.isEmpty)

        let neverPublished = plan([big], [:])
        #expect(neverPublished.saves.isEmpty)
        #expect(neverPublished.tooLarge.count == 1)
    }

    // MARK: - Ce qui est voulu

    private func place() -> WaitPlace { WaitPlace(repository: "/depot/.git", copyRoots: ["/depot"], plansByCopy: [:]) }

    private func loaded(plan text: String = Samples.planPhase2, readAt: Date,
                        path: String = "/depot/docs/superpowers/specs/2026-01-01-projet-design.md") throws -> PublicationSource {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let url = try folder.writeSpec(Samples.spec)
        try folder.writePlan(text, name: "phase-2-inventaire.md")
        guard case .loaded(var roadmap) = RoadmapLoader.load(specURL: url) else { throw CancellationError() }
        roadmap.readAt = readAt
        return PublicationSource(path: path, state: .loaded(roadmap),
                                 place: place(), watchUnavailable: false)
    }

    private func input(_ sources: [PublicationSource], waits: [String: [Wait]] = [:]) -> PublicationInput {
        PublicationInput(sources: sources, layout: WaitBoard.Layout(waits: waits, pointers: [:]),
                         sessionsNotices: [], sessionsComplete: true, now: now)
    }

    @Test func theDigestIgnoresTheComputationTime() throws {
        let early = try loaded(readAt: Date(timeIntervalSince1970: 1_700_000_100))
        let late = try loaded(readAt: Date(timeIntervalSince1970: 1_700_009_999))
        let first = try at(PublicationPlanner.desired(input([early]), home: home, mac: mac), 0)
        let second = try at(PublicationPlanner.desired(input([late]), home: home, mac: mac), 0)
        #expect(first.name == second.name)
        #expect(first.digest == second.digest)
        #expect(first.payload != second.payload)

        let changed = try loaded(plan: "# Plan\n\n### Task 1: Autre\n- [ ] Étape 1\n", readAt: Date(timeIntervalSince1970: 1_700_000_100))
        let third = try at(PublicationPlanner.desired(input([changed]), home: home, mac: mac), 0)
        #expect(third.digest != first.digest)

        let readAt = Date(timeIntervalSince1970: 1_700_000_100)
        let main = try loaded(readAt: readAt)
        let other = try loaded(readAt: readAt, path: "/depot/docs/superpowers/specs/2026-01-02-autre-design.md")
        let mainName = RecordNaming.feuille(mac: mac, key: SnapshotBuilder.relativeKey(main.path, home: home))
        let mainFirst = try PublicationPlanner.desired(input([main, other]), home: home, mac: mac)
        let mainSecond = try PublicationPlanner.desired(input([other, main]), home: home, mac: mac)
        let before = try #require(mainFirst.first { $0.name == mainName })
        let after = try #require(mainSecond.first { $0.name == mainName })
        #expect(before.digest != after.digest)
    }

    @Test func aWaitNamesItsHomeFeuille() throws {
        let source = try loaded(readAt: Date(timeIntervalSince1970: 1_700_000_100))
        let title = try #require(source.state.roadmap?.title)
        let wait = Wait(sessionID: "session-1", sessionTitle: "Session", kind: .question("Une question ?"),
                        since: Date(timeIntervalSince1970: 1_000.9), plan: nil, turn: "tour-1")
        let records = try PublicationPlanner.desired(input([source], waits: [source.path: [wait]]), home: home, mac: mac)
        let record = try #require(records.first { $0.kind == .attente })
        guard case .attente(let home, let homeTitle, let question, let since) = record.payload else {
            Issue.record("la charge utile n'est pas une attente")
            return
        }
        #expect(record.name == "attente-session-1-tour-1")
        #expect(home == RecordNaming.feuille(mac: mac, key: SnapshotBuilder.relativeKey(source.path, home: self.home)))
        #expect(homeTitle == title)
        #expect(question == "Une question ?")
        #expect(since == Date(timeIntervalSince1970: 1_000))
        #expect(records.contains { $0.name == home && $0.kind == .feuille })
    }

    // MARK: - Les alertes

    private func voulue(_ name: String = "alerte-1700000000000", count: Int = 2) -> AlerteVoulue {
        AlerteVoulue(nom: name, niveau: .actif, nombre: count, feuille: "feuille-x", titreFeuille: "Projet",
                     question: "Une question ?", depuis: Date(timeIntervalSince1970: 1_000))
    }

    private func alerte(_ name: String = "alerte-1700000000000", digest text: String = "al1") -> DesiredRecord {
        DesiredRecord(name: name, payload: .alerte(voulue(name)), digest: digest(text))
    }

    @Test func aNewAlertIsSaved() {
        let result = plan([alerte()], [:])
        #expect(result.saves.map(\.name) == ["alerte-1700000000000"])
        #expect(result.saves.first?.kind == .alerte)
        #expect(result.deletes.isEmpty)
    }

    @Test func anAlertIsNeverRewrittenByTheHeartbeat() {
        let result = plan([alerte()], ["alerte-1700000000000": entry(.alerte, "al1", age: 3 * 3600)])
        #expect(result.saves.isEmpty)
        #expect(result.deletes.isEmpty)
    }

    /// Un enregistrement `Alerte` est créé une fois (création = notification) : lu dans la zone après un redémarrage, il
    /// n'est pas réécrit, sinon l'iPhone le recevrait de nouveau.
    @Test func anAlertReadBackFromTheZoneIsNotRewritten() {
        let result = plan([alerte()], ["alerte-1700000000000": entry(.alerte, nil)])
        #expect(result.saves.isEmpty)
    }

    @Test func anAlertIsKeptOnAnIncompleteReading() {
        let mirror = ["alerte-1700000000000": entry(.alerte), "feuille-b": entry(.feuille)]
        let incomplete = plan([], mirror, complete: false)
        #expect(incomplete.deletes == ["feuille-b"])
        #expect(incomplete.keptWaits == ["alerte-1700000000000"])
        let complete = plan([], mirror)
        #expect(complete.deletes == ["alerte-1700000000000", "feuille-b"])
        #expect(complete.keptWaits.isEmpty)
        // Une alerte neuve s'écrit, l'ancienne reste tant que la lecture est incomplète.
        let renewed = plan([alerte("alerte-1700000900000")], ["alerte-1700000000000": entry(.alerte)], complete: false)
        #expect(renewed.saves.map(\.name) == ["alerte-1700000900000"])
        #expect(renewed.deletes.isEmpty)
    }

    @Test func theOlderAlertIsDeletedWhenANewOneIsWanted() {
        let result = plan([alerte("alerte-1700000900000")],
                          ["alerte-1700000000000": entry(.alerte), "alerte-1700000900000": entry(.alerte, nil)])
        #expect(result.deletes == ["alerte-1700000000000"])
        let fresh = plan([alerte("alerte-1700000900000")], ["alerte-1700000000000": entry(.alerte)])
        #expect(fresh.saves.map(\.name) == ["alerte-1700000900000"])
        #expect(fresh.deletes == ["alerte-1700000000000"])
    }

    @Test func theWantedAlertBecomesARecordOfItsOwn() throws {
        let source = try loaded(readAt: Date(timeIntervalSince1970: 1_700_000_000))
        var plain = input([source])
        let without = try PublicationPlanner.desired(plain, home: home, mac: mac)
        #expect(!without.contains { $0.kind == .alerte })
        plain.alerte = voulue()
        let records = try PublicationPlanner.desired(plain, home: home, mac: mac)
        let record = try #require(records.first { $0.kind == .alerte })
        #expect(record.name == "alerte-1700000000000")
        #expect(record.payload == .alerte(voulue()))
        #expect(records.map(\.name) == records.map(\.name).sorted())
        #expect(records.filter { $0.kind == .alerte }.count == 1)
        // Le condensé suit le contenu : le même, tant que rien ne change.
        var again = plain
        again.alerte = voulue()
        let same = try PublicationPlanner.desired(again, home: home, mac: mac).first { $0.kind == .alerte }
        #expect(same?.digest == record.digest)
        again.alerte = voulue(count: 3)
        let other = try PublicationPlanner.desired(again, home: home, mac: mac).first { $0.kind == .alerte }
        #expect(other?.digest != record.digest)
    }
}
