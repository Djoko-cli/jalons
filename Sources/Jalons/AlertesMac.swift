import Foundation
import JalonsCore
import Observation

/// Les alertes du Mac : tient la règle de `DecideurAlertes` à jour d'après la présence et les attentes, et range sa
/// mémoire dans les réglages. Elle ne touche pas CloudKit : l'éditeur publie `voulue`.
@MainActor @Observable
final class AlertesMac {
    private(set) var voulue: AlerteVoulue?

    init(presence: PresenceMac, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         reglages: UserDefaults, journal: PublicationJournal?, horloge: @escaping () -> Date = Date.init,
         dormir: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {}

    func start() {}
    func stop() {}
    func evaluer() {}

    /// L'entrée de l'éditeur : celle du modèle, avec l'alerte voulue.
    static func avecAlerte(_ input: PublicationInput?, _ voulue: AlerteVoulue?) -> PublicationInput? { input }
}
