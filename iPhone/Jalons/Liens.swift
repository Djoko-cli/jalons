import Foundation
import JalonsLecture
import Observation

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
