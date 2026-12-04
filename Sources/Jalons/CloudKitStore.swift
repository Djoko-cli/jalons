import CloudKit
import Foundation
import JalonsCore
import JalonsSnapshot

/// La zone iCloud de Jalons, lue et écrite par CloudKit. À construire seulement après
/// `ICloudEntitlements.missingReason() == nil` : un `CKContainer` sans droits fait planter le processus.
final class CloudKitStore: PublicationStore, @unchecked Sendable {
    init(containerIdentifier: String = CloudSchema.container) {}

    func prepare() async throws { throw StoreFailure.permanent("à écrire") }

    func fetchAll() async throws -> [StoredRecord] { throw StoreFailure.permanent("à écrire") }

    func apply(saves: [DesiredRecord], deletes: [String], mac: String,
               publishedAt: Date) async throws -> [String: Result<Void, StoreFailure>] {
        throw StoreFailure.permanent("à écrire")
    }

    static func record(for desired: DesiredRecord, mac: String, publishedAt: Date) -> CKRecord {
        CKRecord(recordType: "Stub")
    }

    static func stored(_ record: CKRecord) -> StoredRecord {
        StoredRecord(name: "", kind: nil, mac: nil, publishedAt: nil, createdAt: nil, format: nil, instantane: nil)
    }

    static func failure(for error: Error) -> StoreFailure { .permanent("à écrire") }
}
