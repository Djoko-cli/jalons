import AppKit
import JalonsCore
import JalonsSignes
import JalonsSnapshot
import SwiftUI

/// La frise verticale : l'en-tête (titre, avancement global, nombre d'attentes), puis ce qui défile (les attentes de la
/// feuille, repliables, et une ligne par phase reliée aux autres par un rail, les tâches de la phase en cours dépliées,
/// avec les étapes de sa prochaine tâche), et l'heure de la dernière lecture.
struct TimelineView: View {
    @Environment(RoadmapTracker.self) private var tracker

    var body: some View {
        let waits = tracker.model?.waits(for: tracker) ?? []
        let now = tracker.model?.sessions.now ?? Date()
        // Calé en haut : si l'en-tête et le pied ne tenaient pas, c'est le bas qui manquerait, jamais le titre.
        ZStack(alignment: .top) {
            TimelineBackground()
            switch tracker.state {
            case .loaded(let roadmap):
                RoadmapTimeline(roadmap: roadmap, waits: waits, now: now)
                    .id(roadmap.specURL)
            case .failed(let failure):
                FailureView(failure: failure, waits: waits, now: now)
            }
        }
        .frame(minWidth: 280, idealWidth: 360, minHeight: 240, idealHeight: 660, alignment: .top)
    }
}

/// Visible des tests, qui mesurent la hauteur dont elle a besoin (`TimelineLayoutTests`).
struct RoadmapTimeline: View {
    @Environment(RoadmapTracker.self) private var tracker
    let roadmap: Roadmap
    /// Les sessions qui attendent Djoko sur cette feuille : dans l'en-tête (feuille entière) ou sur un plan.
    let waits: [Wait]
    let now: Date
    /// Les phases dépliées ou repliées à la main ; sinon la phase en cours, et celles qui portent une attente.
    @State private var overrides: [Int: Bool] = [:]

    /// Les attentes de la feuille entière : leur nombre dans l'en-tête, leurs cartes en haut de la zone qui défile.
    private var sheetWaits: [Wait] { waits.filter { $0.plan == nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // macOS réserve déjà la hauteur de la barre de titre : une petite marge suffit sous ses boutons.
            Header(roadmap: roadmap, waits: sheetWaits)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            Divider().opacity(0.5)
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if !sheetWaits.isEmpty, !tracker.areWaitsFolded {
                            WaitList(waits: sheetWaits, now: now)
                                .padding(.horizontal, 16)
                                .padding(.top, 12)
                                .id(WaitList.anchor)
                        }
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
                }
                // Dépliées alors qu'on lisait plus bas, les attentes viennent sous les yeux.
                .onChange(of: tracker.areWaitsFolded) { _, areFolded in
                    if !areFolded { reader.scrollTo(WaitList.anchor, anchor: .top) }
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
            ?? Presentation.unfoldsByDefault(phase, in: roadmap, hasWaits: !Presentation.waits(waits, in: phase).isEmpty)
    }
}

/// Une attente sur la frise, en violet (le seul canal libre) : le glyphe et l'âge, le titre de la session puis la
/// question, ou pour une relecture le titre de la session seul ; le titre entier en bulle d'aide. Un clic ouvre l'app
/// Claude.
private struct WaitBlock: View {
    let wait: Wait
    let now: Date

    private var waitSign: Signe { Signes.attente([SnapshotBuilder.kind(of: wait)]) ?? Signes.attente([.question])! }

    var body: some View {
        Button {
            ClaudeApp.open()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label(Presentation.waitHeadline(wait, now: now), systemImage: waitSign.glyphe)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(waitSign.teinte.couleur)
                if let session = Presentation.waitSessionLine(wait) {
                    Text(session)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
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

/// Les attentes de la feuille entière, en haut de la zone qui défile : dans une fenêtre trop basse pour elles, elles
/// défilent, au lieu de pousser le titre et le pied hors du cadre.
private struct WaitList: View {
    static let anchor = "attentes"
    let waits: [Wait]
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(waits) { wait in WaitBlock(wait: wait, now: now) }
        }
    }
}

/// Le bouton qui replie ou déplie les attentes de la feuille entière : leur signe, leur nombre et un chevron. Repliées,
/// c'est ce qu'il en reste ; une fenêtre étroite n'en garde que le chiffre.
private struct WaitsFoldButton: View {
    @Environment(RoadmapTracker.self) private var tracker
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let waits: [Wait]

    private var sign: Signe { Signes.attente(waits.map { SnapshotBuilder.kind(of: $0) }) ?? Signes.attente([.question])! }
    private var count: String { Wording.waitingSessions(waits.count) ?? "" }

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { tracker.toggleWaits() }
        } label: {
            ViewThatFits(in: .horizontal) {
                label(count)
                label("\(waits.count)")
            }
        }
        .buttonStyle(.plain)
        .help(tracker.areWaitsFolded ? "Afficher les attentes" : "Masquer les attentes")
        .accessibilityLabel(count)
        .accessibilityValue(tracker.areWaitsFolded ? "repliées" : "dépliées")
    }

    private func label(_ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: sign.glyphe)
            Text(text).lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .rotationEffect(.degrees(tracker.areWaitsFolded ? 0 : 90))
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(sign.teinte.couleur)
        .padding(.vertical, 3)
        .padding(.horizontal, 8)
        .background(sign.teinte.couleur.opacity(0.12), in: Capsule())
        .contentShape(Capsule())
    }
}

private struct Header: View {
    @Environment(RoadmapTracker.self) private var tracker
    let roadmap: Roadmap
    /// Les attentes de la feuille entière.
    let waits: [Wait]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(roadmap.title)
                .font(.headline)
                .lineLimit(2)
            HStack(spacing: 8) {
                BarreDAvancement(avancement: roadmap.progress, finie: roadmap.isFinished)
                Text(Wording.percent(roadmap.progress))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Text(roadmap.isFinished ? "Toutes les phases sont terminées"
                     : Wording.phasesDone(roadmap.doneCount, of: roadmap.phases.count))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !waits.isEmpty {
                    Spacer(minLength: 0)
                    WaitsFoldButton(waits: waits)
                }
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
            tracker.model?.trackers.first { $0.path == pointer.homePath }?.revealPanel()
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
            PhaseRail(status: status, progress: phase.progress, isFirst: isFirst, isLast: isLast,
                 upperDone: upperDone, lowerDone: phase.isChecked)
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    if canExpand { toggle() }
                } label: {
                    HStack(alignment: .center, spacing: 6) {
                        VStack(alignment: .leading, spacing: 1) {
                            NumeroDePhase(phase.number, reste: phase.isChecked ? 0 : AvecToi.remaining(in: phase))
                            Text(phase.title.isEmpty ? "Phase \(phase.number)" : Wording.capitalizedFirst(phase.title))
                                .font(status == .current ? .body.weight(.semibold) : .body)
                                .foregroundStyle(status == .upcoming ? .secondary : .primary)
                        }
                        Spacer(minLength: 8)
                        if let sign = Signes.attente(waits.map { SnapshotBuilder.kind(of: $0) }) {
                            Image(systemName: sign.glyphe)
                                .font(.caption)
                                .foregroundStyle(sign.teinte.couleur)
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
private struct PhaseRail: View {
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
            NoeudDePhase(SnapshotBuilder.phaseState(status), avancement: progress)
                .frame(width: 22, height: 22)
                .accessibilityLabel(status == .done ? "terminée" : status == .current ? "en cours" : "à venir")
            Rectangle()
                .fill(isLast ? Color.clear : lineColor(done: lowerDone))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 22)
    }

    private func lineColor(done: Bool) -> Color { Rail.couleur(fait: done) }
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
    /// Les passages dépliés ou repliés à la main, par tâche et ligne de l'étape (voir `StepList.passagesKey`).
    @State private var passageOverrides: [String: Bool] = [:]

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
                            IconeDeTache(SnapshotBuilder.taskState(total: item.task.total, deferred: item.task.deferred,
                                                                   status: item.task.status),
                                         part: item.task.progress)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(Wording.taskLabel(item.task))
                                    .font(.callout)
                                    .lineLimit(2)
                                    .foregroundStyle(item.task.status == .done ? .secondary : .primary)
                                if case let remaining = AvecToi.remaining(in: item.task), remaining > 0 {
                                    CompteAvecVous(remaining)
                                }
                            }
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
                    StepList(item: item, highlightsNext: item.id == highlighted?.id, passageOverrides: $passageOverrides)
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
                Label("Plan illisible : \(url.lastPathComponent)", systemImage: Signes.avertissement.glyphe)
                    .font(.caption)
                    .foregroundStyle(Signes.avertissement.teinte.couleur)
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
                Image(systemName: Signes.copie.glyphe)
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
/// venir. Une étape à passages porte son « k/n » et son chevron, qui montre ou cache ses passages. Un clic sur une
/// ligne ouvre le plan.
private struct StepList: View {
    @Environment(RoadmapTracker.self) private var tracker
    let item: PhaseTask
    let highlightsNext: Bool
    /// Les passages dépliés ou repliés à la main : un clic l'emporte sur la règle par défaut.
    @Binding var passageOverrides: [String: Bool]

    var body: some View {
        let next = highlightsNext ? item.task.nextStep?.line : nil
        VStack(alignment: .leading, spacing: 3) {
            let groups = AvecToi.groups(of: item.task.steps)
            let keys = Presentation.passagesKeys(taskKey: item.key, groups: groups)
            ForEach(Array(groups.enumerated()), id: \.element.step.line) { rank, group in
                stepRow(group, key: keys[rank], isNext: group.step.line == next)
                if !group.passages.isEmpty, isShown(group, key: keys[rank], next: next) {
                    passages(of: group, next: next)
                }
            }
        }
    }

    private func isShown(_ group: StepGroup, key: String, next: Int?) -> Bool {
        passageOverrides[key] ?? Presentation.passagesUnfoldByDefault(group, nextLine: next)
    }

    private func stepRow(_ group: StepGroup, key: String, isNext: Bool) -> some View {
        let step = group.step
        let next = highlightsNext ? item.task.nextStep?.line : nil
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Button {
                tracker.open(item.plan)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    IconeDEtape(SnapshotBuilder.stepState(isChecked: step.isChecked, isDeferred: step.isDeferred,
                                                          isNext: isNext))
                    Text(Wording.stepLabel(step))
                        .font(isNext ? .caption.weight(.semibold) : .caption)
                        .lineLimit(2)
                        .foregroundStyle(isNext ? .primary : .secondary)
                    Spacer(minLength: 0)
                    if group.isWithYou { MarqueAvecVous() }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Ouvrir le plan")
            if !group.passages.isEmpty {
                let shown = isShown(group, key: key, next: next)
                if group.totalPassages > 0 {
                    Text(Wording.passageCount(checked: group.checkedPassages, total: group.totalPassages))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(group.isWithYou ? Signes.avecToi.teinte.couleur : Color.secondary)
                        .accessibilityLabel(Wording.passageCountSpoken(checked: group.checkedPassages,
                                                                       total: group.totalPassages))
                }
                Button {
                    passageOverrides[key] = !shown
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(shown ? 90 : 0))
                        .frame(minWidth: 24, minHeight: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(shown ? "Masquer les passages" : "Afficher les passages")
                .accessibilityLabel("Passages de \(Wording.stepLabel(step))")
                .accessibilityValue(shown ? "dépliés" : "repliés")
            }
        }
    }

    /// Les passages en retrait sous leur étape, avec un filet à leur gauche : rose pour une étape avec vous.
    private func passages(of group: StepGroup, next: Int?) -> some View {
        let nextPassage = Presentation.passagesUnfoldByDefault(group, nextLine: next)
            ? Presentation.nextPassageLine(in: group) : nil
        let filet = group.isWithYou ? Signes.avecToi.teinte.couleur : Color.secondary.opacity(0.35)
        return HStack(alignment: .top, spacing: 8) {
            Rectangle()
                .fill(filet)
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(group.passages, id: \.line) { passage in
                    let isNext = passage.line == nextPassage
                    Button {
                        tracker.open(item.plan)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            IconeDEtape(SnapshotBuilder.stepState(isChecked: passage.isChecked,
                                                                  isDeferred: passage.isDeferred, isNext: isNext))
                            Text(Wording.stepLabel(passage))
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
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 6)
    }
}

private struct Footer: View {
    @Environment(RoadmapTracker.self) private var tracker
    let roadmap: Roadmap

    var body: some View {
        let warnings = Presentation.warnings(roadmap)
            + (tracker.watchUnavailable ? [Wording.timelineWatchUnavailable] : [])
        // Les fiches de session : une lecture incomplète se dit sur chaque frise, jamais « rien ne vous attend ».
        let notices = tracker.model?.sessionsNotices ?? []
        VStack(alignment: .leading, spacing: 4) {
            if !notices.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(notices, id: \.self) { notice in
                        Label(notice, systemImage: Signes.avertissement.glyphe)
                            .font(.caption2)
                    }
                }
                .foregroundStyle(Signes.avertissement.teinte.couleur)
            }
            if !warnings.isEmpty {
                // L'orange ne vaut que pour les avertissements : `.secondary` se calcule à partir du style hérité.
                VStack(alignment: .leading, spacing: 2) {
                    Label("Lecture incomplète : l'avancement peut être faux", systemImage: Signes.avertissement.glyphe)
                        .font(.caption.weight(.semibold))
                    ForEach(warnings, id: \.self) { warning in
                        Text(warning).font(.caption2)
                    }
                }
                .foregroundStyle(Signes.avertissement.teinte.couleur)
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

/// Une frise dont la spec ne se lit pas : ce qui manque, et de quoi en sortir. Trop haute pour la fenêtre, elle défile.
/// Visible des tests, comme `RoadmapTimeline`.
struct FailureView: View {
    @Environment(RoadmapTracker.self) private var tracker
    let failure: RoadmapFailure
    let waits: [Wait]
    let now: Date

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var content: some View {
        VStack(spacing: 12) {
            Image(systemName: failure == .noSpecChosen ? "map" : Signes.avertissement.glyphe)
                .font(.largeTitle)
                .foregroundStyle(failure == .noSpecChosen ? Teinte.discret.couleur : Signes.avertissement.teinte.couleur)
            Text(Wording.failure(failure))
                .multilineTextAlignment(.center)
            HStack {
                // Différés : ces actions ferment la fenêtre qui porte ces boutons.
                Button("Ne plus suivre") { Task { @MainActor in tracker.model?.remove(tracker) } }
                Button("Choisir une autre spec…") { Task { @MainActor in tracker.model?.replaceInteractively(tracker) } }
            }
            // Les attentes qu'elle porte encore (seule feuille de son dépôt) et son renvoi : une frise en échec ne les
            // tait pas.
            if !waits.isEmpty {
                WaitsFoldButton(waits: waits)
                if !tracker.areWaitsFolded { WaitList(waits: waits, now: now) }
            }
            if let pointer = tracker.model?.waitPointer(for: tracker) {
                WaitPointerRow(pointer: pointer)
            }
            // Une lecture incomplète des fiches de session se dit aussi sur une frise en échec.
            ForEach(tracker.model?.sessionsNotices ?? [], id: \.self) { notice in
                Label(notice, systemImage: Signes.avertissement.glyphe)
                    .font(.caption2)
                    .foregroundStyle(Signes.avertissement.teinte.couleur)
            }
        }
        .padding(24)
    }
}
