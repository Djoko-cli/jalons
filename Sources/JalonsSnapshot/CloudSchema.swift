import Foundation

/// Les noms du schéma CloudKit de Production (conteneur, zone, types d'enregistrement et champs).
/// Un champ s'ajoute en Production, jamais ne s'en retire.
public enum CloudSchema {
    public static let container = ""
    public static let zone = ""

    public enum Feuille {
        public static let type = ""
        public static let format = ""
        public static let instantane = ""
        public static let mac = ""
        public static let publieLe = ""
    }

    public enum Attente {
        public static let type = ""
        public static let feuille = ""
        public static let titreFeuille = ""
        public static let question = ""
        public static let depuis = ""
        public static let mac = ""
    }
}
