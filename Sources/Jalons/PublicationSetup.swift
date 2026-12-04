import CloudKit
import Foundation

/// Le branchement de la publication iCloud dans l'app : droits, identité, verrou, magasin, éditeur.
@MainActor
enum PublicationSetup {
    static func make(model: AppModel, options: LaunchOptions,
                     entitlements: () -> String? = { ICloudEntitlements.missingReason() },
                     identity: () -> String? = { MacIdentity.current() },
                     lock: () -> PublicationLock? = { PublicationLock.acquire(at: PublicationLock.defaultURL) },
                     store: () -> any PublicationStore = { CloudKitStore() },
                     journal: PublicationJournal? = PublicationJournal.standard)
        -> (publisher: ICloudPublisher?, offLine: String?) {
        (nil, nil)
    }
}
