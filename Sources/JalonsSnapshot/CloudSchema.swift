import Foundation

/// Les noms du schéma CloudKit de Production (conteneur, zone, types d'enregistrement et champs).
/// Un champ s'ajoute en Production, jamais ne s'en retire.
public enum CloudSchema {
    public static let container = "iCloud.io.github.djoko-cli.jalons"
    public static let zone = "Jalons"

    public enum Feuille {
        public static let type = "Feuille"
        public static let format = "format"
        public static let instantane = "instantane"
        public static let mac = "mac"
        public static let publieLe = "publieLe"
    }

    public enum Attente {
        public static let type = "Attente"
        public static let feuille = "feuille"
        public static let titreFeuille = "titreFeuille"
        public static let question = "question"
        public static let depuis = "depuis"
        public static let mac = "mac"
    }
}
