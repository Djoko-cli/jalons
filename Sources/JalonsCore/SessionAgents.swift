import Foundation

/// Les agents qu'une session a lancés en tâche de fond et qui ne sont pas revenus, lus dans la fin de la transcription de
/// sa conversation en cours (`~/.claude/projects/<dossier encodé>/<conversation>.jsonl`). Tant qu'il y en a un, la
/// relecture de la session attend leur retour : elle n'est pas pour Djoko (choix de Djoko, 08/12/2026).
///
/// Formes relevées le 08/12/2026 (clés, types et balises) : un lancement est un résultat d'outil `user` dont
/// `toolUseResult` dit `isAsync`, `async_launched` et `agentId` ; un retour, une notification `<task-notification>` qui
/// porte `<task-id>`, rangée par la file (`queue-operation`, champ `content`), jointe au tour suivant (`attachment`, champ
/// `prompt`) ou remise (`user`, texte seul) ; un arrêt, le résultat de TaskStop (`toolUseResult.task_id`). Un texte cité
/// ailleurs (sortie d'une commande, fichier lu) ne compte pas. Le format est interne à Claude Code : une transcription
/// introuvable ou d'une autre forme ne fait taire aucune relecture.
public struct SessionAgents: Sendable {
    /// Le plus long agent relevé sur 30 jours (2 386 agents, jusqu'au 08/12/2026) a duré 3 h 09 : au-delà de 4 h, un agent
    /// sans nouvelle est tenu pour perdu (une app quittée l'arrête sans notification), et la relecture se montre.
    public static let patience: TimeInterval = 4 * 3600
    /// Les octets relus à la fin de la transcription : un agent revient moins de 5 Mo après son lancement (relevé sur 30
    /// jours) ; les transcriptions dépassent souvent 60 Mo.
    public static let window = 16_000_000

    public let directory: URL
    public let window: Int
    /// La dernière lecture de chaque transcription, relue seulement quand sa taille ou sa date change.
    private var readings: [String: Reading] = [:]

    private struct Reading: Sendable {
        var size: Int?
        var date: Date?
        /// Les agents dehors à la fin de la lecture, avec l'heure de leur dernier lancement.
        var out: [String: Date]
    }

    public init(directory: URL, window: Int = SessionAgents.window) {
        self.directory = directory
        self.window = window
    }

    /// Vrai si un agent lancé par la session dans sa conversation en cours n'est pas revenu, et l'a été il y a moins de
    /// `patience`.
    public mutating func hasAgentOut(_ record: SessionRecord, now: Date, fileManager: FileManager = .default) -> Bool {
        guard let conversation = record.conversations.last,
              let url = SessionBriefs.transcript(conversation, of: record, in: directory, fileManager: fileManager)
        else { return false }
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let reading: Reading
        if let known = readings[url.path], known.size == values?.fileSize, known.date == values?.contentModificationDate {
            reading = known
        } else {
            guard let data = Self.tail(of: url, bytes: window) else { return false }
            reading = Reading(size: values?.fileSize, date: values?.contentModificationDate, out: Self.read(data))
            readings[url.path] = reading
        }
        return reading.out.values.contains { now.timeIntervalSince($0) < Self.patience }
    }

    /// Les `bytes` derniers octets d'un fichier, à partir du début d'une ligne.
    static func tail(of url: URL, bytes: Int) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return nil }
        let start = size > UInt64(bytes) ? size - UInt64(bytes) : 0
        // Un octet de plus, celui d'avant la fenêtre : un saut de ligne dit qu'elle commence au début d'une ligne.
        let from = start > 0 ? start - 1 : 0
        guard (try? handle.seek(toOffset: from)) != nil, let data = try? handle.readToEnd() else { return nil }
        guard start > 0 else { return data }
        guard let newline = data.firstIndex(of: UInt8(ascii: "\n")) else { return Data() }
        return Data(data[data.index(after: newline)...])
    }

    /// Les agents dehors à la fin des lignes, avec l'heure de leur dernier lancement : lus dans l'ordre, un retour ou un
    /// arrêt fait rentrer un agent, un nouveau lancement (un agent relancé) le fait ressortir.
    static func read(_ data: Data) -> [String: Date] {
        var out: [String: Date] = [:]
        let markers = ["async_launched", "<task-notification>", "task_id"].map { Data($0.utf8) }
        for line in data.split(separator: UInt8(ascii: "\n")) {
            // La plupart des lignes ne parlent pas de tâches : on ne décode que celles qui en nomment une.
            guard markers.contains(where: { line.range(of: $0) != nil }),
                  let record = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else { continue }
            switch record["type"] as? String {
            case "user":
                if let result = record["toolUseResult"] as? [String: Any] {
                    if result["isAsync"] as? Bool == true, result["status"] as? String == "async_launched",
                       let agent = result["agentId"] as? String,
                       let launch = (record["timestamp"] as? String).flatMap(Self.date) {
                        out[agent] = launch
                    }
                    if let task = result["task_id"] as? String, result["task_type"] is String {
                        out.removeValue(forKey: task)
                    }
                }
                if let text = (record["message"] as? [String: Any])?["content"] as? String {
                    Self.notifiedTasks(in: text).forEach { out.removeValue(forKey: $0) }
                }
            case "queue-operation":
                if let text = record["content"] as? String {
                    Self.notifiedTasks(in: text).forEach { out.removeValue(forKey: $0) }
                }
            case "attachment":
                if let text = (record["attachment"] as? [String: Any])?["prompt"] as? String {
                    Self.notifiedTasks(in: text).forEach { out.removeValue(forKey: $0) }
                }
            default:
                break
            }
        }
        return out
    }

    /// Les tâches dont un texte est la notification de fin. L'identifiant ne sert qu'à apparier un lancement et son retour,
    /// jamais à former un chemin : il est pris tel quel, comme celui du lancement.
    static func notifiedTasks(in text: String) -> Set<String> {
        guard text.contains("<task-notification>") else { return [] }
        return Set(text.matches(of: #/<task-id>([^<]+)</task-id>/#).map { String($0.output.1) })
    }

    /// Une heure ISO 8601 des transcriptions, avec ou sans fraction de seconde.
    static func date(_ text: String) -> Date? {
        (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text))
            ?? (try? Date.ISO8601FormatStyle().parse(text))
    }
}
