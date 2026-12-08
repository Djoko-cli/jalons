import Foundation
import JalonsLecture

/// Journal de l'app : `Library/jalons.log` du conteneur du groupe d'apps (ou de l'app quand le groupe manque), lu depuis
/// le Mac. L'écriture est celle de `JournalFichier` (JalonsLecture), que les extensions emploient avec leur propre nom
/// de fichier. En mode `-fixture`, toujours dans `Library/` de l'app : `captures.sh` le lit là.
///
/// Les événements : `lancement`, `cache`, `lecture`, `echec`, `abonnement`, `push-enregistre`, `push-echec`, `reveil`,
/// `premier-plan`, `rendu`, `notifications`, `abonnement-attentes`, `retrait`, `widgets`, `lien` et `activite`. Les détails sont des comptes, des durées, des noms d'enregistrements et des codes en
/// `clé=valeur` : jamais un titre, une question, un chemin, un nom d'appareil ni le texte d'une erreur.
enum Journal {
    static let groupe = "group.io.github.djoko-cli.jalons"

    static let partage: JournalFichier = {
        let enFixture = ProcessInfo.processInfo.arguments.contains("-fixture")
        let dossier = enFixture
            ? FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
            : JournalFichier.dossierDuGroupe(groupe)
        return JournalFichier(dossier: dossier, nom: "jalons.log")
    }()
}
