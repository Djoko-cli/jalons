import Foundation
import JalonsSnapshot

/// La requête APNs d'une Activité : hôte, corps JSON et en-têtes.
public enum ChargeActivite {
    public static let sujet = "io.github.djoko-cli.jalons.iphone.push-type.liveactivity"
    public static let limite = 4_096

    public enum Erreur: Error, Equatable { case tropGrosse(octets: Int) }

    public static func hote(_ environnement: EnvironnementAPNs) -> URL {
        URL(string: "about:blank")!
    }

    public static func corps(_ envoi: EnvoiSuivi, horodatage: Date) throws -> Data {
        Data()
    }

    public static func enTetes(_ envoi: EnvoiSuivi, autorisation: String) -> [String: String] {
        [:]
    }
}
