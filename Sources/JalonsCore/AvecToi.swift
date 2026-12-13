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
        var looseZones: [Int: [ParsedStep]] = [:]
        for step in plan.looseSteps { looseZones[step.zone, default: []].append(step) }
        let loose = looseZones.keys.sorted().map { looseZones[$0] ?? [] }
        return groups(zones: loose + plan.tasks.map(\.steps))
    }

    /// Les étapes « avec vous » d'une tâche dont la case n'est ni cochée ni reportée ; une étape compte une fois.
    public static func remaining(in task: ParsedTask) -> Int { count(groups(of: task.steps)) }

    public static func remaining(in plan: PlanFile) -> Int { count(groups(in: plan)) }

    /// La somme sur les plans de la phase, cases hors tâche comprises ; rien pour une phase cochée.
    public static func remaining(in phase: Phase) -> Int {
        phase.isChecked ? 0 : phase.plans.reduce(0) { $0 + remaining(in: $1) }
    }

    private static func count(_ groups: [StepGroup]) -> Int { groups.filter { $0.isWithYou && $0.isOpen }.count }
}
