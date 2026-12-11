import Foundation
import JalonsSnapshot

extension Wording {
    /// « depuis 3 j », « depuis 5 h », « depuis 12 min », « depuis moins d'une minute » : arrondi par défaut, pour ne
    /// jamais vieillir une attente.
    public static func waitAge(since: Date, now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(since) / 60)
        if minutes < 1 { return "depuis moins d'une minute" }
        if minutes < 60 { return "depuis \(minutes) min" }
        if minutes < 24 * 60 { return "depuis \(minutes / 60) h" }
        return "depuis \(minutes / (24 * 60)) j"
    }

    /// « 1 session vous attend », « 3 sessions vous attendent » ; nil sans attente.
    public static func waitingSessions(_ count: Int) -> String? {
        switch count {
        case ..<1: nil
        case 1: "1 session vous attend"
        default: "\(count) sessions vous attendent"
        }
    }
}

/// Le glyphe d'une attente, en violet : la main pour une question, les lunettes pour une relecture (choix du 03/12/2026).
public enum WaitGlyph: String, Sendable, Equatable {
    case hand = "hand.raised.fill"
    case glasses = "eyeglasses"
}

extension Roadmap {
    /// Le numéro de la phase qui contient ce plan.
    public func phaseNumber(containing plan: URL) -> Int? {
        phases.first { $0.plans.contains { $0.url == plan } }?.number
    }
}

extension Presentation {
    /// La main dès qu'une des attentes est une question ; les lunettes s'il n'y a que des relectures ; rien sans attente.
    public static func waitGlyph(_ waits: [Wait]) -> WaitGlyph? {
        waitGlyph(kinds: waits.map { SnapshotBuilder.kind(of: $0) })
    }

    /// Le même choix sur des valeurs simples, pour l'iPhone qui n'a pas de `Wait`.
    public static func waitGlyph(kinds: [WaitKind]) -> WaitGlyph? {
        guard !kinds.isEmpty else { return nil }
        return kinds.contains(.question) ? .hand : .glasses
    }

    /// Les attentes rattachées aux plans de cette phase.
    public static func waits(_ waits: [Wait], in phase: Phase) -> [Wait] {
        let plans = Set(phase.plans.map(\.url))
        return waits.filter { $0.plan.map(plans.contains) ?? false }
    }

    /// Le renvoi d'une frise vers celle du même dépôt qui porte ses attentes sans plan précis.
    public static func waitPointerText(count: Int, homeTitle: String) -> String {
        "\(count) \(count > 1 ? "attentes" : "attente") du dépôt sur la frise « \(homeTitle) »"
    }

    /// La seconde ligne du menu : la question, coupée à une ligne ; rien pour une relecture.
    public static func waitMenuDetail(_ wait: Wait) -> String? {
        guard case .question = wait.kind else { return nil }
        return truncated(waitDetail(wait), to: 90)
    }

    /// Le libellé d'accessibilité de l'icône, avec les sessions qui attendent et une lecture incomplète des fiches.
    public static func accessibilityLabel(_ state: RoadmapState, waitingSessions: Int, sessionsWarning: String?) -> String {
        accessibilityLabel(state) + (Wording.waitingSessions(waitingSessions).map { " ; \($0)" } ?? "")
            + (sessionsWarning == nil ? "" : " ; état des sessions illisible")
    }

    /// « Vous attend depuis 3 j », « À relire depuis 20 min ».
    public static func waitHeadline(_ wait: Wait, now: Date) -> String {
        waitHeadline(kind: SnapshotBuilder.kind(of: wait), since: wait.since, now: now)
    }

    /// Le même texte sur des valeurs simples, pour l'iPhone qui n'a pas de `Wait`.
    public static func waitHeadline(kind: WaitKind, since: Date, now: Date) -> String {
        let age = Wording.waitAge(since: since, now: now)
        switch kind {
        case .question: return "Vous attend \(age)"
        case .review: return "À relire \(age)"
        }
    }

    /// Le titre de la session sur la carte d'une question, au-dessus de la question (retour de Djoko, 07/12/2026) : sans
    /// lui, une question ne dit pas de quelle session elle vient. Nil pour une relecture, dont le détail est déjà ce
    /// titre, et pour une session sans titre.
    public static func waitSessionLine(_ wait: Wait) -> String? {
        if case .review = wait.kind { return waitSessionLine(isReview: true, sessionTitle: wait.sessionTitle) }
        return waitSessionLine(isReview: false, sessionTitle: wait.sessionTitle)
    }

    /// La même règle pour une attente lue dans un instantané (l'iPhone).
    public static func waitSessionLine(isReview: Bool, sessionTitle: String) -> String? {
        let title = sessionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return isReview || title.isEmpty ? nil : title
    }

    /// La question, ou pour une relecture le titre de la session.
    public static func waitDetail(_ wait: Wait) -> String {
        switch wait.kind {
        case .question(let question):
            let text = question.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? "Question non précisée" : text
        case .review:
            return wait.sessionTitle.isEmpty ? "Session sans titre" : wait.sessionTitle
        }
    }

    /// La ligne du menu : « Projet · Phase 2 : depuis 3 j », « Projet : à relire depuis 20 min ».
    public static func waitMenuTitle(_ wait: Wait, roadmapTitle: String, phase: Int?, now: Date) -> String {
        let place = phase.map { "\(roadmapTitle) · Phase \($0)" } ?? roadmapTitle
        let age = Wording.waitAge(since: wait.since, now: now)
        switch wait.kind {
        case .question: return "\(place) : \(age)"
        case .review: return "\(place) : à relire \(age)"
        }
    }

    /// Les avis de la lecture des fiches, en pied de frise et dans le menu.
    public static func sessionsNotices(problem: SessionsProblem?, watchUnavailable: Bool) -> [String] {
        (problem.map { [sessionsWarning($0)] } ?? []) + (watchUnavailable ? [Wording.sessionsWatchUnavailable] : [])
    }

    /// L'avertissement d'une lecture incomplète des fiches de session : jamais « rien ne vous attend » à sa place.
    public static func sessionsWarning(_ problem: SessionsProblem) -> String {
        let prefix = "État des sessions illisible : "
        switch problem {
        case .directoryMissing:
            return prefix + "dossier des sessions de l'app Claude introuvable"
        case .noRecognizedFiche:
            return prefix + "aucune fiche reconnue dans le dossier de l'app Claude"
        case .directoryUnreadable(let reason):
            return prefix + "dossier refusé, \(reason)"
        case .files(let problems):
            guard let first = problems.first else { return prefix + "fiches non lues" }
            let reason: String
            switch first.error {
            case .unreadable(let text), .unknownFormat(let text): reason = text
            }
            return problems.count == 1 ? prefix + "\(first.file), \(reason)"
                : prefix + "\(problems.count) fiches non lues, dont \(first.file) (\(reason))"
        }
    }
}
