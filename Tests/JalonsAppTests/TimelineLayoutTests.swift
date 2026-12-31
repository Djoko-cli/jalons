import AppKit
import Foundation
import JalonsCore
import SwiftUI
import Testing
@testable import Jalons

/// La frise dans une petite fenêtre : le titre, l'avancement et le pied y tiennent toujours, quel que soit le nombre de
/// sessions qui attendent ; ce qui ne tient pas défile. Contenu inventé.
@MainActor @Suite(.serialized) struct TimelineLayoutTests {
    /// La plus petite fenêtre que la frise accepte (`FloatingPanelController.makePanel`).
    private static let smallest = CGSize(width: 280, height: 240)

    /// Un projet inventé, sa spec et ses sessions qui attendent, suivis comme par `-specPath`.
    private func followed(waits count: Int, spec text: String) throws -> (AppModel, RoadmapTracker, InventedSessions) {
        _ = NSApplication.shared
        let sessions = try InventedSessions()
        let project = sessions.root.appendingPathComponent("projet", isDirectory: true)
        let specs = project.appendingPathComponent("docs/superpowers/specs", isDirectory: true)
        try FileManager.default.createDirectory(at: specs, withIntermediateDirectories: true)
        let spec = specs.appendingPathComponent("2026-01-01-serre-design.md")
        try text.write(to: spec, atomically: true, encoding: .utf8)
        for index in 0..<count {
            try sessions.write("local_\(index).json", cwd: project.path,
                               question: "Une question inventée, assez longue pour prendre deux lignes ici ?")
        }
        let model = AppModel(options: LaunchOptions(arguments: ["Jalons", "-specPath", spec.path, "-noWatch",
                                                                "-settingsSuite", "jalons-tests-\(UUID().uuidString)",
                                                                "-sessionsDir", sessions.root.path]))
        model.start()
        return (model, try #require(model.trackers.first), sessions)
    }

    /// Douze phases : de quoi défiler même quand les attentes sont repliées.
    private static let roadmap = "# Une serre au nom assez long pour tenir sur deux lignes\n\n"
        + (1...12).map { "- [\($0 == 1 ? "x" : " ")] Phase \($0) : lot \($0)\n" }.joined()

    private func stop(_ model: AppModel, _ sessions: InventedSessions) {
        model.trackers.forEach { $0.stop() }
        model.sessions.stop()
        sessions.remove()
    }

    /// La hauteur dont une vue a besoin quand on ne lui en propose aucune : ce qui ne défile pas.
    private func neededHeight(_ view: some View, _ tracker: RoadmapTracker) -> CGFloat {
        NSHostingController(rootView: view.environment(tracker))
            .sizeThatFits(in: CGSize(width: Self.smallest.width, height: 0)).height
    }

    @Test(arguments: [0, 1, 9])
    func theHeaderAndTheFooterFitTheSmallestWindow(waits count: Int) async throws {
        let (model, tracker, sessions) = try followed(waits: count, spec: Self.roadmap)
        defer { stop(model, sessions) }
        #expect(try await eventually { model.sessions.snapshot != nil })
        let waits = model.waits(for: tracker)
        #expect(waits.count == count)
        let roadmap = try #require(tracker.state.roadmap)
        let height = neededHeight(RoadmapTimeline(roadmap: roadmap, waits: waits, now: Date()), tracker)
        #expect(height <= Self.smallest.height, "hauteur qui ne défile pas : \(height)")
    }

    /// Une spec sans phase : la frise dit ce qui manque, et ses attentes y défilent aussi.
    @Test func aFailedTimelineFitsTheSmallestWindow() async throws {
        let (model, tracker, sessions) = try followed(waits: 9, spec: "# Une spec sans phase\n")
        defer { stop(model, sessions) }
        #expect(try await eventually { model.waits(for: tracker).count == 9 })
        guard case .failed(let failure) = tracker.state else {
            Issue.record("la spec sans phase devrait être en échec")
            return
        }
        let height = neededHeight(FailureView(failure: failure, waits: model.waits(for: tracker), now: Date()), tracker)
        #expect(height <= Self.smallest.height, "hauteur qui ne défile pas : \(height)")
    }

    /// La vraie fenêtre, réduite au plus petit avec neuf attentes : la zone qui défile reste dans le cadre. Replier les
    /// attentes rend leur place aux phases, les déplier la reprend.
    @Test func inTheSmallestWindowTheWaitsScrollAndFold() async throws {
        let (model, tracker, sessions) = try followed(waits: 9, spec: Self.roadmap)
        defer { stop(model, sessions) }
        #expect(try await eventually { model.waits(for: tracker).count == 9 })
        let window = try #require(tracker.panelWindow)
        window.setFrame(NSRect(origin: window.frame.origin, size: Self.smallest), display: true)
        let content = try #require(window.contentView)
        func scroll() -> NSScrollView? {
            content.layoutSubtreeIfNeeded()
            return Self.scrollView(in: content)
        }
        func documentHeight() -> CGFloat { scroll()?.documentView?.frame.height ?? 0 }

        #expect(try await eventually { documentHeight() > 500 })
        let area = try #require(scroll())
        #expect(content.bounds.contains(area.convert(area.bounds, to: content)))
        #expect(area.bounds.height >= 40, "zone qui défile : \(area.bounds.height)")
        let unfolded = documentHeight()

        tracker.toggleWaits()
        #expect(try await eventually { documentHeight() < unfolded - 400 }, "repliées : \(documentHeight()) contre \(unfolded)")
        // Dépliées alors qu'on lit le bas de la frise, elles viennent sous les yeux.
        func offset() -> CGFloat { scroll()?.contentView.bounds.minY ?? -1 }
        let folded = try #require(scroll())
        folded.contentView.scroll(to: NSPoint(x: 0, y: documentHeight() - folded.contentView.bounds.height))
        folded.reflectScrolledClipView(folded.contentView)
        #expect(offset() > 20, "la frise repliée se lit plus bas : \(offset())")
        tracker.toggleWaits()
        #expect(try await eventually { abs(documentHeight() - unfolded) < 1 }, "dépliées : \(documentHeight()) contre \(unfolded)")
        #expect(try await eventually { offset() < 13 }, "les attentes dépliées sont hors de vue : \(offset())")
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        (view as? NSScrollView) ?? view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }
}
