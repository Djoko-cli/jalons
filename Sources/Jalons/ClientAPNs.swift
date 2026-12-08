import Foundation
import JalonsCore
import JalonsSnapshot

/// L'envoi d'une push à APNs : ce que `SuiviEnDirect` appelle, et qu'un faux remplace dans les tests.
protocol EnvoyeurAPNs: Sendable {
    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs
    /// Une clé neuve ne réemploie jamais une connexion ouverte avec l'ancienne.
    func renouvelerConnexion()
}

/// Le client d'APNs : une session éphémère, un délai de 15 s. Une erreur de transport se réduit à son code `URLError` :
/// l'adresse de la requête porte le jeton, donc ni `localizedDescription`, ni `failingURL`, ni `userInfo` ne sortent.
final class ClientAPNs: EnvoyeurAPNs, @unchecked Sendable {
    private let configuration: URLSessionConfiguration
    private let hotes: [EnvironnementAPNs: URL]?
    private let delai: TimeInterval
    private let verrou = NSLock()
    private var session: URLSession

    init(configuration: URLSessionConfiguration = .ephemeral, hotes: [EnvironnementAPNs: URL]? = nil,
         delai: TimeInterval = 15) {
        self.configuration = configuration
        self.hotes = hotes
        self.delai = delai
        self.session = URLSession(configuration: configuration)
    }

    /// La session en cours : la même jusqu'au prochain `renouvelerConnexion()`.
    var sessionActuelle: URLSession {
        verrou.lock(); defer { verrou.unlock() }
        return session
    }

    /// Un renouvellement ne passe jamais entre la lecture de la session et la création de la tâche : une tâche créée
    /// sur une session invalidée lève `NSGenericException`. Le verrou couvre les deux ; l'ancienne session finit ses
    /// envois en cours (`finishTasksAndInvalidate`), hors du verrou.
    func renouvelerConnexion() {
        let neuve = URLSession(configuration: configuration)
        verrou.lock()
        let ancienne = session
        session = neuve
        verrou.unlock()
        ancienne.finishTasksAndInvalidate()
    }

    private func executer(_ requete: URLRequest) async throws -> (Data, URLResponse) {
        try await withCheckedThrowingContinuation { continuation in
            verrou.lock()
            let tache = session.dataTask(with: requete) { donnees, reponse, erreur in
                if let erreur {
                    continuation.resume(throwing: erreur)
                } else if let donnees, let reponse {
                    continuation.resume(returning: (donnees, reponse))
                } else {
                    continuation.resume(throwing: URLError(.unknown))
                }
            }
            tache.resume()
            verrou.unlock()
        }
    }

    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs {
        guard Self.estHexadecimal(jeton) else { return .definitive("jeton") }
        let hote: URL
        if let hotes {
            guard let trouve = hotes[environnement] else { return .definitive("HoteAbsent") }
            hote = trouve
        } else {
            hote = ChargeActivite.hote(environnement)
        }
        var requete = URLRequest(url: hote.appending(path: "3/device/\(jeton)"), timeoutInterval: delai)
        requete.httpMethod = "POST"
        requete.httpBody = corps
        for (nom, valeur) in enTetes { requete.setValue(valeur, forHTTPHeaderField: nom) }
        do {
            let (donnees, reponse) = try await executer(requete)
            guard let http = reponse as? HTTPURLResponse else { return .transport(-1) }
            return ReponseAPNs.classer(statut: http.statusCode, raison: Self.raison(donnees))
        } catch {
            return .transport((error as? URLError)?.code.rawValue ?? -1)
        }
    }

    /// `^[0-9a-f]+$`, sans la tolérance du `$` pour un saut de ligne final.
    private static func estHexadecimal(_ jeton: String) -> Bool {
        !jeton.isEmpty && jeton.utf8.allSatisfy { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x66) }
    }

    private static func raison(_ donnees: Data) -> String? {
        let objet = try? JSONSerialization.jsonObject(with: donnees) as? [String: Any]
        return objet?["reason"] as? String
    }
}
