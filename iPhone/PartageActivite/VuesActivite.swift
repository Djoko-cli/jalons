import JalonsCore
import JalonsSignes
import JalonsSnapshot
import SwiftUI

/// Les textes de l'Activité (V3 à V5), communs à l'écran verrouillé, à la Dynamic Island et à la galerie.
enum TextesSuivi {
    /// Le libellé du plan : « 6a » pour la phase 6 et la lettre « a » ; nil sans lettre de plan.
    static func libelle(_ etat: EtatSuivi) -> String? { etat.plan.map { "\(etat.phase)\($0)" } }

    /// La ligne de l'état et son signe : l'avancement quand le plan court, un libellé de fin ou d'attente sinon.
    static func ligne(_ etat: EtatSuivi) -> (texte: String, signe: Signe?) {
        let libelle = libelle(etat)
        switch etat.etape {
        case .enCours: return (Suivi.ligne(etat), nil)
        case .attend:
            return (libelle.map { "Plan \($0) vous attend" } ?? "Phase \(etat.phase) : le plan vous attend", Signes.attente([.question]))
        case .fini:
            return (libelle.map { "Plan \($0) fini" } ?? "Phase \(etat.phase) : plan fini", Signes.tache(.done))
        case .introuvable: return ("Plan introuvable sur le Mac", Signes.avertissement)
        case .arrete: return ("Suivi arrêté après 7 h 50", nil)
        }
    }

    /// La ligne de la Dynamic Island dépliée : « Phase 6 · plan 6a » pendant le suivi (« 5/9 » a sa propre région).
    static func ligneCourte(_ etat: EtatSuivi) -> (texte: String, signe: Signe?) {
        guard etat.etape == .enCours else { return ligne(etat) }
        return (libelle(etat).map { _ in "Phase \(etat.phase) · plan \(etat.phase)\(etat.plan ?? "")" } ?? "Phase \(etat.phase)", nil)
    }

    /// « 5/9 », ou « 12/40 » cases pour un plan sans tâche.
    static func compteur(_ etat: EtatSuivi) -> String {
        etat.taches > 0 ? "\(etat.tache)/\(etat.taches)" : "\(etat.cochees)/\(etat.cases)"
    }

    /// « 16:05 » le jour même, « 4 déc. à 16:05 » un autre jour, en fr_FR : la forme commune (`Suivi.heureDuMac`).
    static func heure(_ etat: EtatSuivi, maintenant: Date, fuseau: TimeZone) -> String {
        Suivi.heureDuMac(etat, maintenant: maintenant, fuseau: fuseau)
    }

    static func part(_ etat: EtatSuivi) -> Double {
        etat.cases > 0 ? Double(etat.cochees) / Double(etat.cases) : 0
    }
}

private struct LigneEtat: View {
    let etat: EtatSuivi
    var courte = false
    var ancienne = false

    var body: some View {
        let ligne = courte ? TextesSuivi.ligneCourte(etat) : TextesSuivi.ligne(etat)
        HStack(spacing: 4) {
            if let signe = ligne.signe {
                Image(systemName: signe.glyphe).foregroundStyle(signe.teinte.couleur).accessibilityLabel(signe.libelle)
            }
            Text(ligne.texte).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// « Mac à 16:05 » : orange et précédé du triangle quand l'Activité est ancienne (V5).
struct HeureDuMac: View {
    let etat: EtatSuivi
    let ancienne: Bool
    let maintenant: Date
    let fuseau: TimeZone

    var body: some View {
        HStack(spacing: 4) {
            if ancienne {
                Image(systemName: Signes.avertissement.glyphe).accessibilityLabel(Signes.avertissement.libelle)
            }
            Text("Mac à \(TextesSuivi.heure(etat, maintenant: maintenant, fuseau: fuseau))").lineLimit(1)
        }
        .font(.caption)
        .foregroundStyle(ancienne ? Teinte.avertissement.couleur : Color.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AnneauSuivi: View {
    let etat: EtatSuivi
    let cote: CGFloat

    var body: some View {
        // Le trait de 3 pt de l'anneau commun est centré sur le cercle : sans cette marge, sa moitié déborde du cadre,
        // et la compacte la voyait rognée par le capteur (banc de la phase 6a, 09/12/2026).
        AnneauDAvancement(avancement: TextesSuivi.part(etat), finie: etat.etape == .fini)
            .padding(1.5)
            .frame(width: cote, height: cote)
            .accessibilityHidden(true)
    }
}

/// Le compteur de la Dynamic Island : « 5/9 », ou le signe d'une attente, d'une fin ou d'un avertissement.
/// `avecTriangle` : la compacte, qui n'a pas d'heure, dit l'ancienneté par le triangle (devant le compteur, ou à la place du signe
/// d'une attente) (V5) ; la dépliée la dit déjà par l'heure et garde le signe de la ligne.
private struct CompteurSuivi: View {
    let etat: EtatSuivi
    let ancienne: Bool
    var avecTriangle = false

    var body: some View {
        switch Suivi.compacte(etape: etat.etape, ancienne: ancienne) {
        case .signeDeLigne:
            signeDeLigne
        case .triangle:
            // Une attente ancienne : dans la compacte, qui n'a pas d'heure, le triangle prend la place du signe (même largeur) ;
            // la dépliée garde le signe de la ligne (la main violette) et dit l'ancienneté par l'heure.
            if avecTriangle { SigneAncien(taille: 11) } else { signeDeLigne }
        case .compteur(let triangle, let orange):
            HStack(spacing: 2) {
                if avecTriangle && triangle { SigneAncien(taille: 11) }
                Text(TextesSuivi.compteur(etat)).font(.caption.monospacedDigit()).lineLimit(1)
                    .foregroundStyle(orange ? Teinte.avertissement.couleur : Color.primary)
            }
        }
    }
}

extension CompteurSuivi {
    @ViewBuilder fileprivate var signeDeLigne: some View {
        if let signe = TextesSuivi.ligne(etat).signe {
            Image(systemName: signe.glyphe).foregroundStyle(signe.teinte.couleur).accessibilityLabel(signe.libelle)
        }
    }
}

/// Le triangle d'avertissement d'une Activité ancienne (glyphe, teinte et libellé de `Signes.avertissement`).
private struct SigneAncien: View {
    let taille: CGFloat

    var body: some View {
        Image(systemName: Signes.avertissement.glyphe).font(.system(size: taille))
            .foregroundStyle(Signes.avertissement.teinte.couleur).accessibilityLabel(Signes.avertissement.libelle)
    }
}

/// L'écran verrouillé : l'anneau, le titre de la feuille, la ligne, la tâche en cours et l'heure du Mac.
struct VueSuiviEcran: View {
    let attributs: AttributsSuivi
    let etat: EtatSuivi
    let ancienne: Bool
    var fuseau: TimeZone = .current
    var maintenant: Date = Date()

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AnneauSuivi(etat: etat, cote: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(attributs.titreFeuille).font(.headline).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                LigneEtat(etat: etat).font(.subheadline)
                if !etat.titreTache.isEmpty {
                    Text(etat.titreTache).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HeureDuMac(etat: etat, ancienne: ancienne, maintenant: maintenant, fuseau: fuseau)
            }
        }
        .padding(16)
    }
}

/// La Dynamic Island compacte, à gauche : l'anneau.
struct VueSuiviCompacteGauche: View {
    let etat: EtatSuivi
    /// Une marge côté capteur : l'anneau s'y collait (banc du 09/12/2026).
    var body: some View { AnneauSuivi(etat: etat, cote: 20).padding(.trailing, 4) }
}

/// La Dynamic Island compacte, à droite : « 5/9 ».
struct VueSuiviCompacteDroite: View {
    let etat: EtatSuivi
    let ancienne: Bool
    var body: some View { CompteurSuivi(etat: etat, ancienne: ancienne, avecTriangle: true) }
}

/// La Dynamic Island minimale : l'anneau, ou le triangle d'avertissement à sa place quand l'état est ancien (V5).
struct VueSuiviMinimale: View {
    let etat: EtatSuivi
    let ancienne: Bool
    var body: some View {
        if ancienne { SigneAncien(taille: 18) } else { AnneauSuivi(etat: etat, cote: 20) }
    }
}

/// Les régions de la Dynamic Island dépliée.
enum RegionSuivi { case gauche, centre, droite, bas }

/// Une région de la Dynamic Island dépliée : l'anneau et « 6a », la ligne courte, « 5/9 », puis la tâche et l'heure.
struct VueSuiviDepliee: View {
    let attributs: AttributsSuivi
    let etat: EtatSuivi
    let ancienne: Bool
    let region: RegionSuivi
    var fuseau: TimeZone = .current
    var maintenant: Date = Date()

    var body: some View {
        switch region {
        case .gauche:
            VStack(spacing: 2) {
                AnneauSuivi(etat: etat, cote: 34)
                Text(TextesSuivi.libelle(etat) ?? "\(etat.phase)").font(.caption.weight(.semibold)).lineLimit(1)
            }
            .padding(.leading, 4)
        case .centre:
            LigneEtat(etat: etat, courte: true).font(.subheadline)
        case .droite:
            // Une marge loin du coin arrondi : « 5/9 » y était rogné (banc du 09/12/2026).
            CompteurSuivi(etat: etat, ancienne: ancienne).font(.title3.weight(.semibold)).padding(.trailing, 6)
        case .bas:
            VStack(alignment: .leading, spacing: 2) {
                if !etat.titreTache.isEmpty {
                    Text(etat.titreTache).font(.subheadline).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                }
                HeureDuMac(etat: etat, ancienne: ancienne, maintenant: maintenant, fuseau: fuseau)
            }
            .padding(.horizontal, 6) // loin des coins arrondis : « Mac à » y était rogné (banc du 09/12/2026)
        }
    }
}
