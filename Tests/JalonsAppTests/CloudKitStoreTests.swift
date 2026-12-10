import CloudKit
import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import Jalons

// Le magasin CloudKit sans CloudKit : seuls `CKRecord`, `CKRecord.ID`, `CKRecordZone.ID` et `CKError` se construisent,
// jamais `CKContainer` (il fait planter un processus sans droits iCloud). Les droits se simulent par `read` ; aucune
// valeur réelle, aucun accès au système.

private let macOne = "mac-0000000000000001"
private let published = Date(timeIntervalSince1970: 1_700_000_000)
private let since = Date(timeIntervalSince1970: 1_699_990_000)

private struct Unexpected: Error {}

/// `Result<Void, _>` n'est pas `Equatable` : on compare une description.
private func outcome(_ result: Result<Void, StoreFailure>?) -> String {
    switch result {
    case .success?: "ok"
    case .failure(let failure)?: "échec \(failure)"
    case nil: "absent"
    }
}

@Suite struct CloudKitStoreTests {
    private func demandeRecord(jeton: String? = "0123456789abcdef0123456789abcdef",
                               environnement: String? = "development") -> CKRecord {
        let record = CKRecord(recordType: CloudSchema.Suivi.type,
                              recordID: CKRecord.ID(recordName: CloudSchema.Suivi.nom, zoneID: CloudKitStore.zoneID))
        record[CloudSchema.Suivi.jeton] = jeton
        record[CloudSchema.Suivi.feuille] = "feuille-0000000000000001"
        record[CloudSchema.Suivi.mac] = macOne
        record[CloudSchema.Suivi.plan] = "phase-2-inventaire.md"
        record[CloudSchema.Suivi.debut] = since
        record[CloudSchema.Suivi.environnement] = environnement
        record[CloudSchema.Suivi.activite] = "activite-fictive"
        return record
    }

    @Test func aDemandeRecordReadsAsLue() {
        let expected = DemandeSuivi(jeton: "0123456789abcdef0123456789abcdef", feuille: "feuille-0000000000000001",
                                    mac: macOne, plan: "phase-2-inventaire.md", debut: since, environnement: .development,
                                    activite: "activite-fictive")
        #expect(CloudKitStore.lecture(demandeRecord()) == .lue(expected))
        #expect(CloudKitStore.lecture(demandeRecord(environnement: "production")) != .lue(expected))
    }

    @Test func aMalformedDemandeIsUnreadable() {
        #expect(CloudKitStore.lecture(demandeRecord(jeton: "pas-hexadecimal")) == .illisible)
        #expect(CloudKitStore.lecture(demandeRecord(jeton: nil)) == .illisible)
        #expect(CloudKitStore.lecture(demandeRecord(environnement: "autre")) == .illisible)
        let sansDebut = demandeRecord()
        sansDebut[CloudSchema.Suivi.debut] = nil
        #expect(CloudKitStore.lecture(sansDebut) == .illisible)
    }

    @Test func noRecordIsAbsent() {
        #expect(CloudKitStore.lecture(nil) == .absente)
    }

    @Test func recordsCarryExactlyTheDeployedFields() throws {
        let payload = Data("instantane-fictif".utf8)
        let sheet = DesiredRecord(name: "feuille-0000000000000001",
                                  payload: .feuille(format: 1, instantane: payload, specName: "spec-fictive.md"),
                                  digest: Data())
        let sheetRecord = CloudKitStore.record(for: sheet, mac: macOne, publishedAt: published)
        #expect(Set(sheetRecord.allKeys()) == ["format", "instantane", "mac", "publieLe"])
        #expect(sheetRecord.recordType == "Feuille")
        #expect(sheetRecord.recordID.recordName == "feuille-0000000000000001")
        #expect(sheetRecord.recordID.zoneID.zoneName == "Jalons")
        #expect(sheetRecord["format"] as? Int64 == 1)
        #expect(sheetRecord["instantane"] as? Data == payload)
        #expect(sheetRecord["mac"] as? String == macOne)
        #expect(sheetRecord["publieLe"] as? Date == published)

        let wait = DesiredRecord(name: "attente-session-1-tour-1",
                                 payload: .attente(feuille: "feuille-0000000000000001", titreFeuille: "Feuille fictive",
                                                   question: "Question fictive ?", depuis: since),
                                 digest: Data())
        let waitRecord = CloudKitStore.record(for: wait, mac: macOne, publishedAt: published)
        #expect(Set(waitRecord.allKeys()) == ["depuis", "feuille", "mac", "question", "titreFeuille"])
        #expect(waitRecord.recordType == "Attente")
        #expect(waitRecord.recordID.recordName == "attente-session-1-tour-1")
        #expect(waitRecord.recordID.zoneID.zoneName == "Jalons")
        #expect(waitRecord["feuille"] as? String == "feuille-0000000000000001")
        #expect(waitRecord["titreFeuille"] as? String == "Feuille fictive")
        #expect(waitRecord["question"] as? String == "Question fictive ?")
        #expect(waitRecord["depuis"] as? Date == since)
        #expect(waitRecord["mac"] as? String == macOne)
    }

    @Test func storedReadsBackWhatRecordWrote() {
        let payload = Data("instantane-fictif".utf8)
        let sheet = DesiredRecord(name: "feuille-0000000000000001",
                                  payload: .feuille(format: 1, instantane: payload, specName: "spec-fictive.md"),
                                  digest: Data())
        #expect(CloudKitStore.stored(CloudKitStore.record(for: sheet, mac: macOne, publishedAt: published))
                == StoredRecord(name: "feuille-0000000000000001", kind: .feuille, mac: macOne, publishedAt: published,
                                createdAt: nil, format: 1, instantane: payload))

        let wait = DesiredRecord(name: "attente-session-1-tour-1",
                                 payload: .attente(feuille: "feuille-0000000000000001", titreFeuille: "Feuille fictive",
                                                   question: "Question fictive ?", depuis: since),
                                 digest: Data())
        #expect(CloudKitStore.stored(CloudKitStore.record(for: wait, mac: macOne, publishedAt: published))
                == StoredRecord(name: "attente-session-1-tour-1", kind: .attente, mac: macOne, publishedAt: nil,
                                createdAt: nil, format: nil, instantane: nil))

        let stranger = CKRecord(recordType: "Autre", recordID: CKRecord.ID(recordName: "autre-1",
                                zoneID: CKRecordZone.ID(zoneName: "Jalons", ownerName: CKCurrentUserDefaultName)))
        #expect(CloudKitStore.stored(stranger).kind == nil)
    }

    private func alerte() -> AlerteVoulue {
        AlerteVoulue(nom: "alerte-1700000000000", niveau: .passif, nombre: 3, feuille: "feuille-0000000000000001",
                     titreFeuille: "Feuille fictive", question: "Question fictive ?", depuis: since)
    }

    @Test func anAlertRecordCarriesTheSchemaFieldsOnly() {
        let wanted = DesiredRecord(name: "alerte-1700000000000", payload: .alerte(alerte()), digest: Data())
        let record = CloudKitStore.record(for: wanted, mac: macOne, publishedAt: published)
        #expect(Set(record.allKeys()) == ["niveau", "nombre", "feuille", "titreFeuille", "question", "depuis", "mac"])
        #expect(record.recordType == "Alerte")
        #expect(record.recordID.recordName == "alerte-1700000000000")
        #expect(record.recordID.zoneID.zoneName == "Jalons")
        #expect(record["niveau"] as? String == "passif")
        #expect(record["nombre"] as? Int64 == 3)
        #expect(record["feuille"] as? String == "feuille-0000000000000001")
        #expect(record["titreFeuille"] as? String == "Feuille fictive")
        #expect(record["question"] as? String == "Question fictive ?")
        #expect(record["depuis"] as? Date == since)
        #expect(record["mac"] as? String == macOne)
    }

    @Test func aStoredAlertReadsAsAlerte() {
        let wanted = DesiredRecord(name: "alerte-1700000000000", payload: .alerte(alerte()), digest: Data())
        #expect(CloudKitStore.stored(CloudKitStore.record(for: wanted, mac: macOne, publishedAt: published))
                == StoredRecord(name: "alerte-1700000000000", kind: .alerte, mac: macOne, publishedAt: nil,
                                createdAt: nil, format: nil, instantane: nil))
    }

    @Test func errorsAreClassified() {
        func ck(_ code: CKError.Code) -> Error { CKError(code, userInfo: [CKErrorRetryAfterKey: 7.0]) }
        let cases: [(Error, StoreFailure)] = [
            (ck(.zoneNotFound), .zoneMissing),
            (ck(.userDeletedZone), .zoneDeletedByUser),
            (ck(.limitExceeded), .requestTooLarge),
            (ck(.notAuthenticated), .noAccount),
            (ck(.networkUnavailable), .transient(retryAfter: 7, code: CKError.Code.networkUnavailable.rawValue)),
            (ck(.networkFailure), .transient(retryAfter: 7, code: CKError.Code.networkFailure.rawValue)),
            (ck(.serviceUnavailable), .transient(retryAfter: 7, code: CKError.Code.serviceUnavailable.rawValue)),
            (ck(.requestRateLimited), .transient(retryAfter: 7, code: CKError.Code.requestRateLimited.rawValue)),
            (ck(.zoneBusy), .transient(retryAfter: 7, code: CKError.Code.zoneBusy.rawValue)),
            (ck(.accountTemporarilyUnavailable), .transient(retryAfter: 7, code: CKError.Code.accountTemporarilyUnavailable.rawValue)),
            (ck(.quotaExceeded), .permanent("quota iCloud dépassé")),
            (ck(.internalError), .permanent("CKError 1")),
            (CKError(.networkUnavailable), .transient(retryAfter: nil, code: CKError.Code.networkUnavailable.rawValue)),
            (Unexpected(), .permanent("erreur inattendue")),
        ]
        for (error, expected) in cases {
            #expect(CloudKitStore.failure(for: error) == expected, "pour \(error)")
        }
    }

    @Test func aPartialFailureIsClassifiedByItsItemsNotAsAPermanentCode() {
        func id(_ name: String) -> CKRecord.ID { CKRecord.ID(recordName: name, zoneID: CloudKitStore.zoneID) }
        func partial(_ items: [CKRecord.ID: Error]) -> Error {
            CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: items])
        }
        #expect(CloudKitStore.failure(for: partial([id("a"): CKError(.zoneNotFound)])) == .zoneMissing)
        // Plusieurs causes : celle qui commande l'emporte, quel que soit l'ordre du dictionnaire.
        let mixed = partial([id("a"): CKError(.networkFailure), id("b"): CKError(.zoneNotFound), id("c"): CKError(.internalError)])
        #expect(CloudKitStore.failure(for: mixed) == .zoneMissing)
        #expect(CloudKitStore.failure(for: partial([id("a"): CKError(.internalError)])) == .permanent("CKError 1"))
        // Sans cause lisible, l'échec est passager : il n'affiche pas un code brut permanent.
        #expect(CloudKitStore.failure(for: CKError(.partialFailure))
                == .transient(retryAfter: nil, code: CKError.Code.partialFailure.rawValue))
    }

    /// M3 : deux causes de même rang donnent le même résultat quel que soit l'ordre du dictionnaire ; le code 22 (écho
    /// du lot) n'est pas une cause.
    @Test func aPartialFailureWithSeveralCausesOfRankThreeIsDeterministic() {
        let transitoire = StoreFailure.transient(retryAfter: nil, code: CKError.Code.networkFailure.rawValue)
        let cas: [(causes: [CKError.Code], attendu: StoreFailure)] = [
            ([.internalError, .networkFailure], transitoire),
            ([.limitExceeded, .internalError], .requestTooLarge),
            ([.networkFailure, .limitExceeded], transitoire),
            ([.batchRequestFailed, .networkFailure], transitoire),
            ([.batchRequestFailed, .limitExceeded], .requestTooLarge),
            ([.batchRequestFailed, .internalError], .permanent("CKError 1")),
            ([.batchRequestFailed, .internalError, .networkFailure, .limitExceeded], transitoire),
        ]
        for (causes, attendu) in cas {
            for ordre in [causes, causes.reversed()] {
                for essai in 0..<40 {
                    var items: [CKRecord.ID: Error] = [:]
                    for (i, code) in ordre.enumerated() {
                        items[CKRecord.ID(recordName: "e\(essai)-\(i)", zoneID: CloudKitStore.zoneID)] = CKError(code)
                    }
                    let echec = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: items])
                    #expect(CloudKitStore.failure(for: echec) == attendu, "causes \(ordre.map(\.rawValue)), essai \(essai)")
                }
            }
        }
    }

    @Test func perRecordAnswersAreTranslated() {
        func id(_ name: String) -> CKRecord.ID { CKRecord.ID(recordName: name, zoneID: CloudKitStore.zoneID) }
        func record(_ name: String) -> CKRecord { CKRecord(recordType: "Feuille", recordID: id(name)) }
        let saved = CloudKitStore.results(
            saves: ["ecrit", "perdu", "absent"], deletes: [],
            saveResults: [id("ecrit"): .success(record("ecrit")),
                          id("perdu"): .failure(CKError(.zoneNotFound))],
            deleteResults: [:])
        #expect(outcome(saved["ecrit"]) == "ok")
        // Une zone perdue pour un seul enregistrement remonte comme `zoneMissing`.
        #expect(outcome(saved["perdu"]) == outcome(Result<Void, StoreFailure>.failure(.zoneMissing)))
        // Un résultat absent est un échec permanent, jamais une réussite.
        #expect(outcome(saved["absent"]) == outcome(Result<Void, StoreFailure>.failure(.permanent("résultat absent"))))
        #expect(saved.count == 3)

        let deleted = CloudKitStore.results(
            saves: [], deletes: ["efface", "deja-efface", "refuse", "perdu", "absent"],
            saveResults: [:],
            deleteResults: [id("efface"): .success(()),
                            id("deja-efface"): .failure(CKError(.unknownItem)),
                            id("refuse"): .failure(CKError(.quotaExceeded)),
                            id("perdu"): .failure(CKError(.zoneNotFound))])
        #expect(outcome(deleted["efface"]) == "ok")
        // Un enregistrement déjà effacé est un effacement réussi.
        #expect(outcome(deleted["deja-efface"]) == "ok")
        // Les autres erreurs d'un effacement restent des échecs.
        #expect(outcome(deleted["refuse"]) == outcome(Result<Void, StoreFailure>.failure(.permanent("quota iCloud dépassé"))))
        #expect(outcome(deleted["perdu"]) == outcome(Result<Void, StoreFailure>.failure(.zoneMissing)))
        #expect(outcome(deleted["absent"]) == outcome(Result<Void, StoreFailure>.failure(.permanent("résultat absent"))))
        #expect(deleted.count == 5)

        // Un `unknownItem` n'est une réussite que pour un effacement : une écriture reste un échec.
        let unknownSave = CloudKitStore.results(saves: ["x"], deletes: [],
                                                saveResults: [id("x"): .failure(CKError(.unknownItem))],
                                                deleteResults: [:])
        #expect(outcome(unknownSave["x"]) == outcome(Result<Void, StoreFailure>.failure(.permanent("CKError \(CKError.Code.unknownItem.rawValue)"))))
    }

    @Test func entitlementsWithoutCloudKitOrContainerOrProductionAreRefused() {
        let container = "iCloud.io.github.djoko-cli.jalons"
        let noProfile = "app construite sans profil"
        func signed(_ values: [String: Any]) -> (String) -> Any? { { values[$0] } }
        let services = "com.apple.developer.icloud-services"
        let containers = "com.apple.developer.icloud-container-identifiers"
        let environment = "com.apple.developer.icloud-container-environment"

        // Tout y est : des services listés, ou « * ».
        #expect(ICloudEntitlements.missingReason(read: signed([services: ["CloudKit"], containers: [container],
                                                                environment: "Production"])) == nil)
        #expect(ICloudEntitlements.missingReason(read: signed([services: "*", containers: [container],
                                                                environment: "Production"])) == nil)
        // Pas de CloudKit dans les services, ou aucun droit du tout (app ad hoc).
        #expect(ICloudEntitlements.missingReason(read: signed([services: ["CloudDocuments"], containers: [container],
                                                                environment: "Production"])) == noProfile)
        #expect(ICloudEntitlements.missingReason(read: signed([:])) == noProfile)
        // Un autre conteneur.
        #expect(ICloudEntitlements.missingReason(read: signed([services: ["CloudKit"],
                                                                containers: ["iCloud.exemple.autre"],
                                                                environment: "Production"])) == noProfile)
        // Un autre environnement, ou aucun.
        #expect(ICloudEntitlements.missingReason(read: signed([services: ["CloudKit"], containers: [container],
                                                                environment: "Development"]))
                == "environnement iCloud autre que Production")
        #expect(ICloudEntitlements.missingReason(read: signed([services: ["CloudKit"], containers: [container]]))
                == "environnement iCloud autre que Production")
    }

    @Test func macIdentityIsStableAndHidesTheUUID() {
        let uuid = (0..<16).map { UInt8($0) }
        let identity = MacIdentity.identifier(hostUUID: uuid)
        #expect(identity == "mac-6aa992a18d7a5dab")
        #expect(MacIdentity.identifier(hostUUID: uuid) == identity)
        #expect(!identity.contains("000102030405"))
        #expect(!identity.contains("0f"+"0e"))
        #expect(MacIdentity.identifier(hostUUID: (1...16).map { UInt8($0) }) != identity)
        #expect(MacIdentity.identifier(hostUUID: (1...16).map { UInt8($0) }) == "mac-948334cbac23a3c2")
    }
}
