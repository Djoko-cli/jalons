import Foundation

/// `current` : une phase en cours, la courante (la première non cochée) ou une phase entamée après elle ; plusieurs à la
/// fois depuis le 08/12/2026, la première étant toujours la courante. Cet élargissement garde le format : une app qui le
/// précède dessine déjà chaque phase `current` en cours et prend la première pour le widget rond.
public enum PhaseState: String, Codable, Sendable, Equatable { case done, current, upcoming }
public enum TaskState: String, Codable, Sendable, Equatable { case done, inProgress, todo, deferred }
public enum StepState: String, Codable, Sendable, Equatable { case done, deferred, next, todo }
public enum WaitKind: String, Codable, Sendable, Equatable { case question, review }
public enum SessionsState: String, Codable, Sendable, Equatable { case read, incomplete }

public enum SnapshotDecodeError: Error, Equatable {
    case newerFormat(Int)
    case unreadable(String)
}

/// Une case d'une tâche. `withYou` et `passageOf` (phase 2 des bancs) sont facultatifs et absents du JSON quand ils sont
/// vides : une étape sans marque ni passage s'écrit comme avant, et une app qui les précède les ignore.
public struct StepSnapshot: Codable, Sendable, Equatable {
    public var label: String
    public var state: StepState
    /// `true` sur l'étape d'un groupe avec vous (sa case ou l'un de ses passages porte le marqueur) ; nil partout
    /// ailleurs, passages compris, jamais `false`.
    public var withYou: Bool?
    /// Pour un passage, le rang de son étape dans `TaskSnapshot.steps` (à partir de 0) ; nil pour une étape.
    public var passageOf: Int?
    public init(label: String, state: StepState, withYou: Bool? = nil, passageOf: Int? = nil) {
        self.label = label
        self.state = state
        self.withYou = withYou
        self.passageOf = passageOf
    }
}

public struct TaskSnapshot: Codable, Sendable, Equatable {
    public var label: String
    public var state: TaskState
    public var count: String?
    public var isNext: Bool
    public var steps: [StepSnapshot]
    public init(label: String, state: TaskState, count: String?, isNext: Bool, steps: [StepSnapshot]) {
        self.label = label
        self.state = state
        self.count = count
        self.isNext = isNext
        self.steps = steps
    }
}

public struct WaitSnapshot: Codable, Sendable, Equatable {
    public var id: String
    public var kind: WaitKind
    public var detail: String
    public var sessionTitle: String
    public var since: Date
    public init(id: String, kind: WaitKind, detail: String, sessionTitle: String, since: Date) {
        self.id = id
        self.kind = kind
        self.detail = detail
        self.sessionTitle = sessionTitle
        self.since = since
    }
}

public struct WaitPointerSnapshot: Codable, Sendable, Equatable {
    public var homeKey: String
    public var text: String
    public var kind: WaitKind
    public var count: Int
    public init(homeKey: String, text: String, kind: WaitKind, count: Int) {
        self.homeKey = homeKey
        self.text = text
        self.kind = kind
        self.count = count
    }
}

public struct PlanSnapshot: Codable, Sendable, Equatable {
    public var name: String
    public var title: String
    public var copyName: String?
    public var checked: Int
    public var total: Int
    public var deferred: Int
    public var tasks: [TaskSnapshot]
    public var waits: [WaitSnapshot]
    /// Les étapes avec vous des cases hors tâche qui restent, que l'instantané ne porte pas ; nil quand il n'y en a
    /// aucune, jamais 0 (phase 2 des bancs, décision D1).
    public var looseWithYou: Int?
    public init(name: String, title: String, copyName: String?, checked: Int, total: Int, deferred: Int,
                tasks: [TaskSnapshot], waits: [WaitSnapshot], looseWithYou: Int? = nil) {
        self.name = name
        self.title = title
        self.copyName = copyName
        self.checked = checked
        self.total = total
        self.deferred = deferred
        self.tasks = tasks
        self.waits = waits
        self.looseWithYou = looseWithYou
    }
}

public struct PhaseSnapshot: Codable, Sendable, Equatable {
    public var number: Int
    public var title: String
    public var state: PhaseState
    public var progress: Double
    public var subtitle: String
    public var subtitleIsWarning: Bool
    public var plans: [PlanSnapshot]
    public var unreadablePlans: [String]
    public init(number: Int, title: String, state: PhaseState, progress: Double, subtitle: String,
                subtitleIsWarning: Bool, plans: [PlanSnapshot], unreadablePlans: [String]) {
        self.number = number
        self.title = title
        self.state = state
        self.progress = progress
        self.subtitle = subtitle
        self.subtitleIsWarning = subtitleIsWarning
        self.plans = plans
        self.unreadablePlans = unreadablePlans
    }
}

/// L'instantané publié d'une feuille : le contrat entre la Jalons du Mac et l'app iPhone.
///
/// Règle du format :
/// - un champ facultatif ajouté ne change pas le format ;
/// - un cas d'énumération ajouté, un champ retiré ou un sens changé le fait monter (`currentFormat`) ;
/// - un cas élargi que les apps déjà installées lisent juste, élément par élément, ne le fait pas monter : `PhaseState.current`
///   sur plusieurs phases (08/12/2026).
public struct RoadmapSnapshot: Codable, Sendable, Equatable {
    public static let currentFormat = 1

    public var format: Int
    public var key: String
    public var rank: Int
    public var title: String
    public var specName: String
    public var computedAt: Date
    public var failure: String?
    public var progress: Double
    public var summary: String
    public var headline: String?
    public var phases: [PhaseSnapshot]
    public var warnings: [String]
    public var sessions: SessionsState
    public var notices: [String]
    public var waits: [WaitSnapshot]
    public var pointer: WaitPointerSnapshot?

    public init(format: Int, key: String, rank: Int, title: String, specName: String, computedAt: Date,
                failure: String?, progress: Double, summary: String, headline: String?,
                phases: [PhaseSnapshot], warnings: [String], sessions: SessionsState, notices: [String],
                waits: [WaitSnapshot], pointer: WaitPointerSnapshot?) {
        self.format = format
        self.key = key
        self.rank = rank
        self.title = title
        self.specName = specName
        self.computedAt = computedAt
        self.failure = failure
        self.progress = progress
        self.summary = summary
        self.headline = headline
        self.phases = phases
        self.warnings = warnings
        self.sessions = sessions
        self.notices = notices
        self.waits = waits
        self.pointer = pointer
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    /// Lit d'abord le seul `format`, puis le reste. Un format plus récent (de l'enregistrement ou du JSON) donne
    /// `newerFormat` ; un cas inconnu ou un champ obligatoire absent donne `unreadable`, jamais une valeur par défaut.
    public static func decode(_ data: Data, recordFormat: Int) -> Result<RoadmapSnapshot, SnapshotDecodeError> {
        if recordFormat > currentFormat { return .failure(.newerFormat(recordFormat)) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let probe = try decoder.decode(FormatProbe.self, from: data)
            if probe.format > currentFormat { return .failure(.newerFormat(probe.format)) }
            return .success(try decoder.decode(RoadmapSnapshot.self, from: data))
        } catch {
            return .failure(.unreadable(String(describing: error)))
        }
    }

    private struct FormatProbe: Decodable { let format: Int }
}
