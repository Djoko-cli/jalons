import Foundation

/// Les noms des enregistrements CloudKit. Jamais `hashValue` ni `Hasher` : ils sont tirés au hasard à chaque lancement.
public enum RecordNaming {
    public static func stableHash(_ text: String) -> String { "" }
    public static func feuille(mac: String, key: String) -> String { "" }
    public static func attente(sessionID: String, turn: String?, since: Date) -> String { "" }
}
