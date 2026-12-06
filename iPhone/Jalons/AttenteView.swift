import JalonsSignes
import JalonsSnapshot
import SwiftUI

/// Une attente, en violet (le seul canal libre) : le glyphe et l'âge, puis la question, ou pour une relecture le titre de
/// la session. Elle se lit, elle ne s'ouvre pas : répondre depuis l'iPhone est un non-but.
struct AttenteView: View {
    let enTete: String
    let detail: String
    let type: WaitKind

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(enTete, systemImage: Signes.attente([type])?.glyphe ?? "hand.raised.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Teinte.attente.couleur)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .background(Teinte.attente.couleur.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(enTete), \(detail)")
    }
}
