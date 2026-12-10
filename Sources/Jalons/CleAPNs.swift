import CryptoKit
import Darwin
import Foundation
import Security

/// La clé d'authentification d'APNs, lue dans `AuthKey_<10 caractères>.p8`. Elle ne se montre ni par `description` ni par
/// `dump` : ni son identifiant, ni son contenu n'entrent dans un texte.
struct CleAPNs: Sendable, CustomStringConvertible, CustomReflectable {
    let idCle: String
    let privee: P256.Signing.PrivateKey
    /// La date de modification du fichier lu : elle dit qu'une clé a changé.
    let empreinteFichier: Date?

    init(idCle: String, privee: P256.Signing.PrivateKey, empreinteFichier: Date? = nil) {
        self.idCle = idCle
        self.privee = privee
        self.empreinteFichier = empreinteFichier
    }

    static let dossierStandard: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Jalons/APNs", isDirectory: true)

    var description: String { "CleAPNs" }
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }

    /// Charge l'unique clé du dossier. La clé est relue à chaque appel. Rien de son contenu n'entre dans un résultat.
    static func charger(dossier: URL, lireAcl: (String) -> acl_t? = { acl_get_link_np($0, ACL_TYPE_EXTENDED) })
        -> Result<CleAPNs, ProblemeCle> {
        let noms = ((try? FileManager.default.contentsOfDirectory(atPath: dossier.path)) ?? [])
            .filter { identifiant(dansNom: $0) != nil }
            .sorted()
        guard let nom = noms.first else { return .failure(.absente) }
        guard noms.count == 1 else { return .failure(.plusieurs(noms.count)) }

        let fichier = dossier.appendingPathComponent(nom)
        var infosDossier = stat()
        var infosFichier = stat()
        guard stat(dossier.path, &infosDossier) == 0, lstat(fichier.path, &infosFichier) == 0 else {
            return .failure(.illisible)
        }
        let utilisateur = getuid()
        guard infosDossier.st_uid == utilisateur, infosDossier.st_mode & 0o077 == 0,
              infosFichier.st_uid == utilisateur, infosFichier.st_mode & S_IFMT == S_IFREG,
              [0o600, 0o400].contains(Int(infosFichier.st_mode & 0o777)) else { return .failure(.droits) }

        // Une ACL étendue qui accorde un droit ouvre la clé à d'autres, sans que le mode la montre.
        guard !accordeParAcl(fichier.path, lireAcl: lireAcl) else { return .failure(.droits) }

        guard let donnees = try? Data(contentsOf: fichier), let texte = String(data: donnees, encoding: .utf8),
              let privee = try? P256.Signing.PrivateKey(pemRepresentation: texte),
              let id = identifiant(dansNom: nom) else { return .failure(.illisible) }
        let modifie = Date(timeIntervalSince1970: TimeInterval(infosFichier.st_mtimespec.tv_sec)
            + TimeInterval(infosFichier.st_mtimespec.tv_nsec) / 1_000_000_000)
        return .success(CleAPNs(idCle: id, privee: privee, empreinteFichier: modifie))
    }

    /// Vrai si le fichier porte une entrée d'ACL étendue qui accorde (`allow`) ou si son ACL ne se lit pas ; une entrée `deny` seule n'ouvre rien.
    private static func accordeParAcl(_ chemin: String, lireAcl: (String) -> acl_t?) -> Bool {
        errno = 0
        // nil veut dire « aucune ACL » seulement avec `ENOENT` (constaté sur un fichier neuf) ou `ENOTSUP` ; toute autre
        // erreur (`ENOMEM`…) laisse la clé fermée.
        guard let acl = lireAcl(chemin) else { return errno != ENOENT && errno != ENOTSUP }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        var entree: acl_entry_t?
        var rang = Int32(ACL_FIRST_ENTRY.rawValue)
        while acl_get_entry(acl, rang, &entree) == 0 {
            rang = Int32(ACL_NEXT_ENTRY.rawValue)
            var type = ACL_EXTENDED_DENY
            guard let entree, acl_get_tag_type(entree, &type) == 0 else { return true }
            if type == ACL_EXTENDED_ALLOW { return true }
        }
        return false
    }

    /// L'identifiant d'un nom `AuthKey_[A-Z0-9]{10}.p8`, nil pour tout autre nom.
    private static func identifiant(dansNom nom: String) -> String? {
        guard nom.hasPrefix("AuthKey_"), nom.hasSuffix(".p8") else { return nil }
        let id = nom.dropFirst("AuthKey_".count).dropLast(".p8".count)
        guard EquipeSignature.estIdentifiantApple(String(id)) else { return nil }
        return String(id)
    }
}

enum ProblemeCle: Error, Equatable, Sendable { case absente, plusieurs(Int), droits, illisible }

/// L'équipe de développement, lue dans la signature du processus : elle n'est écrite nulle part.
enum EquipeSignature {
    /// Dix caractères `[A-Z0-9]`.
    static func estIdentifiantApple(_ texte: String) -> Bool {
        texte.utf8.count == 10 && texte.utf8.allSatisfy { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) }
    }

    static func equipe(infos: [String: Any]) -> String? {
        guard let equipe = infos[kSecCodeInfoTeamIdentifier as String] as? String,
              estIdentifiantApple(equipe) else { return nil }
        return equipe
    }

    /// L'équipe de la signature de ce processus, nil s'il n'est pas signé ou si la lecture échoue.
    static func lire() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
        var statique: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &statique) == errSecSuccess, let statique else { return nil }
        var infos: CFDictionary?
        guard SecCodeCopySigningInformation(statique, SecCSFlags(rawValue: kSecCSSigningInformation), &infos)
                == errSecSuccess, let dictionnaire = infos as? [String: Any] else { return nil }
        return equipe(infos: dictionnaire)
    }
}
