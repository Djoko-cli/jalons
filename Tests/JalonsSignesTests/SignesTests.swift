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
            (.inProgress, "circle", .enCours, "en cours"),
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
                == Signe(glyphe: "hand.raised.fill", teinte: .attente, libelle: "vous attend"))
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

#if canImport(AppKit)
    /// La couleur résolue sous une apparence, en sRGB sur 8 bits.
    private func resolue(_ teinte: Teinte, _ nom: NSAppearance.Name) -> [Int] {
        var out: [Int] = []
        NSAppearance(named: nom)!.performAsCurrentDrawingAppearance {
            let c = NSColor(teinte.couleur).usingColorSpace(.sRGB)!
            out = [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
        }
        return out
    }

    private func proche(_ a: [Int], _ b: [Int]) -> Bool { zip(a, b).allSatisfy { abs($0 - $1) <= 1 } && a.count == 3 }

    @Test func theRaspberryPinkResolvesInLight() {
        let v = resolue(.avecToi, .aqua)
        #expect(proche(v, [227, 54, 127]), "\(v)")
    }

    @Test func theRaspberryPinkResolvesInDark() {
        let v = resolue(.avecToi, .darkAqua)
        #expect(proche(v, [255, 92, 157]), "\(v)")
    }

    @Test func theRaspberryPinkResolvesInLightHighContrast() {
        let c = Teinte.framboiseAppKit(sombre: false, contraste: true).usingColorSpace(.sRGB)!
        let v = [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
        #expect(proche(v, [194, 31, 102]), "\(v)")
    }

    @Test func theRaspberryPinkResolvesInDarkHighContrast() {
        let c = Teinte.framboiseAppKit(sombre: true, contraste: true).usingColorSpace(.sRGB)!
        let v = [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
        #expect(proche(v, [255, 133, 184]), "\(v)")
    }
#endif

    @Test func theWithYouSignIsTheSilhouetteInPink() {
        #expect(Signes.avecToi == Signe(glyphe: "person.fill", teinte: .avecToi, libelle: "avec vous"))
    }

    @Test func noTaskOrStepStateWearsThePinkTint() {
        for etat in [TaskState.done, .inProgress, .todo, .deferred] {
            #expect(Signes.tache(etat).teinte != .avecToi, "tâche \(etat)")
        }
        for etat in [StepState.done, .deferred, .next, .todo] {
            #expect(Signes.etape(etat).teinte != .avecToi, "étape \(etat)")
        }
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
            + [Signes.avertissement, Signes.copie, Signes.avecToi]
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
        signes.append(("avec vous", Signes.avecToi))
        #expect(signes.count == 13)
        for (nom, signe) in signes {
            #expect(NSImage(systemSymbolName: signe.glyphe, accessibilityDescription: nil) != nil,
                    "\(nom) : « \(signe.glyphe) » n'existe pas")
        }
    }
    #endif
}
