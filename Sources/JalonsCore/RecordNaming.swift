import Foundation

/// Les noms des enregistrements CloudKit. Jamais `hashValue` ni `Hasher` : ils sont tirés au hasard à chaque lancement.
public enum RecordNaming {
    /// FNV-1a sur 64 bits des octets UTF-8, en 16 chiffres hexadécimaux minuscules.
    public static func stableHash(_ text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        let digits = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - digits.count) + digits
    }

    /// Une feuille s'appelle d'après son Mac et sa clé : deux Mac qui suivent la même spec n'écrasent pas leurs feuilles.
    public static func feuille(mac: String, key: String) -> String {
        "feuille-" + stableHash(mac + "\n" + key)
    }

    /// Une attente s'appelle d'après sa session et son tour, jamais d'après le Mac (une session n'existe que sur un Mac).
    /// Sans tour dans la fiche, la fin du tour (en millisecondes, arrondie au plus proche) en tient lieu. Un nom qui
    /// sortirait de `[A-Za-z0-9_-]` ou de 200 caractères est remplacé par un hachage.
    public static func attente(sessionID: String, turn: String?, since: Date) -> String {
        let end = turn ?? "t" + String(Int((since.timeIntervalSince1970 * 1000).rounded()))
        let name = "attente-\(sessionID)-\(end)"
        let safe = name.unicodeScalars.allSatisfy { scalar in
            ("A"..."Z").contains(scalar) || ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar)
                || scalar == "_" || scalar == "-"
        }
        if safe && name.unicodeScalars.count <= 200 { return name }
        return "attente-h" + stableHash(sessionID + "\n" + end)
    }

    /// Une alerte s'appelle d'après l'instant de sa création, en millisecondes : chaque alerte neuve est un enregistrement
    /// neuf, que l'iPhone range par sa date.
    public static func alerte(creeeLe: Date) -> String {
        "alerte-" + String(Int((creeeLe.timeIntervalSince1970 * 1000).rounded()))
    }

    /// L'instant de création que porte le nom d'une alerte (`alerte-<ms>`) ; nil si le nom ne se lit pas.
    public static func instantCreation(alerte nom: String) -> Date? {
        guard nom.hasPrefix("alerte-"), let ms = Int(nom.dropFirst("alerte-".count)), ms >= 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
    }
}
