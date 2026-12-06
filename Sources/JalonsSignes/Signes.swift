import JalonsCore
import JalonsSnapshot
import SwiftUI

public enum Teinte: Sendable, Equatable, CaseIterable { case fait, enCours, avertissement, attente, discret }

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

public enum Signes {
    public static func tache(_ etat: TaskState) -> Signe { Signe(glyphe: "", teinte: .discret, libelle: "") }
    public static func etape(_ etat: StepState) -> Signe { Signe(glyphe: "", teinte: .discret, libelle: "") }
    public static func attente(_ types: [WaitKind]) -> Signe? { nil }
    public static let avertissement = Signe(glyphe: "", teinte: .discret, libelle: "")
    public static let copie = Signe(glyphe: "", teinte: .discret, libelle: "")
}

extension Teinte {
    public var couleur: Color { .clear }
}

public enum Rail {
    public static func couleur(fait: Bool) -> Color { .clear }
}
