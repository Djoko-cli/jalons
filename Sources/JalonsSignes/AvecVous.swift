import JalonsCore
import SwiftUI

/// La silhouette rose d'une étape avec Djoko, en fin de ligne : jamais sur le glyphe d'état ni sur le texte. La même sur
/// le Mac et sur l'iPhone (phase 2 des bancs, décision D4).
public struct MarqueAvecVous: View {
    public static let libelle = Signes.avecToi.libelle

    public init() {}

    public var body: some View {
        Image(systemName: Signes.avecToi.glyphe)
            .font(.caption2)
            .foregroundStyle(Signes.avecToi.teinte.couleur)
            .help(Self.libelle)
            .accessibilityLabel(Self.libelle)
    }
}

/// « PHASE N » et, quand il reste des étapes avec vous, leur compte : sur la même ligne quand il y tient, sinon entier
/// sous le numéro (le compte dit son unité et s'allonge ; une colonne étroite le couperait en deux lignes). Le même sur le
/// Mac et sur l'iPhone.
public struct NumeroDePhase: View {
    let numero: Int
    let reste: Int

    public init(_ numero: Int, reste: Int) {
        self.numero = numero
        self.reste = reste
    }

    public var body: some View {
        if reste > 0 {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    numeroTexte
                    CompteAvecVous(reste).fixedSize()
                }
                // Le repli peut encore passer à la ligne (grandes tailles de texte) : ni fixedSize ni débordement.
                VStack(alignment: .leading, spacing: 1) {
                    numeroTexte
                    CompteAvecVous(reste)
                }
            }
        } else {
            numeroTexte
        }
    }

    private var numeroTexte: some View {
        Text("PHASE \(numero)")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Color.secondary)
    }
}

/// « encore N étapes avec vous » : la silhouette rose et le compte de ce qui reste, sur une phase ou sous le titre d'une tâche.
/// Le même sur le Mac et sur l'iPhone.
public struct CompteAvecVous: View {
    let nombre: Int

    public init(_ nombre: Int) { self.nombre = nombre }

    /// « encore 2 étapes avec vous », « encore 1 étape avec vous ».
    public var texte: String { Wording.withYou(nombre) }

    /// Ce que VoiceOver dit : « 2 étapes avec vous restent ».
    public var libelleDit: String { Wording.withYouRemaining(nombre) }

    public var body: some View {
        HStack(spacing: 3) {
            Image(systemName: Signes.avecToi.glyphe)
            Text(texte)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(Signes.avecToi.teinte.couleur)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(libelleDit)
    }
}
