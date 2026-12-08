import Foundation

/// Une attente rattachée à une feuille suivie : une session de l'app Claude qui attend Djoko.
public struct Wait: Sendable, Equatable, Identifiable {
    public var sessionID: String
    public var sessionTitle: String
    public var kind: SessionWaitKind
    public var since: Date
    /// Le plan précis ; nil pour la feuille entière.
    public var plan: URL?
    /// Le tour résumé (`SessionRecord.turn`) : avec la session, l'identité d'une attente publiée.
    public var turn: String?

    public var id: String { sessionID }

    public init(sessionID: String, sessionTitle: String, kind: SessionWaitKind, since: Date, plan: URL?,
                turn: String? = nil) {
        self.sessionID = sessionID
        self.sessionTitle = sessionTitle
        self.kind = kind
        self.since = since
        self.plan = plan
        self.turn = turn
    }
}

/// Ce que le rattachement sait d'une feuille suivie : son dépôt, ses copies de travail et les plans lus dans chacune.
public struct WaitPlace: Sendable, Equatable {
    /// L'identité du dépôt (son dossier git commun, ou hors git le dossier du projet) : les feuilles d'un même dépôt.
    public var repository: String
    /// Les racines des copies de travail du dépôt, en chemins réels, celle de la spec d'abord.
    public var copyRoots: [String]
    /// Les plans que la frise lit dans chacune des autres copies, par racine de copie.
    public var plansByCopy: [String: [URL]]
    /// Faux pour une feuille illisible (spec renommée, sans phase) : sa frise ne montre pas d'attentes, elle n'accueille
    /// donc pas celles de son dépôt tant qu'une autre feuille du dépôt est lue.
    public var hostsWaits: Bool
    /// La spec de la feuille, reconnue par son nom et ceux de ses plans ; nil pour une feuille illisible.
    public var spec: SpecSignature?
    /// Les autres specs à feuille de route de son dossier, suivies ou non (`Roadmap.siblingRoadmaps`).
    public var siblings: [SpecSignature]

    public init(repository: String, copyRoots: [String], plansByCopy: [String: [URL]], hostsWaits: Bool = true,
                spec: SpecSignature? = nil, siblings: [SpecSignature] = []) {
        self.repository = repository
        self.copyRoots = copyRoots
        self.plansByCopy = plansByCopy
        self.hostsWaits = hostsWaits
        self.spec = spec
        self.siblings = siblings
    }

    /// Lue dans les fichiers de git (`WorkingCopies`) et dans la feuille de route chargée : les plans qu'elle a lus dans
    /// une autre copie (`PlanFile.copyName`), rangés sous la racine de leur copie. Hors git, le dossier du projet.
    public init(specURL: URL, roadmap: Roadmap?, fileManager: FileManager = .default) {
        let spec = URL(fileURLWithPath: canonicalPath(specURL))
        guard let copies = WorkingCopies.around(spec, fileManager: fileManager) else {
            let root = Self.projectRoot(of: spec)
            self.init(repository: root, copyRoots: [root], plansByCopy: [:], hostsWaits: roadmap != nil,
                      spec: Self.signature(of: spec, roadmap), siblings: roadmap?.siblingRoadmaps ?? [])
            return
        }
        let others = copies.others.map(\.root.path)
        var byCopy: [String: [URL]] = [:]
        for plan in roadmap?.phases.flatMap(\.plans) ?? [] where plan.copyName != nil {
            if let root = Self.innermost(others, containing: canonicalPath(plan.url)) {
                byCopy[root, default: []].append(plan.url)
            }
        }
        self.init(repository: copies.registry.deletingLastPathComponent().path,
                  copyRoots: [copies.current.root.path] + others, plansByCopy: byCopy, hostsWaits: roadmap != nil,
                  spec: Self.signature(of: spec, roadmap), siblings: roadmap?.siblingRoadmaps ?? [])
    }

    /// La spec d'une feuille lue : son nom et ceux de ses plans.
    static func signature(of spec: URL, _ roadmap: Roadmap?) -> SpecSignature? {
        roadmap.map { SpecSignature(specName: spec.lastPathComponent, planNames: $0.planNames) }
    }

    /// Hors git : le dossier qui contient `docs/` quand la spec est rangée dessous, sinon le dossier de la spec.
    static func projectRoot(of spec: URL) -> String {
        let components = spec.deletingLastPathComponent().pathComponents
        if let index = components.lastIndex(of: "docs"), index > 0 {
            return NSString.path(withComponents: Array(components[..<index]))
        }
        return spec.deletingLastPathComponent().path
    }

    /// La racine la plus profonde qui contient `path` : les copies ajoutées vivent souvent sous la copie principale
    /// (`.superpowers/wt-…`, `.claude/worktrees/…`).
    static func innermost(_ roots: [String], containing path: String) -> String? {
        roots.filter { path == $0 || path.hasPrefix($0 + "/") }.max { $0.count < $1.count }
    }
}

/// Le sort d'une session pour une feuille suivie, avec sa raison quand elle n'y est pas affichée.
public enum WaitOutcome: Sendable, Equatable {
    case shown(Wait)
    case archived
    case notWaiting
    /// Hors des copies du dépôt de la feuille.
    case outside
    /// Rattachée au plan précis d'une autre feuille du même dépôt : pas répétée dans l'en-tête de celle-ci.
    case onAPlanElsewhere
    /// Sans plan précis, montrée sur une autre feuille du même dépôt (la première dans l'ordre du menu), à laquelle
    /// celle-ci renvoie.
    case onAnotherRoadmap(String)
    /// La session travaille pour une autre spec de son dépôt (son nom) : montrée sur sa frise, ou nulle part si Jalons ne
    /// la suit pas ; aucun renvoi.
    case forAnotherSpec(String)
}

/// Le renvoi d'une feuille vers la feuille du même dépôt qui porte ses attentes sans plan précis.
public struct WaitPointer: Sendable, Equatable {
    public var homeKey: String
    public var waits: [Wait]

    public init(homeKey: String, waits: [Wait]) {
        self.homeKey = homeKey
        self.waits = waits
    }
}

/// Le rattachement des sessions qui attendent aux feuilles suivies (spec, § 2) : par les dossiers où la session a déplacé
/// son shell, le plus récent d'abord (l'app range le dernier ajouté en tête de `shellFolders` : constaté le 03/12/2026),
/// puis son `cwd`, où elle a commencé ; pour chaque feuille, le plus récent qui tombe dans son dépôt décide. Au plan
/// précis quand c'est une copie où la frise lit un seul plan, sinon à la feuille entière. Une attente rattachée à un plan
/// précis n'est pas répétée dans l'en-tête des autres feuilles du même dépôt.
///
/// Dans un dépôt à plusieurs specs (choix de Djoko, 07/12/2026), une attente sans plan précis va à la frise de la spec
/// pour laquelle travaille sa session : celle que cite son brief, ou celui de sa mère (`SessionBriefs`) ; nulle part si
/// Jalons ne suit pas cette spec. Sans spec nommée, elle va comme avant à la première frise du dépôt.
public enum WaitBoard {
    private enum Attachment: Equatable {
        case plan(URL)
        case roadmap
    }

    /// Ce que montrent les feuilles : leurs attentes, et leurs renvois.
    public struct Layout: Sendable, Equatable {
        public var waits: [String: [Wait]]
        public var pointers: [String: WaitPointer]

        public init(waits: [String: [Wait]], pointers: [String: WaitPointer]) {
            self.waits = waits
            self.pointers = pointers
        }
    }

    /// `places` : les feuilles suivies dans l'ordre du menu (la principale d'abord), par clé. Une attente sans plan précis
    /// n'est montrée qu'une fois par dépôt : sur la première feuille du dépôt dans cet ordre ; les autres y renvoient
    /// (choix de Djoko, 03/12/2026).
    public static func outcomes(of session: SessionRecord, in places: [(key: String, place: WaitPlace)],
                                sessions: [String: SessionRecord] = [:]) -> [String: WaitOutcome] {
        var ordered: [(key: String, place: WaitPlace)] = []
        for item in places where !ordered.contains(where: { $0.key == item.key }) { ordered.append(item) }
        if session.isArchived { return Dictionary(uniqueKeysWithValues: ordered.map { ($0.key, WaitOutcome.archived) }) }
        guard let kind = session.wait else {
            return Dictionary(uniqueKeysWithValues: ordered.map { ($0.key, WaitOutcome.notWaiting) })
        }
        var attachments: [String: Attachment] = [:]
        for (key, place) in ordered {
            attachments[key] = attachment(of: session.folders, to: place)
        }
        let precise = Set(ordered.filter { item in
            if case .plan = attachments[item.key] { return true }
            return false
        }.map(\.place.repository))
        // Dans chaque dépôt sans plan précis, la spec que nomme le brief de la session ou celui d'une mère.
        var named: [String: SpecSignature] = [:]
        for repository in Set(ordered.filter { attachments[$0.key] == .roadmap }.map(\.place.repository))
        where !precise.contains(repository) {
            let local = ordered.filter { $0.place.repository == repository }
            if let spec = namedSpec(for: session, among: local, sessions: sessions) { named[repository] = spec }
        }
        // Pour chaque dépôt sans plan précis ni spec nommée, la première feuille lue qui rattache la session la porte ;
        // une feuille illisible ne l'accueille que si aucune feuille du dépôt n'est lue.
        var home: [String: String] = [:]
        let open = ordered.filter { attachments[$0.key] == .roadmap && !precise.contains($0.place.repository)
            && named[$0.place.repository] == nil }
        for (key, place) in open where place.hostsWaits && home[place.repository] == nil { home[place.repository] = key }
        for (key, place) in open where home[place.repository] == nil { home[place.repository] = key }
        var result: [String: WaitOutcome] = [:]
        for (key, place) in ordered {
            switch attachments[key] {
            case .plan(let url):
                result[key] = .shown(wait(session, kind: kind, plan: url))
            case .roadmap:
                if precise.contains(place.repository) {
                    result[key] = .onAPlanElsewhere
                } else if let spec = named[place.repository] {
                    // Les feuilles du dépôt qui suivent cette spec (aucune si Jalons ne la suit pas) : celle de la copie
                    // où travaille la session la porte, les autres y renvoient ; les feuilles des autres specs n'en
                    // disent rien.
                    let followers = ordered.filter { $0.place.repository == place.repository
                        && $0.place.spec?.specName == spec.specName }
                    let carrier = Self.carrier(among: followers, folders: session.folders)
                    if carrier == key {
                        result[key] = .shown(wait(session, kind: kind, plan: nil))
                    } else if let carrier, followers.contains(where: { $0.key == key }) {
                        result[key] = .onAnotherRoadmap(carrier)
                    } else {
                        result[key] = .forAnotherSpec(spec.specName)
                    }
                } else if let first = home[place.repository], first != key {
                    result[key] = .onAnotherRoadmap(first)
                } else {
                    result[key] = .shown(wait(session, kind: kind, plan: nil))
                }
            case nil:
                result[key] = .outside
            }
        }
        return result
    }

    /// Parmi les feuilles qui suivent une même spec (une par copie de travail où elle est suivie), celle lue dans la copie
    /// où travaille la session, son dossier le plus récent d'abord ; sinon la première dans l'ordre du menu.
    private static func carrier(among followers: [(key: String, place: WaitPlace)], folders: [String]) -> String? {
        for folder in folders.dropFirst() + folders.prefix(1) {
            if let follower = followers.first(where: { item in
                guard let own = item.place.copyRoots.first else { return false }
                return WaitPlace.innermost(item.place.copyRoots, containing: folder) == own
            }) {
                return follower.key
            }
        }
        return followers.first?.key
    }

    /// La spec à feuille de route pour laquelle travaille la session dans un dépôt : celle dont la copie d'un plan porte
    /// une session mère, ou la seule que cite son brief (une spec ou l'un de ses plans) ; sinon, la même question pour
    /// sa mère, puis la mère de sa mère (`SessionBriefs.ancestry` au plus). Nil si rien ne la nomme seule.
    private static func namedSpec(for session: SessionRecord, among local: [(key: String, place: WaitPlace)],
                                  sessions: [String: SessionRecord]) -> SpecSignature? {
        var signatures: [SpecSignature] = []
        for signature in local.compactMap(\.place.spec) + local.flatMap(\.place.siblings)
        where !signatures.contains(where: { $0.specName == signature.specName }) {
            signatures.append(signature)
        }
        var current = session
        var seen: Set<String> = [session.id]
        for depth in 0...SessionBriefs.ancestry {
            if depth > 0 {
                for (_, place) in local {
                    if case .plan = attachment(of: current.folders, to: place), let spec = place.spec { return spec }
                }
            }
            let cited = current.citations ?? []
            let named = signatures.filter { cited.contains($0.specName) || !$0.planNames.isDisjoint(with: cited) }
            if named.count == 1 { return named[0] }
            guard let mother = current.mother, !seen.contains(mother), let next = sessions[mother] else { return nil }
            seen.insert(mother)
            current = next
        }
        return nil
    }

    /// Les attentes de chaque feuille, de la plus ancienne à la plus récente, et le renvoi des autres feuilles d'un dépôt
    /// vers celle qui porte ses attentes sans plan précis. Une feuille ne renvoie qu'à une seule autre, et son renvoi ne
    /// compte que les attentes montrées là : quand deux feuilles du dépôt en portent (la première du dépôt, et celle
    /// d'une spec suivie dans plusieurs copies), celle qui en porte le plus, puis la première du menu (relecture finale
    /// du 08/12/2026).
    public static func assign(_ sessions: [SessionRecord], to places: [(key: String, place: WaitPlace)]) -> Layout {
        func sorted(_ waits: [Wait]) -> [Wait] { waits.sorted { ($0.since, $0.sessionID) < ($1.since, $1.sessionID) } }
        var board: [String: [Wait]] = [:]
        var pointed: [String: [String: [Wait]]] = [:]
        let byID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for session in sessions {
            let outcomes = outcomes(of: session, in: places, sessions: byID)
            for (key, outcome) in outcomes {
                switch outcome {
                case .shown(let wait):
                    board[key, default: []].append(wait)
                case .onAnotherRoadmap(let first):
                    if case .shown(let wait)? = outcomes[first] {
                        pointed[key, default: [:]][first, default: []].append(wait)
                    }
                default:
                    break
                }
            }
        }
        var rank: [String: Int] = [:]
        for (index, item) in places.enumerated() where rank[item.key] == nil { rank[item.key] = index }
        let pointers = pointed.compactMapValues { targets -> WaitPointer? in
            let home = targets.keys.max { left, right in
                let a = (targets[left, default: []].count, -(rank[left] ?? Int.max))
                let b = (targets[right, default: []].count, -(rank[right] ?? Int.max))
                return a < b
            }
            return home.map { WaitPointer(homeKey: $0, waits: sorted(targets[$0, default: []])) }
        }
        return Layout(waits: board.mapValues(sorted), pointers: pointers)
    }

    /// `folders` = le `cwd`, puis `shellFolders` (le plus récent en tête) : essayés du plus récent au plus ancien, le
    /// premier qui tombe dans une copie du dépôt de la feuille décide.
    private static func attachment(of folders: [String], to place: WaitPlace) -> Attachment? {
        for folder in folders.dropFirst() + folders.prefix(1) {
            guard let root = WaitPlace.innermost(place.copyRoots, containing: folder) else { continue }
            if root != place.copyRoots.first, let plans = place.plansByCopy[root], plans.count == 1 {
                return .plan(plans[0])
            }
            return .roadmap
        }
        return nil
    }

    private static func wait(_ session: SessionRecord, kind: SessionWaitKind, plan: URL?) -> Wait {
        Wait(sessionID: session.id, sessionTitle: session.title, kind: kind, since: session.since, plan: plan,
             turn: session.turn)
    }
}
