import JalonsLecture
import SwiftUI

/// La galerie des widgets (`-fixture <scénario> -galerie`, pour les captures) : les quatre familles, rendues par
/// `VueWidget` sur le résumé du scénario, à leurs tailles d'iPhone. Les familles de l'écran verrouillé sont rendues en
/// monochrome sur fond sombre, celles de l'écran d'accueil en couleur sur le fond du système. Hors d'un widget, le fond
/// du système n'existe pas : la galerie pose le sien et les marges de 16 points de l'écran d'accueil.
struct GalerieView: View {
    let modele: ModeleZone

    /// Le résumé du widget sur ce que le modèle a lu : relu à chaque publication de la liste.
    private var resume: ResumeWidget {
        _ = modele.liste
        return Lecture.resumeWidget(modele.etat, lien: modele.lien, maintenant: Date())
    }

    var body: some View {
        let resume = resume
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Galerie des widgets").font(.headline)
                // Le triangle ne se lit pas sur une capture : sa présence s'écrit.
                Text(resume.avertit ? "Avertissement : oui" : "Avertissement : non").font(.caption)
                HStack(alignment: .top, spacing: 16) {
                    cadre("Rond", resume, .rond, largeur: 76, hauteur: 76)
                    cadre("Rectangulaire", resume, .rectangle, largeur: 172, hauteur: 76)
                }
                cadre("Petit", resume, .petit, largeur: 170, hauteur: 170)
                cadre("Moyen", resume, .moyen, largeur: 364, hauteur: 170)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func cadre(_ nom: String, _ resume: ResumeWidget, _ famille: FamilleWidget, largeur: CGFloat, hauteur: CGFloat) -> some View {
        let verrouille = famille == .rond || famille == .rectangle
        return VStack(alignment: .leading, spacing: 4) {
            Text(nom).font(.caption2).foregroundStyle(.secondary)
            VueWidget(resume: resume, famille: famille, monochrome: verrouille)
                .padding(verrouille ? 0 : 16)
                .frame(width: largeur, height: hauteur)
                .background(RoundedRectangle(cornerRadius: verrouille ? 14 : 22, style: .continuous)
                    .fill(verrouille ? Color(white: 0.12) : Color(.secondarySystemGroupedBackground)))
                .environment(\.colorScheme, verrouille ? .dark : colorScheme)
        }
    }

    @Environment(\.colorScheme) private var colorScheme
}
