import AppKit
import Foundation
import JalonsCore
import SwiftUI
import Testing
@testable import Jalons

/// Une frise réduite à sa forme : un en-tête, une zone qui défile de hauteur donnée, un pied. Contenu inventé.
private struct ShapedTimeline: View {
    let content: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 80)
            ScrollView {
                Color.gray.frame(height: content)
            }
            Color.clear.frame(height: 30)
        }
        .frame(minWidth: 280, idealWidth: 360, minHeight: 240, idealHeight: 660)
    }
}

/// La capture de mise au point (`-snapshotDir`) : la fenêtre de chaque frise s'allonge jusqu'au bas de la frise, même
/// plus haute que l'écran, et `frises.txt` dit pour chaque image si la frise y est entière.
@MainActor @Suite(.serialized) struct DebugCaptureTests {
    @Test func theWindowGrowsByWhatTheScrollAreaHides() {
        #expect(DebugCapture.wholeHeight(window: 660, visible: 500, content: 1_800, minimum: 660) == 1_960)
    }

    @Test func aTimelineThatFitsKeepsTheUsualHeight() {
        #expect(DebugCapture.wholeHeight(window: 660, visible: 500, content: 300, minimum: 660) == 660)
    }

    /// Une barre de défilement qui disparaît quand tout tient rend de la largeur, et le contenu raccourcit : la seconde
    /// passe reprend ce que la première a donné de trop, jamais en dessous de la hauteur d'avant.
    @Test func aSecondPassGivesBackWhatTheFirstOvershot() {
        #expect(DebugCapture.wholeHeight(window: 1_975, visible: 1_815, content: 1_800, minimum: 660) == 1_960)
    }

    @Test func theReportSaysWhetherEachTimelineIsWhole() {
        #expect(DebugCapture.reportLine(image: "frise.png", size: CGSize(width: 360, height: 1_480), fit: .whole)
                == "frise.png : 360 × 1480 points, frise entière")
        #expect(DebugCapture.reportLine(image: "frise-2.png", size: CGSize(width: 360, height: 2_056),
                                        fit: .cut(content: 2_600, shown: 1_914))
                == "frise-2.png : 360 × 2056 points, frise coupée (2600 points de contenu, 1914 visibles)")
        #expect(DebugCapture.reportLine(image: "frise.png", size: CGSize(width: 360, height: 660), fit: .unknown)
                == "frise.png : 360 × 660 points, hauteur de la frise inconnue (aucune zone qui défile)")
    }

    /// Une frise plus haute que la zone utile de l'écran : le système raccourcirait sa fenêtre, la capture la garde
    /// entière, le haut à sa place. La géométrie de l'écran est une entrée du test : le contenu se règle sur elle.
    @Test func aScrollAreaTallerThanTheScreenIsShownWhole() async throws {
        _ = NSApplication.shared
        let visible = try #require(NSScreen.screens.first).visibleFrame
        let panel = Self.panel(showing: ShapedTimeline(content: (visible.height + 400).rounded()), under: visible)
        defer { panel.close() }
        try await Task.sleep(for: .milliseconds(300))
        let top = panel.frame.maxY
        let fit = await DebugCapture.fitToContent(panel)
        #expect(fit == .whole, "cadre \(panel.frame), zone utile \(visible)")
        #expect(panel.frame.height > visible.height, "cadre \(panel.frame), zone utile \(visible)")
        #expect(abs(panel.frame.maxY - top) < 1, "haut de la frise : \(top) puis \(panel.frame.maxY)")
    }

    /// Une fenêtre que le système raccourcit (un panneau ordinaire, sans la permission de la capture) ne montre pas tout :
    /// la capture le dit coupée, avec ce qui manque, jamais entière.
    @Test func aWindowThatTheSystemShortensIsReportedCut() async throws {
        _ = NSApplication.shared
        let visible = try #require(NSScreen.screens.first).visibleFrame
        let content = (visible.height + 400).rounded()
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 660),
                            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: ShapedTimeline(content: content))
        panel.setFrameTopLeftPoint(NSPoint(x: (visible.maxX - 400).rounded(.down), y: visible.maxY.rounded(.down)))
        panel.orderFrontRegardless()
        defer { panel.close() }
        try await Task.sleep(for: .milliseconds(300))
        let fit = await DebugCapture.fitToContent(panel)
        guard case let .cut(measured, shown) = fit else {
            Issue.record("attendu : coupée ; lu : \(fit), cadre \(panel.frame), zone utile \(visible)")
            return
        }
        #expect(abs(measured - content) < 1, "contenu mesuré \(measured), attendu \(content)")
        #expect(shown < measured - 100, "visible \(shown) sur \(measured)")
    }

    /// Sans zone qui défile (une feuille illisible n'a que son message), rien ne se mesure : la fenêtre reste telle
    /// quelle, et la capture le dit.
    @Test func aWindowWithoutScrollAreaIsLeftAsIs() async throws {
        _ = NSApplication.shared
        let visible = try #require(NSScreen.screens.first).visibleFrame
        let panel = Self.panel(showing: Text("Feuille de route illisible").frame(width: 360, height: 660), under: visible)
        defer { panel.close() }
        try await Task.sleep(for: .milliseconds(300))
        let before = panel.frame
        #expect(await DebugCapture.fitToContent(panel) == .unknown)
        #expect(panel.frame == before, "cadre \(before) puis \(panel.frame)")
    }

    /// Le parcours entier, sur une feuille inventée de dix phases dont sept entamées, dépliées d'office : la fenêtre
    /// s'allonge au-delà de 660 points, `frise.png` a sa hauteur, `frises.txt` dit la frise entière, et la frise ne porte
    /// aucun nom de place retenue (une capture ne touche jamais à la taille et à la place de la vraie frise).
    @Test func theCaptureOfALongRoadmapShowsItWhole() async throws {
        let root = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-capture-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let spec = try Self.inventedRoadmap(in: root, phases: 10, done: 3, tasks: 5)
        let images = root.appendingPathComponent("images", isDirectory: true)
        _ = NSApplication.shared
        let model = AppModel(options: LaunchOptions(arguments: [
            "Jalons", "-specPath", spec.path, "-snapshotDir", images.path, "-noWatch",
            "-sessionsDir", root.appendingPathComponent("aucune-fiche").path,
        ]))
        defer {
            for tracker in model.trackers { model.remove(tracker) }
            model.sessions.stop()
        }
        model.start()
        let report = images.appendingPathComponent("frises.txt")
        for _ in 0..<200 where !FileManager.default.fileExists(atPath: report.path) {
            try await Task.sleep(for: .milliseconds(100))
        }
        let panel = try #require(model.trackers.first?.panelWindow)
        let written = try String(contentsOf: report, encoding: .utf8)
        #expect(written == DebugCapture.reportLine(image: "frise.png", size: panel.frame.size, fit: .whole) + "\n",
                "frises.txt : \(written)")
        #expect(panel.frame.height > 660, "cadre \(panel.frame)")
        let png = try #require(NSBitmapImageRep(data: Data(contentsOf: images.appendingPathComponent("frise.png"))))
        #expect(png.pixelsHigh >= Int(panel.frame.height), "image \(png.pixelsWide) × \(png.pixelsHigh), cadre \(panel.frame)")
        #expect(panel.frameAutosaveName.isEmpty, "nom de place retenue : \(panel.frameAutosaveName)")
    }

    /// Un panneau de frise montrant `view`, posé en haut à droite de la zone utile, sur des points entiers, et affiché.
    private static func panel(showing view: some View, under visible: NSRect) -> TimelinePanel {
        let panel = TimelinePanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 660),
                                  styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
                                  backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: view)
        panel.setFrameTopLeftPoint(NSPoint(x: (visible.maxX - 400).rounded(.down), y: visible.maxY.rounded(.down)))
        panel.orderFrontRegardless()
        return panel
    }

    /// Une feuille inventée : `phases` phases, les `done` premières cochées, les autres entamées (une étape cochée par
    /// tâche), chacune avec un plan de `tasks` tâches ; rangée comme dans un dépôt (`docs/superpowers/specs` et `plans`).
    private static func inventedRoadmap(in root: URL, phases: Int, done: Int, tasks: Int) throws -> URL {
        let specs = root.appendingPathComponent("docs/superpowers/specs", isDirectory: true)
        let plans = root.appendingPathComponent("docs/superpowers/plans", isDirectory: true)
        try FileManager.default.createDirectory(at: specs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: plans, withIntermediateDirectories: true)
        var roadmap = "# Feuille longue (conception)\n\n## Feuille de route\n\n"
        for phase in 1...phases {
            let finished = phase <= done
            roadmap += "- [\(finished ? "x" : " ")] Phase \(phase) : lot \(phase)\n"
            var plan = "# Phase \(phase) : lot \(phase)\n"
            for task in 1...tasks {
                plan += "\n### Tâche \(task) : tâche \(task) du lot \(phase)\n\n- [x] Étape 1 : faite\n"
                plan += "- [\(finished ? "x" : " ")] Étape 2 : \(finished ? "faite" : "à faire")\n"
            }
            try plan.write(to: plans.appendingPathComponent("2026-01-01-phase-\(phase)-lot-\(phase).md"),
                           atomically: true, encoding: .utf8)
        }
        let spec = specs.appendingPathComponent("2026-01-01-feuille-longue-design.md")
        try roadmap.write(to: spec, atomically: true, encoding: .utf8)
        return spec
    }
}
