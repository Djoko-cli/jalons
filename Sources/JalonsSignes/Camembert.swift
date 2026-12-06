import JalonsCore
import SwiftUI

/// Le camembert d'une tâche en cours (demande de Djoko, 06/12/2026), le même sur le Mac et sur l'iPhone : rempli de la
/// part de ses cases à faire déjà cochées, la part de son compteur « 9/10 ». L'anneau est le symbole de la table
/// (`circle`, teinte « en cours »), et la part pleine le disque de `circle.fill` découpé en part : même taille, même
/// trait et même ligne de base que les autres glyphes de tâche, et la part collée à l'anneau, comme dans l'ancien
/// demi-disque. Dessiné à la main plutôt qu'avec `ProgressView`, qui perd sa couleur quand la frise du Mac n'est pas au
/// premier plan. Interne au module : les frises le reçoivent par `IconeDeTache`.
struct CamembertDeTache: View {
    static let libelle = Signes.tache(.inProgress).libelle
    private let part: Double

    init(part: Double) { self.part = part }

    /// Ce que VoiceOver dit après « en cours » : « 90 % », arrondi comme partout, donc jamais 0 % ni 100 % pour une tâche
    /// en cours.
    var valeurDite: String { Wording.percent(part) }

    var body: some View {
        let signe = Signes.tache(.inProgress)
        Image(systemName: signe.glyphe)
            .overlay {
                Image(systemName: "circle.fill")
                    .mask { PartDeCamembert(part: part) }
            }
            .foregroundStyle(signe.teinte.couleur)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.libelle)
            .accessibilityValue(valeurDite)
    }
}

/// La part pleine d'un camembert : de midi, dans le sens des aiguilles d'une montre, sur `part` du tour (de 0 à 1) ; rien
/// à 0, le disque entier à 1. Son rayon couvre tout le cadre : c'est le disque du symbole qui la découpe.
struct PartDeCamembert: Shape {
    var part: Double

    func path(in rect: CGRect) -> Path {
        let part = min(max(self.part, 0), 1)
        var path = Path()
        guard part > 0 else { return path }
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        // Dans le repère de SwiftUI (y vers le bas), les angles croissants tournent dans le sens des aiguilles d'une
        // montre : `clockwise: false` les suit, et un tour entier donne le disque plein.
        path.move(to: centre)
        path.addArc(center: centre, radius: hypot(rect.width, rect.height) / 2, startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + 360 * part), clockwise: false)
        path.closeSubpath()
        return path
    }
}
