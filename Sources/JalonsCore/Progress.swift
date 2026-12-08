import Foundation
import JalonsSnapshot
import PlanParsing

public enum TaskStatus: Sendable, Equatable {
    case done, inProgress, todo
}

/// L'état d'une phase dans la frise : finie (cochée), en cours (`Roadmap.status(of:)` : la courante et toute phase
/// entamée, plusieurs à la fois), à venir.
public enum PhaseStatus: Sendable, Equatable {
    case done, current, upcoming
}

extension ParsedTask {
    /// Faite quand toutes ses cases à faire sont cochées (les cases reportées ne comptent pas, mais une tâche dont toutes
    /// les cases sont reportées est faite) ; en cours dès la première case cochée.
    public var status: TaskStatus {
        if checked == total && total + deferred > 0 { return .done }
        return checked > 0 ? .inProgress : .todo
    }

    /// La part des cases à faire déjà cochées, de 0 à 1 : 0,9 pour « 9/10 ». Les cases reportées n'y entrent pas, comme
    /// dans le compteur de la tâche (`Wording.taskCount`) et l'avancement des phases ; 0 sans case à faire, y compris pour
    /// une tâche toute reportée (faite, elle a son propre glyphe ; une phase toute reportée vaut 1, elle). C'est le
    /// remplissage du camembert d'une tâche en cours, dans la frise.
    public var progress: Double { total > 0 ? Double(checked) / Double(total) : 0 }

    /// La première case ni cochée ni reportée de la tâche.
    public var nextStep: ParsedStep? { steps.first { !$0.isChecked && !$0.isDeferred } }
}

extension TaskSnapshot {
    /// La part du camembert d'une tâche lue dans un instantané (l'iPhone) : ses étapes faites, sur ses étapes qui ne sont
    /// pas reportées. L'instantané porte toutes les étapes, si bien qu'elle égale `ParsedTask.progress` du Mac ; 0 sans
    /// étape à faire.
    public var progress: Double {
        let aFaire = steps.filter { $0.state != .deferred }.count
        return aFaire > 0 ? Double(steps.filter { $0.state == .done }.count) / Double(aFaire) : 0
    }
}

/// Une tâche d'une phase, avec le plan qui la contient (pour l'ouvrir) et son titre (quand la phase a plusieurs plans).
public struct PhaseTask: Sendable, Equatable, Identifiable {
    public var plan: URL
    public var planTitle: String
    public var task: ParsedTask
    /// Rang de ce numéro de tâche dans le plan : 0, ou 1 pour une deuxième « Tâche 3 », etc.
    public var occurrence = 0
    /// La copie de travail où son plan a été lu, quand ce n'est pas celle de la spec suivie.
    public var copyName: String?

    public var id: String { "\(plan.path)#\(task.line)" }
    /// La même tâche d'une lecture à l'autre, même quand des lignes s'insèrent au-dessus d'elle dans le plan ou que la
    /// version retenue passe d'une copie de travail à une autre : le nom du fichier, pas son chemin.
    public var key: String { "\(plan.lastPathComponent)#tâche-\(task.number)-\(occurrence)" }
}

extension Phase {
    /// Cases cochées et cases en tout, dans tous les plans de la phase (tâches et cases isolées).
    public var steps: (checked: Int, total: Int) {
        var checked = 0
        var total = 0
        for plan in plans {
            checked += plan.looseChecked
            total += plan.looseTotal
            for task in plan.tasks {
                checked += task.checked
                total += task.total
            }
        }
        return (checked, total)
    }

    /// Cases reportées (`- [-]`) des plans de la phase, dans les tâches et hors : hors de `steps`, ni faites ni à faire.
    public var deferredSteps: Int {
        plans.reduce(0) { sum, plan in sum + plan.looseDeferred + plan.tasks.reduce(0) { $0 + $1.deferred } }
    }

    /// 1 si la phase est cochée dans la feuille de route ; sinon la part des cases cochées de ses plans, cases reportées
    /// mises à part (1 s'il ne reste que des cases reportées, 0 sans plan).
    public var progress: Double {
        if isChecked { return 1 }
        let steps = steps
        if steps.total > 0 { return Double(steps.checked) / Double(steps.total) }
        return deferredSteps > 0 ? 1 : 0
    }

    public var hasPlan: Bool { !plans.isEmpty }

    public var tasks: [PhaseTask] {
        plans.flatMap { plan in
            var seen: [Int: Int] = [:]
            return plan.tasks.map { task in
                defer { seen[task.number, default: 0] += 1 }
                return PhaseTask(plan: plan.url, planTitle: plan.title ?? plan.url.deletingPathExtension().lastPathComponent,
                                 task: task, occurrence: seen[task.number] ?? 0, copyName: plan.copyName)
            }
        }
    }

    /// La première tâche qui a des cases et ne les a pas toutes cochées (une tâche sans case n'est jamais « la suivante »).
    public var nextTask: PhaseTask? { tasks.first { $0.task.total > 0 && $0.task.status != .done } }

    /// Plans lus mais sans aucune case (une case reportée en est une) : l'avancement ne s'y mesure pas.
    public var plansWithoutSteps: [URL] {
        plans.filter { plan in
            plan.looseTotal + plan.looseDeferred + plan.tasks.reduce(0) { $0 + $1.total + $1.deferred } == 0
        }.map(\.url)
    }

    /// Des plans, mais aucune case, même reportée.
    public var hasPlanWithoutAnyBox: Bool { hasPlan && steps.total == 0 && deferredSteps == 0 }

    /// Faux si un plan de la phase (ou le dossier des plans) est illisible, ou si ses plans n'ont aucune case :
    /// son pourcentage ne veut alors rien dire. Une phase cochée reste mesurable (100 %).
    public func isMeasurable(in roadmap: Roadmap) -> Bool {
        if isChecked { return true }
        if !unreadablePlans.isEmpty || roadmap.plansDirectoryUnreadable { return false }
        return !hasPlanWithoutAnyBox
    }

    /// Toutes les cases à faire des plans sont cochées (il peut rester des cases reportées), mais la phase ne l'est pas
    /// encore dans la feuille de route.
    public var awaitsSignOff: Bool {
        let steps = steps
        return !isChecked && steps.total + deferredSteps > 0 && steps.checked == steps.total
    }
}

extension Roadmap {
    /// La moyenne des phases : chaque phase pèse pareil.
    public var progress: Double {
        phases.isEmpty ? 0 : phases.reduce(0) { $0 + $1.progress } / Double(phases.count)
    }

    /// La phase courante : la première non cochée, dans l'ordre de la feuille de route. Le résumé, l'icône, le menu et le
    /// widget rond la suivent, même quand une phase entamée plus loin est en cours avec elle.
    public var currentPhase: Phase? { phases.first { !$0.isChecked } }

    public var isFinished: Bool { !phases.isEmpty && currentPhase == nil }

    public var doneCount: Int { phases.filter(\.isChecked).count }

    /// En cours : la courante, même à 0 %, et toute phase non cochée déjà entamée (une case cochée dans ses plans, ou
    /// « à valider »), même quand une phase précédente n'est pas finie. Plusieurs phases peuvent être en cours à la fois ;
    /// la première est toujours la courante. Choix de Djoko, 08/12/2026 : les phases en cours sont à égalité dans la
    /// frise (anneau, cadre, titre en gras, dépliées d'office).
    public func status(of phase: Phase) -> PhaseStatus {
        if phase.isChecked { return .done }
        return phase.number == currentPhase?.number || phase.progress > 0 ? .current : .upcoming
    }

    /// Un dossier ou un plan n'a pas pu être lu : à signaler, l'avancement montré peut être faux.
    public var hasReadProblems: Bool {
        plansDirectoryUnreadable || phases.contains { !$0.unreadablePlans.isEmpty }
    }

    /// Une lecture incomplète : erreur de lecture, plan non rattaché, à rattacher ou sans case, case « Phase » ignorée,
    /// commentaire jamais refermé.
    public var hasWarnings: Bool {
        hasReadProblems || !unattachedPlans.isEmpty || !ambiguousPlans.isEmpty || !ignoredBoxLines.isEmpty
            || unclosedCommentLine != nil
            || phases.contains { !$0.isChecked && !$0.plansWithoutSteps.isEmpty }
    }
}
