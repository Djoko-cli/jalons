import AppKit
import Foundation
import JalonsCore
import Testing
@testable import Jalons

/// Ce que l'app montre des attentes hors de la frise : le point violet et le triangle orange de l'icône, la section du
/// menu (une ligne par session), et les avis des fiches illisibles.
@MainActor @Suite(.serialized) struct WaitDisplayTests {
    @Test func aWaitAddsTheDotAndUnreadableSessionsTheTriangle() {
        _ = NSApplication.shared
        let state = RoadmapState.failed(.noSpecChosen)
        let warning = "État des sessions illisible : x"
        let plain = MenuBarIcon.image(for: state, waitingSessions: 0, sessionsWarning: nil)
        let waiting = MenuBarIcon.image(for: state, waitingSessions: 1, sessionsWarning: nil)
        let warned = MenuBarIcon.image(for: state, waitingSessions: 0, sessionsWarning: warning)
        let both = MenuBarIcon.image(for: state, waitingSessions: 2, sessionsWarning: warning)
        #expect(waiting.size.width > plain.size.width)
        #expect(warned.size.width > plain.size.width)
        #expect(both.size.width > waiting.size.width)
        #expect(both.size.width > warned.size.width)
        #expect(both.accessibilityDescription
                == Presentation.accessibilityLabel(state, waitingSessions: 2, sessionsWarning: warning))
    }

    @Test func theMenuListsEachWaitingSessionOnceWithItsRoadmap() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let project = sessions.root.appendingPathComponent("projet", isDirectory: true)
        let specs = project.appendingPathComponent("docs/superpowers/specs", isDirectory: true)
        try FileManager.default.createDirectory(at: specs, withIntermediateDirectories: true)
        let first = specs.appendingPathComponent("2026-01-01-premiere-design.md")
        let second = specs.appendingPathComponent("2026-01-01-seconde-design.md")
        try "# Première\n\n- [ ] Phase 1 : socle\n".write(to: first, atomically: true, encoding: .utf8)
        try "# Seconde\n\n- [ ] Phase 1 : socle\n".write(to: second, atomically: true, encoding: .utf8)
        try sessions.write("local_a.json", cwd: project.path, question: "Valider la palette ?")

        _ = NSApplication.shared
        let suite = "jalons-tests-\(UUID().uuidString)"
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite, "-noWatch",
                                                                "-sessionsDir", sessions.root.path]))
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
            UserDefaults().removePersistentDomain(forName: suite)
        }
        model.start()
        model.add(first)
        model.add(second)
        #expect(try await eventually { model.sessions.snapshot != nil })
        // La première feuille du dépôt (la principale) porte l'attente ; la seconde n'a qu'un renvoi vers elle ; le menu
        // ne la liste qu'une fois.
        // Le modèle range le chemin standardisé (`/var/…` pour `/private/var/…`) : comparer les noms de fichier.
        let premiere = try #require(model.trackers.first { $0.specURL.lastPathComponent == first.lastPathComponent })
        let seconde = try #require(model.trackers.first { $0.specURL.lastPathComponent == second.lastPathComponent })
        #expect(model.waits(for: premiere).map(\.sessionID) == ["local_a"])
        #expect(model.waits(for: seconde).isEmpty)
        #expect(model.waitPointer(for: premiere) == nil)
        #expect(model.waitPointer(for: seconde)?.count == 1)
        #expect(model.waitPointer(for: seconde)?.homeTitle == "Première")
        #expect(model.waitPointer(for: seconde)?.text == "1 attente du dépôt sur la frise « Première »")
        #expect(model.menuWaits.count == 1)
        #expect(model.menuWaits.first?.title.hasPrefix("Première : depuis 1 h") == true)
        #expect(model.menuWaits.first?.detail == "Valider la palette ?")
        #expect(model.menuWaits.first?.glyph == .hand)

        // La principale accueille les attentes de son dépôt, même quand elle n'est pas la première suivie.
        model.setPrimary(seconde)
        #expect(model.waits(for: seconde).map(\.sessionID) == ["local_a"])
        #expect(model.waits(for: premiere).isEmpty)
        #expect(model.waitPointer(for: premiere)?.homeTitle == "Seconde")
        #expect(model.menuWaits.first?.title.hasPrefix("Seconde : ") == true)
    }

    /// Deux specs dans un dossier, une session dans le projet dont le brief cite la seconde (choix de Djoko, 07/12/2026) :
    /// l'attente va sur la seconde, la première n'en dit rien, sans renvoi.
    @Test func aWaitGoesToTheRoadmapOfTheSpecItsBriefCites() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let transcripts = sessions.root.deletingLastPathComponent()
            .appendingPathComponent("jalons-transcriptions-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: transcripts) }
        let project = sessions.root.appendingPathComponent("projet", isDirectory: true)
        let specs = project.appendingPathComponent("docs/superpowers/specs", isDirectory: true)
        try FileManager.default.createDirectory(at: specs, withIntermediateDirectories: true)
        let first = specs.appendingPathComponent("2026-01-01-premiere-design.md")
        let second = specs.appendingPathComponent("2026-01-01-seconde-design.md")
        try "# Première\n\n- [ ] Phase 1 : socle\n".write(to: first, atomically: true, encoding: .utf8)
        try "# Seconde\n\n- [ ] Phase 1 : socle\n".write(to: second, atomically: true, encoding: .utf8)
        try sessions.write("local_a.json", cwd: project.path, conversation: "conv-a")
        let folder = transcripts.appendingPathComponent(SessionBriefs.encodedFolder(project.path), isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let brief: [String: Any] = ["type": "user", "message": ["role": "user",
                                                                "content": "Exécute docs/superpowers/specs/\(second.lastPathComponent)"]]
        try JSONSerialization.data(withJSONObject: brief).write(to: folder.appendingPathComponent("conv-a.jsonl"))

        _ = NSApplication.shared
        let suite = "jalons-tests-\(UUID().uuidString)"
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite, "-noWatch",
                                                                "-sessionsDir", sessions.root.path,
                                                                "-transcriptsDir", transcripts.path]))
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
            UserDefaults().removePersistentDomain(forName: suite)
        }
        model.start()
        model.add(first)
        model.add(second)
        #expect(try await eventually { model.sessions.snapshot != nil })
        let premiere = try #require(model.trackers.first { $0.specURL.lastPathComponent == first.lastPathComponent })
        let seconde = try #require(model.trackers.first { $0.specURL.lastPathComponent == second.lastPathComponent })
        #expect(model.waits(for: seconde).map(\.sessionID) == ["local_a"])
        #expect(model.waits(for: premiere).isEmpty)
        #expect(model.waitPointer(for: premiere) == nil)
        #expect(model.menuWaits.count == 1)
        #expect(model.menuWaits.first?.title.hasPrefix("Seconde : ") == true)
    }

    /// Le dossier des transcriptions : celui de Claude Code par défaut, `-transcriptsDir` au banc ; des fiches inventées
    /// (`-sessionsDir`) sans `-transcriptsDir` ne font lire aucune vraie transcription.
    @Test func theBriefsAreReadInClaudeCodesFolderUnlessTheSessionsAreInvented() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(AppModel(options: LaunchOptions(arguments: ["Jalons"])).transcriptsDirectory?.path
                == home + "/.claude/projects")
        #expect(AppModel(options: LaunchOptions(arguments: ["Jalons", "-sessionsDir", "/tmp/fiches"])).transcriptsDirectory
                == nil)
        #expect(AppModel(options: LaunchOptions(arguments: ["Jalons", "-sessionsDir", "/tmp/fiches", "-transcriptsDir",
                                                            "/tmp/transcriptions"])).transcriptsDirectory?.path
                == "/tmp/transcriptions")
        #expect(!LaunchOptions(arguments: ["Jalons", "-transcriptsDir", "/tmp/transcriptions"]).publishes)
    }

    @Test func theNoticesSayWhatTheSessionsReadingLacks() async throws {
        let sessions = try InventedSessions()
        defer { sessions.remove() }
        let spec = sessions.root.appendingPathComponent("spec.md")
        try "# Projet\n\n- [ ] Phase 1 : socle\n".write(to: spec, atomically: true, encoding: .utf8)
        _ = NSApplication.shared
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-specPath", spec.path, "-noWatch",
                                                                "-sessionsDir", sessions.root.appendingPathComponent("absent").path]))
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
        }
        model.start()
        #expect(try await eventually { model.sessions.snapshot != nil })
        #expect(model.sessionsNotices == ["État des sessions illisible : dossier des sessions de l'app Claude introuvable"])
    }
}
