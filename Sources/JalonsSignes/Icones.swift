import JalonsCore
import JalonsSnapshot
import SwiftUI

/// L'icône d'une tâche : le glyphe et la teinte de `Signes.tache`, le libellé en accessibilité ; une tâche en cours montre
/// le camembert de sa part (de 0 à 1 : `ParsedTask.progress` sur le Mac, `TaskSnapshot.progress` sur l'iPhone). La part
/// est demandée à chaque appel : un appel qui l'oublierait montrerait un camembert vide, sans que rien le signale.
public struct IconeDeTache: View {
    /// Ce que l'icône dessine : un symbole de la table, ou le camembert d'une tâche en cours.
    enum Forme: Equatable { case symbole(String), camembert(Double) }

    private let signe: Signe
    private let etat: TaskState
    private let part: Double

    public init(_ etat: TaskState, part: Double) {
        signe = Signes.tache(etat)
        self.etat = etat
        self.part = part
    }

    var forme: Forme { etat == .inProgress ? .camembert(part) : .symbole(signe.glyphe) }

    public var body: some View {
        switch forme {
        case .camembert(let part):
            CamembertDeTache(part: part)
        case .symbole(let glyphe):
            Image(systemName: glyphe)
                .foregroundStyle(signe.teinte.couleur)
                .accessibilityLabel(signe.libelle)
        }
    }
}

/// L'icône d'une étape, petite et grasse, dans un cadre de 12 points de large.
public struct IconeDEtape: View {
    private let signe: Signe

    public init(_ etat: StepState) { signe = Signes.etape(etat) }

    public var body: some View {
        Image(systemName: signe.glyphe)
            .foregroundStyle(signe.teinte.couleur)
            .accessibilityLabel(signe.libelle)
            .font(.caption2.weight(.semibold))
            .frame(width: 12)
    }
}

/// L'anneau de la phase en cours : plein et vert quand la feuille est finie.
public struct AnneauDAvancement: View {
    private let avancement: Double
    private let finie: Bool

    public init(avancement: Double, finie: Bool) {
        self.avancement = avancement
        self.finie = finie
    }

    public var body: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 3)
            Circle()
                .trim(from: 0, to: finie ? 1 : max(avancement, 0.001))
                .stroke(finie ? Color.green : Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// Le nœud d'une phase : coche pleine si finie, anneau de progression si en cours, cercle vide si à venir.
public struct NoeudDePhase: View {
    private let etat: PhaseState
    private let avancement: Double

    public init(_ etat: PhaseState, avancement: Double) {
        self.etat = etat
        self.avancement = avancement
    }

    public var body: some View {
        switch etat {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 19))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Teinte.fait.couleur)
        case .current:
            AnneauDAvancement(avancement: avancement, finie: false)
                .padding(2)
        case .upcoming:
            Circle()
                .strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1.5)
                .padding(3)
        }
    }
}

/// Une barre de progression dessinée : contrairement à `ProgressView`, elle garde sa couleur quand la fenêtre est
/// inactive, ce qui est le cas presque tout le temps pour une frise flottante.
public struct BarreDAvancement: View {
    private let avancement: Double
    private let finie: Bool

    public init(avancement: Double, finie: Bool) {
        self.avancement = avancement
        self.finie = finie
    }

    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                Capsule()
                    .fill(finie ? Teinte.fait.couleur : Teinte.enCours.couleur)
                    .frame(width: avancement > 0 ? max(geometry.size.width * min(avancement, 1), 6) : 0)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Avancement global")
        .accessibilityValue(Wording.percent(avancement))
    }
}
