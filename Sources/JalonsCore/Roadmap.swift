import Foundation
import PlanParsing

/// Une case « Phase N : titre » de la feuille de route d'une spec.
public struct RoadmapEntry: Sendable, Equatable {
    public var number: Int
    public var title: String
    public var isChecked: Bool
    /// Ligne de la case, à partir de 1.
    public var line: Int
}

/// Ce que la spec dit d'elle-même : son titre et les cases de sa feuille de route.
public struct ParsedRoadmap: Sendable, Equatable {
    public var title: String?
    public var entries: [RoadmapEntry]
    /// Lignes des cases « Phase… » non retenues (« Phase 1.1 », numéro en double, case dans l'en-tête YAML).
    public var ignoredLines: [Int] = []
    /// Ligne d'ouverture d'un commentaire HTML jamais refermé : la suite de la spec n'a pas été lue.
    public var unclosedCommentLine: Int?
}

/// Un plan lu sur le disque.
public struct PlanFile: Sendable, Equatable {
    public var url: URL
    public var title: String?
    public var tasks: [ParsedTask]
    /// Cases hors de toute tâche.
    public var looseChecked: Int
    public var looseTotal: Int
    /// Cases reportées hors de toute tâche.
    public var looseDeferred = 0
    /// Les cases hors de toute tâche, reportées comprises, dans l'ordre du plan.
    public var looseSteps: [ParsedStep] = []
    /// La copie de travail où ce plan a été lu, quand ce n'est pas celle de la spec suivie (voir `RoadmapLoader`).
    public var copyName: String?

    /// Cases faites ou reportées : la version d'un plan qui en a le plus est la plus avancée.
    public var settledSteps: Int {
        looseChecked + looseDeferred + tasks.reduce(0) { $0 + $1.checked + $1.deferred }
    }
}

/// Une phase : sa case dans la feuille de route et les plans qui la détaillent.
public struct Phase: Sendable, Equatable, Identifiable {
    public var number: Int
    public var title: String
    public var isChecked: Bool
    public var plans: [PlanFile]
    /// Plans présents mais illisibles : signalés, jamais comptés comme vides.
    public var unreadablePlans: [URL]

    public var id: Int { number }
}

/// Une spec à feuille de route, reconnue par son nom ou par celui de l'un de ses plans : ce que le rattachement des
/// attentes cherche dans le premier message d'une session.
public struct SpecSignature: Sendable, Equatable {
    public var specName: String
    public var planNames: Set<String>

    public init(specName: String, planNames: Set<String>) {
        self.specName = specName
        self.planNames = planNames
    }
}

/// Une feuille de route lue : la spec, ses phases et l'heure de la lecture.
public struct Roadmap: Sendable, Equatable {
    public var title: String
    public var specURL: URL
    public var phases: [Phase]
    /// Le dossier des plans existe mais n'a pas pu être lu.
    public var plansDirectoryUnreadable: Bool
    /// Plans du dossier qu'aucune phase ne réclame : nom sans « phase-N », ou numéro absent de la feuille de route.
    public var unattachedPlans: [URL] = []
    /// Lignes des cases « Phase… » de la spec qui n'ont pas été retenues.
    public var ignoredBoxLines: [Int] = []
    /// Ligne d'ouverture d'un commentaire HTML jamais refermé dans la spec.
    public var unclosedCommentLine: Int?
    public var readAt: Date
    /// Plans sans sujet que plusieurs feuilles de route du dossier peuvent réclamer : signalés, jamais comptés.
    public var ambiguousPlans: [URL] = []
    /// Les autres specs à feuille de route du dossier des specs, avec leurs plans.
    public var siblingRoadmaps: [SpecSignature] = []

    /// Les noms des plans de cette spec : ceux des phases, illisibles compris, et ceux qu'aucune phase ne réclame.
    public var planNames: Set<String> {
        Set(phases.flatMap { $0.plans.map(\.url.lastPathComponent) + $0.unreadablePlans.map(\.lastPathComponent) }
            + unattachedPlans.map(\.lastPathComponent))
    }
}

/// Pourquoi il n'y a pas de feuille de route à montrer. Une erreur n'est jamais présentée comme un 0 %.
public enum RoadmapFailure: Sendable, Equatable {
    case noSpecChosen
    case specUnreadable(URL)
    case noPhases(URL)
}

public enum RoadmapState: Sendable, Equatable {
    case loaded(Roadmap)
    case failed(RoadmapFailure)

    /// La feuille de route lue ; nil en cas d'échec.
    public var roadmap: Roadmap? {
        if case .loaded(let roadmap) = self { return roadmap }
        return nil
    }
}
