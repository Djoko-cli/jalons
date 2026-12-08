import Foundation

/// Une spec du dossier des specs, telle que le rattachement des plans la voit.
public struct SpecEntry: Sendable, Equatable {
    /// Le nom du fichier (`2026-11-29-projet-design.md`).
    public var name: String
    /// Vrai si la spec a une feuille de route : au moins une case « Phase N ».
    public var hasRoadmap: Bool

    public init(name: String, hasRoadmap: Bool) {
        self.name = name
        self.hasRoadmap = hasRoadmap
    }
}

/// À qui revient un plan d'un dossier `plans/` partagé par plusieurs specs.
public enum PlanOwner: Sendable, Equatable {
    /// La spec de ce nom.
    case spec(String)
    /// Plusieurs feuilles de route possibles, que rien dans le nom du plan ne départage (noms triés).
    case ambiguous([String])
    /// Aucune spec du dossier n'est connue avec une feuille de route : la règle d'avant, le plan va à la spec suivie.
    case unknown
}

/// Le rattachement d'un plan à sa spec (règle validée par Djoko le 07/12/2026). Le sujet d'un plan est ce qui suit sa
/// date, avant « phase-N » : `2026-12-07-projet-x-phase-5-widgets.md` → « projet-x ». Celui d'une spec est son nom sans
/// date ni « -design » : `2026-11-29-projet-x-design.md` → « projet-x ». Un plan va à la spec dont il porte le sujet, la
/// plus longue s'il en porte plusieurs ; sans sujet reconnu, à la seule spec du dossier qui a une feuille de route.
public enum PlanOwnership {
    /// Le sujet d'un plan, en minuscules ; nil s'il n'en reste rien (`2026-10-15-phase-1-socle.md`). Le jeton de phase est
    /// le mot « phase » suivi d'un numéro, isolé comme dans `PlanLocator.phaseNumber` (`emphase-2` n'en est pas un).
    public static func subject(ofPlan name: String) -> String? {
        var stem = withoutExtension(name)
        if let token = stem.firstMatch(of: #/(?i)(?:^|[^a-z])phase[-_ ]?\d+(?:[^0-9]|$)/#) {
            stem = String(stem[..<token.range.lowerBound])
        }
        return cleaned(withoutDate(stem))
    }

    /// Le sujet d'une spec, en minuscules ; nil s'il n'en reste rien.
    public static func subject(ofSpec name: String) -> String? {
        var stem = withoutDate(withoutExtension(name)).lowercased()
        for suffix in ["-design", "_design", " design"] where stem.hasSuffix(suffix) {
            stem = String(stem.dropLast(suffix.count))
            break
        }
        return cleaned(stem)
    }

    /// La spec d'un plan parmi celles de son dossier.
    public static func owner(ofPlan name: String, among specs: [SpecEntry]) -> PlanOwner {
        var candidates: [SpecEntry] = []
        if let planSubject = subject(ofPlan: name) {
            let matching = specs.compactMap { spec -> (spec: SpecEntry, length: Int)? in
                guard let specSubject = subject(ofSpec: spec.name), carries(planSubject, specSubject) else { return nil }
                return (spec, specSubject.count)
            }
            let longest = matching.map(\.length).max()
            candidates = matching.filter { $0.length == longest }.map(\.spec)
        }
        if candidates.count == 1 { return .spec(candidates[0].name) }
        let roadmaps = (candidates.isEmpty ? specs : candidates).filter(\.hasRoadmap)
        if roadmaps.count == 1 { return .spec(roadmaps[0].name) }
        if !roadmaps.isEmpty { return .ambiguous(roadmaps.map(\.name).sorted()) }
        return candidates.isEmpty ? .unknown : .ambiguous(candidates.map(\.name).sorted())
    }

    /// Le sujet d'un plan porte celui d'une spec : le même, ou le même suivi d'un séparateur (`app` ne porte pas
    /// `application`).
    static func carries(_ planSubject: String, _ specSubject: String) -> Bool {
        planSubject == specSubject || planSubject.hasPrefix(specSubject + "-") || planSubject.hasPrefix(specSubject + "_")
    }

    private static func withoutExtension(_ name: String) -> String {
        name.lowercased().hasSuffix(".md") ? String(name.dropLast(3)) : name
    }

    /// Sans « 2026-12-07 » en tête, suivi d'un séparateur ou de rien.
    private static func withoutDate(_ stem: String) -> String {
        guard let date = stem.firstMatch(of: #/^\d{4}-\d{2}-\d{2}(?:[-_ ]|$)/#) else { return stem }
        return String(stem[date.range.upperBound...])
    }

    private static func cleaned(_ text: String) -> String? {
        let subject = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "-_ "))
        return subject.isEmpty ? nil : subject
    }
}
