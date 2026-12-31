import AppKit
import Foundation
import JalonsCore
import Testing
@testable import Jalons

/// Le repli des attentes en tête d'une frise : chaque frise a le sien, retenu d'un lancement à l'autre.
@MainActor @Suite(.serialized) struct WaitsFoldTests {
    private func spec(_ name: String, in folder: URL) throws -> URL {
        let url = folder.appendingPathComponent("2026-01-01-\(name)-design.md")
        try "# \(name)\n\n- [ ] Phase 1 : socle\n".write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test func eachTimelineRemembersItsFoldAcrossLaunches() throws {
        _ = NSApplication.shared
        let sessions = try InventedSessions()
        let suite = "jalons-tests-\(UUID().uuidString)"
        defer {
            UserDefaults().removePersistentDomain(forName: suite)
            sessions.remove()
        }
        func launched() -> AppModel {
            let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite, "-noWatch",
                                                                    "-sessionsDir", sessions.root.path]))
            model.start()
            return model
        }
        func quit(_ model: AppModel) {
            model.trackers.forEach { $0.stop() }
            model.sessions.stop()
        }

        let first = launched()
        first.add(try spec("serre", in: sessions.root))
        first.add(try spec("grange", in: sessions.root))
        #expect(first.trackers.map(\.areWaitsFolded) == [false, false])
        first.trackers[0].toggleWaits()
        #expect(first.trackers.map(\.areWaitsFolded) == [true, false])
        quit(first)

        let second = launched()
        #expect(second.trackers.map(\.areWaitsFolded) == [true, false])
        second.trackers[0].toggleWaits()
        quit(second)

        let third = launched()
        defer {
            for tracker in third.trackers { third.remove(tracker) }
            third.sessions.stop()
        }
        #expect(third.trackers.map(\.areWaitsFolded) == [false, false])
    }

    /// Une mise au point (`-specPath`) replie sa frise, sans rien écrire dans les réglages.
    @Test func aDebugRunFoldsWithoutRememberingIt() throws {
        _ = NSApplication.shared
        let sessions = try InventedSessions()
        let suite = "jalons-tests-\(UUID().uuidString)"
        let path = try spec("serre", in: sessions.root).path
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite, "-specPath", path,
                                                                "-noWatch", "-sessionsDir", sessions.root.path]))
        defer {
            model.trackers.forEach { $0.stop() }
            model.sessions.stop()
            UserDefaults().removePersistentDomain(forName: suite)
            sessions.remove()
        }
        model.start()
        let tracker = try #require(model.trackers.first)
        tracker.toggleWaits()
        #expect(tracker.areWaitsFolded)
        #expect(try #require(UserDefaults(suiteName: suite)).data(forKey: AppModel.followedKey) == nil)
    }

    /// La vraie fenêtre d'une frise reste sur son bureau, et Mission Control la montre ; seule une capture de mise au point
    /// paraît partout.
    @Test func aTimelineBelongsToTheDesktopWhereItIsPlaced() throws {
        _ = NSApplication.shared
        let sessions = try InventedSessions()
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-specPath", try spec("serre", in: sessions.root).path,
                                                                "-settingsSuite", "jalons-tests-\(UUID().uuidString)",
                                                                "-noWatch", "-sessionsDir", sessions.root.path]))
        defer {
            model.trackers.forEach { $0.stop() }
            model.sessions.stop()
            sessions.remove()
        }
        model.start()
        let behavior = try #require(model.trackers.first?.panelWindow).collectionBehavior
        #expect(behavior.contains(.managed))
        #expect(behavior.isDisjoint(with: [.canJoinAllSpaces, .moveToActiveSpace, .fullScreenAuxiliary, .transient]))
        #expect(FloatingPanelController.spaces(capturing: true).contains(.canJoinAllSpaces))
    }
}
