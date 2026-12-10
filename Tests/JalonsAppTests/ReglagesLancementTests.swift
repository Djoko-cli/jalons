import Foundation
import Testing
@testable import Jalons

@Suite struct ReglagesLancementTests {
    /// M6 : la mémoire des alertes suit la suite des réglages en usage, `-settingsSuite` compris.
    @Test func theSettingsFollowTheSuiteOfTheLaunchOptions() {
        let suite = "jalons-tests-\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let cle = "temoin-\(UUID().uuidString)"
        LaunchOptions(arguments: ["Jalons", "-settingsSuite", suite]).reglages.set("dans-la-suite", forKey: cle)
        #expect(UserDefaults(suiteName: suite)?.string(forKey: cle) == "dans-la-suite")
        #expect(UserDefaults.standard.string(forKey: cle) == nil)

        UserDefaults.standard.set("standard", forKey: cle)
        defer { UserDefaults.standard.removeObject(forKey: cle) }
        #expect(LaunchOptions(arguments: ["Jalons"]).reglages.string(forKey: cle) == "standard")
    }
}
