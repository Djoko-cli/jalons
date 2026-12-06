import JalonsLecture
import JalonsSignes
import SwiftUI

/// Le pied d'un écran : l'heure de publication, en orange (avec le triangle) quand elle est ancienne ou que iCloud ne répond pas.
struct PiedView: View {
    let pied: Pied
    var marge: CGFloat = 16

    var body: some View {
        if !pied.texte.isEmpty {
            HStack(spacing: 6) {
                if pied.avertit {
                    Image(systemName: Signes.avertissement.glyphe)
                        .accessibilityLabel(Signes.avertissement.libelle)
                }
                Text(pied.texte)
                Spacer(minLength: 0)
            }
            .font(.footnote)
            .foregroundStyle(pied.avertit ? Teinte.avertissement.couleur : Color.secondary)
            .padding(.horizontal, marge)
            .padding(.vertical, 8)
            .accessibilityElement(children: .combine)
        }
    }
}
