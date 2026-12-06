import AppKit
import JalonsCore
import JalonsSignes

/// L'icône de la barre des menus : un anneau qui se remplit avec l'avancement global, puis la phase en cours et son
/// avancement, un point violet quand une session attend Djoko, un triangle orange sur une lecture incomplète. Une image
/// non « modèle », dessinée à chaque affichage : l'anneau, le point et le triangle gardent leurs couleurs, le texte suit
/// l'apparence de la barre (modèle : l'icône d'Orchestre).
enum MenuBarIcon {
    /// `waitingSessions` : les sessions qui attendent Djoko, toutes feuilles confondues ; `sessionsWarning` : les fiches
    /// de session n'ont pas toutes été lues.
    static func image(for state: RoadmapState, waitingSessions: Int, sessionsWarning: String?) -> NSImage {
        let waiting = waitingSessions > 0
        let label = Presentation.accessibilityLabel(state, waitingSessions: waitingSessions, sessionsWarning: sessionsWarning)
        switch state {
        case .loaded(let roadmap):
            let warning = roadmap.hasWarnings || sessionsWarning != nil
            guard let phase = roadmap.currentPhase else {
                return compose(progress: 1, text: "Terminé", warning: warning, waiting: waiting, label: label)
            }
            return compose(progress: roadmap.progress,
                           text: "Phase \(phase.number) · \(Presentation.phasePercent(phase, in: roadmap))",
                           warning: warning, waiting: waiting, label: label)
        case .failed(.noSpecChosen):
            return compose(progress: nil, text: "Jalons", warning: sessionsWarning != nil, waiting: waiting, label: label)
        case .failed:
            return compose(progress: nil, text: "Jalons", warning: true, waiting: waiting, label: label)
        }
    }

    private static func compose(progress: Double?, text: String, warning: Bool, waiting: Bool, label: String) -> NSImage {
        let height: CGFloat = 18
        let ring: CGFloat = 13
        let lineWidth: CGFloat = 2.2
        let dot: CGFloat = 6
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let text = text as NSString
        let textWidth = ceil(text.size(withAttributes: [.font: font]).width)
        let warningGlyph = warning ? symbol(Signes.avertissement.glyphe, color: .systemOrange) : nil
        var width = 1 + ring + 5 + textWidth + 1
        if waiting { width += 4 + dot }
        if let warningGlyph { width += 4 + warningGlyph.size.width }
        let image = NSImage(size: NSSize(width: ceil(width), height: height), flipped: false) { _ in
            let center = NSPoint(x: 1 + ring / 2, y: height / 2)
            let radius = (ring - lineWidth) / 2
            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = lineWidth
            NSColor.labelColor.withAlphaComponent(0.28).setStroke()
            track.stroke()
            if let progress, progress > 0 {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90,
                              endAngle: 90 - 360 * min(progress, 1), clockwise: true)
                arc.lineWidth = lineWidth
                arc.lineCapStyle = .round
                (progress >= 1 ? NSColor.systemGreen : NSColor.controlAccentColor).setStroke()
                arc.stroke()
            }
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
            let size = text.size(withAttributes: attributes)
            text.draw(at: NSPoint(x: 1 + ring + 5, y: (height - size.height) / 2), withAttributes: attributes)
            var x = 1 + ring + 5 + textWidth
            if waiting {
                // Le violet est le seul canal libre : vert = fait, accent = en cours, orange = avertissements.
                NSColor.systemPurple.setFill()
                NSBezierPath(ovalIn: NSRect(x: x + 4, y: (height - dot) / 2, width: dot, height: dot)).fill()
                x += 4 + dot
            }
            if let warningGlyph {
                warningGlyph.draw(in: NSRect(x: x + 4, y: (height - warningGlyph.size.height) / 2,
                                             width: warningGlyph.size.width, height: warningGlyph.size.height))
            }
            return true
        }
        image.isTemplate = false
        // Lu par VoiceOver sur l'élément de la barre des menus, en plus du libellé SwiftUI.
        image.accessibilityDescription = label
        return image
    }

    private static func symbol(_ name: String, color: NSColor) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
    }
}
