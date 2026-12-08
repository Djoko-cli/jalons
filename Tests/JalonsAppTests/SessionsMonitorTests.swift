import AppKit
import Foundation
import JalonsCore
import Testing
@testable import Jalons

/// Un dossier de fiches inventé, rangé comme celui de l'app Claude (`<racine>/<compte>/<espace>/local_*.json`).
struct InventedSessions {
    let root: URL
    var leaf: URL { root.appendingPathComponent("compte-essai/espace-essai", isDirectory: true) }

    init(root: URL? = nil) throws {
        self.root = root ?? URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-fiches-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: leaf, withIntermediateDirectories: true)
    }

    /// Une fiche qui attend Djoko (ou non, `category` « completed »), dans `cwd` ; `conversation` : sa conversation Claude
    /// Code (`cliSessionId`), partie de `cwd` (`originCwd`).
    @discardableResult
    func write(_ name: String, cwd: String, category: String = "blocked", question: String = "Valider la palette ?",
               ageInSeconds: TimeInterval = 3_600, conversation: String? = nil) throws -> URL {
        var fiche: [String: Any] = [
            "cwd": cwd, "isArchived": false, "title": "Session d'essai",
            "lastActivityAt": Int((Date().timeIntervalSince1970 - ageInSeconds) * 1000),
            "postTurnSummary": ["status_category": category, "needs_action": category == "blocked" ? question : "",
                                "status_detail": "Détail inventé", "summarizes_uuid": "tour-1"],
        ]
        if let conversation {
            fiche["cliSessionId"] = conversation
            fiche["originCwd"] = cwd
        }
        let url = leaf.appendingPathComponent(name)
        try JSONSerialization.data(withJSONObject: fiche).write(to: url)
        return url
    }

    /// Le chemin d'un dossier de fiches pas encore créé, sous `parent`.
    static func root(under parent: URL, named name: String) -> URL {
        parent.appendingPathComponent(name, isDirectory: true)
    }

    /// Des octets tels quels : une fiche tronquée, comme pendant son écriture.
    @discardableResult
    func writeRaw(_ data: Data, name: String) throws -> URL {
        let url = leaf.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}

/// Attend qu'une condition soit vraie, 5 s au plus ; rend la condition à la fin.
@MainActor
func eventually(_ condition: () -> Bool) async throws -> Bool {
    for _ in 0..<50 where !condition() {
        try await Task.sleep(for: .milliseconds(100))
    }
    return condition()
}

@MainActor @Suite(.serialized) struct SessionsMonitorTests {
    @Test func readsTheFolderAtStart() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        try sessions.write("local_a.json", cwd: "/essai/depot")
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: true)
        defer { monitor.stop() }
        #expect(monitor.snapshot == nil)
        monitor.start()
        #expect(try await eventually { monitor.snapshot != nil })
        #expect(monitor.snapshot?.records.map(\.id) == ["local_a"])
        #expect(monitor.snapshot?.problem == nil)
    }

    @Test func seesAFicheWrittenLaterWithoutRestart() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        try sessions.write("local_a.json", cwd: "/essai/depot")
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: false)
        defer { monitor.stop() }
        monitor.start()
        #expect(try await eventually { monitor.snapshot?.records.count == 1 })
        try await Task.sleep(for: .milliseconds(300))
        try sessions.write("local_b.json", cwd: "/essai/depot")
        #expect(try await eventually { monitor.snapshot?.records.count == 2 })
        #expect(!monitor.watchUnavailable)
    }

    @Test func anUnreadableFicheIsReportedOnlyIfItStaysUnreadableASecond() {
        let monitor = SessionsMonitor(directory: URL(fileURLWithPath: "/essai/absent"), noWatch: true)
        defer { monitor.stop() }
        let start = Date(timeIntervalSince1970: 1_000)
        let unreadable = SessionsSnapshot(records: [], problem: .files([
            SessionFileProblem(file: "local_x.json", error: .unreadable("JSON invalide"))]))
        monitor.apply(unreadable, at: start)
        #expect(monitor.snapshot != nil)
        #expect(monitor.snapshot?.problem == nil)
        monitor.apply(unreadable, at: start.addingTimeInterval(0.5))
        #expect(monitor.snapshot?.problem == nil)
        monitor.apply(unreadable, at: start.addingTimeInterval(1.1))
        #expect(monitor.snapshot?.problem == unreadable.problem)
    }

    @Test func aFicheThatBecameReadableAgainIsForgotten() {
        let monitor = SessionsMonitor(directory: URL(fileURLWithPath: "/essai/absent"), noWatch: true)
        defer { monitor.stop() }
        let start = Date(timeIntervalSince1970: 1_000)
        let unreadable = SessionsSnapshot(records: [], problem: .files([
            SessionFileProblem(file: "local_x.json", error: .unreadable("JSON invalide"))]))
        monitor.apply(unreadable, at: start)
        monitor.apply(SessionsSnapshot(records: [], problem: nil), at: start.addingTimeInterval(0.5))
        // Illisible de nouveau : un nouveau délai de grâce, pas la date de la première fois.
        monitor.apply(unreadable, at: start.addingTimeInterval(1.2))
        #expect(monitor.snapshot != nil)
        #expect(monitor.snapshot?.problem == nil)
    }

    @Test func anUnknownFormatAndAMissingFolderAreReportedAtOnce() {
        let monitor = SessionsMonitor(directory: URL(fileURLWithPath: "/essai/absent"), noWatch: true)
        defer { monitor.stop() }
        let unknown = SessionsSnapshot(records: [], problem: .files([
            SessionFileProblem(file: "local_x.json", error: .unknownFormat("statut « zz » inconnu"))]))
        monitor.apply(unknown, at: Date())
        #expect(monitor.snapshot?.problem == unknown.problem)
        monitor.apply(SessionsSnapshot(records: [], problem: .directoryMissing), at: Date())
        #expect(monitor.snapshot?.problem == .directoryMissing)
    }

    @Test func aFicheBeingWrittenIsReadAgainAfterTheGrace() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        try sessions.writeRaw(Data("{\"cwd\": \"/essai".utf8), name: "local_a.json")
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: true)
        defer { monitor.stop() }
        monitor.start()
        #expect(try await eventually { monitor.snapshot != nil })
        #expect(monitor.snapshot?.problem == nil)
        // L'écriture se termine sans aucun événement (pas de surveillance) : la relecture d'après la grâce la trouve.
        try sessions.write("local_a.json", cwd: "/essai/depot")
        #expect(try await eventually { monitor.snapshot?.records.map(\.id) == ["local_a"] })
        #expect(monitor.snapshot?.problem == nil)
    }

    @Test func aFicheStillUnreadableAfterTheGraceIsReported() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        try sessions.writeRaw(Data("{\"cwd\": \"/essai".utf8), name: "local_a.json")
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: true)
        defer { monitor.stop() }
        monitor.start()
        #expect(try await eventually {
            if case .files(let problems) = monitor.snapshot?.problem { return problems.map(\.file) == ["local_a.json"] }
            return false
        })
    }

    @Test func aReadingInFlightWhenStoppedIsNotPublished() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        try sessions.write("local_a.json", cwd: "/essai/depot")
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: true)
        monitor.start()
        monitor.stop()
        try await Task.sleep(for: .milliseconds(500))
        #expect(monitor.snapshot == nil)
    }

    @Test func onlyANewerReadingIsPublished() {
        let monitor = SessionsMonitor(directory: URL(fileURLWithPath: "/essai/absent"), noWatch: true)
        defer { monitor.stop() }
        #expect(monitor.takesReading(ranked: 2))
        #expect(!monitor.takesReading(ranked: 1))
        #expect(!monitor.takesReading(ranked: 2))
        #expect(monitor.takesReading(ranked: 3))
    }

    /// Le dossier des fiches n'existe pas au lancement (app Claude installée plus tard) : une fiche écrite après sa
    /// création se voit par la surveillance, sans attendre la relecture régulière (réglée ici à une minute).
    @Test func seesAFicheInAFolderCreatedAfterStart() async throws {
        let base = try InventedSessions()
        defer { base.remove() }
        let later = InventedSessions.root(under: base.root, named: "plus-tard")
        let monitor = SessionsMonitor(directory: later, noWatch: false, clockInterval: .seconds(60))
        defer { monitor.stop() }
        monitor.start()
        #expect(try await eventually { monitor.snapshot?.problem == .directoryMissing })
        let sessions = try InventedSessions(root: later)
        try await Task.sleep(for: .milliseconds(300))
        try sessions.write("local_a.json", cwd: "/essai/depot")
        #expect(try await eventually { monitor.snapshot?.records.map(\.id) == ["local_a"] })
    }

    @Test func theClockMovesWithoutAnyFileEvent() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let monitor = SessionsMonitor(directory: sessions.root, noWatch: false, clockInterval: .milliseconds(200))
        defer { monitor.stop() }
        let before = monitor.now
        monitor.start()
        #expect(try await eventually { monitor.now > before.addingTimeInterval(0.15) })
    }
}

/// Les attentes vues par le modèle : la lecture des fiches, le rattachement aux feuilles suivies, l'avertissement.
@MainActor @Suite(.serialized) struct ModelWaitsTests {
    private func model(spec: URL, sessions: URL) -> AppModel {
        _ = NSApplication.shared
        return AppModel(options: LaunchOptions(arguments: ["Jalons", "-specPath", spec.path, "-sessionsDir", sessions.path,
                                                           "-noWatch"]))
    }

    @Test func aSessionWaitingInTheSpecsFolderWaitsOnTheWholeRoadmap() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let project = sessions.root.appendingPathComponent("projet", isDirectory: true)
        let spec = project.appendingPathComponent("docs/superpowers/specs/2026-01-01-projet-design.md")
        try FileManager.default.createDirectory(at: spec.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "# Projet\n\n- [ ] Phase 1 : socle\n".write(to: spec, atomically: true, encoding: .utf8)
        try sessions.write("local_a.json", cwd: project.path)
        try sessions.write("local_b.json", cwd: "/essai/ailleurs")
        try sessions.write("local_c.json", cwd: project.path, category: "completed")

        let model = model(spec: spec, sessions: sessions.root)
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
        }
        model.start()
        let tracker = try #require(model.trackers.first)
        #expect(try await eventually { model.sessions.snapshot != nil })
        #expect(model.waits(for: tracker).map(\.sessionID) == ["local_a"])
        #expect(model.waits(for: tracker).first?.plan == nil)
        #expect(model.waitingSessionCount == 1)
        #expect(model.sessionsWarning == nil)
    }

    @Test func aMissingSessionsFolderGivesTheWarningNeverSilence() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let spec = sessions.root.appendingPathComponent("spec.md")
        try "# Projet\n\n- [ ] Phase 1 : socle\n".write(to: spec, atomically: true, encoding: .utf8)
        let model = model(spec: spec, sessions: sessions.root.appendingPathComponent("absent"))
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
        }
        model.start()
        #expect(try await eventually { model.sessions.snapshot != nil })
        #expect(model.sessionsWarning == "État des sessions illisible : dossier des sessions de l'app Claude introuvable")
        #expect(model.waitingSessionCount == 0)
    }
}
