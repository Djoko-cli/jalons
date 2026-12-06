import CloudKit
import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsLecture

/// Une erreur qui ne vient pas de CloudKit.
private struct ErreurEtrangere: Error {}
private struct Boite<T>: Error { let valeur: T }

/// Aucun test ne crée de conteneur iCloud : un processus sans droits iCloud plante (code 133). Tout passe par les fonctions
/// statiques, des `CKRecord` et des `CKError` construits.
@Suite struct CloudKitSourceZoneTests {
    static let zone = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)
    static let publie = Temoin.date(12, 4, 16, 5)
    static let depuis = Temoin.date(12, 4, 9, 30)
    static let octets = Data("instantane-inventé".utf8)

    static func feuille(sans manquant: String? = nil, nom: String = "F-1") -> CKRecord {
        let r = CKRecord(recordType: CloudSchema.Feuille.type, recordID: CKRecord.ID(recordName: nom, zoneID: zone))
        let champs: [(String, CKRecordValue)] = [
            (CloudSchema.Feuille.format, Int64(1) as NSNumber), (CloudSchema.Feuille.instantane, octets as NSData),
            (CloudSchema.Feuille.mac, "mac-1" as NSString), (CloudSchema.Feuille.publieLe, publie as NSDate)]
        for (cle, valeur) in champs where cle != manquant { r[cle] = valeur }
        return r
    }

    static func attente(sans manquant: String? = nil, nom: String = "A-1") -> CKRecord {
        let r = CKRecord(recordType: CloudSchema.Attente.type, recordID: CKRecord.ID(recordName: nom, zoneID: zone))
        let champs: [(String, CKRecordValue)] = [
            (CloudSchema.Attente.feuille, "F-1" as NSString), (CloudSchema.Attente.titreFeuille, "Feuille inventée" as NSString),
            (CloudSchema.Attente.question, "Question inventée" as NSString), (CloudSchema.Attente.depuis, depuis as NSDate),
            (CloudSchema.Attente.mac, "mac-1" as NSString)]
        for (cle, valeur) in champs where cle != manquant { r[cle] = valeur }
        return r
    }

    @Test func aFeuilleRecordBecomesAFeuille() {
        let attendu = EnregistrementZone.feuille(FeuilleLue(nom: "F-1", format: 1, instantane: Self.octets, mac: "mac-1",
                                                           publieLe: Self.publie))
        #expect(CloudKitSourceZone.enregistrement(Self.feuille()) == attendu)
        // Le format se lit aussi en `Int` natif.
        let r = Self.feuille(sans: CloudSchema.Feuille.format)
        r[CloudSchema.Feuille.format] = 1 as NSNumber
        #expect(CloudKitSourceZone.enregistrement(r) == attendu)
    }

    @Test func anAttenteRecordBecomesAnAttente() {
        let attendu = EnregistrementZone.attente(AttenteLue(nom: "A-1", feuille: "F-1", titreFeuille: "Feuille inventée",
                                                           question: "Question inventée", depuis: Self.depuis, mac: "mac-1"))
        #expect(CloudKitSourceZone.enregistrement(Self.attente()) == attendu)
    }

    @Test func aRecordMissingAFieldIsIgnored() {
        // Le témoin complet est reconnu : sans lui, « nil partout » passerait.
        #expect(CloudKitSourceZone.enregistrement(Self.feuille()) != nil)
        #expect(CloudKitSourceZone.enregistrement(Self.attente()) != nil)
        let feuilles = [CloudSchema.Feuille.format, CloudSchema.Feuille.instantane, CloudSchema.Feuille.mac,
                        CloudSchema.Feuille.publieLe]
        let attentes = [CloudSchema.Attente.feuille, CloudSchema.Attente.titreFeuille, CloudSchema.Attente.question,
                        CloudSchema.Attente.depuis, CloudSchema.Attente.mac]
        #expect(feuilles.count + attentes.count == 9)
        for champ in feuilles {
            #expect(CloudKitSourceZone.enregistrement(Self.feuille(sans: champ)) == nil, "Feuille sans \(champ)")
        }
        for champ in attentes {
            #expect(CloudKitSourceZone.enregistrement(Self.attente(sans: champ)) == nil, "Attente sans \(champ)")
        }
    }

    @Test func aFieldOfAnotherTypeIsIgnored() {
        #expect(CloudKitSourceZone.enregistrement(Self.feuille()) != nil)
        #expect(CloudKitSourceZone.enregistrement(Self.attente()) != nil)
        let r = Self.feuille()
        r[CloudSchema.Feuille.publieLe] = "demain" as NSString
        #expect(CloudKitSourceZone.enregistrement(r) == nil)
        let f = Self.feuille()
        f[CloudSchema.Feuille.format] = "1" as NSString
        #expect(CloudKitSourceZone.enregistrement(f) == nil)
        let i = Self.feuille()
        i[CloudSchema.Feuille.instantane] = "texte" as NSString
        #expect(CloudKitSourceZone.enregistrement(i) == nil)
        let q = Self.attente()
        q[CloudSchema.Attente.question] = 3 as NSNumber
        #expect(CloudKitSourceZone.enregistrement(q) == nil)
        let d = Self.attente()
        d[CloudSchema.Attente.depuis] = "hier" as NSString
        #expect(CloudKitSourceZone.enregistrement(d) == nil)
    }

    @Test func anUnknownTypeIsIgnored() {
        let r = CKRecord(recordType: "Autre", recordID: CKRecord.ID(recordName: "X-1", zoneID: Self.zone))
        r[CloudSchema.Feuille.format] = 1 as NSNumber
        r[CloudSchema.Feuille.instantane] = Self.octets as NSData
        r[CloudSchema.Feuille.mac] = "mac-1" as NSString
        r[CloudSchema.Feuille.publieLe] = Self.publie as NSDate
        #expect(CloudKitSourceZone.enregistrement(Self.feuille()) != nil)
        #expect(CloudKitSourceZone.enregistrement(r) == nil)
    }

    static func ck(_ code: Int) -> CKError { CKError(CKError.Code(rawValue: code)!) }

    @Test func theErrorsAreClassified() {
        let table: [(Int, ErreurLecture)] = [
            (21, .jetonPerime), (26, .zoneAbsente), (28, .zoneAbsente), (9, .compteAbsent),
            (3, .passagere("ck=3")), (4, .passagere("ck=4")), (6, .passagere("ck=6")), (7, .passagere("ck=7")),
            (23, .passagere("ck=23")), (36, .passagere("ck=36")),
            (2, .passagere("ck=2")),
            (10, .definitive("ck=10")), (12, .definitive("ck=12"))]
        for (code, attendu) in table {
            #expect(CloudKitSourceZone.erreur(Self.ck(code)) == attendu, "code \(code)")
        }
        #expect(CloudKitSourceZone.erreur(ErreurEtrangere()) == .definitive("type=ErreurEtrangere"))
        #expect(CloudKitSourceZone.erreur(Boite(valeur: 1)) == .definitive("type=BoiteInt"))
    }

    @Test func aPartialFailureOfMissingZonesIsAMissingZone() {
        func partielle(_ erreurs: [CKError]) -> CKError {
            var par: [AnyHashable: Error] = [:]
            for (i, e) in erreurs.enumerated() { par[CKRecordZone.ID(zoneName: "Z\(i)", ownerName: CKCurrentUserDefaultName)] = e }
            return CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: par])
        }
        #expect(CloudKitSourceZone.erreur(partielle([Self.ck(26)])) == .zoneAbsente)
        #expect(CloudKitSourceZone.erreur(partielle([Self.ck(26), Self.ck(28)])) == .zoneAbsente)
        #expect(CloudKitSourceZone.erreur(partielle([Self.ck(26), Self.ck(4)])) == .passagere("ck=2"))
        #expect(CloudKitSourceZone.erreur(partielle([Self.ck(4)])) == .passagere("ck=2"))
        // Sans erreur par élément, rien ne dit que la zone manque.
        #expect(CloudKitSourceZone.erreur(partielle([])) == .passagere("ck=2"))
    }

    @Test func aProductionRefusalIsSaid() {
        let refus = CKError(.invalidArguments, userInfo: [
            "ServerErrorDescription": "attempting to create a subscription in a production container"])
        #expect(CloudKitSourceZone.erreur(refus) == .definitive("ck=12 refus=production"))
        // Le message du serveur n'entre jamais dans le texte.
        if case .definitive(let texte) = CloudKitSourceZone.erreur(refus) { #expect(!texte.contains("subscription")) }
        // Le même code sans ce message reste un simple code.
        #expect(CloudKitSourceZone.erreur(CKError(.invalidArguments, userInfo: ["ServerErrorDescription": "autre"]))
                == .definitive("ck=12"))
    }

    @Test func theSubscriptionIsSilentOnTheJalonsZone() throws {
        let abonnement = CloudKitSourceZone.abonnement()
        #expect(abonnement.zoneID == Self.zone)
        #expect(abonnement.zoneID.zoneName == "Jalons")
        #expect(abonnement.subscriptionID == "jalons-zone")
        let info = try #require(abonnement.notificationInfo)
        #expect(info.shouldSendContentAvailable)
        #expect(info.title == nil)
        #expect(info.alertBody == nil)
        #expect(info.soundName == nil)
        #expect(!info.shouldBadge)
    }

    @Test func garbageTokenDataIsAnExpiredToken() throws {
        #expect(try CloudKitSourceZone.jeton(nil) == nil)
        #expect(throws: ErreurLecture.jetonPerime) { try CloudKitSourceZone.jeton(Data("x".utf8)) }
        #expect(throws: ErreurLecture.jetonPerime) { try CloudKitSourceZone.jeton(Data()) }
        // Une archive valide d'une autre classe n'est pas un jeton.
        let autre = try NSKeyedArchiver.archivedData(withRootObject: "texte" as NSString, requiringSecureCoding: true)
        #expect(throws: ErreurLecture.jetonPerime) { try CloudKitSourceZone.jeton(autre) }
    }

    @Test func aRefusedSubscriptionIsAnError() {
        let refus = CKError(.permissionFailure)
        #expect(throws: ErreurLecture.definitive("ck=10")) {
            try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .failure(refus)], abonnements: [])
        }
        let production = CKError(.invalidArguments, userInfo: [
            "ServerErrorDescription": "attempting to create a subscription in a production container"])
        #expect(throws: ErreurLecture.definitive("ck=12 refus=production")) {
            try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .failure(production)], abonnements: [])
        }
        // Un résultat qui manque n'est pas une réussite.
        #expect(throws: ErreurLecture.definitive("abonnement=sans_reponse")) {
            try CloudKitSourceZone.compteRendu(saveResults: [:], abonnements: [])
        }
    }

    @Test func anAcceptedSubscriptionIsReported() throws {
        let zone = CloudKitSourceZone.abonnement()
        let requete = CKQuerySubscription(recordType: "Feuille", predicate: NSPredicate(value: true),
                                          subscriptionID: "requete-1", options: [.firesOnRecordCreation])
        let base = CKDatabaseSubscription(subscriptionID: "base-1")
        let texte = try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .success(zone)],
                                                       abonnements: [zone, requete, base])
        #expect(texte == "abonnement=jalons-zone etat=enregistre total=3 sub=jalons-zone:zone sub=requete-1:requete sub=base-1:base")
    }

    @Test func theReportKeepsFiveSubscriptionsAndCleansTheirIdentifiers() throws {
        let zone = CloudKitSourceZone.abonnement()
        let sales = CKDatabaseSubscription(subscriptionID: "Titre secret/é " + String(repeating: "x", count: 60))
        let autres = (1...6).map { CKDatabaseSubscription(subscriptionID: "b\($0)") }
        let texte = try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .success(zone)],
                                                       abonnements: [sales] + autres)
        let mots = texte.split(separator: " ")
        #expect(mots.count == 3 + 5)
        #expect(mots.prefix(3) == ["abonnement=jalons-zone", "etat=enregistre", "total=7"])
        let premier = try #require(mots.dropFirst(3).first)
        #expect(premier == "sub=Titresecret" + String(repeating: "x", count: 29) + ":base")
        #expect(mots.dropFirst(4).first == "sub=b1:base")
    }

    @Test func everySourceTextPassesTheJournalFilter() throws {
        var textes: [String] = []
        let erreurs: [any Error] = [
            Self.ck(21), Self.ck(26), Self.ck(9), Self.ck(3), Self.ck(2), Self.ck(10), ErreurEtrangere(), Boite(valeur: "x"),
            CKError(.invalidArguments, userInfo: ["ServerErrorDescription": "in a production container"])]
        for e in erreurs {
            switch CloudKitSourceZone.erreur(e) {
            case .passagere(let t), .definitive(let t): textes.append(t)
            default: break
            }
        }
        let zone = CloudKitSourceZone.abonnement()
        textes.append(try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .success(zone)], abonnements: [zone]))
        for e in [CKError(.permissionFailure) as any Error, ErreurEtrangere()] {
            do { _ = try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .failure(e)], abonnements: []) } catch let l as ErreurLecture {
                if case .passagere(let t) = l { textes.append(t) }
                if case .definitive(let t) = l { textes.append(t) }
            }
        }
        #expect(textes.count == 9)
        for texte in textes { #expect(TexteSource.filtrer(texte) == texte, "« \(texte) »") }
    }

    /// Le refus de Production est dit même quand la liste des abonnements échouerait : on juge l'enregistrement d'abord.
    @Test func aRefusalIsSaidEvenIfTheListFails() async {
        let refus = CKError(.invalidArguments, userInfo: [
            "ServerErrorDescription": "attempting to create a subscription in a production container"])
        let appels = Compteur()
        do {
            _ = try await CloudKitSourceZone.abonner(
                sauver: { [CloudKitSourceZone.abonnementID: .failure(refus)] },
                lister: { await appels.ajouter(); throw CKError(.networkFailure) })
            Issue.record("le refus aurait dû être levé")
        } catch {
            #expect(error as? ErreurLecture == .definitive("ck=12 refus=production"))
        }
        #expect(await appels.valeur == 0)
    }
}

private actor Compteur {
    private(set) var valeur = 0
    func ajouter() { valeur += 1 }
}
