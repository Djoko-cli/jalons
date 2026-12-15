import Foundation
import PlanParsing

/// Une étape (case sans retrait) et ses passages (les cases en retrait qui la suivent).
public struct StepGroup: Sendable, Equatable {
    public var step: ParsedStep
    public var passages: [ParsedStep]

    public init(step: ParsedStep, passages: [ParsedStep] = []) {
        self.step = step
        self.passages = passages
    }

    /// L'étape est « avec vous » quand sa case ou l'un de ses passages porte le marqueur.
    public var isWithYou: Bool {
        AvecToi.isMarked(step.text) || passages.contains { AvecToi.isMarked($0.text) }
    }

    /// Passages cochés.
    public var checkedPassages: Int { passages.filter { $0.isChecked && !$0.isDeferred }.count }

    /// Passages non reportés.
    public var totalPassages: Int { passages.filter { !$0.isDeferred }.count }

    /// La case de l'étape n'est ni cochée ni reportée.
    public var isOpen: Bool { !step.isChecked && !step.isDeferred }
}

/// Les règles « avec vous » et passages, en fonctions pures (spec des bancs, § 1 à 3). Elles lisent la liste à plat des
/// étapes : aucun compte du reste de l'app n'en dépend.
public enum AvecToi {
    /// Le nom du marqueur, entre parenthèses dans le texte d'une case.
    public static let name = "Djoko"

    /// Le texte contient `(Djoko` suivi aussitôt d'une parenthèse fermante, d'une virgule ou d'une espace. `(Djoko-cli`,
    /// `(Djokovic` et `(djoko)` n'en sont pas.
    public static func isMarked(_ text: String) -> Bool {
        let needle = "(" + name
        var rest = text[...]
        while let found = rest.range(of: needle) {
            if let next = rest[found.upperBound...].first, next == ")" || next == "," || next == " " { return true }
            rest = rest[found.upperBound...]
        }
        return false
    }

    /// Les groupes d'une suite de zones (une tâche, ou un bloc de cases hors tâche) : un titre de tâche remet à zéro.
    public static func groups(zones: [[ParsedStep]]) -> [StepGroup] {
        var result: [StepGroup] = []
        var current: Int?
        for zone in zones {
            current = nil
            for step in zone {
                if step.isIndented, let index = current {
                    result[index].passages.append(step)
                } else {
                    result.append(StepGroup(step: step))
                    current = step.isIndented ? nil : result.count - 1
                }
            }
        }
        return result
    }

    public static func groups(of steps: [ParsedStep]) -> [StepGroup] { groups(zones: [steps]) }

    /// Les groupes d'un plan : chaque tâche est une zone, et les cases hors tâche se coupent à chaque titre de niveau 1 à 3.
    public static func groups(in plan: PlanFile) -> [StepGroup] {
        groups(zones: looseZones(of: plan) + plan.tasks.map(\.steps))
    }

    /// Les zones de cases hors tâche d'un plan, dans l'ordre : une par bloc qu'un titre de niveau 1 à 3 coupe.
    private static func looseZones(of plan: PlanFile) -> [[ParsedStep]] {
        var zones: [Int: [ParsedStep]] = [:]
        for step in plan.looseSteps { zones[step.zone, default: []].append(step) }
        return zones.keys.sorted().map { zones[$0] ?? [] }
    }

    /// Les étapes « avec vous » d'une tâche dont la case n'est ni cochée ni reportée ; une étape compte une fois.
    public static func remaining(in task: ParsedTask) -> Int { count(groups(of: task.steps)) }

    public static func remaining(in plan: PlanFile) -> Int { count(groups(in: plan)) }

    /// La somme sur les plans de la phase, cases hors tâche comprises ; rien pour une phase cochée.
    public static func remaining(in phase: Phase) -> Int {
        phase.isChecked ? 0 : phase.plans.reduce(0) { $0 + remaining(in: $1) }
    }

    /// Ce que l'instantané porte pour chaque case, dans l'ordre des étapes (phase 2 des bancs, décision D2) : la marque
    /// sur l'étape d'un groupe avec vous (`true`, jamais `false`), et pour un passage le rang de son étape dans la liste.
    /// Les groupes se suivent dans l'ordre des cases, chaque case dans un seul groupe : la liste rendue a une paire par
    /// case, dans l'ordre de `steps`.
    public static func snapshotMarks(of steps: [ParsedStep]) -> [(withYou: Bool?, passageOf: Int?)] {
        var marks: [(withYou: Bool?, passageOf: Int?)] = []
        for group in groups(of: steps) {
            let rank = marks.count
            marks.append((group.isWithYou ? true : nil, nil))
            marks.append(contentsOf: group.passages.map { _ in (nil, rank) })
        }
        return marks
    }

    /// Les étapes avec vous des seules cases hors tâche : `remaining(in plan:)` sans ses tâches (décision D1).
    public static func remainingLoose(in plan: PlanFile) -> Int { count(groups(zones: looseZones(of: plan))) }

    private static func count(_ groups: [StepGroup]) -> Int { groups.filter { $0.isWithYou && $0.isOpen }.count }
}
