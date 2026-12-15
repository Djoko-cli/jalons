import Foundation
import PlanParsing

/// Les textes affichés, en français.
public enum Wording {
    /// « 37 % » (espace fine insécable). Arrondi au plus proche, mais jamais 100 % avant la fin ni 0 % après un début.
    public static func percent(_ value: Double) -> String {
        let clamped = min(max(value, 0), 1)
        var number = Int((clamped * 100).rounded())
        if clamped < 1 && number == 100 { number = 99 }
        if clamped > 0 && number == 0 { number = 1 }
        return "\(number)\u{202F}%"
    }

    /// « socle » → « Socle ».
    public static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    /// « Phase 1 : Socle », ou « Phase 1 » sans titre.
    public static func phaseLabel(_ phase: Phase) -> String {
        phase.title.isEmpty ? "Phase \(phase.number)" : "Phase \(phase.number) : \(capitalizedFirst(phase.title))"
    }

    /// « Tâche 3 : Brancher Hue ».
    public static func taskLabel(_ task: ParsedTask) -> String {
        task.title.isEmpty ? "Tâche \(task.number)" : "Tâche \(task.number) : \(task.title)"
    }

    /// Un texte sans ses marques Markdown de gras, de code et de lien : « **Étape 2 :** lancer `swift test` »
    /// → « Étape 2 : lancer swift test » ; « [la spec](a.md) » → « la spec ».
    public static func plainText(_ text: String) -> String {
        text.replacing(#/\[([^\]]*)\]\([^)]*\)/#) { String($0.1) }
            .replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    /// Le texte d'une case sans ses marques Markdown (`plainText`), ou « Étape sans texte ».
    public static func stepLabel(_ step: ParsedStep) -> String {
        let text = plainText(step.text)
        return text.isEmpty ? "Étape sans texte" : text
    }

    /// Le compteur d'une tâche : « 3/5 », « 3/5 · 1 reportée » quand des cases sont reportées, « 2 reportées » quand il
    /// n'y a que des cases reportées.
    public static func taskCount(_ task: ParsedTask) -> String {
        let count = "\(task.checked)/\(task.total)"
        guard task.deferred > 0 else { return count }
        let deferred = "\(task.deferred) " + (task.deferred > 1 ? "reportées" : "reportée")
        return task.total > 0 ? "\(count) · \(deferred)" : deferred
    }

    /// L'avis d'une frise dont la surveillance des fichiers a échoué.
    public static let timelineWatchUnavailable = "Surveillance des fichiers indisponible : relecture chaque minute"
    /// L'avis de la lecture des fiches dont la surveillance a échoué.
    public static let sessionsWatchUnavailable = "Surveillance des sessions indisponible : relecture chaque minute"

    /// Après une tâche dont le plan a été lu dans une autre copie de travail du dépôt.
    public static let inAnotherCopy = "(copie de travail)"

    /// L'aide d'un plan lu dans une autre copie de travail du dépôt.
    public static func copyHelp(_ copyName: String) -> String {
        "Lu dans la copie de travail « \(copyName) », pas encore remonté"
    }

    /// « 1 phase terminée sur 7 », « 3 phases terminées sur 7 ».
    public static func phasesDone(_ done: Int, of total: Int) -> String {
        "\(done) \(done > 1 ? "phases terminées" : "phase terminée") sur \(total)"
    }

    public static func failure(_ failure: RoadmapFailure) -> String {
        switch failure {
        case .noSpecChosen: "Aucune feuille de route choisie"
        case .specUnreadable(let url): "Feuille de route illisible ou introuvable : \(url.lastPathComponent)"
        case .noPhases(let url): "Aucune case « Phase N : … » dans \(url.lastPathComponent)"
        }
    }

    /// « Mis à jour à 14:32 ».
    public static func updated(_ date: Date) -> String {
        "Mis à jour à " + date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR")))
    }

    /// « 16:05 » le jour même, « 4 déc. à 16:05 » un autre jour, en fr_FR, dans le fuseau reçu.
    public static func heureDatee(_ date: Date, maintenant: Date, fuseau: TimeZone = .current) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = fuseau
        let fr = Locale(identifier: "fr_FR")
        let heure = date.formatted(Date.FormatStyle(locale: fr, timeZone: fuseau).hour().minute())
        if calendrier.isDate(date, inSameDayAs: maintenant) { return heure }
        let jour = date.formatted(Date.FormatStyle(locale: fr, timeZone: fuseau).day().month(.abbreviated))
        return "\(jour) à \(heure)"
    }

    /// « encore 1 étape avec vous », « encore 14 étapes avec vous » : les étapes avec Djoko qui restent. Le texte dit son
    /// unité, comme VoiceOver : à côté du « k/n » d'une étape à passages, il ne se lit pas comme un compte de passages
    /// (choix de Djoko au banc de la phase 2, 15/12/2026).
    public static func withYou(_ count: Int) -> String {
        count > 1 ? "encore \(count) étapes avec vous" : "encore \(count) étape avec vous"
    }

    /// VoiceOver : « 1 étape avec vous reste », « 2 étapes avec vous restent ».
    public static func withYouRemaining(_ count: Int) -> String {
        count > 1 ? "\(count) étapes avec vous restent" : "\(count) étape avec vous reste"
    }

    /// « 3/6 » : passages cochés sur passages non reportés.
    public static func passageCount(checked: Int, total: Int) -> String { "\(checked)/\(total)" }

    /// VoiceOver : « 3 passages faits sur 6 », « 1 passage fait sur 1 ».
    public static func passageCountSpoken(checked: Int, total: Int) -> String {
        checked > 1 ? "\(checked) passages faits sur \(total)" : "\(checked) passage fait sur \(total)"
    }
}
