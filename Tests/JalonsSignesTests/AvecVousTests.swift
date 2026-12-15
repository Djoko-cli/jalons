import Testing
@testable import JalonsSignes

/// Les signes « avec vous », partagés par le Mac et l'iPhone : les mêmes mots, et la même lecture VoiceOver, que la frise
/// du Mac.
@MainActor @Suite struct AvecVousTests {
    @Test func theWithYouSignsReadAndSpeakAsTheMac() {
        #expect(CompteAvecVous(2).texte == "encore 2 étapes avec vous")
        #expect(CompteAvecVous(1).texte == "encore 1 étape avec vous")
        #expect(CompteAvecVous(2).libelleDit == "2 étapes avec vous restent")
        #expect(CompteAvecVous(1).libelleDit == "1 étape avec vous reste")
        #expect(MarqueAvecVous.libelle == "avec vous")
    }
}
