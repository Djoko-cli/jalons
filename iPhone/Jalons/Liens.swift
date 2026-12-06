import Foundation
import Observation

/// Les liens `jalons://feuille/<nom d'enregistrement>` : une frise à ouvrir.
enum Liens {
    static func feuille(_ url: URL) -> String? {
        guard url.scheme == "jalons", url.host() == "feuille" else { return nil }
        let morceaux = url.pathComponents.filter { $0 != "/" }
        return morceaux.count == 1 ? morceaux[0] : nil
    }
}

/// Une demande d'ouverture de frise (lien ou notification), que la liste exécute quand elle porte la ligne.
@MainActor @Observable
final class DemandesOuverture {
    struct Demande: Equatable {
        let id = UUID()
        let nom: String
    }

    var demande: Demande?

    func demander(nom: String) { demande = Demande(nom: nom) }
}
