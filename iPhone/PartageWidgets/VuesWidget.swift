import JalonsLecture
import JalonsSignes
import JalonsSnapshot
import SwiftUI
import WidgetKit

/// Les quatre familles de widgets de Jalons : le rond et le rectangulaire de l'écran verrouillé, le petit et le moyen de
/// l'écran d'accueil.
enum FamilleWidget: CaseIterable { case rond, rectangle, petit, moyen }

/// Ce qu'un widget dessine d'un `ResumeWidget` (décisions N2, N3, N4, V3, V4 et V5 du plan de la phase 5). Compilé dans
/// l'extension de widgets et dans l'app, dont la galerie (`-fixture <scénario> -galerie`) montre les quatre familles.
///
/// `monochrome` : rendu `.vibrant` ou `.accented`, et familles de l'écran verrouillé. Les couleurs s'effacent, les formes
/// restent (la main, le triangle, la coche), et l'anneau et la main se marquent `widgetAccentable()`.
/// Le fond est celui du système (`containerBackground`) ; les marges de l'écran d'accueil sont celles du système aussi.
struct VueWidget: View {
    let resume: ResumeWidget
    let famille: FamilleWidget
    let monochrome: Bool

    init(resume: ResumeWidget, famille: FamilleWidget, monochrome: Bool) {
        self.resume = resume
        self.famille = famille
        self.monochrome = monochrome
    }

    /// `jalons://feuille/<nom d'enregistrement>` : la frise de cette feuille (`Liens.feuille` dans l'app).
    static func lien(feuille: String) -> URL? { URL(string: "jalons://feuille/\(feuille)") }

    var body: some View {
        contenu
            .widgetURL(resume.principale.flatMap { Self.lien(feuille: $0.nom) })
            .containerBackground(for: .widget) { fond }
    }

    @ViewBuilder private var contenu: some View {
        switch famille {
        case .rond: rond
        case .rectangle: rectangle
        case .petit: petit
        case .moyen: moyen
        }
    }

    @ViewBuilder private var fond: some View {
        switch famille {
        case .rond, .rectangle: Color.clear
        case .petit, .moyen: Rectangle().fill(.fill.tertiary)
        }
    }

    // MARK: - Les quatre familles

    /// N2 : l'anneau de la principale ; au centre, la main et le nombre d'attentes, sinon le triangle, la coche ou le
    /// numéro de la phase en cours.
    private var rond: some View {
        ZStack {
            AccessoryWidgetBackground()
            anneau(cote: 60, chiffre: 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texteAccessible)
    }

    /// N3 : les attentes, puis la principale, puis l'heure.
    private var rectangle: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let raison = resume.vide {
                texteVide(raison, triangle: true).font(.subheadline.weight(.semibold))
            } else {
                ligneAttentes(courte: true).font(.subheadline.weight(.semibold))
                if let principale = resume.principale {
                    ligneRectangulaire(principale).font(.caption)
                }
                ligneHeure.font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// La deuxième ligne du rectangulaire, en deux textes : le titre, qui se tronque, puis « · Phase N · P % » (ou « · en échec »),
    /// qui garde toute sa place, et le triangle quand la principale est en cause.
    private func ligneRectangulaire(_ principale: PrincipaleWidget) -> some View {
        HStack(spacing: 3) {
            Text(principale.titre).lineLimit(1)
            Text("· " + detail(principale)).lineLimit(1).fixedSize().layoutPriority(1)
            if resume.causes.principale { icone(Signes.avertissement).layoutPriority(1) }
        }
    }

    /// V3 : l'anneau, le titre, le résumé du Mac, la ligne des attentes et l'heure.
    private var petit: some View {
        VStack(alignment: .leading, spacing: 3) {
            anneau(cote: 44, chiffre: 16)
            if let raison = resume.vide {
                texteVide(raison, triangle: false).font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
            } else {
                if let principale = resume.principale {
                    Text(principale.titre).font(.headline).lineLimit(1)
                    lignePrincipale(detail(principale)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                ligneAttentes().font(.caption.weight(.semibold))
                ligneHeure.font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// N4 : à gauche l'anneau de la principale ; à droite deux attentes au plus (feuille, âge, question, main ou lunettes),
    /// et sans attente les autres feuilles.
    private var moyen: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                anneau(cote: 52, chiffre: 18)
                if resume.vide == nil, let principale = resume.principale {
                    Text(principale.titre).font(.subheadline.weight(.semibold)).lineLimit(1)
                    lignePrincipale(detail(principale)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if resume.vide == nil { ligneHeure.font(.caption2) }
            }
            .frame(width: 118, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                if let raison = resume.vide {
                    texteVide(raison, triangle: false).font(.subheadline.weight(.semibold))
                } else {
                    ligneAttentes().font(.caption.weight(.semibold))
                    if resume.attentes.isEmpty {
                        ForEach(resume.autres) { ligneAutre($0) }
                    } else {
                        ForEach(resume.attentes) { ligneAttente($0) }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Les pièces

    /// L'anneau de la principale quand elle est lisible, et son centre. Une principale en échec, illisible ou d'un format
    /// plus récent n'a pas d'anneau (jamais 0 %) : seul le centre reste, et c'est le triangle.
    private func anneau(cote: CGFloat, chiffre: CGFloat) -> some View {
        ZStack {
            if let principale = resume.principale, case .lisible(_, let avancement, let finie) = principale.etat {
                AnneauDAvancement(avancement: avancement, finie: finie)
                    .widgetAccentable(monochrome)
            }
            centre(chiffre: chiffre)
        }
        .frame(width: cote, height: cote)
    }

    /// L'ordre du centre est celui de `ResumeWidget.centre` : la main, le triangle, la coche, le numéro de phase.
    @ViewBuilder private func centre(chiffre: CGFloat) -> some View {
        switch resume.centre {
        case .attentes(let nombre):
            VStack(spacing: 0) {
                if let signe = signeAttentes { icone(signe).font(.system(size: chiffre * 0.7)) }
                Text("\(nombre)").font(.system(size: chiffre, weight: .bold).monospacedDigit())
            }
            .widgetAccentable(monochrome)
        case .avertissement:
            icone(Signes.avertissement).font(.system(size: chiffre))
        case .finie:
            Image(systemName: "checkmark").font(.system(size: chiffre, weight: .bold))
                .foregroundStyle(style(.fait))
                .accessibilityLabel("finie")
        case .phase(let numero):
            Text("\(numero)").font(.system(size: chiffre, weight: .bold).monospacedDigit())
        case .aucun:
            if resume.principale == nil {
                Image(systemName: "circle.dashed").font(.system(size: chiffre)).foregroundStyle(.secondary)
            }
        }
    }

    /// « 2 plans vous attendent » (« 2 plans en attente » dans le rectangulaire), « Rien ne vous attend » ou « Sessions : état
    /// inconnu » (avec le triangle). VoiceOver garde la forme entière (texteAccessible).
    private func ligneAttentes(courte: Bool = false) -> some View {
        HStack(spacing: 4) {
            switch resume.ligneAttentes {
            case .nombre:
                if let signe = signeAttentes { icone(signe).widgetAccentable(monochrome) }
                Text(TexteWidget.attentes(resume.ligneAttentes, courte: courte)).foregroundStyle(style(.attente)).lineLimit(1).minimumScaleFactor(0.8)
                if resume.causes.sessions { icone(Signes.avertissement) }
            case .rien:
                Text(TexteWidget.attentes(resume.ligneAttentes, courte: courte)).lineLimit(1).minimumScaleFactor(0.8)
            case .sessionsInconnues:
                icone(Signes.avertissement)
                Text(TexteWidget.attentes(resume.ligneAttentes, courte: courte)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
    }

    /// L'heure des données, le triangle devant quand l'heure ou le lien est en cause ; orange quand la publication a plus d'une heure.
    @ViewBuilder private var ligneHeure: some View {
        if let heure = resume.heure {
            HStack(spacing: 3) {
                if resume.causes.heure { icone(Signes.avertissement) }
                Text(heure.avertit ? heure.texte : "Mis à jour " + heure.texte)
                    .foregroundStyle(heure.avertit ? AnyShapeStyle(style(.avertissement)) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
        }
    }

    /// Rien à montrer : jamais « Rien ne vous attend » sur une lecture absente.
    /// Le triangle ne s'y pose que sans anneau : avec un anneau, son centre le porte déjà.
    private func texteVide(_ raison: RaisonVide, triangle: Bool) -> some View {
        HStack(spacing: 4) {
            if triangle && resume.avertit { icone(Signes.avertissement) }
            Text(TexteWidget.vide(raison)).lineLimit(2)
        }
    }

    /// La ligne de la principale, le triangle derrière quand la principale ou le nombre de Mac est en cause.
    private func lignePrincipale(_ texte: String) -> some View {
        HStack(spacing: 3) {
            Text(texte).lineLimit(1)
            if resume.causes.principale { icone(Signes.avertissement) }
        }
    }

    private func ligneAttente(_ attente: AttenteWidget) -> some View {
        let genre: [WaitKind] = [attente.relecture ? .review : .question]
        let contenu = HStack(alignment: .top, spacing: 5) {
            if let signe = Signes.attente(genre) { icone(signe).font(.caption).widgetAccentable(monochrome) }
            VStack(alignment: .leading, spacing: 0) {
                // Le titre se tronque ; l'âge, confié à iOS, avance seul et reste lisible derrière un titre long.
                HStack(spacing: 4) {
                    Text(attente.titreFeuille).lineLimit(1)
                    Text("·").fixedSize().layoutPriority(1)
                    // « 15 minutes », « 1 heure », « 1 jour » : la forme choisie par Djoko au banc (07/12/2026), sans « il y a ».
                    // Dans le moteur de rendu des widgets, ce texte vivant n'a pas de largeur propre : avec .fixedSize(),
                    // tout le widget reste blanc ; sans borne, il prend la ligne et le titre disparaît (banc du 07/12/2026).
                    // Sa place se réserve donc par la forme la plus large qu'il écrive, cachée, et l'âge se pose dessus.
                    Text(verbatim: "00 minutes").monospacedDigit().hidden()
                        .fixedSize().layoutPriority(1)
                        .overlay(alignment: .leading) {
                            Text(.currentDate, format: .offset(to: attente.depuis, allowedFields: [.day, .hour, .minute],
                                                               maxFieldCount: 1, sign: .never))
                                .monospacedDigit().lineLimit(1)
                        }
                }
                .font(.caption.weight(.semibold)).foregroundStyle(Color.primary)
                Text(attente.question).font(.caption).foregroundStyle(Color.secondary).lineLimit(2)
            }
        }
        return Group {
            if let url = Self.lien(feuille: attente.feuille) { Link(destination: url) { contenu } } else { contenu }
        }
    }

    private func ligneAutre(_ feuille: AutreFeuilleWidget) -> some View {
        HStack(spacing: 4) {
            if feuille.finie { Image(systemName: "checkmark").foregroundStyle(style(.fait)).font(.caption2.weight(.bold)) }
            Text(feuille.titre).font(.caption.weight(.semibold)).lineLimit(1)
            Spacer(minLength: 2)
            Text(feuille.resume).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    // MARK: - Texte, signes et couleurs

    /// Le résumé du Mac après le titre : « Phase 3 · 42 % », « en échec ».
    private func detail(_ principale: PrincipaleWidget) -> String {
        let complet = TexteWidget.principale(principale)
        let prefixe = principale.titre + " · "
        return complet.hasPrefix(prefixe) ? String(complet.dropFirst(prefixe.count)) : complet
    }

    /// La main dès qu'une attente est une question, les lunettes quand toutes les attentes sont des relectures
    /// (`ResumeWidget.queDesRelectures`, qui compte aussi les attentes que le résumé ne détaille pas).
    private var signeAttentes: Signe? {
        Signes.attente([resume.queDesRelectures ? .review : .question])
    }

    private func icone(_ signe: Signe) -> some View {
        Image(systemName: signe.glyphe).foregroundStyle(style(signe.teinte)).accessibilityLabel(signe.libelle)
    }

    /// Une teinte de la table de `JalonsSignes`, ou le premier plan en monochrome.
    private func style(_ teinte: Teinte) -> AnyShapeStyle {
        monochrome ? AnyShapeStyle(HierarchicalShapeStyle.primary) : AnyShapeStyle(teinte.couleur)
    }

    /// Ce que VoiceOver dit du rond : les attentes, la principale, l'heure, l'avertissement.
    private var texteAccessible: String {
        if let raison = resume.vide { return TexteWidget.vide(raison) }
        var morceaux = [TexteWidget.attentes(resume.ligneAttentes)]
        if let principale = resume.principale { morceaux.append(TexteWidget.principale(principale)) }
        if resume.avertit { morceaux.append(Signes.avertissement.libelle) }
        return morceaux.joined(separator: ", ")
    }
}
