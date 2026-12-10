import CloudKit
import Foundation
import JalonsCore
import JalonsSnapshot

/// La zone iCloud de Jalons, lue et écrite par CloudKit. À construire seulement après
/// `ICloudEntitlements.missingReason() == nil` : un `CKContainer` sans droits fait planter le processus.
final class CloudKitStore: PublicationStore, @unchecked Sendable {
    private let container: CKContainer
    private let database: CKDatabase

    init(containerIdentifier: String = CloudSchema.container) {
        container = CKContainer(identifier: containerIdentifier)
        database = container.privateCloudDatabase
    }

    static let zoneID = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)

    // MARK: - PublicationStore

    func prepare() async throws {
        let status = try await run { try await container.accountStatus() }
        switch status {
        case .available: break
        case .noAccount: throw StoreFailure.noAccount
        case .restricted: throw StoreFailure.permanent("compte iCloud restreint")
        default: throw StoreFailure.transient(retryAfter: nil, code: nil)
        }
        let results = try await run {
            try await database.modifyRecordZones(saving: [CKRecordZone(zoneID: Self.zoneID)], deleting: []).saveResults
        }
        for result in results.values {
            if case .failure(let error) = result { throw Self.failure(for: error) }
        }
    }

    func fetchAll() async throws -> [StoredRecord] {
        var records: [StoredRecord] = []
        var token: CKServerChangeToken?
        var more = true
        while more {
            let page = try await run { try await database.recordZoneChanges(inZoneWith: Self.zoneID, since: token) }
            for result in page.modificationResultsByID.values {
                switch result {
                case .success(let modification): records.append(Self.stored(modification.record))
                case .failure(let error): throw Self.failure(for: error)
                }
            }
            token = page.changeToken
            more = page.moreComing
        }
        return records
    }

    func apply(saves: [DesiredRecord], deletes: [String], mac: String,
               publishedAt: Date) async throws -> [String: Result<Void, StoreFailure>] {
        let records = saves.map { Self.record(for: $0, mac: mac, publishedAt: publishedAt) }
        let ids = deletes.map { CKRecord.ID(recordName: $0, zoneID: Self.zoneID) }
        let answer = try await run {
            try await database.modifyRecords(saving: records, deleting: ids, savePolicy: .allKeys, atomically: false)
        }
        return Self.results(saves: saves.map(\.name), deletes: deletes, saveResults: answer.saveResults,
                            deleteResults: answer.deleteResults)
    }

    // MARK: - LecteurSuivi

    func lireSuivi() async throws -> LectureSuivi {
        let id = CKRecord.ID(recordName: CloudSchema.Suivi.nom, zoneID: Self.zoneID)
        do {
            return Self.lecture(try await database.record(for: id))
        } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
            return .absente
        } catch {
            throw Self.failure(for: error)
        }
    }

    /// L'enregistrement `suivi` lu : `illisible` s'il ne passe pas la validation de `DemandeSuivi`.
    static func lecture(_ record: CKRecord?) -> LectureSuivi {
        guard let record else { return .absente }
        guard record.recordType == CloudSchema.Suivi.type,
              let demande = DemandeSuivi.valide(
                jeton: record[CloudSchema.Suivi.jeton] as? String, feuille: record[CloudSchema.Suivi.feuille] as? String,
                mac: record[CloudSchema.Suivi.mac] as? String, plan: record[CloudSchema.Suivi.plan] as? String,
                debut: record[CloudSchema.Suivi.debut] as? Date,
                environnement: record[CloudSchema.Suivi.environnement] as? String,
                activite: record[CloudSchema.Suivi.activite] as? String) else { return .illisible }
        return .lue(demande)
    }

    /// Les réponses par enregistrement de `modifyRecords`, traduites : un résultat par nom écrit ou effacé.
    /// Un effacement d'un enregistrement déjà absent (`unknownItem`) est une réussite ; un résultat manquant est un échec.
    static func results(saves: [String], deletes: [String], saveResults: [CKRecord.ID: Result<CKRecord, Error>],
                        deleteResults: [CKRecord.ID: Result<Void, Error>]) -> [String: Result<Void, StoreFailure>] {
        var results: [String: Result<Void, StoreFailure>] = [:]
        for name in saves {
            let id = CKRecord.ID(recordName: name, zoneID: zoneID)
            switch saveResults[id] {
            case .success: results[name] = .success(())
            case .failure(let error): results[name] = .failure(failure(for: error))
            case nil: results[name] = .failure(.permanent("résultat absent"))
            }
        }
        for name in deletes {
            let id = CKRecord.ID(recordName: name, zoneID: zoneID)
            switch deleteResults[id] {
            case .success: results[name] = .success(())
            case .failure(let error):
                // Un enregistrement déjà effacé est un effacement réussi.
                if let cloudError = error as? CKError, cloudError.code == .unknownItem {
                    results[name] = .success(())
                } else {
                    results[name] = .failure(failure(for: error))
                }
            case nil: results[name] = .failure(.permanent("résultat absent"))
            }
        }
        return results
    }

    /// Traduit toute erreur levée par CloudKit en `StoreFailure` : l'éditeur ne connaît pas `CKError`.
    private func run<T>(_ body: () async throws -> T) async throws -> T {
        do { return try await body() } catch { throw Self.failure(for: error) }
    }

    // MARK: - Enregistrements

    /// Les champs du schéma déployé, ni plus ni moins.
    static func record(for desired: DesiredRecord, mac: String, publishedAt: Date) -> CKRecord {
        let id = CKRecord.ID(recordName: desired.name, zoneID: zoneID)
        switch desired.payload {
        case .feuille(let format, let instantane, _):
            let record = CKRecord(recordType: CloudSchema.Feuille.type, recordID: id)
            record[CloudSchema.Feuille.format] = Int64(format)
            record[CloudSchema.Feuille.instantane] = instantane
            record[CloudSchema.Feuille.mac] = mac
            record[CloudSchema.Feuille.publieLe] = publishedAt
            return record
        case .attente(let feuille, let titreFeuille, let question, let depuis):
            let record = CKRecord(recordType: CloudSchema.Attente.type, recordID: id)
            record[CloudSchema.Attente.feuille] = feuille
            record[CloudSchema.Attente.titreFeuille] = titreFeuille
            record[CloudSchema.Attente.question] = question
            record[CloudSchema.Attente.depuis] = depuis
            record[CloudSchema.Attente.mac] = mac
            return record
        case .alerte(let alerte):
            let record = CKRecord(recordType: CloudSchema.Alerte.type, recordID: id)
            record[CloudSchema.Alerte.niveau] = alerte.niveau.rawValue
            record[CloudSchema.Alerte.nombre] = Int64(alerte.nombre)
            record[CloudSchema.Alerte.feuille] = alerte.feuille
            record[CloudSchema.Alerte.titreFeuille] = alerte.titreFeuille
            record[CloudSchema.Alerte.question] = alerte.question
            record[CloudSchema.Alerte.depuis] = alerte.depuis
            record[CloudSchema.Alerte.mac] = mac
            return record
        }
    }

    static func stored(_ record: CKRecord) -> StoredRecord {
        let kind: RecordKind?
        switch record.recordType {
        case CloudSchema.Feuille.type: kind = .feuille
        case CloudSchema.Attente.type: kind = .attente
        case CloudSchema.Alerte.type: kind = .alerte
        default: kind = nil
        }
        return StoredRecord(
            name: record.recordID.recordName, kind: kind, mac: record[CloudSchema.Feuille.mac] as? String,
            publishedAt: record[CloudSchema.Feuille.publieLe] as? Date, createdAt: record.creationDate,
            format: (record[CloudSchema.Feuille.format] as? NSNumber)?.intValue,
            instantane: record[CloudSchema.Feuille.instantane] as? Data)
    }

    // MARK: - Erreurs

    /// L'ordre de commande des causes d'un échec partiel : la zone effacée, le compte, la zone perdue, puis le passager, la
    /// demande trop grande et le permanent, dans cet ordre.
    private static func rang(_ failure: StoreFailure) -> Int {
        switch failure {
        case .zoneDeletedByUser: 0
        case .noAccount: 1
        case .zoneMissing: 2
        case .transient: 3
        case .requestTooLarge: 4
        case .permanent: 5
        }
    }

    /// Le texte d'un échec permanent est un code, jamais un titre, une question ni un chemin.
    static func failure(for error: Error) -> StoreFailure {
        guard let cloudError = error as? CKError else { return .permanent("erreur inattendue") }
        switch cloudError.code {
        case .zoneNotFound: return .zoneMissing
        case .userDeletedZone: return .zoneDeletedByUser
        case .limitExceeded: return .requestTooLarge
        case .notAuthenticated: return .noAccount
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy,
             .accountTemporarilyUnavailable:
            return .transient(retryAfter: cloudError.retryAfterSeconds, code: cloudError.code.rawValue)
        case .quotaExceeded: return .permanent("quota iCloud dépassé")
        case .partialFailure:
            // Un échec partiel enveloppe les échecs de ses éléments : c'est la cause qui commande, jamais le code 2.
            // Le code 22 (`batchRequestFailed`) n'est que l'écho des autres échecs du lot : il n'est pas une cause.
            let causes = (cloudError.partialErrorsByItemID ?? [:]).values
                .filter { ($0 as? CKError)?.code != .batchRequestFailed }.map { failure(for: $0) }
            return causes.min { rang($0) < rang($1) }
                ?? .transient(retryAfter: cloudError.retryAfterSeconds, code: cloudError.code.rawValue)
        default: return .permanent("CKError \(cloudError.code.rawValue)")
        }
    }
}
