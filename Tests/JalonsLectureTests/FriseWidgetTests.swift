import Foundation
import Testing
@testable import JalonsLecture

@Suite struct FriseWidgetTests {
    static let maintenant = Temoin.date(12, 4, 16, 5)

    @Test func theWidgetEntriesAreNowThenTheTurningPointsWithinSixHours() {
        let maintenant = Self.maintenant
        let dates = FriseWidget.dates(changements: [maintenant.addingTimeInterval(1_800), maintenant.addingTimeInterval(7 * 3_600),
                                                    maintenant.addingTimeInterval(-300)], maintenant: maintenant)
        #expect(dates == [maintenant, maintenant.addingTimeInterval(1_800)])
    }

    @Test func theWidgetEntriesAreAscendingWithoutDuplicatesAndKeepTheHorizonItself() {
        let maintenant = Self.maintenant
        let dates = FriseWidget.dates(changements: [maintenant.addingTimeInterval(21_600), maintenant.addingTimeInterval(60),
                                                    maintenant.addingTimeInterval(60), maintenant], maintenant: maintenant)
        #expect(dates == [maintenant, maintenant.addingTimeInterval(60), maintenant.addingTimeInterval(21_600)])
        #expect(FriseWidget.dates(changements: [], maintenant: maintenant) == [maintenant])
    }
}
