import Foundation
import JalonsLecture

/// La source des captures et du banc (`-fixture <nom>`) : des enregistrements inventés, aucun `CKContainer`.
/// Elle rend la réponse de son scénario, ou lève l'erreur qui le fait naître.
struct SourceFixture: SourceZone {
    enum Reponse: Sendable {
        case page(PageZone)
        case erreur(ErreurLecture)
        /// Une première lecture qui dure bien au-delà de la capture.
        case attend(TimeInterval)
    }

    let reponse: Reponse

    func changements(depuis jeton: Data?) async throws -> PageZone {
        switch reponse {
        case .page(let page): return page
        case .erreur(let erreur): throw erreur
        case .attend(let secondes):
            try await Task.sleep(for: .seconds(secondes))
            throw ErreurLecture.passagere("attente=terminee")
        }
    }

    func abonner() async throws -> String { "abonnement=fixture" }
    func abonnerAlertes() async throws -> String { "abonnement=fixture-alertes" }
    func desabonnerAlertes() async throws -> String { "abonnement=fixture-alertes etat=retire" }
    func desabonnerAttentes() async throws -> String { "abonnement=fixture-attentes etat=retire" }
}
