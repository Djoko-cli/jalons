import Foundation
import Testing
@testable import JalonsCore

/// Des transcriptions inventées de Claude Code, rangées comme `~/.claude/projects/<dossier encodé>/<conversation>.jsonl`,
/// sur le modèle relevé le 07/12/2026 (clés et types seulement) : une ligne par enregistrement, des enregistrements de
/// file d'attente et des pièces jointes avant le premier enregistrement `user`, qui porte le brief.
struct TranscriptsFolder {
    let root: URL

    init() throws {
        root = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-transcriptions-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    static func line(_ record: [String: Any]) -> String {
        String(data: try! JSONSerialization.data(withJSONObject: record, options: [.sortedKeys]), encoding: .utf8)!
    }

    /// Les enregistrements qui précèdent le brief dans une vraie transcription (valeurs inventées).
    static func preamble(_ conversation: String) -> [String] {
        [line(["type": "queue-operation", "operation": "enqueue", "sessionId": conversation,
               "timestamp": "2026-12-07T10:00:00.000Z"]),
         line(["type": "attachment", "attachment": ["type": "essai", "contenu": "Pièce jointe inventée"],
               "cwd": "/essai/depot", "sessionId": conversation, "uuid": "piece-1", "parentUuid": NSNull(),
               "isSidechain": false, "userType": "external", "timestamp": "2026-12-07T10:00:01.000Z"])]
    }

    static func user(_ content: Any) -> String {
        line(["type": "user", "message": ["role": "user", "content": content], "cwd": "/essai/depot", "uuid": "message-1",
              "parentUuid": "piece-1", "isSidechain": false, "timestamp": "2026-12-07T10:00:02.000Z"])
    }

    /// Écrit une transcription dans le dossier d'un projet (son nom encodé).
    @discardableResult
    func write(conversation: String, folder: String, lines: [String]) throws -> URL {
        let directory = root.appendingPathComponent(folder, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(conversation).jsonl")
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// La transcription d'une conversation dont le brief est `brief`, dans le dossier de `origin`.
    @discardableResult
    func write(conversation: String, origin: String, brief: String) throws -> URL {
        try write(conversation: conversation, folder: SessionBriefs.encodedFolder(origin),
                  lines: Self.preamble(conversation) + [Self.user(brief)])
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}

/// Le brief d'une session (son premier message), lu dans les transcriptions locales de Claude Code : seuls les noms de
/// fichiers `.md` qu'il cite en sont gardés (choix de Djoko, 07/12/2026).
@Suite struct SessionBriefsTests {
    private func record(id: String = "local_s", origin: String? = "/essai/depot", conversations: [String] = ["conv-1"],
                        mother: String? = nil) -> SessionRecord {
        SessionRecord(id: id, title: "Session \(id)", folders: [origin ?? "/essai/depot"], isArchived: false,
                      status: "blocked", wait: .question("Une question ?"), since: Date(timeIntervalSince1970: 1_000),
                      turn: "tour", mother: mother, conversations: conversations, origin: origin)
    }

    @Test func theFolderNameReplacesEveryNonAlphanumericCharacter() {
        #expect(SessionBriefs.encodedFolder("/Volumes/essai/Dev/projet avec espace") == "-Volumes-essai-Dev-projet-avec-espace")
        #expect(SessionBriefs.encodedFolder("/a/b.c_d") == "-a-b-c-d")
    }

    @Test func theFirstMessageIsTheFirstUserRecord() {
        let lines = TranscriptsFolder.preamble("conv-1") + [TranscriptsFolder.user("Le brief"),
                                                             TranscriptsFolder.user("Une réponse plus tard")]
        #expect(SessionBriefs.firstMessage(in: Data(lines.joined(separator: "\n").utf8)) == "Le brief")
    }

    @Test func aFirstMessageInBlocksKeepsItsText() {
        let blocks: [[String: Any]] = [["type": "text", "text": "Première partie"], ["type": "image", "source": "x"],
                                       ["type": "text", "text": "Seconde partie"]]
        let data = Data(TranscriptsFolder.user(blocks).utf8)
        #expect(SessionBriefs.firstMessage(in: data) == "Première partie\nSeconde partie")
    }

    @Test func withoutUserRecordThereIsNoFirstMessage() {
        let cut = TranscriptsFolder.preamble("conv-1").joined(separator: "\n") + "\n{\"type\":\"user\",\"mess"
        #expect(SessionBriefs.firstMessage(in: Data(cut.utf8)) == nil)
        #expect(SessionBriefs.firstMessage(in: Data()) == nil)
    }

    /// Un rappel système glissé dans le premier message (le contenu d'un CLAUDE.md, d'une mémoire) n'est pas le brief :
    /// ses noms de fichiers ne nomment pas la spec de la session (relecture du 07/12/2026).
    @Test func aSystemReminderInTheFirstMessageIsNotTheBrief() {
        let rappel = "<system-reminder>\nContexte : voir 2026-01-01-a-design.md.\n</system-reminder>"
        let blocks: [[String: Any]] = [["type": "text", "text": rappel], ["type": "text", "text": "Exécute 2026-01-01-b-design.md"]]
        let enBlocs = SessionBriefs.firstMessage(in: Data(TranscriptsFolder.user(blocks).utf8)) ?? ""
        #expect(SessionBriefs.citedNames(in: enBlocs) == ["2026-01-01-b-design.md"])
        let enTexte = SessionBriefs.firstMessage(in: Data(TranscriptsFolder.user(rappel + "\nExécute 2026-01-01-b-design.md").utf8)) ?? ""
        #expect(SessionBriefs.citedNames(in: enTexte) == ["2026-01-01-b-design.md"])
    }

    /// Un premier enregistrement fait seulement de rappels système ne cache pas le brief qui le suit (relecture finale
    /// du 08/12/2026), en chaîne comme en blocs.
    @Test func aFirstRecordOfRemindersOnlyDoesNotHideTheBrief() {
        let rappel = "<system-reminder>\nContexte : voir 2026-01-01-a-design.md.\n</system-reminder>"
        let brief = TranscriptsFolder.user("Exécute 2026-01-01-b-design.md")
        let enTexte = [TranscriptsFolder.user(rappel), brief].joined(separator: "\n")
        #expect(SessionBriefs.firstMessage(in: Data(enTexte.utf8)) == "Exécute 2026-01-01-b-design.md")
        let blocks: [[String: Any]] = [["type": "text", "text": rappel]]
        let enBlocs = [TranscriptsFolder.user(blocks), brief].joined(separator: "\n")
        #expect(SessionBriefs.firstMessage(in: Data(enBlocs.utf8)) == "Exécute 2026-01-01-b-design.md")
    }

    @Test func theCitedNamesAreTheMarkdownFileNames() {
        let text = """
        Lis `docs/superpowers/plans/2026-12-07-projet-phase-5-widgets.md` et docs/superpowers/specs/2026-11-29-projet-design.md.
        Voir aussi (notes.md), **b.md** ; pas README, ni journal.txt, ni « md » seul.
        """
        #expect(SessionBriefs.citedNames(in: text)
                == ["2026-12-07-projet-phase-5-widgets.md", "2026-11-29-projet-design.md", "notes.md", "b.md"])
    }

    @Test func aBriefIsFoundInTheFolderOfItsOrigin() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-1", origin: "/essai/depot", brief: "Exécute plans/2026-01-01-a-phase-1.md")
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record()) == ["2026-01-01-a-phase-1.md"])
    }

    /// Une session déplacée garde ses transcriptions sous l'ancien dossier : on les cherche dans tous les dossiers.
    @Test func aBriefOutsideTheFolderOfItsOriginIsFoundByScanning() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-1", origin: "/ailleurs/autre", brief: "Lis specs/2026-01-01-a-design.md")
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record()) == ["2026-01-01-a-design.md"])
    }

    @Test func theEarliestConversationHoldsTheBrief() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-1", origin: "/essai/depot", brief: "Le brief cite a.md")
        try transcripts.write(conversation: "conv-2", origin: "/essai/depot", brief: "Une reprise cite b.md")
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record(conversations: ["conv-1", "conv-2"])) == ["a.md"])
    }

    @Test func aMissingTranscriptGivesNoBrief() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record()) == nil)
        #expect(briefs.citations(of: record(conversations: [])) == nil)
    }

    /// Un brief ne change plus : il se lit une fois par session.
    @Test func aBriefIsReadOnce() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        let file = try transcripts.write(conversation: "conv-1", origin: "/essai/depot", brief: "Le brief cite a.md")
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record()) == ["a.md"])
        try FileManager.default.removeItem(at: file)
        #expect(briefs.citations(of: record()) == ["a.md"])
    }

    /// Une transcription introuvable se recherche cinq minutes plus tard (relecture du 07/12/2026) : elle peut naître
    /// après la fiche.
    @Test func aMissingBriefIsLookedForAgainAfterFiveMinutes() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        let depart = Date(timeIntervalSince1970: 2_000_000)
        var briefs = SessionBriefs(directory: transcripts.root)
        #expect(briefs.citations(of: record(), now: depart) == nil)
        try transcripts.write(conversation: "conv-1", origin: "/essai/depot", brief: "Le brief cite a.md")
        #expect(briefs.citations(of: record(), now: depart.addingTimeInterval(60)) == nil)
        #expect(briefs.citations(of: record(), now: depart.addingTimeInterval(301)) == ["a.md"])
    }

    /// La lecture s'arrête à une borne : un premier message au-delà ne se lit pas.
    @Test func aFirstMessageBeyondTheLimitIsNotRead() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        let large = TranscriptsFolder.line(["type": "attachment", "attachment": ["contenu": String(repeating: "x", count: 2_000)]])
        try transcripts.write(conversation: "conv-1", folder: SessionBriefs.encodedFolder("/essai/depot"),
                              lines: [large, TranscriptsFolder.user("Le brief cite a.md")])
        var short = SessionBriefs(directory: transcripts.root, limit: 1_000)
        #expect(short.citations(of: record()) == nil)
        var long = SessionBriefs(directory: transcripts.root, limit: 10_000)
        #expect(long.citations(of: record()) == ["a.md"])
    }
}
