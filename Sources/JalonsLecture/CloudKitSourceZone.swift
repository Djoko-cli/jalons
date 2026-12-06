import CloudKit
import Foundation
import JalonsSnapshot

/// La zone iCloud de Jalons, lue par CloudKit. Signatures seulement : le corps vient avec les tests au vert.
public final class CloudKitSourceZone: SourceZone {
    public static let abonnementID = "jalons-zone"
    public init() {}
    public func changements(depuis jeton: Data?) async throws -> PageZone {
        throw ErreurLecture.definitive("a=b")
    }
    public func abonner() async throws -> String { "" }
    public static func enregistrement(_ record: CKRecord) -> EnregistrementZone? { nil }
    public static func erreur(_ error: any Error) -> ErreurLecture { .definitive("a=b") }
    public static func abonnement() -> CKRecordZoneSubscription {
        CKRecordZoneSubscription(zoneID: CKRecordZone.ID(zoneName: "x", ownerName: CKCurrentUserDefaultName), subscriptionID: "x")
    }
    public static func compteRendu(saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String { "" }
    public static func jeton(_ donnees: Data?) throws -> CKServerChangeToken? { nil }
    public static func donnees(_ jeton: CKServerChangeToken) -> Data? { nil }
}
