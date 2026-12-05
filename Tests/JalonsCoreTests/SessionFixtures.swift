import Foundation
@testable import JalonsCore

/// Des fiches de session inventées, sur le modèle des fiches de l'app Claude relevé le 02/12/2026 : mêmes champs et mêmes
/// types, aucune valeur réelle.
enum SessionFixtures {
    static var base: [String: Any] {
        ["sessionId": "local_essai", "cwd": "/essai/depot", "originCwd": "/essai/depot", "isArchived": false,
         "title": "Session d'essai", "lastActivityAt": 1_764_000_000_000, "createdAt": 1_763_000_000_000,
         "model": "modele-essai", "effort": "high", "alwaysAllowedReasons": [String]()]
    }

    /// Le résumé du dernier tour (`postTurnSummary`).
    static func summary(_ category: String, question: String = "", turn: String = "tour-1") -> [String: Any] {
        ["status_category": category, "needs_action": question, "status_detail": "Détail inventé", "summarizes_uuid": turn]
    }

    /// Une fiche : la base, des champs remplacés ou ajoutés, des champs retirés.
    static func data(_ overrides: [String: Any] = [:], removing: [String] = []) -> Data {
        var fiche = base
        for (key, value) in overrides { fiche[key] = value }
        for key in removing { fiche.removeValue(forKey: key) }
        // Des valeurs inventées, toujours sérialisables.
        return try! JSONSerialization.data(withJSONObject: fiche, options: [.sortedKeys])
    }

    /// Un fichier du dossier `waiting-input` de l'app Claude : les messages qui attendent d'être remis à une session
    /// (`<compte>/<espace>/waiting-input/local_….json`). Forme relevée le 04/12/2026 dans le code de l'app (une entrée
    /// par message : `uuid`, `initiator`, `msg` d'un utilisateur) et le 05/12/2026 sur le disque (clés du premier
    /// niveau : `v`, `sessionId`, `savedAt`, `cleanShutdown`, `entries`) ; valeurs inventées.
    static var waitingInputRecord: Data {
        let message: [String: Any] = ["type": "user", "uuid": "message-essai-1", "parent_tool_use_id": NSNull(),
                                      "message": ["role": "user", "content": "Message inventé"]]
        let record: [String: Any] = ["v": 1, "sessionId": "local_essai", "savedAt": 1_764_000_000_000,
                                     "cleanShutdown": false,
                                     "entries": [["uuid": "message-essai-1", "initiator": "person", "msg": message]]]
        return try! JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    }

    /// Une fiche qui attend Djoko, dans `cwd`.
    static func waiting(in cwd: String, question: String = "Valider la palette ?", shellFolders: [String]? = nil,
                        archived: Bool = false, category: String = "blocked") -> Data {
        var overrides: [String: Any] = ["cwd": cwd, "isArchived": archived,
                                        "postTurnSummary": summary(category, question: category == "blocked" ? question : "")]
        if let shellFolders { overrides["shellFolders"] = shellFolders }
        return data(overrides)
    }
}

/// Un dossier de fiches inventé, rangé comme celui de l'app Claude (`<racine>/<compte>/<espace>/local_*.json`), dans un
/// dossier temporaire effacé par `remove()`.
struct SessionsFolder {
    let root: URL
    var leaf: URL { root.appendingPathComponent("compte-essai/espace-essai", isDirectory: true) }

    init() throws {
        root = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-sessions-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: leaf, withIntermediateDirectories: true)
    }

    @discardableResult
    func write(_ data: Data, name: String) throws -> URL {
        let url = leaf.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    func remove() {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: leaf.path)
        try? FileManager.default.removeItem(at: root)
    }
}
