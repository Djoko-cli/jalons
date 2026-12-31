import CoreGraphics

/// La place d'une frise qui n'en a pas encore : en haut à droite de l'écran où se trouve le pointeur au moment où elle
/// s'ouvre (bouton « Suivre » du sélecteur du menu, bouton « Run » d'une session, « Ouvrir avec » du Finder), à
/// 16 points des bords, à gauche des frises déjà visibles sur cet écran sans sortir de l'écran.
public enum PanelPlacement {
    public struct Screen: Sendable {
        public let frame: CGRect
        public let visibleFrame: CGRect
        public init(frame: CGRect, visibleFrame: CGRect) {
            self.frame = frame
            self.visibleFrame = visibleFrame
        }
    }

    /// `mouse` : nul pour une capture de mise au point, qui se fait toujours sur `fallback`. `fallback` : la zone utile
    /// de l'écran à prendre quand le pointeur n'est sur aucun écran. `occupied` : les cadres des frises visibles. Quand
    /// la rangée est pleine, la frise s'arrête au bord gauche, quitte à en recouvrir une.
    public static func topRight(size: CGSize, mouse: CGPoint?, screens: [Screen], fallback: CGRect?,
                                occupied: [CGRect]) -> CGPoint? {
        let underPointer = mouse.flatMap { point in screens.first { contains($0.frame, point) } }
        guard let visible = underPointer?.visibleFrame ?? fallback else { return nil }
        let step = size.width + 16
        let y = visible.maxY - size.height - 16
        let leftmost = visible.minX + 16
        var slot: CGFloat = 1
        while true {
            let x = max(leftmost, visible.maxX - slot * step)
            let frame = CGRect(x: x, y: y, width: size.width, height: size.height)
            if x == leftmost || !occupied.contains(where: { $0.intersects(frame) }) { return CGPoint(x: x, y: y) }
            slot += 1
        }
    }

    /// La place retenue d'une frise, exactement comme elle a été laissée. `saved` : le texte qu'AppKit enregistre (le cadre
    /// en quatre nombres, puis la zone utile de son écran). AppKit, lui, la remettrait sur l'écran actif, à la même place
    /// relative : une frise rangée sur un autre écran le quitterait à chaque lancement (relevé le 31/12/2026). Nul si le
    /// texte ne se lit pas, ou si le haut de la frise, par lequel on la déplace, n'est plus à portée sur aucun écran.
    public static func remembered(_ saved: String, screens: [Screen]) -> CGRect? {
        let numbers = saved.split(separator: " ").prefix(4).compactMap { Double($0) }.filter(\.isFinite)
        guard numbers.count == 4, numbers[2] > 0, numbers[3] > 0 else { return nil }
        let frame = CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        let top = CGRect(x: frame.minX, y: frame.maxY - 28, width: frame.width, height: 28)
        let isWithinReach = screens.contains { screen in
            let seen = screen.frame.intersection(top)
            return !seen.isNull && seen.width >= 60 && seen.height > 0
        }
        return isWithinReach ? frame : nil
    }

    /// Comme `NSMouseInRect` dans un repère non retourné : le bord haut appartient à l'écran (pointeur dans sa barre
    /// des menus), le bord bas non ; le bord gauche oui, le bord droit non.
    static func contains(_ rect: CGRect, _ point: CGPoint) -> Bool {
        point.x >= rect.minX && point.x < rect.maxX && point.y > rect.minY && point.y <= rect.maxY
    }
}
