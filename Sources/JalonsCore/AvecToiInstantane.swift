import Foundation
import JalonsSnapshot

/// Un groupe lu dans un instantané : le rang de son étape et ceux de ses passages, dans `TaskSnapshot.steps`.
public struct GroupeLu: Sendable, Equatable {
    public var etape: Int
    public var passages: [Int]

    public init(etape: Int, passages: [Int] = []) {
        self.etape = etape
        self.passages = passages
    }
}

/// Les règles « avec vous » et passages relues dans l'instantané (l'iPhone), à partir des champs que le Mac y pose par
/// `AvecToi` (phase 2 des bancs, décision D3). Les jumelles de `AvecToi` et de `Presentation` : un test de parité
/// compare chaque valeur à celle du Mac, comme `TaskSnapshot.progress` pour le camembert.
extension TaskSnapshot {
    /// Une case dont `passageOf` égale le rang de l'étape du groupe en cours se range dans ses passages ; toute autre case
    /// ouvre un groupe, y compris une case dont `passageOf` est égaré.
    public var groupes: [GroupeLu] {
        var result: [GroupeLu] = []
        for (rang, step) in steps.enumerated() {
            if let etape = step.passageOf, let dernier = result.last, etape == dernier.etape {
                result[result.count - 1].passages.append(rang)
            } else {
                result.append(GroupeLu(etape: rang))
            }
        }
        return result
    }

    /// Les groupes dont l'étape porte la marque et n'est ni faite ni reportée.
    public var resteAvecVous: Int {
        groupes.filter { groupe in
            guard let step = step(at: groupe.etape) else { return false }
            return step.withYou == true && step.state != .done && step.state != .deferred
        }.count
    }

    /// Les passages faits, sur les passages qui ne sont pas reportés.
    public func comptePassages(_ groupe: GroupeLu) -> (faits: Int, comptes: Int) {
        let etats = groupe.passages.compactMap { step(at: $0)?.state }
        return (etats.filter { $0 == .done }.count, etats.filter { $0 != .deferred }.count)
    }

    /// Les passages se montrent d'office dans la tâche suivante, quand le groupe contient l'étape suivante.
    public func passagesDepliesParDefaut(_ groupe: GroupeLu) -> Bool {
        isNext && ([groupe.etape] + groupe.passages).contains { step(at: $0)?.state == .next }
    }

    /// Dans un groupe déplié d'office, le premier passage ni fait ni reporté, qui porte le glyphe « étape suivante ».
    public func passageSuivant(_ groupe: GroupeLu) -> Int? {
        guard passagesDepliesParDefaut(groupe) else { return nil }
        return groupe.passages.first { rang in
            guard let state = step(at: rang)?.state else { return false }
            return state != .done && state != .deferred
        }
    }

    private func step(at rang: Int) -> StepSnapshot? { steps.indices.contains(rang) ? steps[rang] : nil }
}

extension PhaseSnapshot {
    /// Rien pour une phase cochée ; sinon les étapes avec vous des tâches de ses plans, plus leurs cases hors tâche.
    public var resteAvecVous: Int {
        guard state != .done else { return 0 }
        return plans.reduce(0) { total, plan in
            total + plan.tasks.reduce(0) { $0 + $1.resteAvecVous } + (plan.looseWithYou ?? 0)
        }
    }
}
