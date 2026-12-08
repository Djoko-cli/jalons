import Foundation

/// Trouve les plans d'une feuille de route : les fichiers Markdown du dossier `plans/` voisin du dossier de la spec
/// (`docs/superpowers/specs/x.md` → `docs/superpowers/plans/`), rangés par le numéro de phase lu dans leur nom
/// (`2026-10-16-phase-1-socle.md` → phase 1). Un plan dont le nom ne donne pas de phase est « non rattaché » :
/// il est signalé, jamais ignoré en silence.
public enum PlanLocator {
    public enum Listing: Sendable, Equatable {
        case found(byPhase: [Int: [URL]], unattached: [URL])
        /// Pas encore de dossier des plans : aucun plan, ce n'est pas une erreur.
        case missing
        case unreadable
    }

    public static func plansDirectory(forSpec spec: URL) -> URL {
        spec.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("plans", isDirectory: true)
    }

    /// Le dossier des plans d'une autre copie de travail du dépôt.
    public struct CopyPlans: Sendable, Equatable {
        /// La branche de la copie, ou le nom de son dossier.
        public var name: String
        /// La racine de la copie.
        public var root: URL
        public var directory: URL
        /// Le dossier des specs dans cette copie, où ses plans trouvent leur spec ; nil s'il est hors de la copie.
        public var specsDirectory: URL? = nil
    }

    /// Où lire les plans d'une spec : son dossier des plans, le même dossier dans chacune des autres copies de travail
    /// du dépôt (chemins réels), et le registre des copies à surveiller. Hors d'un dépôt git, le seul dossier de la spec.
    public struct Sources: Sendable, Equatable {
        public var directory: URL
        public var otherCopies: [CopyPlans]
        public var registry: URL?
    }

    public static func sources(forSpec spec: URL, fileManager: FileManager = .default) -> Sources {
        let directory = plansDirectory(forSpec: spec)
        guard let copies = WorkingCopies.around(spec, fileManager: fileManager) else {
            return Sources(directory: directory, otherCopies: [], registry: nil)
        }
        let real = canonicalPath(directory)
        let root = copies.current.root.path + "/"
        guard real.hasPrefix(root) else { return Sources(directory: directory, otherCopies: [], registry: copies.registry) }
        let relative = String(real.dropFirst(root.count))
        let specs = canonicalPath(spec.deletingLastPathComponent())
        let relativeSpecs = specs.hasPrefix(root) ? String(specs.dropFirst(root.count)) : nil
        let others = copies.others.map { copy in
            CopyPlans(name: copy.name, root: copy.root, directory: copy.root.appendingPathComponent(relative, isDirectory: true),
                      specsDirectory: relativeSpecs.map { copy.root.appendingPathComponent($0, isDirectory: true) })
        }
        return Sources(directory: directory, otherCopies: others, registry: copies.registry)
    }

    /// Les specs d'un dossier (fichiers Markdown), chacune avec l'indication de sa feuille de route, triées par nom ; nil
    /// si le dossier ne se liste pas. Une spec illisible compte sans feuille de route.
    public static func specs(in directory: URL, fileManager: FileManager = .default) -> [SpecEntry]? {
        guard let urls = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                              options: [.skipsHiddenFiles]) else { return nil }
        return urls.filter { $0.pathExtension.lowercased() == "md" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let text = (try? Data(contentsOf: url)).flatMap { String(data: $0, encoding: .utf8) }
                return SpecEntry(name: url.lastPathComponent,
                                 hasRoadmap: text.map { !RoadmapParser.parse($0).entries.isEmpty } ?? false)
            }
    }

    /// `…phase-3-…`, `phase_03`, `phase3.md` → 3 ; le mot doit être isolé (`emphase-2.md` ne compte pas).
    public static func phaseNumber(inFileName name: String) -> Int? {
        guard name.lowercased().hasSuffix(".md"),
              let match = name.firstMatch(of: #/(?i)(?:^|[^a-z])phase[-_ ]?0*(\d+)(?:[^0-9]|$)/#) else { return nil }
        return Int(match.1)
    }

    /// Les plans du dossier (fichiers ordinaires et liens symboliques), par phase, chaque liste triée par nom.
    /// « Pas encore de dossier » seulement s'il n'y a rien du tout à cet endroit : un lien cassé ou un fichier à la place
    /// du dossier est une lecture impossible, à signaler.
    public static func plans(in directory: URL, fileManager: FileManager = .default) -> Listing {
        guard (try? fileManager.attributesOfItem(atPath: directory.path)) != nil else { return .missing }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue,
              let urls = try? fileManager.contentsOfDirectory(at: directory,
                                                              includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
                                                              options: [.skipsHiddenFiles]) else { return .unreadable }
        var byPhase: [Int: [URL]] = [:]
        var unattached: [URL] = []
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            // Un lien vers un plan compte ; s'il est cassé, sa lecture échouera et sera signalée.
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard url.pathExtension.lowercased() == "md",
                  values?.isRegularFile == true || values?.isSymbolicLink == true else { continue }
            if let number = phaseNumber(inFileName: url.lastPathComponent) {
                byPhase[number, default: []].append(url)
            } else {
                unattached.append(url)
            }
        }
        return .found(byPhase: byPhase, unattached: unattached)
    }
}
