import Foundation
import JalonsCore
import JalonsSnapshot
@testable import Jalons

/// Un envoyeur APNs simulé : il note chaque envoi, rend les réponses d'un script (puis `acceptee`), et peut suspendre
/// l'envoi derrière une porte. Aucun réseau ; les jetons et JWT des tests sont inventés ou générés par le test.
final class FakeEnvoyeurAPNs: EnvoyeurAPNs, @unchecked Sendable {
    struct Envoi: Sendable {
        var jeton: String
        var corps: Data
        var enTetes: [String: String]
        var environnement: EnvironnementAPNs
    }

    private let verrou = NSLock()
    private var pris: [Envoi] = []
    private var script: [ReponseAPNs] = []
    private var parDefaut: ReponseAPNs = .acceptee
    private var renouvellementsPris = 0
    private var porteFermee = false
    private var attendants: [CheckedContinuation<Void, Never>] = []

    /// Les réponses des prochains envois, dans l'ordre ; ensuite `parDefaut`.
    func scripter(_ reponses: [ReponseAPNs], parDefaut: ReponseAPNs = .acceptee) {
        verrou.withLock {
            script = reponses
            self.parDefaut = parDefaut
        }
    }

    func fermerPorte() { verrou.withLock { porteFermee = true } }

    func ouvrirPorte() {
        let tous: [CheckedContinuation<Void, Never>] = verrou.withLock {
            porteFermee = false
            let all = attendants
            attendants = []
            return all
        }
        for attendant in tous { attendant.resume() }
    }

    var envois: [Envoi] { verrou.withLock { pris } }
    var renouvellements: Int { verrou.withLock { renouvellementsPris } }

    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs {
        verrou.withLock { pris.append(Envoi(jeton: jeton, corps: corps, enTetes: enTetes, environnement: environnement)) }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            verrou.lock()
            if porteFermee {
                attendants.append(continuation)
                verrou.unlock()
            } else {
                verrou.unlock()
                continuation.resume()
            }
        }
        return verrou.withLock { script.isEmpty ? parDefaut : script.removeFirst() }
    }

    func renouvelerConnexion() { verrou.withLock { renouvellementsPris += 1 } }
}
