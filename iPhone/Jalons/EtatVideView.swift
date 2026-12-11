import JalonsLecture
import JalonsSignes
import SwiftUI

/// Rien à montrer : quatre raisons, chacune son texte, jamais un écran blanc.
struct EtatVideView: View {
    let raison: RaisonVide

    static func texte(_ raison: RaisonVide) -> String {
        switch raison {
        case .premiereLecture: "Lecture d'iCloud…"
        case .compteAbsent: "Connectez-vous à iCloud dans les Réglages de l'iPhone"
        case .injoignable: "iCloud injoignable : rien à montrer pour l'instant"
        case .rienPublie: "Le Mac n'a encore rien publié : Jalons doit tourner sur le Mac"
        }
    }

    private var avertit: Bool { raison == .compteAbsent || raison == .injoignable }

    var body: some View {
        VStack(spacing: 12) {
            if avertit {
                Image(systemName: Signes.avertissement.glyphe)
                    .font(.largeTitle)
                    .foregroundStyle(Teinte.avertissement.couleur)
                    .accessibilityLabel(Signes.avertissement.libelle)
            } else if raison == .premiereLecture {
                ProgressView()
            }
            Text(Self.texte(raison))
                .multilineTextAlignment(.center)
                .foregroundStyle(avertit ? Color.primary : Color.secondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
