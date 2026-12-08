import Foundation
import Testing
@testable import JalonsCore

/// La règle des heures du plan 6a : en fr_FR, l'heure seule le jour même, « 15 nov. à 07:13 » un autre jour, dans le
/// fuseau reçu. Les dates sont fixées : 1 700 000 000 s est le 15 novembre 2023 à 07:13:20 à Tokyo.
@Suite struct HeureDateeTests {
    static let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    static let utc = TimeZone(identifier: "UTC")!
    static let t0 = Date(timeIntervalSince1970: 1_700_000_000)
    /// Minuit à Tokyo, entre le 15 et le 16 novembre.
    static let minuit = Date(timeIntervalSince1970: 1_700_060_400)

    @Test func theSameDayIsJustTheTime() {
        #expect(Wording.heureDatee(Self.t0, maintenant: Self.t0.addingTimeInterval(600), fuseau: Self.tokyo) == "07:13")
        #expect(Wording.heureDatee(Self.t0, maintenant: Self.t0, fuseau: Self.tokyo) == "07:13")
    }

    @Test func theDayBeforeSaysTheDay() {
        let lendemain = Self.minuit.addingTimeInterval(9 * 3_600)
        #expect(Wording.heureDatee(Self.t0, maintenant: lendemain, fuseau: Self.tokyo) == "15 nov. à 07:13")
    }

    @Test func oneMinuteBeforeAndAfterMidnightTheFormChanges() {
        let date = Self.minuit.addingTimeInterval(-60)
        #expect(Wording.heureDatee(date, maintenant: Self.minuit.addingTimeInterval(-30), fuseau: Self.tokyo) == "23:59")
        #expect(Wording.heureDatee(date, maintenant: Self.minuit.addingTimeInterval(-1), fuseau: Self.tokyo) == "23:59")
        #expect(Wording.heureDatee(date, maintenant: Self.minuit, fuseau: Self.tokyo) == "15 nov. à 23:59")
        #expect(Wording.heureDatee(date, maintenant: Self.minuit.addingTimeInterval(60), fuseau: Self.tokyo) == "15 nov. à 23:59")
    }

    @Test func theSameInstantsChangeFormWithTheTimeZone() {
        let date = Self.minuit.addingTimeInterval(-60)
        let maintenant = Self.minuit.addingTimeInterval(60)
        #expect(Wording.heureDatee(date, maintenant: maintenant, fuseau: Self.tokyo) == "15 nov. à 23:59")
        #expect(Wording.heureDatee(date, maintenant: maintenant, fuseau: Self.utc) == "14:59")
    }
}
