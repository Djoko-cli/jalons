import Foundation

/// Le brief d'une session : son premier message, lu dans les transcriptions locales de Claude Code
/// (`~/.claude/projects/<dossier encodé>/<conversation>.jsonl`, relevé le 07/12/2026). Seuls les noms de fichiers `.md`
/// qu'il cite sont gardés, jamais son texte (choix de Djoko, 07/12/2026) : ils disent pour quelle spec la session travaille
/// (`WaitBoard`). Le format est interne à Claude Code ; une transcription introuvable ou d'une forme inconnue ne donne
/// pas de brief, et la session se rattache par ses dossiers, comme avant.
public struct SessionBriefs: Sendable {
    /// La profondeur de la chaîne des sessions mères qu'on remonte.
    public static let ancestry = 10

    public let directory: URL
    /// Les octets lus au plus dans une transcription : le premier message finit avant 1,9 Mo dans les 184 transcriptions
    /// relevées le 07/12/2026 (médiane 69 ko).
    public let limit: Int
    /// Les briefs lus, par session : un brief ne change plus.
    private var found: [String: Set<String>] = [:]
    /// Les conversations déjà cherchées sans succès, par session, et quand : on ne recherche qu'au changement de la liste,
    /// ou `retryDelay` plus tard (une transcription peut naître après la fiche, un volume être monté plus tard).
    private var missed: [String: (conversations: [String], at: Date)] = [:]
    public static let retryDelay: TimeInterval = 300

    public init(directory: URL, limit: Int = 4_000_000) {
        self.directory = directory
        self.limit = limit
    }

    /// Le nom du dossier d'un projet : chaque caractère qui n'est ni une lettre ni un chiffre ASCII devient « - ».
    public static func encodedFolder(_ path: String) -> String {
        String(path.unicodeScalars.map { scalar -> Character in
            scalar.isASCII && CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : "-"
        })
    }

    /// Le texte du premier enregistrement `user` de la transcription : une chaîne, ou les blocs de texte d'une liste, sans
    /// les rappels système que l'app peut y glisser (`<system-reminder>…</system-reminder>`, le contenu d'un CLAUDE.md
    /// ou d'une mémoire) : ils ne sont pas le brief, et leurs noms de fichiers ne nomment pas la spec de la session.
    public static func firstMessage(in data: Data) -> String? {
        for line in data.split(separator: UInt8(ascii: "\n")) {
            guard let record = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                  record["type"] as? String == "user", record["isMeta"] as? Bool != true else { continue }
            let content = (record["message"] as? [String: Any])?["content"]
            let texts: [String]
            if let text = content as? String {
                texts = [withoutReminders(text)].filter { !$0.isEmpty }
            } else {
                texts = (content as? [[String: Any]] ?? []).compactMap { block -> String? in
                    guard block["type"] as? String == "text", let text = block["text"] as? String else { return nil }
                    let kept = withoutReminders(text)
                    return kept.isEmpty ? nil : kept
                }
            }
            // Un enregistrement fait seulement de rappels système (ou sans texte) n'est pas le brief : le suivant l'est
            // (relecture finale du 08/12/2026).
            if !texts.isEmpty { return texts.joined(separator: "\n") }
        }
        return nil
    }

    static func withoutReminders(_ text: String) -> String {
        text.replacing(#/(?s)<system-reminder>.*?<\/system-reminder>/#, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Les noms de fichiers `.md` cités dans un texte, sans leur dossier.
    public static func citedNames(in text: String) -> Set<String> {
        Set(text.matches(of: #/[\p{L}\p{N}._\-]+\.md(?![\p{L}\p{N}_\-])/#).map { String($0.output) })
    }

    /// Les noms que cite le brief d'une session ; nil si sa transcription est introuvable ou sans premier message.
    public mutating func citations(of record: SessionRecord, fileManager: FileManager = .default,
                                   now: Date = Date()) -> Set<String>? {
        if let known = found[record.id] { return known }
        guard !record.conversations.isEmpty else { return nil }
        if let miss = missed[record.id], miss.conversations == record.conversations,
           now.timeIntervalSince(miss.at) < Self.retryDelay {
            return nil
        }
        for conversation in record.conversations {
            guard let url = Self.transcript(conversation, of: record, in: directory, fileManager: fileManager),
                  let data = read(url), let text = Self.firstMessage(in: data) else { continue }
            let names = Self.citedNames(in: text)
            found[record.id] = names
            return names
        }
        missed[record.id] = (record.conversations, now)
        return nil
    }

    /// La transcription d'une conversation : dans le dossier de son départ, sinon dans n'importe quel dossier de projet
    /// (une session déplacée garde les siennes sous l'ancien). Partagée avec `SessionAgents`.
    static func transcript(_ conversation: String, of record: SessionRecord, in directory: URL,
                           fileManager: FileManager) -> URL? {
        // Un identifiant vient d'un fichier de l'app : rien qui puisse sortir du dossier des transcriptions.
        guard conversation.wholeMatch(of: #/[A-Za-z0-9_\-]+/#) != nil else { return nil }
        let name = conversation + ".jsonl"
        var folders: [String] = []
        for path in [record.origin, record.folders.first].compactMap({ $0 }) where !folders.contains(Self.encodedFolder(path)) {
            folders.append(Self.encodedFolder(path))
        }
        for folder in folders {
            let url = directory.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(name)
            if fileManager.fileExists(atPath: url.path) { return url }
        }
        let all = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                        options: [.skipsHiddenFiles])) ?? []
        for folder in all.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let url = folder.appendingPathComponent(name)
            if fileManager.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    private func read(_ url: URL) -> Data? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        return try? handle.read(upToCount: limit)
    }
}
