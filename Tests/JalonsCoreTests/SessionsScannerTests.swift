import Foundation
import Testing
@testable import JalonsCore

/// Un compteur de lectures de fiches, partagé avec le lecteur injecté.
private final class ParseCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var names: [String] = []

    func note(_ name: String) { lock.withLock { names.append(name) } }
    var count: Int { lock.withLock { names.count } }
    func reset() { lock.withLock { names = [] } }
}

/// La lecture du dossier des fiches : deux niveaux de dossiers, seules les fiches `local_*.json`, un problème dit en
/// clair (jamais une liste vide à sa place), et le cache qui ne relit que les fiches changées.
@Suite(.serialized) struct SessionsScannerTests {
    @Test func readsTheFichesTwoLevelsDownAndNothingElse() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try folder.write(SessionFixtures.data(), name: "local_b.json")
        try folder.write(Data("{}".utf8), name: "tasks.json")
        try folder.write(Data("x".utf8), name: "deleted_c")
        try folder.write(Data("{}".utf8), name: "local_d.txt")

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id).sorted() == ["local_a", "local_b"])
        #expect(snapshot.problem == nil)
    }

    @Test func aFicheOutsideTheKnownLayoutIsReportedNotIgnored() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try SessionFixtures.waiting(in: "/essai/depot")
            .write(to: folder.root.appendingPathComponent("compte-essai/local_haut.json"))
        // Un dossier plus bas, y compris un voisin de `waiting-input` par le début de son nom ou par sa casse : seul le nom
        // exact est connu pour ne contenir que des messages en attente, donc dans ces voisins un fichier à leur forme
        // reste signalé comme une fiche.
        let deeper = folder.leaf.appendingPathComponent("sous-dossier", isDirectory: true)
        try FileManager.default.createDirectory(at: deeper, withIntermediateDirectories: true)
        try SessionFixtures.waiting(in: "/essai/depot").write(to: deeper.appendingPathComponent("local_bas.json"))
        for (neighbour, name) in [("waiting-input-ancien", "local_ancien.json"), ("Waiting-Input", "local_casse.json")] {
            let folderNearby = folder.leaf.appendingPathComponent(neighbour, isDirectory: true)
            try FileManager.default.createDirectory(at: folderNearby, withIntermediateDirectories: true)
            try SessionFixtures.waitingInputRecord.write(to: folderNearby.appendingPathComponent(name))
        }

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_a"])
        guard case .files(let problems) = snapshot.problem else {
            Issue.record("une fiche hors de la disposition connue doit être signalée, pas ignorée")
            return
        }
        #expect(problems.map(\.file).sorted() == ["local_ancien.json", "local_bas.json", "local_casse.json", "local_haut.json"])
        #expect(problems.allSatisfy { $0.error == .unknownFormat("fiche hors de la disposition connue") })
    }

    /// `waiting-input` : l'app Claude y garde, un fichier `local_….json` par session, les messages qui attendent d'être
    /// remis à la session (un message tapé pendant qu'elle travaille, une notification), et efface ce fichier dès que ses
    /// messages sont remis. Ce ne sont pas des fiches : ni une disposition inconnue, ni des sessions, même sans fiche à
    /// leur nom (constaté le 04/12/2026 : l'avertissement « fiche hors de la disposition connue » venait et partait avec
    /// eux). Un fichier qu'on ne lit pas (effacé entre la liste et la lecture, ses messages remis) n'est pas signalé non
    /// plus : sinon cette course ramènerait l'avertissement.
    @Test func theMessagesWaitingForASessionAreNotFiches() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        let waitingInput = folder.leaf.appendingPathComponent("waiting-input", isDirectory: true)
        try FileManager.default.createDirectory(at: waitingInput, withIntermediateDirectories: true)
        try SessionFixtures.waitingInputRecord.write(to: waitingInput.appendingPathComponent("local_a.json"))
        try SessionFixtures.waitingInputRecord.write(to: waitingInput.appendingPathComponent("local_sans_fiche.json"))
        let unreadable = waitingInput.appendingPathComponent("local_illisible.json")
        try SessionFixtures.waitingInputRecord.write(to: unreadable)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: unreadable.path)
        #expect((try? Data(contentsOf: unreadable)) == nil, "le témoin d'un fichier illisible se lit encore")

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_a"])
        #expect(snapshot.problem == nil, "problème : \(String(describing: snapshot.problem))")
    }

    /// Une vraie fiche rangée dans `waiting-input`, si l'app changeait un jour sa disposition, reste signalée comme hors
    /// de sa place, et n'est pas une session : seuls les messages en attente, qui n'ont pas la forme d'une fiche, y sont
    /// ignorés (choix de Djoko, 04/12/2026).
    @Test func aFicheInTheWaitingInputFolderIsStillReported() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        let waitingInput = folder.leaf.appendingPathComponent("waiting-input", isDirectory: true)
        try FileManager.default.createDirectory(at: waitingInput, withIntermediateDirectories: true)
        try SessionFixtures.waitingInputRecord.write(to: waitingInput.appendingPathComponent("local_a.json"))
        try SessionFixtures.waiting(in: "/essai/depot").write(to: waitingInput.appendingPathComponent("local_rangee.json"))

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_a"])
        let misplaced = SessionFileProblem(file: "local_rangee.json",
                                           error: .unknownFormat("fiche hors de la disposition connue"))
        #expect(snapshot.problem == .files([misplaced]), "problème : \(String(describing: snapshot.problem))")
    }

    @Test func aFolderWithEntriesButNoRecognizedFicheIsAProblem() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(Data("{}".utf8), name: "tasks.json")
        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.isEmpty)
        #expect(snapshot.problem == .noRecognizedFiche)
    }

    @Test func anEmptyFolderIsNoProblem() throws {
        let root = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-sessions-vide-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        var scanner = SessionsScanner(directory: root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.isEmpty)
        #expect(snapshot.problem == nil)
    }

    @Test func anUnreadableFicheIsReadAgainWithoutHavingToChange() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let url = try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: url.path)
        var scanner = SessionsScanner(directory: folder.root)
        guard case .files = scanner.scan().problem else {
            Issue.record("une fiche refusée doit être signalée")
            return
        }
        // Les droits rendus, la fiche n'a changé ni de date ni de taille : elle doit être relue quand même.
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        let snapshot = scanner.scan()
        #expect(snapshot.problem == nil)
        #expect(snapshot.records.map(\.id) == ["local_a"])
    }

    @Test func aLinkedFicheIsReadAgainWhenItsTargetChanges() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let target = folder.root.appendingPathComponent("ailleurs.json")
        try SessionFixtures.waiting(in: "/essai/depot").write(to: target)
        try FileManager.default.createSymbolicLink(at: folder.leaf.appendingPathComponent("local_lien.json"),
                                                   withDestinationURL: target)
        var scanner = SessionsScanner(directory: folder.root)
        _ = scanner.scan()
        try SessionFixtures.waiting(in: "/essai/depot", question: "Une question changée, plus longue ?").write(to: target)
        #expect(scanner.scan().records.first?.wait == .question("Une question changée, plus longue ?"))
    }

    @Test func aLinkedAccountFolderIsRead() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let elsewhere = folder.root.appendingPathComponent("hors-du-dossier", isDirectory: true)
        let space = elsewhere.appendingPathComponent("espace-lie", isDirectory: true)
        try FileManager.default.createDirectory(at: space, withIntermediateDirectories: true)
        try SessionFixtures.waiting(in: "/essai/depot").write(to: space.appendingPathComponent("local_b.json"))
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        let sessions = folder.root.appendingPathComponent("fiches", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: sessions.appendingPathComponent("compte-lie"), withDestinationURL: elsewhere)
        var scanner = SessionsScanner(directory: sessions)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_b"])
        #expect(snapshot.problem == nil)
    }

    @Test func aLinkedFicheIsRead() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let target = folder.root.appendingPathComponent("ailleurs.json")
        try SessionFixtures.waiting(in: "/essai/depot").write(to: target)
        try FileManager.default.createSymbolicLink(at: folder.leaf.appendingPathComponent("local_lien.json"),
                                                   withDestinationURL: target)
        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_lien"])
        #expect(snapshot.problem == nil)
    }

    @Test func aMissingDirectoryIsAProblemNotAnEmptyList() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-absent-\(UUID().uuidString)")
        var scanner = SessionsScanner(directory: missing)
        let snapshot = scanner.scan()
        #expect(snapshot.records.isEmpty)
        #expect(snapshot.problem == .directoryMissing)
    }

    @Test func aRefusedFolderIsAProblemAndTheReasonIsKept() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: folder.leaf.path)

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        guard case .directoryUnreadable(let reason) = snapshot.problem else {
            Issue.record("un dossier refusé doit être un problème, pas une liste vide")
            return
        }
        #expect(reason.contains("EACCES"))
    }

    @Test func anUnreadableFicheIsReportedAndTheOthersStillCount() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try folder.write(Data("{\"cwd\": \"/essai".utf8), name: "local_b.json")

        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_a"])
        guard case .files(let problems) = snapshot.problem else {
            Issue.record("une fiche illisible doit être signalée")
            return
        }
        #expect(problems.map(\.file) == ["local_b.json"])
    }

    @Test func onlyChangedFichesAreReadAgain() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try folder.write(SessionFixtures.data(), name: "local_b.json")
        let counter = ParseCounter()
        var scanner = SessionsScanner(directory: folder.root) { data, id in
            counter.note(id)
            return SessionFile.parse(data, id: id)
        }

        _ = scanner.scan()
        #expect(counter.count == 2)
        counter.reset()
        _ = scanner.scan()
        #expect(counter.count == 0)
        try folder.write(SessionFixtures.waiting(in: "/essai/depot", question: "Une autre question, plus longue ?"),
                         name: "local_a.json")
        let snapshot = scanner.scan()
        #expect(counter.count == 1)
        #expect(snapshot.records.first { $0.id == "local_a" }?.wait == .question("Une autre question, plus longue ?"))
    }

    @Test func aFicheThatTurnsUnreadableKeepsItsLastGoodRecordAndIsReported() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        var scanner = SessionsScanner(directory: folder.root)
        _ = scanner.scan()

        try folder.write(Data("{\"cwd\": ".utf8), name: "local_a.json")
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_a"])
        #expect(snapshot.records.first?.wait == .question("Valider la palette ?"))
        guard case .files(let problems) = snapshot.problem else {
            Issue.record("la fiche devenue illisible doit être signalée")
            return
        }
        #expect(problems.map(\.file) == ["local_a.json"])
    }

    @Test func aRemovedFicheDisappears() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let url = try folder.write(SessionFixtures.waiting(in: "/essai/depot"), name: "local_a.json")
        try folder.write(SessionFixtures.data(), name: "local_b.json")
        var scanner = SessionsScanner(directory: folder.root)
        _ = scanner.scan()
        try FileManager.default.removeItem(at: url)
        let snapshot = scanner.scan()
        #expect(snapshot.records.map(\.id) == ["local_b"])
        #expect(snapshot.problem == nil)
    }

    @Test func foldersAreReadAsRealPaths() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(SessionFixtures.waiting(in: "/tmp/jalons-essai-depot"), name: "local_a.json")
        var scanner = SessionsScanner(directory: folder.root)
        #expect(scanner.scan().records.first?.folders == ["/private/tmp/jalons-essai-depot"])
    }
}
