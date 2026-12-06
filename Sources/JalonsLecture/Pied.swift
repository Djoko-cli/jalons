import Foundation
import JalonsCore

public struct Pied: Sendable, Equatable {
    public var texte: String
    public var avertit: Bool
    public init(texte: String, avertit: Bool) {
        self.texte = texte
        self.avertit = avertit
    }
}

extension Lecture {
    /// Le pied d'une liste ou d'un groupe : l'heure de la publication la plus récente, et ce qui ne va pas.
    /// Une heure dans le futur (horloge du Mac en avance) n'est jamais ancienne. Sans publication, le texte est vide :
    /// l'état vide parle.
    public static func pied(publieLe: Date?, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> Pied {
        guard let publieLe else { return Pied(texte: "", avertit: false) }
        let quand = heure(publieLe, maintenant: maintenant, fuseau: fuseau)
        var texte: String
        var avertit = false
        if maintenant.timeIntervalSince(publieLe) > seuilAncienne {
            texte = "Le Mac n'a rien publié \(Wording.waitAge(since: publieLe, now: maintenant)), dernière publication \(quand)"
            avertit = true
        } else {
            texte = "Mis à jour par le Mac \(quand)"
        }
        if let suffixe = suffixe(lien) {
            texte += suffixe
            avertit = true
        }
        return Pied(texte: texte, avertit: avertit)
    }

    /// « · iCloud injoignable », « · compte iCloud absent » : des avertissements, jamais un silence.
    static func suffixe(_ lien: Lien) -> String? {
        switch lien {
        case .injoignable: " · iCloud injoignable"
        case .compteAbsent: " · compte iCloud absent"
        case .jamaisLu, .lu, .zoneAbsente: nil
        }
    }

    /// « à 16:05 » le jour même, « le 4 déc. à 16:05 » un autre jour, dans le fuseau reçu, en fr_FR.
    private static func heure(_ date: Date, maintenant: Date, fuseau: TimeZone) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = fuseau
        let locale = Locale(identifier: "fr_FR")
        if calendrier.isDate(date, inSameDayAs: maintenant) {
            return "à " + date.formatted(Date.FormatStyle(locale: locale, timeZone: fuseau).hour().minute())
        }
        return "le " + date.formatted(Date.FormatStyle(locale: locale, timeZone: fuseau).day().month(.abbreviated).hour().minute())
    }
}
