import Foundation
import PlanParsing

/// Lit une feuille de route complète : la spec, puis les plans de chaque phase (lecteur de plans d'Orchestre).
///
/// Les plans se lisent aussi dans les autres copies de travail du dépôt (`git worktree`), où un plan avance souvent
/// avant de remonter : pour chaque fichier, la version qui a le plus de cases faites ou reportées l'emporte (à égalité,
/// celle de la spec suivie), et un plan qui n'existe que dans une autre copie rejoint sa phase. Ces copies n'ajoutent
/// ni avertissement ni plan non rattaché, et un plan illisible de la spec suivie reste signalé comme tel.
///
/// Un dossier `plans/` peut servir plusieurs specs : chaque plan va à sa spec (`PlanOwnership`), d'après les specs de son
/// propre dossier (celui de sa copie). Les plans des autres specs ne sont ni comptés ni signalés ; un plan sans sujet
/// que plusieurs feuilles de route peuvent réclamer est signalé « à rattacher », jamais compté.
public enum RoadmapLoader {
    public static func load(specURL: URL?, now: Date = Date(), fileManager: FileManager = .default) -> RoadmapState {
        guard let specURL else { return .failed(.noSpecChosen) }
        guard let text = readText(specURL) else { return .failed(.specUnreadable(specURL)) }
        let parsed = RoadmapParser.parse(text)
        guard !parsed.entries.isEmpty else { return .failed(.noPhases(specURL)) }

        let specName = specURL.lastPathComponent
        let specs = withFollowed(specName, PlanLocator.specs(in: specURL.deletingLastPathComponent(),
                                                             fileManager: fileManager) ?? [])
        var byPhase: [Int: [URL]] = [:]
        var unattached: [URL] = []
        var ambiguous: [URL] = []
        var foreign: [String: Set<String>] = [:]
        var directoryUnreadable = false
        let sources = PlanLocator.sources(forSpec: specURL, fileManager: fileManager)
        switch PlanLocator.plans(in: sources.directory, fileManager: fileManager) {
        case .found(let found, let others):
            for (number, urls) in found {
                for url in urls {
                    switch share(of: url, specs: specs, followed: specName) {
                    case .mine: byPhase[number, default: []].append(url)
                    case .ambiguous: ambiguous.append(url)
                    case .other(let owner): if let owner { foreign[owner, default: []].insert(url.lastPathComponent) }
                    }
                }
            }
            for url in others {
                switch share(of: url, specs: specs, followed: specName) {
                case .mine: unattached.append(url)
                case .ambiguous: ambiguous.append(url)
                case .other(let owner): if let owner { foreign[owner, default: []].insert(url.lastPathComponent) }
                }
            }
        case .missing: break
        case .unreadable: directoryUnreadable = true
        }
        // Un plan « phase-9 » sans phase 9 dans la feuille de route n'est rattaché à rien.
        let known = Set(parsed.entries.map(\.number))
        for (number, urls) in byPhase where !known.contains(number) { unattached += urls }
        unattached.sort { $0.lastPathComponent < $1.lastPathComponent }
        ambiguous.sort { $0.lastPathComponent < $1.lastPathComponent }

        // Les versions des autres copies, par phase connue puis par nom de fichier, dans l'ordre des copies ; chaque plan
        // y trouve sa spec parmi celles de sa copie (une spec peut y être née).
        var elsewhere: [Int: [String: [(url: URL, copy: String)]]] = [:]
        // Les autres specs à feuille de route : celles du dossier de la spec suivie d'abord, puis celles nées dans une autre
        // copie, qu'une session de cette copie peut citer (relecture finale du 08/12/2026).
        var siblingNames = specs.filter { $0.hasRoadmap && $0.name != specName }.map(\.name)
        for copy in sources.otherCopies {
            let copySpecs = withFollowed(specName, copy.specsDirectory.flatMap {
                PlanLocator.specs(in: $0, fileManager: fileManager)
            } ?? specs)
            for entry in copySpecs where entry.hasRoadmap && entry.name != specName && !siblingNames.contains(entry.name) {
                siblingNames.append(entry.name)
            }
            guard case .found(let found, let others) = PlanLocator.plans(in: copy.directory, fileManager: fileManager) else {
                continue
            }
            for (number, urls) in found {
                for url in urls {
                    switch share(of: url, specs: copySpecs, followed: specName) {
                    case .mine where known.contains(number):
                        elsewhere[number, default: [:]][url.lastPathComponent, default: []].append((url, copy.name))
                    case .other(let owner?): foreign[owner, default: []].insert(url.lastPathComponent)
                    default: break
                    }
                }
            }
            for url in others {
                if case .other(let owner?) = share(of: url, specs: copySpecs, followed: specName) {
                    foreign[owner, default: []].insert(url.lastPathComponent)
                }
            }
        }

        let phases = parsed.entries.map { entry -> Phase in
            var plans: [PlanFile] = []
            var unreadable: [URL] = []
            var versions = elsewhere[entry.number] ?? [:]
            for url in byPhase[entry.number] ?? [] {
                let others = versions.removeValue(forKey: url.lastPathComponent) ?? []
                guard let plan = readPlan(url, copy: nil) else {
                    unreadable.append(url)
                    continue
                }
                plans.append(mostAdvanced([plan] + others.compactMap { readPlan($0.url, copy: $0.copy) }))
            }
            for (_, others) in versions {
                let readable = others.compactMap { readPlan($0.url, copy: $0.copy) }
                if !readable.isEmpty { plans.append(mostAdvanced(readable)) }
            }
            plans.sort { $0.url.lastPathComponent < $1.url.lastPathComponent }
            return Phase(number: entry.number, title: entry.title, isChecked: entry.isChecked,
                         plans: plans, unreadablePlans: unreadable)
        }
        let siblings = siblingNames.map { SpecSignature(specName: $0, planNames: foreign[$0] ?? []) }
        return .loaded(Roadmap(title: parsed.title ?? specURL.deletingPathExtension().lastPathComponent,
                               specURL: specURL, phases: phases, plansDirectoryUnreadable: directoryUnreadable,
                               unattachedPlans: unattached, ignoredBoxLines: parsed.ignoredLines,
                               unclosedCommentLine: parsed.unclosedCommentLine, readAt: now,
                               ambiguousPlans: ambiguous, siblingRoadmaps: siblings))
    }

    /// La part d'un plan pour la spec suivie.
    enum Share {
        case mine
        /// Plusieurs feuilles de route du dossier, dont la spec suivie, peuvent le réclamer.
        case ambiguous
        /// Une autre spec (son nom), ou une ambiguïté qui ne concerne pas la spec suivie (nil).
        case other(String?)
    }

    static func share(of plan: URL, specs: [SpecEntry], followed: String) -> Share {
        switch PlanOwnership.owner(ofPlan: plan.lastPathComponent, among: specs) {
        case .unknown: .mine
        case .spec(let name): name == followed ? .mine : .other(name)
        case .ambiguous(let names): names.contains(followed) ? .ambiguous : .other(nil)
        }
    }

    /// La liste des specs du dossier, la spec suivie comprise : elle a une feuille de route, puisqu'elle s'est lue.
    static func withFollowed(_ name: String, _ specs: [SpecEntry]) -> [SpecEntry] {
        var specs = specs
        if let index = specs.firstIndex(where: { $0.name == name }) {
            specs[index].hasRoadmap = true
        } else {
            specs.append(SpecEntry(name: name, hasRoadmap: true))
        }
        return specs
    }

    static func readPlan(_ url: URL, copy: String?) -> PlanFile? {
        guard let text = readText(url) else { return nil }
        let plan = PlanParser.parse(text)
        return PlanFile(url: url, title: plan.title, tasks: plan.tasks, looseChecked: plan.looseChecked,
                        looseTotal: plan.looseTotal, looseDeferred: plan.looseDeferred, looseSteps: plan.looseSteps,
                        copyName: copy)
    }

    /// La version qui a le plus de cases faites ou reportées ; à égalité, la première (celle de la spec suivie).
    static func mostAdvanced(_ versions: [PlanFile]) -> PlanFile {
        versions.dropFirst().reduce(versions[0]) { $1.settledSteps > $0.settledSteps ? $1 : $0 }
    }

    static func readText(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
