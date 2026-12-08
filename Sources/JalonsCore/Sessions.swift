import Foundation

/// Ce qu'une session de l'app Claude attend de Djoko, d'après le résumé de son dernier tour.
public enum SessionWaitKind: Sendable, Equatable {
    /// `blocked` : une question (`needs_action`), vide si la fiche n'en donne pas.
    case question(String)
    /// `review_ready` : un travail prêt pour sa relecture.
    case review
}

/// Une fiche de session lue, réduite à ce que Jalons en tire.
public struct SessionRecord: Sendable, Equatable {
    /// Le nom de la fiche sans son extension (`local_…`).
    public var id: String
    public var title: String
    /// Le `cwd` de la session (où elle a commencé), puis les dossiers où elle a déplacé son shell (`shellFolders`, le
    /// dernier ajouté en tête) : le `cwd` d'une fiche ne suit pas un `cd` (constaté le 02/12/2026).
    public var folders: [String]
    public var isArchived: Bool
    /// Le `status_category` du résumé du dernier tour, nil sans résumé.
    public var status: String?
    /// Ce que la session attend ; nil si rien (tour terminé, pas de résumé, fiche archivée).
    public var wait: SessionWaitKind?
    /// La fin du tour qui attend (`lastActivityAt`) ; la date la plus ancienne quand la fiche ne la donne pas.
    public var since: Date
    /// Le tour résumé (`summarizes_uuid`) : avec la session, l'identité d'une attente.
    public var turn: String?
    /// La session qui a lancé celle-ci (`spawnedFrom.sessionId`) ; nil pour une session ouverte par Djoko.
    public var mother: String?
    /// Ses conversations Claude Code, la plus ancienne d'abord (`priorCliSessionIds`, puis `cliSessionId`) : la première
    /// porte son brief.
    public var conversations: [String]
    /// Le dossier où elle a commencé (`originCwd`), qui nomme le dossier de ses transcriptions.
    public var origin: String?
    /// Les noms de fichiers `.md` que cite son premier message (`SessionBriefs`) ; nil s'il n'a pas été lu.
    public var citations: Set<String>?

    public init(id: String, title: String, folders: [String], isArchived: Bool, status: String?,
                wait: SessionWaitKind?, since: Date, turn: String?, mother: String? = nil, conversations: [String] = [],
                origin: String? = nil, citations: Set<String>? = nil) {
        self.id = id
        self.title = title
        self.folders = folders
        self.isArchived = isArchived
        self.status = status
        self.wait = wait
        self.since = since
        self.turn = turn
        self.mother = mother
        self.conversations = conversations
        self.origin = origin
        self.citations = citations
    }
}

/// Pourquoi une fiche n'a pas été lue.
public enum SessionReadError: Error, Sendable, Equatable {
    /// Fichier illisible ou JSON invalide : l'app Claude peut être en train de l'écrire.
    case unreadable(String)
    /// JSON lisible, mais d'une forme que Jalons ne connaît pas.
    case unknownFormat(String)
}

/// La lecture défensive d'une fiche (`local_*.json`), dont le format est interne à l'app Claude et non documenté. Une
/// forme inattendue est une erreur, jamais une session « sans attente » : sinon un changement de format passerait pour
/// « rien ne t'attend ». Une fiche archivée est lue sans juger son résumé, puisque Jalons l'ignore.
public enum SessionFile {
    /// Les statuts connus du résumé du dernier tour (relevés le 29/11 et le 02/12/2026).
    static let knownStatuses: Set<String> = ["completed", "blocked", "review_ready"]

    public static func parse(_ data: Data, id: String) -> Result<SessionRecord, SessionReadError> {
        let decoder = JSONDecoder()
        do {
            let head = try decoder.decode(Head.self, from: data)
            let lineage = (try? decoder.decode(Lineage.self, from: data)) ?? Lineage()
            if head.isArchived {
                let loose = (try? decoder.decode(Loose.self, from: data)) ?? Loose()
                return .success(SessionRecord(id: id, title: loose.title ?? "", folders: loose.cwd.map { [$0] } ?? [],
                                              isArchived: true, status: nil, wait: nil, since: .distantPast, turn: nil,
                                              mother: lineage.mother, conversations: lineage.conversations,
                                              origin: lineage.origin))
            }
            let fiche = try decoder.decode(Fiche.self, from: data)
            let status = fiche.postTurnSummary?.status_category
            let wait: SessionWaitKind?
            switch status {
            case nil, "completed": wait = nil
            case "blocked": wait = .question(fiche.postTurnSummary?.needs_action ?? "")
            case "review_ready": wait = .review
            case let other?: return .failure(.unknownFormat("statut « \(other) » inconnu (postTurnSummary.status_category)"))
            }
            if wait != nil, fiche.lastActivityAt == nil {
                return .failure(.unknownFormat("champ « lastActivityAt » absent pour une session qui attend"))
            }
            // Des millisecondes depuis 1970 : une valeur d'avant 2020 trahit une autre unité, pas une session ancienne.
            if let activity = fiche.lastActivityAt, activity < 1_577_836_800_000 {
                return .failure(.unknownFormat("champ « lastActivityAt » invraisemblable (millisecondes attendues)"))
            }
            return .success(SessionRecord(
                id: id, title: fiche.title ?? "", folders: [fiche.cwd] + (fiche.shellFolders ?? []), isArchived: false,
                status: status, wait: wait,
                since: fiche.lastActivityAt.map { Date(timeIntervalSince1970: $0 / 1000) } ?? .distantPast,
                turn: fiche.postTurnSummary?.summarizes_uuid, mother: lineage.mother,
                conversations: lineage.conversations, origin: lineage.origin))
        } catch let error as DecodingError {
            return .failure(describe(error))
        } catch {
            return .failure(.unreadable(error.localizedDescription))
        }
    }

    /// Un JSON invalide (`dataCorrupted` à la racine) est illisible ; toute autre erreur dit quel champ a surpris.
    static func describe(_ error: DecodingError) -> SessionReadError {
        func path(_ keys: [CodingKey]) -> String { keys.map(\.stringValue).joined(separator: ".") }
        switch error {
        case .dataCorrupted(let context) where context.codingPath.isEmpty:
            return .unreadable("JSON invalide")
        case .dataCorrupted(let context):
            return .unknownFormat("champ « \(path(context.codingPath)) » illisible")
        case .keyNotFound(let key, let context):
            return .unknownFormat("champ « \(path(context.codingPath + [key])) » absent")
        case .typeMismatch(_, let context) where context.codingPath.isEmpty,
             .valueNotFound(_, let context) where context.codingPath.isEmpty:
            return .unknownFormat("la fiche n'est pas un objet JSON")
        case .typeMismatch(_, let context), .valueNotFound(_, let context):
            return .unknownFormat("champ « \(path(context.codingPath)) » d'un type inattendu")
        @unknown default:
            return .unknownFormat("forme inattendue")
        }
    }

    private struct Head: Decodable {
        var isArchived: Bool
    }

    /// Ce qu'on garde d'une fiche archivée, sans exiger de type.
    private struct Loose: Decodable {
        var cwd: String?
        var title: String?

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            cwd = try? container.decodeIfPresent(String.self, forKey: .cwd)
            title = try? container.decodeIfPresent(String.self, forKey: .title)
        }

        private enum CodingKeys: String, CodingKey { case cwd, title }
    }

    /// Ce que la fiche dit de l'origine de sa session (relevé le 07/12/2026), lu sans exiger de type : ces champs ne
    /// décident que du rattachement, et une forme inattendue les laisse vides au lieu de rendre la fiche illisible.
    private struct Lineage: Decodable {
        var mother: String?
        var conversations: [String] = []
        var origin: String?

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let spawned = try? container.nestedContainer(keyedBy: SpawnedKeys.self, forKey: .spawnedFrom) {
                mother = (try? spawned.decodeIfPresent(String.self, forKey: .sessionId)) ?? nil
            }
            let prior = ((try? container.decodeIfPresent([String].self, forKey: .priorCliSessionIds)) ?? nil) ?? []
            let current = (try? container.decodeIfPresent(String.self, forKey: .cliSessionId)) ?? nil
            for conversation in prior + (current.map { [$0] } ?? []) where !conversations.contains(conversation) {
                conversations.append(conversation)
            }
            origin = (try? container.decodeIfPresent(String.self, forKey: .originCwd)) ?? nil
        }

        private enum CodingKeys: String, CodingKey { case spawnedFrom, priorCliSessionIds, cliSessionId, originCwd }
        private enum SpawnedKeys: String, CodingKey { case sessionId }
    }

    private struct Fiche: Decodable {
        var cwd: String
        var title: String?
        var shellFolders: [String]?
        var lastActivityAt: Double?
        var postTurnSummary: Summary?
    }

    private struct Summary: Decodable {
        var status_category: String
        var needs_action: String?
        var summarizes_uuid: String?
    }
}

/// Une fiche qui n'a pas été lue, et pourquoi.
public struct SessionFileProblem: Sendable, Equatable {
    public var file: String
    public var error: SessionReadError

    public init(file: String, error: SessionReadError) {
        self.file = file
        self.error = error
    }
}

/// Ce qui manque à une lecture du dossier des fiches.
public enum SessionsProblem: Sendable, Equatable {
    case directoryMissing
    /// Le dossier a du contenu, mais aucune fiche à la place connue : sa disposition a changé.
    case noRecognizedFiche
    /// Le dossier, ou l'un de ses sous-dossiers, n'a pas pu être listé ; la raison du système (« … (EPERM) »).
    case directoryUnreadable(String)
    case files([SessionFileProblem])
}

/// Les briefs cherchés pendant une lecture : ceux des sessions qui attendent et de leurs mères.
public struct BriefsCount: Sendable, Equatable {
    public var read: Int
    public var missing: Int

    public init(read: Int, missing: Int) {
        self.read = read
        self.missing = missing
    }
}

/// Une lecture du dossier : les fiches lues, et ce qui manque (nil quand rien ne manque).
public struct SessionsSnapshot: Sendable, Equatable {
    public var records: [SessionRecord]
    public var problem: SessionsProblem?
    /// Les briefs cherchés ; nil sans lecteur de briefs.
    public var briefs: BriefsCount?

    public init(records: [SessionRecord], problem: SessionsProblem?, briefs: BriefsCount? = nil) {
        self.records = records
        self.problem = problem
        self.briefs = briefs
    }
}

extension SessionsSnapshot {
    /// Le compte rendu de mise au point : des comptes et des raisons, jamais une question, un titre ou un dossier.
    public var report: String {
        let live = records.filter { !$0.isArchived }
        func count(_ status: String?) -> Int { live.filter { $0.status == status }.count }
        var lines = ["fiches lues : \(records.count), dont \(records.count - live.count) archivées",
                     "non archivées : t'attend \(count("blocked")) ; à relire \(count("review_ready")) ; "
                        + "terminées \(count("completed")) ; sans résumé \(count(nil))"]
        if let briefs {
            lines.append("briefs des sessions qui attendent et de leurs mères : lus \(briefs.read), "
                         + "introuvables \(briefs.missing)")
        }
        switch problem {
        case nil:
            lines.append("problème : aucun")
        case .directoryMissing:
            lines.append("problème : dossier introuvable")
        case .noRecognizedFiche:
            lines.append("problème : aucune fiche de session reconnue")
        case .directoryUnreadable(let reason):
            lines.append("problème : dossier refusé, \(reason)")
        case .files(let problems):
            let first = problems.first.map { problem -> String in
                switch problem.error {
                case .unreadable(let reason), .unknownFormat(let reason): " ; \(problem.file) : \(reason)"
                }
            } ?? ""
            lines.append("problème : \(problems.count) \(problems.count > 1 ? "fiches non lues" : "fiche non lue")\(first)")
        }
        return lines.joined(separator: "\n") + "\n"
    }
}

/// Lit le dossier des fiches de l'app Claude (`<dossier>/*/*/local_*.json`). Une fiche n'est relue que si sa date de
/// modification ou sa taille a changé : l'app réécrit souvent ses fiches (16 Mo pour 158 fiches, le 02/12/2026). Une
/// fiche illisible est relue à chaque lecture, garde son dernier contenu lu, et la lecture la signale. Rien n'est écarté
/// en silence : une fiche `local_*.json` hors de sa place connue, ou un dossier qui a du contenu sans aucune fiche
/// reconnue, est une disposition inconnue, signalée comme telle. Seul le dossier `waiting-input` d'un espace est connu
/// pour ne contenir, malgré les noms de ses fichiers, que des messages en attente (`waitingInputFolder`) : une fiche qui
/// s'y trouverait reste signalée.
public struct SessionsScanner: Sendable {
    /// Le dossier où l'app Claude garde, un fichier `local_….json` par session, les messages qui attendent d'être remis à
    /// une session (un message tapé pendant qu'elle travaille, une notification) ; elle efface ce fichier dès que ses
    /// messages sont remis. Le dossier voisine les fiches mais n'en contient pas (constaté le 04/12/2026, dans le code de
    /// l'app et sur le disque) ; un fichier qui s'y lirait comme une fiche reste signalé (choix de Djoko, 04/12/2026).
    static let waitingInputFolder = "waiting-input"

    public let directory: URL
    private let parse: @Sendable (Data, String) -> Result<SessionRecord, SessionReadError>
    private var cache: [String: Entry] = [:]
    /// Le lecteur des briefs ; nil : aucune transcription n'est lue.
    private var briefs: SessionBriefs?

    private struct Entry: Sendable {
        var date: Date?
        var size: Int?
        var result: Result<SessionRecord, SessionReadError>
        var lastGood: SessionRecord?
    }

    public init(directory: URL, briefs: SessionBriefs? = nil,
                parse: @escaping @Sendable (Data, String) -> Result<SessionRecord, SessionReadError> = SessionFile.parse) {
        self.directory = directory
        self.briefs = briefs
        self.parse = parse
    }

    public mutating func scan(fileManager: FileManager = .default) -> SessionsSnapshot {
        do {
            _ = try fileManager.attributesOfItem(atPath: directory.path)
        } catch {
            cache = [:]
            return SessionsSnapshot(records: [], problem: Self.isMissing(error) ? .directoryMissing
                                    : .directoryUnreadable(Self.reason(error)))
        }
        var directoryProblem: String?
        func list(_ url: URL, keys: [URLResourceKey]) -> [URL] {
            do {
                return try fileManager.contentsOfDirectory(at: url.resolvingSymlinksInPath(), includingPropertiesForKeys: keys,
                                                           options: [.skipsHiddenFiles])
            } catch {
                let relative = url.path == directory.path ? "" : String(url.path.dropFirst(directory.path.count + 1)) + " : "
                directoryProblem = directoryProblem ?? relative + Self.reason(error)
                return []
            }
        }
        // Un lien se juge par sa cible : un dossier lié est un dossier, et une fiche liée se date par la fiche.
        func isDirectory(_ url: URL) -> Bool {
            (try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        }
        func isFiche(_ url: URL) -> Bool {
            let name = url.lastPathComponent
            return name.hasPrefix("local_") && name.hasSuffix(".json")
        }

        // Les fiches à leur place (`<compte>/<espace>/local_*.json`, liens compris : la lecture dira s'ils mènent à une
        // fiche), et celles trouvées ailleurs, au-dessus ou un dossier plus bas : une disposition inconnue.
        var files: [(url: URL, date: Date?, size: Int?)] = []
        var misplaced: [SessionFileProblem] = []
        func outOfPlace(_ url: URL) {
            misplaced.append(SessionFileProblem(file: url.lastPathComponent,
                                                error: .unknownFormat("fiche hors de la disposition connue")))
        }
        // Dans `waiting-input`, seul un fichier qui se lit comme une fiche en est une : les messages en attente n'en ont pas
        // la forme, et un fichier qu'on ne lit plus vient d'être effacé, ses messages remis.
        let parse = self.parse
        func readsAsAFiche(_ url: URL) -> Bool {
            guard let data = try? Data(contentsOf: url) else { return false }
            if case .success = parse(data, url.deletingPathExtension().lastPathComponent) { return true }
            return false
        }
        let fileKeys: [URLResourceKey] = [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey]
        let accounts = list(directory, keys: [.isDirectoryKey])
        for account in accounts {
            guard isDirectory(account) else {
                if isFiche(account) { outOfPlace(account) }
                continue
            }
            for space in list(account, keys: [.isDirectoryKey]) {
                guard isDirectory(space) else {
                    if isFiche(space) { outOfPlace(space) }
                    continue
                }
                for url in list(space, keys: fileKeys) {
                    if isFiche(url) {
                        let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: Set(fileKeys))
                        files.append((url, values?.contentModificationDate, values?.fileSize))
                    } else if isDirectory(url) {
                        let waitingInput = url.lastPathComponent == Self.waitingInputFolder
                        list(url, keys: []).filter(isFiche)
                            .filter { !waitingInput || readsAsAFiche($0) }
                            .forEach(outOfPlace)
                    }
                }
            }
        }

        var records: [SessionRecord] = []
        var problems: [SessionFileProblem] = misplaced
        var seen = Set<String>()
        for file in files.sorted(by: { $0.url.path < $1.url.path }) {
            let key = file.url.path
            seen.insert(key)
            if let entry = cache[key], entry.date == file.date, entry.size == file.size {
                collect(entry, name: file.url.lastPathComponent, into: &records, &problems)
                continue
            }
            let id = file.url.deletingPathExtension().lastPathComponent
            var result: Result<SessionRecord, SessionReadError>
            if let data = try? Data(contentsOf: file.url) {
                result = parse(data, id)
            } else {
                result = .failure(.unreadable("fichier illisible"))
            }
            if case .success(var record) = result {
                record.folders = record.folders.map { canonicalPath(URL(fileURLWithPath: $0)) }
                result = .success(record)
            }
            let lastGood = (try? result.get()) ?? cache[key]?.lastGood
            // Une fiche illisible n'est pas retenue par sa date : elle sera relue à la prochaine lecture, même inchangée
            // (droits rendus, lecture interrompue).
            var unreadable = false
            if case .failure(.unreadable) = result { unreadable = true }
            let entry = Entry(date: unreadable ? nil : file.date, size: file.size, result: result, lastGood: lastGood)
            cache[key] = entry
            collect(entry, name: file.url.lastPathComponent, into: &records, &problems)
        }
        cache = cache.filter { seen.contains($0.key) }

        let problem: SessionsProblem?
        if let directoryProblem {
            problem = .directoryUnreadable(directoryProblem)
        } else if !problems.isEmpty {
            problem = .files(problems)
        } else if files.isEmpty, !accounts.isEmpty {
            problem = .noRecognizedFiche
        } else {
            problem = nil
        }
        let count = readBriefs(&records, fileManager: fileManager)
        return SessionsSnapshot(records: records.sorted { $0.id < $1.id }, problem: problem, briefs: count)
    }

    /// Lit le brief des sessions qui attendent et de leurs mères (`SessionBriefs.ancestry` au plus), et seulement le
    /// leur : les autres ne décident d'aucun rattachement. Rend leur compte ; nil sans lecteur de briefs.
    private mutating func readBriefs(_ records: inout [SessionRecord], fileManager: FileManager) -> BriefsCount? {
        guard var reader = briefs else { return nil }
        let byID = Dictionary(records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var wanted: [String] = []
        for record in records where !record.isArchived && record.wait != nil {
            var current: SessionRecord? = record
            var depth = 0
            while let session = current, depth <= SessionBriefs.ancestry, !wanted.contains(session.id) {
                wanted.append(session.id)
                current = session.mother.flatMap { byID[$0] }
                depth += 1
            }
        }
        var count = BriefsCount(read: 0, missing: 0)
        var cited: [String: Set<String>] = [:]
        for id in wanted {
            guard let record = byID[id] else { continue }
            if let names = reader.citations(of: record, fileManager: fileManager) {
                cited[id] = names
                count.read += 1
            } else {
                count.missing += 1
            }
        }
        for index in records.indices { records[index].citations = cited[records[index].id] }
        briefs = reader
        return count
    }

    private func collect(_ entry: Entry, name: String, into records: inout [SessionRecord],
                         _ problems: inout [SessionFileProblem]) {
        switch entry.result {
        case .success(let record):
            records.append(record)
        case .failure(let error):
            problems.append(SessionFileProblem(file: name, error: error))
            if let lastGood = entry.lastGood { records.append(lastGood) }
        }
    }

    /// L'erreur POSIX sous une erreur de fichier, si elle y est.
    static func posixCode(_ error: Error) -> Int32? {
        let error = error as NSError
        if error.domain == NSPOSIXErrorDomain { return Int32(error.code) }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError, underlying.domain == NSPOSIXErrorDomain {
            return Int32(underlying.code)
        }
        return nil
    }

    static func isMissing(_ error: Error) -> Bool {
        posixCode(error) == ENOENT || (error as NSError).code == NSFileReadNoSuchFileError
    }

    /// « Operation not permitted (EPERM) » : le nom de l'erreur permet de distinguer un refus des autorisations du
    /// système (EPERM) d'un refus des droits du fichier (EACCES).
    static func reason(_ error: Error) -> String {
        guard let code = posixCode(error) else { return (error as NSError).localizedDescription }
        let names: [Int32: String] = [EPERM: "EPERM", EACCES: "EACCES", ENOENT: "ENOENT", ENOTDIR: "ENOTDIR"]
        return "\(String(cString: strerror(code))) (\(names[code] ?? "errno \(code)"))"
    }
}
