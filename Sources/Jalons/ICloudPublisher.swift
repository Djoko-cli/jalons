import Foundation
import JalonsCore
import Observation

/// L'éditeur (stub du commit des tests : aucun comportement).
@MainActor @Observable
final class ICloudPublisher {
    static let defaultWindow: Duration = .seconds(3)

    enum Status: Equatable {
        case waiting
        case upToDate(Date)
        case failing(since: Date, reason: String)
        case off(String)
    }

    private(set) var status: Status = .waiting

    init(store: any PublicationStore, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         journal: PublicationJournal?, window: Duration = ICloudPublisher.defaultWindow,
         heartbeatCheck: Duration = .seconds(60), retryBase: Duration = .seconds(5), retryCap: Duration = .seconds(300),
         requestLimit: (records: Int, bytes: Int) = (400, 1_500_000), now: @escaping () -> Date = Date.init,
         holding resource: AnyObject? = nil) {}

    var menuLine: String? { nil }

    func start() {}
    func stop() {}
    func requestPublication(reason: String) {}
    func accountChanged() {}
}
