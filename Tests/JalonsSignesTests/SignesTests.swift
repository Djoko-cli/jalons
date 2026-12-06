import JalonsSnapshot
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
import Testing
@testable import JalonsSignes

/// La table des signes : un même état a le même glyphe, la même teinte et le même libellé sur le Mac et sur l'iPhone.
@Suite struct SignesTests {
    @Test func everyTaskStateHasTheMacSign() {
        let table: [(TaskState, String, Teinte, String)] = [
            (.done, "checkmark.circle.fill", .fait, "faite"),
            (.inProgress, "circle.lefthalf.filled", .enCours, "en cours"),
            (.todo, "circle", .discret, "à faire"),
            (.deferred, "arrow.down.right.circle", .discret, "reportée"),
        ]
        for (state, glyph, tint, label) in table {
            #expect(Signes.tache(state) == Signe(glyphe: glyph, teinte: tint, libelle: label), "tâche \(state)")
        }
    }

    @Test func everyStepStateHasTheMacSign() {
        let table: [(StepState, String, Teinte, String)] = [
            (.done, "checkmark", .fait, "faite"),
            (.deferred, "arrow.turn.down.right", .discret, "reportée"),
            (.next, "arrowtriangle.right.fill", .enCours, "étape suivante"),
            (.todo, "circle", .discret, "à faire"),
        ]
        for (state, glyph, tint, label) in table {
            #expect(Signes.etape(state) == Signe(glyphe: glyph, teinte: tint, libelle: label), "étape \(state)")
        }
    }

    @Test func aQuestionWinsOverAReview() {
        #expect(Signes.attente([.review, .question])
                == Signe(glyphe: "hand.raised.fill", teinte: .attente, libelle: "t'attend"))
        #expect(Signes.attente([.review]) == Signe(glyphe: "eyeglasses", teinte: .attente, libelle: "à relire"))
        #expect(Signes.attente([]) == nil)
    }

    @Test func theWarningAndTheCopyHaveTheirSigns() {
        #expect(Signes.avertissement
                == Signe(glyphe: "exclamationmark.triangle.fill", teinte: .avertissement, libelle: "avertissement"))
        #expect(Signes.copie == Signe(glyphe: "arrow.triangle.branch", teinte: .discret, libelle: "copie de travail"))
    }

    @Test func theTintsAreTheChannelsOfTheSpec() {
        #expect(Teinte.fait.couleur == .green)
        #expect(Teinte.enCours.couleur == .accentColor)
        #expect(Teinte.avertissement.couleur == .orange)
        #expect(Teinte.attente.couleur == .purple)
        #expect(Teinte.discret.couleur == .secondary)
    }

    @Test func theRailIsGreenWhenDoneAndGreyOtherwise() {
        #expect(Rail.couleur(fait: true) == Color.green.opacity(0.7))
        #expect(Rail.couleur(fait: false) == Color.secondary.opacity(0.3))
    }

    @Test func everyTintIsUsed() {
        let tasks: [TaskState] = [.done, .inProgress, .todo, .deferred]
        let steps: [StepState] = [.done, .deferred, .next, .todo]
        let signs: [Signe] = tasks.map { Signes.tache($0) }
            + steps.map { Signes.etape($0) }
            + [Signes.attente([.question]), Signes.attente([.review])].compactMap { $0 }
            + [Signes.avertissement, Signes.copie]
        let used = Set(signs.map(\.teinte))
        for tint in Teinte.allCases { #expect(used.contains(tint), "teinte \(tint) jamais employée") }
    }

    #if canImport(AppKit)
    /// Aucun glyphe de la table n'est un symbole inventé : chacun existe dans les symboles du système.
    @Test func everyGlyphOfTheTableExists() {
        var signes: [(String, Signe)] = []
        for etat in [TaskState.done, .inProgress, .todo, .deferred] { signes.append(("tâche \(etat)", Signes.tache(etat))) }
        for etat in [StepState.done, .deferred, .next, .todo] { signes.append(("étape \(etat)", Signes.etape(etat))) }
        if let s = Signes.attente([.question]) { signes.append(("attente question", s)) }
        if let s = Signes.attente([.review]) { signes.append(("attente relecture", s)) }
        signes.append(("avertissement", Signes.avertissement))
        signes.append(("copie", Signes.copie))
        #expect(signes.count == 12)
        for (nom, signe) in signes {
            #expect(NSImage(systemSymbolName: signe.glyphe, accessibilityDescription: nil) != nil,
                    "\(nom) : « \(signe.glyphe) » n'existe pas")
        }
    }
    #endif
}
