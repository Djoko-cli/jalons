import JalonsLecture
import SwiftUI

/// La galerie des widgets (`-fixture <scénario> -galerie`, pour les captures) : les quatre familles, rendues par
/// `VueWidget` sur le résumé du scénario, à leurs tailles d'iPhone. Les familles de l'écran verrouillé sont rendues en
/// monochrome sur fond sombre, celles de l'écran d'accueil en couleur sur le fond du système. Hors d'un widget, le fond
/// du système n'existe pas : la galerie pose le sien et les marges de 16 points de l'écran d'accueil.
struct GalerieView: View {
    let modele: ModeleZone
    /// `rond`, `rectangle`, `petit` ou `moyen` : la galerie n'en rend que cette famille (capture isolée). Absent : les quatre.
    var famille: String?

    /// Le résumé du widget sur ce que le modèle a lu : relu à chaque publication de la liste.
    private var resume: ResumeWidget {
        _ = modele.liste
        return Lecture.resumeWidget(modele.etat, lien: modele.lien, maintenant: Date())
    }

    var body: some View {
        if let famille, famille.hasPrefix("activite-"),
           let inventee = Fixtures.activite(Composition.arguments.fixture ?? "", maintenant: Date()) {
            GalerieActivite(inventee: inventee, famille: famille)
        } else {
            galerieDesWidgets
        }
    }

    private var galerieDesWidgets: some View {
        let resume = resume
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Galerie des widgets").font(.headline)
                // Le triangle ne se lit pas sur une capture : sa présence s'écrit.
                Text(resume.avertit ? "Avertissement : oui" : "Avertissement : non").font(.caption)
                if famille == nil || famille == "rond" || famille == "rectangle" {
                    HStack(alignment: .top, spacing: 16) {
                        if famille != "rectangle" { cadre("Rond", resume, .rond, largeur: 76, hauteur: 76) }
                        if famille != "rond" { cadre("Rectangulaire", resume, .rectangle, largeur: 172, hauteur: 76) }
                    }
                }
                if famille == nil || famille == "petit" { cadre("Petit", resume, .petit, largeur: 170, hauteur: 170) }
                if famille == nil || famille == "moyen" { cadre("Moyen", resume, .moyen, largeur: 364, hauteur: 170) }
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

/// La galerie de l'Activité (`-galerie -famille activite-ecran|activite-compacte|activite-depliee`) : les vues de
/// `VuesActivite` sur un état inventé. La Dynamic Island est toujours noire, donc rendue en sombre ; l'écran verrouillé suit
/// l'apparence. Hors d'une vraie Dynamic Island, la galerie pose son fond et ses bords.
struct GalerieActivite: View {
    let inventee: Fixtures.ActiviteInventee
    let famille: String
    @Environment(\.colorScheme) private var apparence

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Galerie de l'Activité").font(.headline)
            Text(inventee.ancienne ? "Ancienne : oui" : "Ancienne : non").font(.caption)
            switch famille {
            case "activite-compacte": compacte
            case "activite-depliee": depliee
            default: ecran
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.systemGroupedBackground))
    }

    private var ecran: some View {
        VueSuiviEcran(attributs: inventee.attributs, etat: inventee.etat, ancienne: inventee.ancienne)
            .frame(width: 361)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }

    private var compacte: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Compacte").font(.caption2).foregroundStyle(.secondary)
            HStack {
                VueSuiviCompacteGauche(etat: inventee.etat)
                Spacer()
                VueSuiviCompacteDroite(etat: inventee.etat, ancienne: inventee.ancienne)
            }
            .padding(.horizontal, 14).frame(width: 240, height: 37)
            .background(Capsule().fill(.black))
            .environment(\.colorScheme, .dark)
            Text("Minimale").font(.caption2).foregroundStyle(.secondary)
            VueSuiviMinimale(etat: inventee.etat, ancienne: inventee.ancienne)
                .frame(width: 37, height: 37).background(Circle().fill(.black))
                .environment(\.colorScheme, .dark)
        }
    }

    private var depliee: some View {
        let region = { (r: RegionSuivi) in
            VueSuiviDepliee(attributs: inventee.attributs, etat: inventee.etat, ancienne: inventee.ancienne, region: r)
        }
        return VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                region(.gauche)
                region(.centre)
                region(.droite)
            }
            region(.bas)
        }
        .padding(16).frame(width: 361)
        .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(.black))
        .environment(\.colorScheme, .dark)
    }
}
