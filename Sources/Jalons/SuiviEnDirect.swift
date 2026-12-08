import Foundation
import JalonsCore
import JalonsSnapshot
import Observation

/// Le suivi en direct sur le Mac : lit la demande déposée par l'iPhone, décide et envoie les push d'Activité.
@MainActor @Observable
final class SuiviEnDirect {
    private(set) var menuLine: String?

    init(lecteur: any LecteurSuivi, envoyeur: any EnvoyeurAPNs, cle: @escaping () -> Result<CleAPNs, ProblemeCle>,
         equipe: @escaping () -> String?, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         journal: PublicationJournal?, relecture: Duration = .seconds(60), fenetre: Duration = .seconds(10),
         horloge: @escaping () -> Date = Date.init,
         fabriquerCorps: @escaping (EnvoiSuivi, Date) throws -> Data = { try ChargeActivite.corps($0, horodatage: $1) },
         dormir: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
    }

    func start() {}
    func stop() {}
    func evaluer() async {}
}
