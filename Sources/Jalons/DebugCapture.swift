import AppKit
import Foundation
import JalonsCore

/// Mise au point (`-snapshotDir <dossier>`) : écrit `frise.png` et `barre-des-menus.png` une fois la feuille de route lue,
/// sans autorisation d'enregistrement d'écran, puisque l'app dessine ses propres fenêtres (modèle : Orchestre). Chaque
/// frise est photographiée entière, sa fenêtre allongée jusqu'au bas de la frise, et `frises.txt` dit ce qu'il en est.
@MainActor
enum DebugCapture {
    static func run(model: AppModel, directory: String) async {
        try? await Task.sleep(for: .seconds(1))
        switch model.options.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
        model.showAllPanels()
        try? await Task.sleep(for: .seconds(1.5))
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        // Ce que la lecture des fiches de session a trouvé, en comptes seulement : le dossier de l'app Claude se lit-il
        // depuis une Jalons signée (mesuré le 03/12/2026), et combien d'attentes se rattachent aux feuilles suivies.
        // La lecture telle quelle pour le compte rendu, sans la grâce d'une seconde que le moniteur laisse à une fiche
        // illisible ; les attentes rattachées, telles que les frises les montrent.
        await model.sessions.scanNow()
        var scanner = SessionsScanner(directory: model.sessionsDirectory,
                                      briefs: model.transcriptsDirectory.map { SessionBriefs(directory: $0) },
                                      agents: model.transcriptsDirectory.map { SessionAgents(directory: $0) })
        let raw = scanner.scan()
        let waits = model.waitsByRoadmap.values.flatMap { $0 }
        let attached = "attentes rattachées : \(waits.count) (en-tête \(waits.filter { $0.plan == nil }.count), "
            + "plans \(waits.filter { $0.plan != nil }.count))\n"
        try? (raw.report + attached).write(toFile: "\(directory)/attentes.txt", atomically: true, encoding: .utf8)
        // La principale dans frise.png, les autres dans frise-2.png, frise-3.png… dans l'ordre de la liste ; chacune
        // entière, et frises.txt le dit.
        let ordered = model.orderedTrackers
        var report = ""
        for (index, tracker) in ordered.enumerated() {
            guard let panel = tracker.panelWindow else { continue }
            // Une fenêtre inactive perd la teinte de son verre : la rendre active avant de la photographier.
            panel.makeKeyAndOrderFront(nil)
            try? await Task.sleep(for: .milliseconds(800))
            let before = panel.frame
            let fit = await fitToContent(panel)
            let image = index == 0 ? "frise.png" : "frise-\(index + 1).png"
            let written = write(panel, to: "\(directory)/\(image)")
            report += reportLine(image: image, size: panel.frame.size, fit: fit, written: written) + "\n"
            // La photo prise, la frise reprend sa hauteur et la règle du système : rien de la capture ne reste à l'écran.
            (panel as? TimelinePanel)?.ignoresScreenBounds = false
            panel.setFrame(before, display: true)
        }
        try? report.write(toFile: "\(directory)/frises.txt", atomically: true, encoding: .utf8)
        writeMenuBarIcon(MenuBarIcon.image(for: model.primaryState, waitingSessions: model.waitingSessionCount,
                                           sessionsWarning: model.sessionsWarning),
                         to: "\(directory)/barre-des-menus.png")
        if model.options.quitAfterSnapshot {
            NSApplication.shared.terminate(nil)
            try? await Task.sleep(for: .seconds(2))
            exit(0)
        }
    }

    /// Ce que la capture a pu faire de la hauteur d'une frise, dit dans `frises.txt`.
    enum Fit: Equatable {
        /// Toute la frise est dans la fenêtre.
        case whole
        /// La fenêtre n'a pas pu tout montrer : hauteur du contenu de la zone qui défile, et sa hauteur visible.
        case cut(content: CGFloat, shown: CGFloat)
        /// Aucune zone qui défile dans la fenêtre : laissée à sa taille.
        case unknown
    }

    /// La hauteur de fenêtre qui montre toute la zone qui défile : la fenêtre s'allonge de ce que la zone cache, ou rend ce
    /// qu'une passe précédente a donné de trop, jamais en dessous de `minimum` (sa hauteur avant la capture). Arrondie
    /// vers le haut : un demi-point de moins ferait revenir la barre de défilement.
    static func wholeHeight(window: CGFloat, visible: CGFloat, content: CGFloat, minimum: CGFloat) -> CGFloat {
        max(minimum, (window + content - visible).rounded(.up))
    }

    /// Allonge la fenêtre jusqu'au bas de la frise, son haut à sa place, même plus haute que l'écran : la zone qui défile
    /// (une `NSScrollView` sous la vue de SwiftUI, constaté le 08/12/2026) montre alors tout son contenu. Deux passes au
    /// plus : une barre de défilement qui disparaît rend de la largeur, et le contenu raccourcit. Rien n'est enregistré :
    /// une capture ne retient ni la taille ni la place de la frise (`FloatingPanelController.makePanel`).
    static func fitToContent(_ window: NSWindow) async -> Fit {
        guard let scroll = scrollView(in: window.contentView), let document = scroll.documentView else { return .unknown }
        (window as? TimelinePanel)?.ignoresScreenBounds = true
        let minimum = window.frame.height
        for _ in 0..<2 {
            let height = wholeHeight(window: window.frame.height, visible: visibleHeight(of: scroll),
                                     content: document.frame.height, minimum: minimum)
            guard abs(height - window.frame.height) >= 0.5 else { break }
            let top = window.frame.maxY
            window.setFrame(NSRect(x: window.frame.minX, y: top - height, width: window.frame.width, height: height),
                            display: true)
            window.contentView?.layoutSubtreeIfNeeded()
            try? await Task.sleep(for: .milliseconds(400))
        }
        let shown = visibleHeight(of: scroll)
        let content = document.frame.height
        return shown + 0.5 >= content ? .whole : .cut(content: content, shown: shown)
    }

    /// La hauteur où la zone montre son contenu, marges intérieures retirées.
    private static func visibleHeight(of scroll: NSScrollView) -> CGFloat {
        scroll.contentView.bounds.height - scroll.contentInsets.top - scroll.contentInsets.bottom
    }

    /// La zone qui défile la plus haute sous `view` : celle des phases, pas une zone de côté qu'un en-tête aurait.
    private static func scrollView(in view: NSView?) -> NSScrollView? {
        scrollViews(in: view).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }
    }

    private static func scrollViews(in view: NSView?) -> [NSScrollView] {
        guard let view else { return [] }
        if let scroll = view as? NSScrollView { return [scroll] }
        return view.subviews.flatMap { scrollViews(in: $0) }
    }

    /// La ligne de `frises.txt` pour une image : la taille de la fenêtre en points, et si la frise est entière dans
    /// l'image écrite (`written`, en points ; nil si rien n'a été écrit).
    static func reportLine(image: String, size: CGSize, fit: Fit, written: CGSize?) -> String {
        let frame = "\(image) : \(Int(size.width.rounded())) × \(Int(size.height.rounded())) points"
        guard let written else { return "\(frame), image non écrite" }
        if written.height + 1 < size.height { return "\(frame), image coupée à \(Int(written.height.rounded())) points" }
        switch fit {
        case .whole:
            return "\(frame), frise entière"
        case let .cut(content, shown):
            return "\(frame), frise coupée (\(Int(content.rounded())) points de contenu, \(Int(shown.rounded())) visibles)"
        case .unknown:
            return "\(frame), hauteur de la frise inconnue (aucune zone qui défile)"
        }
    }

    /// Écrit l'image de la fenêtre ; rend sa taille en points (pixels divisés par l'échelle de la fenêtre), ou nil si
    /// rien n'a été écrit.
    private static func write(_ window: NSWindow, to path: String) -> CGSize? {
        let scale = window.backingScaleFactor
        if let image = composited(window), let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
            guard (try? data.write(to: URL(fileURLWithPath: path))) != nil else { return nil }
            return CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        }
        guard let view = window.contentView?.superview ?? window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]),
              (try? data.write(to: URL(fileURLWithPath: path))) != nil else { return nil }
        return CGSize(width: CGFloat(bitmap.pixelsWide) / scale, height: CGFloat(bitmap.pixelsHigh) / scale)
    }

    /// L'icône sur le fond de fenêtre de l'apparence en cours, au double de sa taille.
    private static func writeMenuBarIcon(_ image: NSImage, to path: String) {
        let size = NSSize(width: image.size.width + 16, height: 26)
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        bitmap.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            NSRect(origin: .zero, size: size).fill()
            image.draw(in: NSRect(x: 8, y: (size.height - image.size.height) / 2, width: image.size.width, height: image.size.height))
        }
        NSGraphicsContext.restoreGraphicsState()
        if let data = bitmap.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }

    /// `CGWindowListCreateImage` sur la seule fenêtre donnée (API marquée obsolète dans le SDK, d'où `dlsym`) ; une
    /// fenêtre de l'app elle-même se capture sans autorisation d'enregistrement d'écran.
    private static func composited(_ window: NSWindow) -> CGImage? {
        typealias Function = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        let create = unsafeBitCast(symbol, to: Function.self)
        // kCGWindowListOptionIncludingWindow ; kCGWindowImageBoundsIgnoreFraming | kCGWindowImageBestResolution.
        return create(.null, 1 << 3, UInt32(window.windowNumber), (1 << 0) | (1 << 3))?.takeRetainedValue()
    }
}
