import Foundation
import JalonsSnapshot

/// Une attente à publier : un enregistrement `Attente`.
public struct WaitEntry: Sendable, Equatable {
    public var id: String
    public var homeKey: String
    public var homeTitle: String
    public var kind: WaitKind
    public var detail: String
    public var since: Date

    public init(id: String, homeKey: String, homeTitle: String, kind: WaitKind, detail: String, since: Date) {
        self.id = id
        self.homeKey = homeKey
        self.homeTitle = homeTitle
        self.kind = kind
        self.detail = detail
        self.since = since
    }
}

/// Les instantanés des feuilles suivies et les attentes à publier, en fonctions pures de l'entrée de la publication.
/// `home` est le dossier personnel : aucun chemin qui le contient ne sort d'ici.
public enum SnapshotBuilder {
    /// Un instantané par feuille, dans l'ordre des sources (celui du menu) : `rank` est cet ordre.
    public static func roadmaps(_ input: PublicationInput, home: String) -> [RoadmapSnapshot] {
        input.sources.enumerated().map { index, source in
            snapshot(of: source, rank: index, input: input, home: home)
        }
    }

    /// Les attentes à publier, une fois chacune, dans l'ordre du menu comme `AppModel.menuWaits` : d'abord celles d'un
    /// plan précis, puis celles de feuille entière. La première feuille qui montre une attente la porte.
    public static func waits(_ input: PublicationInput, home: String) -> [WaitEntry] {
        var seen = Set<String>()
        var entries: [WaitEntry] = []
        for precise in [true, false] {
            for source in input.sources {
                let title = source.state.roadmap?.title ?? specName(of: source)
                for wait in input.layout.waits[source.path] ?? [] where (wait.plan != nil) == precise {
                    let id = RecordNaming.attente(sessionID: wait.sessionID, turn: wait.turn, since: wait.since)
                    guard seen.insert(id).inserted else { continue }
                    entries.append(WaitEntry(id: id, homeKey: relativeKey(source.path, home: home), homeTitle: title,
                                             kind: kind(of: wait), detail: Presentation.waitDetail(wait),
                                             since: floored(wait.since)))
                }
            }
        }
        return entries.sorted { ($0.since, $0.id) < ($1.since, $1.id) }
    }

    /// Le chemin relatif au dossier personnel (`~/Dev/…`) ; hors du dossier personnel, le chemin tel quel. Un dossier
    /// voisin qui partage seulement le préfixe n'est pas dans le dossier personnel.
    public static func relativeKey(_ path: String, home: String) -> String {
        var base = home
        while base.count > 1, base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty, base != "/" else { return path }
        if path == base { return "~" }
        if path.hasPrefix(base + "/") { return "~" + path.dropFirst(base.count) }
        return path
    }

    // MARK: - Une feuille

    private static func snapshot(of source: PublicationSource, rank: Int, input: PublicationInput,
                                 home: String) -> RoadmapSnapshot {
        let name = specName(of: source)
        let waits = input.layout.waits[source.path] ?? []
        let watch = source.watchUnavailable ? [Wording.timelineWatchUnavailable] : []
        var title = name
        var computedAt = input.now
        var failure: String?
        var progress = 0.0
        var headline: String?
        var phases: [PhaseSnapshot] = []
        var warnings = watch
        var planURLs = Set<URL>()
        switch source.state {
        case .loaded(let roadmap):
            title = roadmap.title
            computedAt = roadmap.readAt
            progress = roadmap.progress
            headline = roadmap.currentPhase == nil ? "Toutes les phases sont terminées"
                : Wording.phasesDone(roadmap.doneCount, of: roadmap.phases.count)
            planURLs = Set(roadmap.phases.flatMap(\.plans).map(\.url))
            phases = roadmap.phases.map { phase(of: $0, in: roadmap, waits: waits) }
            warnings = Presentation.warnings(roadmap) + watch
        case .failed(let reason):
            failure = Wording.failure(reason)
        }
        return RoadmapSnapshot(
            format: RoadmapSnapshot.currentFormat, key: relativeKey(source.path, home: home), rank: rank, title: title,
            specName: name, computedAt: floored(computedAt), failure: failure, progress: progress,
            summary: Presentation.roadmapSummary(source.state), headline: headline, phases: phases, warnings: warnings,
            sessions: input.sessionsComplete ? .read : .incomplete, notices: input.sessionsNotices,
            waits: waits.filter { $0.plan.map(planURLs.contains) != true }.map(snapshot(of:)),
            pointer: pointer(for: source, input: input, home: home))
    }

    private static func pointer(for source: PublicationSource, input: PublicationInput,
                                home: String) -> WaitPointerSnapshot? {
        guard let pointer = input.layout.pointers[source.path], !pointer.waits.isEmpty,
              let target = input.sources.first(where: { $0.path == pointer.homeKey }) else { return nil }
        let title = target.state.roadmap?.title ?? specName(of: target)
        let hasQuestion = pointer.waits.contains { kind(of: $0) == .question }
        return WaitPointerSnapshot(homeKey: relativeKey(pointer.homeKey, home: home),
                                   text: Presentation.waitPointerText(count: pointer.waits.count, homeTitle: title),
                                   kind: hasQuestion ? .question : .review, count: pointer.waits.count)
    }

    // MARK: - Phases, plans, tâches, étapes

    private static func phase(of phase: Phase, in roadmap: Roadmap, waits: [Wait]) -> PhaseSnapshot {
        let subtitle = Presentation.phaseSubtitle(phase, in: roadmap)
        let highlighted = Presentation.highlightedTask(phase, in: roadmap)?.id
        let tasks = phase.tasks
        var taskIndex = 0
        let plans = phase.plans.map { plan -> PlanSnapshot in
            let items = tasks[taskIndex..<taskIndex + plan.tasks.count]
            taskIndex += plan.tasks.count
            let loose = AvecToi.remainingLoose(in: plan)
            return PlanSnapshot(
                name: plan.url.lastPathComponent,
                title: plan.title ?? plan.url.deletingPathExtension().lastPathComponent,
                copyName: plan.copyName,
                checked: plan.looseChecked + plan.tasks.reduce(0) { $0 + $1.checked },
                total: plan.looseTotal + plan.tasks.reduce(0) { $0 + $1.total },
                deferred: plan.looseDeferred + plan.tasks.reduce(0) { $0 + $1.deferred },
                tasks: items.map { task(of: $0, isNext: $0.id == highlighted) },
                waits: waits.filter { $0.plan == plan.url }.map(snapshot(of:)),
                looseWithYou: loose > 0 ? loose : nil)
        }
        return PhaseSnapshot(
            number: phase.number, title: phase.title.isEmpty ? "Phase \(phase.number)" : Wording.capitalizedFirst(phase.title),
            state: phaseState(roadmap.status(of: phase)), progress: phase.progress, subtitle: subtitle.text,
            subtitleIsWarning: subtitle.isWarning, plans: plans,
            unreadablePlans: phase.unreadablePlans.map(\.lastPathComponent))
    }

    /// Les conversions de l'instantané, publiques : la frise du Mac emploie les mêmes.
    /// Une tâche dont toutes les cases sont reportées a le statut `.done` : l'instantané la dit « reportée ».
    public static func taskState(total: Int, deferred: Int, status: TaskStatus) -> TaskState {
        if total == 0, deferred > 0 { return .deferred }
        switch status {
        case .done: return .done
        case .inProgress: return .inProgress
        case .todo: return .todo
        }
    }

    public static func stepState(isChecked: Bool, isDeferred: Bool, isNext: Bool) -> StepState {
        isChecked ? .done : isDeferred ? .deferred : isNext ? .next : .todo
    }

    public static func phaseState(_ status: PhaseStatus) -> PhaseState {
        switch status {
        case .done: .done
        case .current: .current
        case .upcoming: .upcoming
        }
    }

    private static func task(of item: PhaseTask, isNext: Bool) -> TaskSnapshot {
        let parsed = item.task
        let next = isNext ? parsed.steps.firstIndex { !$0.isChecked && !$0.isDeferred } : nil
        let state = taskState(total: parsed.total, deferred: parsed.deferred, status: parsed.status)
        let marks = AvecToi.snapshotMarks(of: parsed.steps)
        let steps = parsed.steps.enumerated().map { index, step -> StepSnapshot in
            let state = stepState(isChecked: step.isChecked, isDeferred: step.isDeferred, isNext: index == next)
            let mark = marks.indices.contains(index) ? marks[index] : (withYou: nil, passageOf: nil)
            return StepSnapshot(label: Wording.stepLabel(step), state: state, withYou: mark.withYou,
                                passageOf: mark.passageOf)
        }
        return TaskSnapshot(label: Wording.taskLabel(parsed), state: state,
                            count: parsed.total + parsed.deferred == 0 ? nil : Wording.taskCount(parsed),
                            isNext: isNext, steps: steps)
    }

    // MARK: - Attentes

    private static func snapshot(of wait: Wait) -> WaitSnapshot {
        WaitSnapshot(id: RecordNaming.attente(sessionID: wait.sessionID, turn: wait.turn, since: wait.since),
                     kind: kind(of: wait), detail: Presentation.waitDetail(wait), sessionTitle: wait.sessionTitle,
                     since: floored(wait.since))
    }

    /// Le genre d'une attente, tel que l'instantané le porte.
    public static func kind(of wait: Wait) -> WaitKind {
        switch wait.kind {
        case .question: .question
        case .review: .review
        }
    }

    private static func specName(of source: PublicationSource) -> String {
        (source.path as NSString).lastPathComponent
    }

    /// `.iso8601` tronque les fractions de seconde : on arrondit d'avance, pour que l'aller-retour reste égal.
    private static func floored(_ date: Date) -> Date {
        Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down))
    }
}
