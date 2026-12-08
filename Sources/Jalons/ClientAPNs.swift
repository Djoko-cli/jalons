import Foundation
import JalonsCore
import JalonsSnapshot

protocol EnvoyeurAPNs: Sendable {
    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs
    func renouvelerConnexion()
}

final class ClientAPNs: EnvoyeurAPNs, @unchecked Sendable {
    var sessionActuelle: URLSession { .shared }

    init(configuration: URLSessionConfiguration = .ephemeral, hotes: [EnvironnementAPNs: URL]? = nil,
         delai: TimeInterval = 15) {}

    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs {
        .acceptee
    }

    func renouvelerConnexion() {}
}
