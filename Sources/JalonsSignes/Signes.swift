import JalonsCore
import JalonsSnapshot
import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

/// Les canaux de couleur de la spec : vert pour fait, accent pour en cours, orange pour les avertissements seulement,
/// violet pour une attente, gris pour à venir ou reporté, rose framboise pour une étape avec Djoko (jamais sur un état ni un fond).
public enum Teinte: Sendable, Equatable, CaseIterable { case fait, enCours, avertissement, attente, discret, avecToi }

/// Ce qui dit un état : le glyphe (nom de symbole SF), sa teinte et son libellé d'accessibilité.
public struct Signe: Sendable, Equatable {
    public let glyphe: String
    public let teinte: Teinte
    public let libelle: String

    public init(glyphe: String, teinte: Teinte, libelle: String) {
        self.glyphe = glyphe
        self.teinte = teinte
        self.libelle = libelle
    }
}

/// La table des signes, la même sur le Mac et sur l'iPhone : un même état a le même glyphe, la même teinte et le même
/// libellé des deux côtés. Les libellés des attentes, de l'avertissement et de la copie sont neufs : le Mac n'en posait
/// pas sur ces glyphes.
public enum Signes {
    /// Une tâche se dessine par `IconeDeTache`, qui remplit l'anneau d'une tâche en cours de sa part : « en cours » et
    /// « à faire » partagent le glyphe `circle`, pas la teinte.
    public static func tache(_ etat: TaskState) -> Signe {
        switch etat {
        case .done: Signe(glyphe: "checkmark.circle.fill", teinte: .fait, libelle: "faite")
        // L'anneau du camembert : `IconeDeTache` le remplit de la part de la tâche (`CamembertDeTache`).
        case .inProgress: Signe(glyphe: "circle", teinte: .enCours, libelle: "en cours")
        case .todo: Signe(glyphe: "circle", teinte: .discret, libelle: "à faire")
        case .deferred: Signe(glyphe: "arrow.down.right.circle", teinte: .discret, libelle: "reportée")
        }
    }

    public static func etape(_ etat: StepState) -> Signe {
        switch etat {
        case .done: Signe(glyphe: "checkmark", teinte: .fait, libelle: "faite")
        case .deferred: Signe(glyphe: "arrow.turn.down.right", teinte: .discret, libelle: "reportée")
        case .next: Signe(glyphe: "arrowtriangle.right.fill", teinte: .enCours, libelle: "étape suivante")
        case .todo: Signe(glyphe: "circle", teinte: .discret, libelle: "à faire")
        }
    }

    /// La main dès qu'une des attentes est une question, les lunettes s'il n'y a que des relectures, rien sans attente.
    public static func attente(_ types: [WaitKind]) -> Signe? {
        guard let glyphe = Presentation.waitGlyph(kinds: types) else { return nil }
        switch glyphe {
        case .hand: return Signe(glyphe: glyphe.rawValue, teinte: .attente, libelle: "vous attend")
        case .glasses: return Signe(glyphe: glyphe.rawValue, teinte: .attente, libelle: "à relire")
        }
    }

    public static let avertissement = Signe(glyphe: "exclamationmark.triangle.fill", teinte: .avertissement,
                                            libelle: "avertissement")
    public static let avecToi = Signe(glyphe: "person.fill", teinte: .avecToi, libelle: "avec vous")
    public static let copie = Signe(glyphe: "arrow.triangle.branch", teinte: .discret, libelle: "copie de travail")
}

extension Teinte {
    /// Le rose framboise : clair, sombre, et leurs variantes à contraste accru (sRGB sur 8 bits).
    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        (r / 255, g / 255, b / 255)
    }
    private static let clair = rgb(227, 54, 127), sombre = rgb(255, 92, 157)
    private static let clairContraste = rgb(194, 31, 102), sombreContraste = rgb(255, 133, 184)

    #if canImport(AppKit)
    /// La couleur pour un état d'apparence : clair ou sombre, contraste accru ou non.
    static func framboiseAppKit(sombre estSombre: Bool, contraste: Bool) -> NSColor {
        let v = estSombre ? (contraste ? sombreContraste : sombre) : (contraste ? clairContraste : clair)
        return NSColor(srgbRed: v.0, green: v.1, blue: v.2, alpha: 1)
    }

    /// Ce que le fournisseur dynamique rend pour une apparence. macOS rend parfois les apparences à contraste accru
    /// sous le nom des normales : le réglage « Augmenter le contraste » du système complète alors la lecture.
    static func framboiseAppKit(_ apparence: NSAppearance) -> NSColor {
        let nom = apparence.bestMatch(from: [.accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua,
                                             .darkAqua, .aqua])
        let sombreActif = nom == .darkAqua || nom == .accessibilityHighContrastDarkAqua
        let contraste = nom == .accessibilityHighContrastAqua || nom == .accessibilityHighContrastDarkAqua
            || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return framboiseAppKit(sombre: sombreActif, contraste: contraste)
    }
    #endif

    static let framboise: Color = {
        #if canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { framboiseAppKit($0) })
        #elseif canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let sombreActif = traits.userInterfaceStyle == .dark
            let contraste = traits.accessibilityContrast == .high
            let v = sombreActif ? (contraste ? sombreContraste : sombre) : (contraste ? clairContraste : clair)
            return UIColor(red: v.0, green: v.1, blue: v.2, alpha: 1)
        })
        #else
        return Color(red: clair.0, green: clair.1, blue: clair.2)
        #endif
    }()

    public var couleur: Color {
        switch self {
        case .fait: .green
        case .enCours: .accentColor
        case .avertissement: .orange
        case .attente: .purple
        case .discret: .secondary
        case .avecToi: Teinte.framboise
        }
    }
}

/// Les segments du rail de la frise : vert entre deux phases finies, gris sinon.
public enum Rail {
    public static func couleur(fait: Bool) -> Color {
        fait ? Color.green.opacity(0.7) : Color.secondary.opacity(0.3)
    }
}
