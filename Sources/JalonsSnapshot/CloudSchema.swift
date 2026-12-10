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

    /// L'alerte que le Mac publie et que l'iPhone montre : un enregistrement neuf par alerte (`alerte-<millisecondes>`).
    /// Né en Development, déployé en Production par Djoko.
    public enum Alerte {
        public static let type = "Alerte"
        public static let niveau = "niveau"
        public static let nombre = "nombre"
        public static let feuille = "feuille"
        public static let titreFeuille = "titreFeuille"
        public static let question = "question"
        public static let depuis = "depuis"
        public static let mac = "mac"
    }

    /// La demande d'Activité que l'app iOS dépose et que le Mac lit. Né en Development, déployé en Production par Djoko.
    public enum Suivi {
        public static let type = "Suivi"
        /// Le nom de l'enregistrement : un seul par iPhone.
        public static let nom = "suivi"
        public static let jeton = "jeton"
        public static let feuille = "feuille"
        public static let mac = "mac"
        public static let plan = "plan"
        public static let debut = "debut"
        public static let environnement = "environnement"
        public static let activite = "activite"
    }
}
