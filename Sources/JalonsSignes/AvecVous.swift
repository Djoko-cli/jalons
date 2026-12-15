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
