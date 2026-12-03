import AppKit
import JalonsCore
import SwiftUI

/// La frise verticale : l'en-tête (titre et avancement global), une ligne par phase reliée aux autres par un rail,
/// les tâches de la phase en cours dépliées (et les étapes de sa prochaine tâche), et l'heure de la dernière lecture.
struct TimelineView: View {
    @Environment(RoadmapTracker.self) private var tracker

    var body: some View {
        ZStack {
            TimelineBackground()
            switch tracker.state {
            case .loaded(let roadmap):
                RoadmapTimeline(roadmap: roadmap, waits: tracker.model?.waits(for: tracker) ?? [],
                                now: tracker.model?.sessions.now ?? Date())
                    .id(roadmap.specURL)
            case .failed(let failure):
                FailureView(failure: failure)
            }
        }
        .frame(minWidth: 280, idealWidth: 360, minHeight: 240, idealHeight: 660)
    }
}

private struct RoadmapTimeline: View {
    let roadmap: Roadmap
    /// Les sessions qui attendent Djoko sur cette feuille : dans l'en-tête (feuille entière) ou sur un plan.
    let waits: [Wait]
    let now: Date
    /// Les phases dépliées ou repliées à la main ; sinon la phase en cours, et celles qui portent une attente.
    @State private var overrides: [Int: Bool] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Header(roadmap: roadmap, waits: waits.filter { $0.plan == nil }, now: now)
                .padding(.horizontal, 16)
                .padding(.top, 30)
                .padding(.bottom, 12)
            Divider().opacity(0.5)
            ScrollView {
                GlassGroup {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(roadmap.phases.enumerated()), id: \.element.id) { index, phase in
                            row(phase, at: index)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                }
            }
            Divider().opacity(0.5)
            Footer(roadmap: roadmap)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
    }

    private func row(_ phase: Phase, at index: Int) -> PhaseRow {
        PhaseRow(phase: phase, status: roadmap.status(of: phase),
                 subtitle: Presentation.phaseSubtitle(phase, in: roadmap),
                 isFirst: index == 0, isLast: index == roadmap.phases.count - 1,
                 upperDone: index > 0 && roadmap.phases[index - 1].isChecked,
                 highlighted: Presentation.highlightedTask(phase, in: roadmap),
                 waits: Presentation.waits(waits, in: phase), now: now,
                 isExpanded: isExpanded(phase)) {
            overrides[phase.number] = !isExpanded(phase)
        }
    }

    private func isExpanded(_ phase: Phase) -> Bool {
        overrides[phase.number]
            ?? (roadmap.status(of: phase) == .current || !Presentation.waits(waits, in: phase).isEmpty)
    }
}

/// Une attente sur la frise, en violet (le seul canal libre) : le glyphe et l'âge, puis la question, ou pour une
/// relecture le titre de la session ; le titre de la session en bulle d'aide. Un clic ouvre l'app Claude.
private struct WaitBlock: View {
    let wait: Wait
    let now: Date

    var body: some View {
        Button {
            ClaudeApp.open()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(Presentation.waitHeadline(wait, now: now),
                      systemImage: (Presentation.waitGlyph([wait]) ?? .hand).rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.purple)
                Text(Presentation.waitDetail(wait))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(Color.purple.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(wait.sessionTitle.isEmpty ? "Ouvrir l'app Claude" : "\(wait.sessionTitle) · ouvrir l'app Claude")
        .accessibilityElement(children: .combine)
        .accessibilityHint("Ouvre l'app Claude")
    }
}

private struct Header: View {
    @Environment(RoadmapTracker.self) private var tracker
    let roadmap: Roadmap
    /// Les attentes de la feuille entière.
    let waits: [Wait]
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(roadmap.title)
                .font(.headline)
                .lineLimit(2)
            HStack(spacing: 8) {
                ProgressBar(value: roadmap.progress, color: roadmap.isFinished ? .green : .accentColor)
                Text(Wording.percent(roadmap.progress))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(roadmap.isFinished ? "Toutes les phases sont terminées"
                 : Wording.phasesDone(roadmap.doneCount, of: roadmap.phases.count))
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(waits) { wait in
                WaitBlock(wait: wait, now: now)
                    .padding(.top, 2)
            }
            // Les attentes du dépôt sans plan précis sont sur une autre frise : une ligne y renvoie, et la fait venir.
            if let pointer = tracker.model?.waitPointer(for: tracker) {
                WaitPointerRow(pointer: pointer)
                    .padding(.top, 2)
            }
        }
    }
}

/// Le renvoi vers la frise du même dépôt qui porte les attentes sans plan précis ; un clic la fait venir.
private struct WaitPointerRow: View {
    @Environment(RoadmapTracker.self) private var tracker
    let pointer: AppModel.WaitPointerLine

    var body: some View {
        Button {
            tracker.model?.trackers.first { $0.path == pointer.homePath }?.showPanel()
        } label: {
            Label(pointer.text, systemImage: pointer.glyph.rawValue)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.purple)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 5)
                .padding(.horizontal, 8)
                .background(Color.purple.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Afficher la frise « \(pointer.homeTitle) »")
    }
}

/// Une barre de progression dessinée : contrairement à `ProgressView`, elle garde sa couleur quand la fenêtre est
/// inactive, ce qui est le cas presque tout le temps pour une frise flottante.
private struct ProgressBar: View {
    let value: Double
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                Capsule()
                    .fill(color)
                    .frame(width: value > 0 ? max(geometry.size.width * min(value, 1), 6) : 0)
            }
        }
        .frame(height: 6)
        .accessibilityElement()
        .accessibilityLabel("Avancement global")
        .accessibilityValue(Wording.percent(value))
    }
}

private struct PhaseRow: View {
    let phase: Phase
    let status: PhaseStatus
    let subtitle: (text: String, isWarning: Bool)
    let isFirst: Bool
    let isLast: Bool
    let upperDone: Bool
    /// La tâche mise en avant (voir `Presentation.highlightedTask`).
    let highlighted: PhaseTask?
    /// Les attentes rattachées aux plans de la phase.
    let waits: [Wait]
    let now: Date
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Rail(status: status, progress: phase.progress, isFirst: isFirst, isLast: isLast,
                 upperDone: upperDone, lowerDone: phase.isChecked)
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    if canExpand { toggle() }
                } label: {
                    HStack(alignment: .center, spacing: 6) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("PHASE \(phase.number)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(phase.title.isEmpty ? "Phase \(phase.number)" : Wording.capitalizedFirst(phase.title))
                                .font(status == .current ? .body.weight(.semibold) : .body)
                                .foregroundStyle(status == .upcoming ? .secondary : .primary)
                        }
                        Spacer(minLength: 8)
                        if let glyph = Presentation.waitGlyph(waits) {
                            Image(systemName: glyph.rawValue)
                                .font(.caption)
                                .foregroundStyle(Color.purple)
                                .help(Wording.waitingSessions(waits.count) ?? "")
                                .accessibilityLabel(Wording.waitingSessions(waits.count) ?? "")
                        }
                        Text(subtitle.text)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(subtitle.isWarning ? Color.orange : Color.secondary)
                        if canExpand {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if isExpanded {
                    TaskList(phase: phase, highlighted: highlighted, waits: waits, now: now)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .phaseSurface(isCurrent: status == .current)
            .padding(.bottom, isLast ? 0 : 6)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var canExpand: Bool { !phase.tasks.isEmpty || !phase.unreadablePlans.isEmpty || !waits.isEmpty }
}

/// Le rail : un segment vers la phase précédente, le nœud, un segment vers la suivante (vert entre phases finies).
private struct Rail: View {
    let status: PhaseStatus
    let progress: Double
    let isFirst: Bool
    let isLast: Bool
    let upperDone: Bool
    let lowerDone: Bool

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : lineColor(done: upperDone))
                .frame(width: 2, height: 12)
            Node(status: status, progress: progress)
                .frame(width: 22, height: 22)
                .accessibilityLabel(status == .done ? "terminée" : status == .current ? "en cours" : "à venir")
            Rectangle()
                .fill(isLast ? Color.clear : lineColor(done: lowerDone))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 22)
    }

    private func lineColor(done: Bool) -> Color {
        done ? Color.green.opacity(0.7) : Color.secondary.opacity(0.3)
    }
}

/// Le nœud d'une phase : coche pleine si finie, anneau de progression si en cours, cercle vide si à venir.
private struct Node: View {
    let status: PhaseStatus
    let progress: Double

    var body: some View {
        switch status {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 19))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, .green)
        case .current:
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.25), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: max(progress, 0.001))
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(2)
        case .upcoming:
            Circle()
                .strokeBorder(Color.secondary.opacity(0.5), lineWidth: 1.5)
                .padding(3)
        }
    }
}

/// Les tâches d'une phase dépliée. Les étapes de la prochaine tâche sont dépliées d'office ; les autres se déplient à
/// la main, par leur chevron.
private struct TaskList: View {
    @Environment(RoadmapTracker.self) private var tracker
    let phase: Phase
    let highlighted: PhaseTask?
    /// Les attentes rattachées aux plans de la phase : sous le titre de leur plan.
    let waits: [Wait]
    let now: Date
    /// Les tâches dépliées ou repliées à la main, par `PhaseTask.key`.
    @State private var overrides: [String: Bool] = [:]

    var body: some View {
        let tasks = phase.tasks
        // La première tâche de chaque plan, sous le titre du plan quand la phase en a plusieurs.
        let planStarts = Set(Dictionary(grouping: tasks, by: \.plan).values.compactMap { $0.first?.id })
        let waitsByPlan = Dictionary(grouping: waits) { $0.plan }
        // Un plan qui attend mais n'a aucune tâche : son titre et ses attentes, après les tâches.
        let plansWithTasks = Set(tasks.map(\.plan))
        let waitingWithoutTasks = phase.plans.filter { !plansWithTasks.contains($0.url) && waitsByPlan[$0.url] != nil }
        VStack(alignment: .leading, spacing: 5) {
            ForEach(tasks) { item in
                if planStarts.contains(item.id) {
                    if phase.plans.count > 1 || item.copyName != nil {
                        PlanHeader(title: item.planTitle, copyName: item.copyName)
                            .padding(.top, item.id == tasks.first?.id ? 0 : 4)
                    }
                    ForEach(waitsByPlan[item.plan] ?? []) { wait in
                        WaitBlock(wait: wait, now: now)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Button {
                        tracker.open(item.plan)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            TaskIcon(status: item.task.status, isAllDeferred: item.task.total == 0 && item.task.deferred > 0)
                            Text(Wording.taskLabel(item.task))
                                .font(.callout)
                                .lineLimit(2)
                                .foregroundStyle(item.task.status == .done ? .secondary : .primary)
                            Spacer(minLength: 6)
                            if item.task.total + item.task.deferred > 0 {
                                Text(Wording.taskCount(item.task))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Ouvrir le plan")
                    if !item.task.steps.isEmpty {
                        Button {
                            overrides[item.key] = !isExpanded(item)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(isExpanded(item) ? 90 : 0))
                                .frame(minWidth: 24, minHeight: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(isExpanded(item) ? "Masquer les étapes" : "Afficher les étapes")
                        .accessibilityLabel("Étapes de \(Wording.taskLabel(item.task))")
                        .accessibilityValue(isExpanded(item) ? "dépliées" : "repliées")
                    }
                }
                if isExpanded(item) {
                    StepList(item: item, highlightsNext: item.id == highlighted?.id)
                        .padding(.leading, 22)
                }
            }
            ForEach(waitingWithoutTasks, id: \.url) { plan in
                PlanHeader(title: plan.title ?? plan.url.deletingPathExtension().lastPathComponent, copyName: plan.copyName)
                    .padding(.top, tasks.isEmpty ? 0 : 4)
                ForEach(waitsByPlan[plan.url] ?? []) { wait in
                    WaitBlock(wait: wait, now: now)
                }
            }
            ForEach(phase.unreadablePlans, id: \.self) { url in
                Label("Plan illisible : \(url.lastPathComponent)", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.top, 2)
    }

    private func isExpanded(_ item: PhaseTask) -> Bool {
        guard !item.task.steps.isEmpty else { return false }
        return overrides[item.key] ?? (item.id == highlighted?.id)
    }
}

/// Le titre d'un plan dans la liste des tâches, avec le glyphe de branche et le nom de la copie quand il a été lu dans
/// une autre copie de travail du dépôt (pas encore remonté). Le glyphe est libre : la couleur et l'icône codent déjà
/// l'état des phases et des tâches, l'orange les avertissements.
private struct PlanHeader: View {
    let title: String
    let copyName: String?

    var body: some View {
        HStack(spacing: 4) {
            if copyName != nil {
                Image(systemName: "arrow.triangle.branch")
            }
            Text(title)
                .lineLimit(1)
            if let copyName {
                Text("· \(copyName)")
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .help(copyName.map(Wording.copyHelp) ?? title)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(copyName.map { "\(title), \(Wording.copyHelp($0))" } ?? title)
    }
}

/// Les étapes d'une tâche : cochées, la suivante mise en avant (dans la prochaine tâche seulement), puis celles à
/// venir. Un clic ouvre le plan.
private struct StepList: View {
    @Environment(RoadmapTracker.self) private var tracker
    let item: PhaseTask
    let highlightsNext: Bool

    var body: some View {
        let next = highlightsNext ? item.task.nextStep?.line : nil
        VStack(alignment: .leading, spacing: 3) {
            ForEach(item.task.steps, id: \.line) { step in
                let isNext = step.line == next
                Button {
                    tracker.open(item.plan)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        StepIcon(isChecked: step.isChecked, isDeferred: step.isDeferred, isNext: isNext)
                        Text(Wording.stepLabel(step))
                            .font(isNext ? .caption.weight(.semibold) : .caption)
                            .lineLimit(2)
                            .foregroundStyle(isNext ? .primary : .secondary)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Ouvrir le plan")
            }
        }
    }
}

private struct StepIcon: View {
    let isChecked: Bool
    let isDeferred: Bool
    let isNext: Bool

    var body: some View {
        Group {
            if isChecked {
                Image(systemName: "checkmark").foregroundStyle(.green).accessibilityLabel("faite")
            } else if isDeferred {
                Image(systemName: "arrow.turn.down.right").foregroundStyle(.secondary).accessibilityLabel("reportée")
            } else if isNext {
                Image(systemName: "arrowtriangle.right.fill").foregroundStyle(Color.accentColor)
                    .accessibilityLabel("étape suivante")
            } else {
                Image(systemName: "circle").foregroundStyle(.secondary).accessibilityLabel("à faire")
            }
        }
        .font(.caption2.weight(.semibold))
        .frame(width: 12)
    }
}

private struct TaskIcon: View {
    let status: TaskStatus
    /// Toutes ses cases sont reportées : rien n'a été fait, la tâche est seulement sortie du travail.
    var isAllDeferred = false

    var body: some View {
        switch status {
        case .done where isAllDeferred:
            Image(systemName: "arrow.turn.down.right.circle").foregroundStyle(.secondary).accessibilityLabel("reportée")
        case .done:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("faite")
        case .inProgress:
            Image(systemName: "circle.lefthalf.filled").foregroundStyle(Color.accentColor).accessibilityLabel("en cours")
        case .todo:
            Image(systemName: "circle").foregroundStyle(.secondary).accessibilityLabel("à faire")
        }
    }
}

private struct Footer: View {
    @Environment(RoadmapTracker.self) private var tracker
    let roadmap: Roadmap

    var body: some View {
        let warnings = Presentation.warnings(roadmap)
            + (tracker.watchUnavailable ? ["Surveillance des fichiers indisponible : relecture chaque minute"] : [])
        // Les fiches de session : une lecture incomplète se dit sur chaque frise, jamais « rien ne t'attend ».
        let notices = tracker.model?.sessionsNotices ?? []
        VStack(alignment: .leading, spacing: 4) {
            if !notices.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(notices, id: \.self) { notice in
                        Label(notice, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2)
                    }
                }
                .foregroundStyle(Color.orange)
            }
            if !warnings.isEmpty {
                // L'orange ne vaut que pour les avertissements : `.secondary` se calcule à partir du style hérité.
                VStack(alignment: .leading, spacing: 2) {
                    Label("Lecture incomplète : l'avancement peut être faux", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.semibold))
                    ForEach(warnings, id: \.self) { warning in
                        Text(warning).font(.caption2)
                    }
                }
                .foregroundStyle(Color.orange)
            }
            HStack(spacing: 6) {
                Text(Wording.updated(roadmap.readAt))
                Spacer(minLength: 8)
                Text(roadmap.specURL.lastPathComponent)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }
}

private struct FailureView: View {
    @Environment(RoadmapTracker.self) private var tracker
    let failure: RoadmapFailure

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: failure == .noSpecChosen ? "map" : "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(failure == .noSpecChosen ? Color.secondary : Color.orange)
            Text(Wording.failure(failure))
                .multilineTextAlignment(.center)
            HStack {
                // Différés : ces actions ferment la fenêtre qui porte ces boutons.
                Button("Ne plus suivre") { Task { @MainActor in tracker.model?.remove(tracker) } }
                Button("Choisir une autre spec…") { Task { @MainActor in tracker.model?.replaceInteractively(tracker) } }
            }
            // Les attentes qu'elle porte encore (seule feuille de son dépôt) et son renvoi : une frise en échec ne les
            // tait pas.
            ForEach(tracker.model?.waits(for: tracker) ?? []) { wait in
                WaitBlock(wait: wait, now: tracker.model?.sessions.now ?? Date())
            }
            if let pointer = tracker.model?.waitPointer(for: tracker) {
                WaitPointerRow(pointer: pointer)
            }
            // Une lecture incomplète des fiches de session se dit aussi sur une frise en échec.
            ForEach(tracker.model?.sessionsNotices ?? [], id: \.self) { notice in
                Label(notice, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(Color.orange)
            }
        }
        .padding(24)
    }
}
