import Foundation
import JalonsSnapshot

/// La requête APNs d'une Activité : hôte, corps JSON et en-têtes.
public enum ChargeActivite {
    /// Le sujet d'une push d'Activité : l'identifiant de l'app de l'iPhone, suivi de `.push-type.liveactivity`.
    public static let sujet = "io.github.djoko-cli.jalons.iphone.push-type.liveactivity"
    /// Apple refuse un corps de plus de 4 096 octets.
    public static let limite = 4_096

    public enum Erreur: Error, Equatable { case tropGrosse(octets: Int) }

    /// Le bac à sable pour un jeton de développement, la production sinon.
    public static func hote(_ environnement: EnvironnementAPNs) -> URL {
        switch environnement {
        case .development: URL(string: "https://api.sandbox.push.apple.com")!
        case .production: URL(string: "https://api.push.apple.com")!
        }
    }

    private struct Corps: Encodable {
        struct Aps: Encodable {
            let contentState: EtatSuivi
            let dismissalDate: Int?
            let event: String
            let staleDate: Int
            let timestamp: Int

            enum CodingKeys: String, CodingKey {
                case contentState = "content-state", dismissalDate = "dismissal-date", event
                case staleDate = "stale-date", timestamp
            }
        }
        let aps: Aps
    }

    /// Le corps JSON : clés triées, dates en secondes entières, `dismissal-date` pour une fin seulement. Le `content-state`
    /// part avec les réglages par défaut du codeur (hors le tri des clés) : le décodeur par défaut du système le relit.
    public static func corps(_ envoi: EnvoiSuivi, horodatage: Date) throws -> Data {
        let aps = Corps.Aps(contentState: envoi.etat,
                            dismissalDate: envoi.evenement == .end ? envoi.retraitLe.map(secondes) : nil,
                            event: envoi.evenement.rawValue, staleDate: secondes(envoi.perimeLe),
                            timestamp: secondes(horodatage))
        let encodeur = JSONEncoder()
        encodeur.outputFormatting = [.sortedKeys]
        let donnees = try encodeur.encode(Corps(aps: aps))
        guard donnees.count <= limite else { throw Erreur.tropGrosse(octets: donnees.count) }
        return donnees
    }

    public static func enTetes(_ envoi: EnvoiSuivi, autorisation: String) -> [String: String] {
        [
            "authorization": "bearer \(autorisation)",
            "apns-push-type": "liveactivity",
            "apns-topic": sujet,
            "apns-priority": String(envoi.priorite),
            "apns-expiration": String(secondes(envoi.expireLe)),
            "content-type": "application/json",
        ]
    }

    private static func secondes(_ date: Date) -> Int { Int(date.timeIntervalSince1970.rounded(.down)) }
}
