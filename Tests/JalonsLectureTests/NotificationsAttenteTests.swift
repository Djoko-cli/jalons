import CloudKit
import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsLecture

/// Aucun test ne crée de `CKContainer` : tout passe par des fonctions statiques, des dictionnaires de notification et des
/// `CKError` construits.
@Suite struct NotificationsAttenteTests {
    static let zone = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)
    static let maintenant = Temoin.date(12, 4, 16, 15)

    /// Le dépôt, depuis l'emplacement de ce fichier : les fixtures et le fichier de textes se lisent sans ressource SwiftPM.
    static var racine: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    static func charge() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/charge-attente.json")
        let objet = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        return try #require(objet as? [String: Any])
    }

    // MARK: - L'abonnement

    @Test func theWaitSubscriptionFiresOnCreationOnly() {
        let abonnement = CloudKitSourceZone.abonnementAttentes()
        #expect(abonnement.recordType == CloudSchema.Attente.type)
        #expect(abonnement.recordType == "Attente")
        #expect(abonnement.subscriptionID == "jalons-attentes")
        #expect(CloudKitSourceZone.abonnementAttentesID == "jalons-attentes")
        #expect(abonnement.zoneID == Self.zone)
        #expect(abonnement.zoneID?.zoneName == "Jalons")
        #expect(abonnement.querySubscriptionOptions == [.firesOnRecordCreation])
        #expect(abonnement.predicate.predicateFormat == NSPredicate(value: true).predicateFormat)
    }

    @Test func theWaitNotificationCarriesItsTextSoundAndFields() throws {
        let info = try #require(CloudKitSourceZone.abonnementAttentes().notificationInfo)
        #expect(info.alertLocalizationKey == "ATTENTE_ALERTE")
        #expect(info.alertLocalizationKey == TexteNotification.cle)
        #expect(info.alertLocalizationArgs == [CloudSchema.Attente.titreFeuille, CloudSchema.Attente.question])
        #expect(info.soundName == "default")
        #expect(info.desiredKeys == [CloudSchema.Attente.feuille, CloudSchema.Attente.titreFeuille, CloudSchema.Attente.question])
        #expect(info.shouldSendMutableContent)
        #expect(info.shouldSendContentAvailable)
    }

    @Test func aWaitSubscriptionIsSavedThenReported() async throws {
        let attentes = CloudKitSourceZone.abonnementAttentes()
        let zone = CloudKitSourceZone.abonnement()
        let texte = try await CloudKitSourceZone.abonner(
            sauver: { ["jalons-attentes": .success(attentes)] }, lister: { [zone, attentes] }, pour: "jalons-attentes")
        #expect(texte == "abonnement=jalons-attentes etat=enregistre total=2 sub=jalons-zone:zone sub=jalons-attentes:requete")
        // L'ancienne forme, sans identifiant, reste celle de la zone.
        let ancien = try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .success(zone)], abonnements: [zone])
        #expect(ancien == "abonnement=jalons-zone etat=enregistre total=1 sub=jalons-zone:zone")
        #expect(throws: ErreurLecture.definitive("abonnement=sans_reponse")) {
            try CloudKitSourceZone.compteRendu(pour: "jalons-attentes", saveResults: ["jalons-zone": .success(zone)],
                                               abonnements: [])
        }
    }

    @Test func aRefusedWaitSubscriptionSaysProduction() async {
        let refus = CKError(.invalidArguments, userInfo: [
            "ServerErrorDescription": "attempting to create a subscription in a production container"])
        await #expect(throws: ErreurLecture.definitive("ck=12 refus=production")) {
            _ = try await CloudKitSourceZone.abonner(sauver: { ["jalons-attentes": .failure(refus)] },
                                                     lister: { [] }, pour: "jalons-attentes")
        }
    }

    @Test func unsubscribingAnAbsentWaitIsASuccess() async throws {
        let id = "jalons-attentes"
        #expect(try await CloudKitSourceZone.desabonner(retirer: { [id: .success(())] }) == "abonnement=jalons-attentes etat=retire")
        #expect(try await CloudKitSourceZone.desabonner(retirer: { [id: .failure(CKError(.unknownItem))] })
                == "abonnement=jalons-attentes etat=absent")
        let partiel = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.unknownItem)]])
        #expect(try await CloudKitSourceZone.desabonner(retirer: { throw partiel }) == "abonnement=jalons-attentes etat=absent")
        await #expect(throws: ErreurLecture.passagere("ck=3")) {
            _ = try await CloudKitSourceZone.desabonner(retirer: { [id: .failure(CKError(.networkUnavailable))] })
        }
        await #expect(throws: ErreurLecture.definitive("abonnement=sans_reponse")) {
            _ = try await CloudKitSourceZone.desabonner(retirer: { [:] })
        }
        await #expect(throws: ErreurLecture.compteAbsent) {
            _ = try await CloudKitSourceZone.desabonner(retirer: { throw CKError(.notAuthenticated) })
        }
    }

    // MARK: - Le texte

    @Test func theNotificationTextIsTheOneOfTheStringsFile() throws {
        let url = Self.racine.appendingPathComponent("iPhone/Jalons/fr.lproj/Localizable.strings")
        let textes = try #require(NSDictionary(contentsOf: url) as? [String: String])
        let modele = try #require(textes[TexteNotification.cle])
        let attendu = String(format: modele, "Verger d'essai", "Choisir a ou b ?")
        #expect(attendu.hasPrefix("Un plan t'attend"))
        #expect(TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?") == attendu)
    }

    // MARK: - La lecture de la charge

    @Test func theWaitIsReadFromACloudKitPayload() throws {
        let charge = try Self.charge()
        // Le témoin : l'analyseur d'Apple lui-même y voit une notification de requête.
        #expect(CKNotification(fromRemoteNotificationDictionary: charge) is CKQueryNotification)
        let lue = try #require(NotificationsAttente.lire(charge))
        #expect(lue == NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Feuille inventée",
                                           question: "Question inventée ?"))
    }

    @Test func aZonePayloadIsNotAWait() throws {
        let zone: [String: Any] = [
            "aps": ["content-available": 1],
            "ck": ["nid": "00000000-0000-0000-0000-000000000002", "cid": "iCloud.io.github.djoko-cli.jalons", "fet": "t",
                   "met": ["zid": "Jalons", "zoid": "_0000000000000001", "sid": "jalons-zone", "dbs": 1]]]
        #expect(CKNotification(fromRemoteNotificationDictionary: zone) is CKRecordZoneNotification)
        #expect(NotificationsAttente.lire(zone) == nil)
        // Une notification de requête d'un autre abonnement n'est pas une attente non plus.
        var charge = try Self.charge()
        var ck = try #require(charge["ck"] as? [String: Any])
        var qry = try #require(ck["qry"] as? [String: Any])
        qry["sid"] = "jalons-zone"
        ck["qry"] = qry
        charge["ck"] = ck
        let autre = try #require(CKNotification(fromRemoteNotificationDictionary: charge) as? CKQueryNotification)
        #expect(autre.subscriptionID == "jalons-zone")
        #expect(NotificationsAttente.lire(charge) == nil)
    }

    @Test func aForeignPayloadIsIgnored() throws {
        #expect(NotificationsAttente.lire([:]) == nil)
        #expect(NotificationsAttente.lire(["aps": ["alert": "texte"]]) == nil)
        // Une charge de requête sans enregistrement n'est pas une attente.
        var charge = try Self.charge()
        var ck = try #require(charge["ck"] as? [String: Any])
        var qry = try #require(ck["qry"] as? [String: Any])
        qry["rid"] = nil
        ck["qry"] = qry
        charge["ck"] = ck
        #expect(NotificationsAttente.lire(charge) == nil)
    }

    @Test func aWaitWithoutItsFieldsIsStillAWait() throws {
        var charge = try Self.charge()
        var ck = try #require(charge["ck"] as? [String: Any])
        var qry = try #require(ck["qry"] as? [String: Any])
        qry["af"] = nil
        ck["qry"] = qry
        charge["ck"] = ck
        #expect(NotificationsAttente.lire(charge) == NotificationAttente(nomAttente: "A-1", feuille: nil, titreFeuille: nil, question: nil))
    }

    // MARK: - Le retrait

    static func livree(_ id: String, attente: String?, age: TimeInterval) -> NotificationLivree {
        NotificationLivree(identifiant: id, nomAttente: attente, date: maintenant.addingTimeInterval(-age))
    }

    static let etat = Temoin.etat([Temoin.feuille("F-1")], attentes: [Temoin.attenteLue("A-2", feuille: "F-1")])
    static let lu = Lien.lu(maintenant)

    @Test func aResolvedNotificationIsRemoved() {
        let livrees = [Self.livree("N-1", attente: "A-1", age: 120), Self.livree("N-3", attente: "A-3", age: 3600)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1", "N-3"])
    }

    @Test func aFreshNotificationIsKeptEvenIfItsWaitIsUnread() {
        let temoin = [Self.livree("N-1", attente: "A-1", age: 61)]
        #expect(NotificationsAttente.aRetirer(temoin, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
        for age in [0, 30, 60] as [TimeInterval] {
            let livrees = [Self.livree("N-1", attente: "A-1", age: age)]
            #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == [],
                    "une notification de \(age) s reste")
        }
    }

    @Test func aWaitStillThereKeepsItsNotification() {
        let livrees = [Self.livree("N-2", attente: "A-2", age: 120)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == [])
        // Le témoin : la même notification, attente absente de l'état, se retire.
        #expect(NotificationsAttente.aRetirer(livrees, etat: EtatZone(), lien: Self.lu, maintenant: Self.maintenant) == ["N-2"])
    }

    @Test func aFailedReadRemovesNoNotification() {
        let livrees = [Self.livree("N-1", attente: "A-1", age: 120)]
        let liens: [Lien] = [.injoignable(depuis: Self.maintenant), .compteAbsent, .jamaisLu, .zoneAbsente]
        for lien in liens {
            #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: lien, maintenant: Self.maintenant) == [],
                    "\(lien) ne retire rien")
        }
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
    }

    @Test func otherNotificationsAreLeftAlone() {
        let livrees = [Self.livree("N-9", attente: nil, age: 3600), Self.livree("N-1", attente: "A-1", age: 120)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
    }

    // MARK: - L'extension

    /// Les appels d'une extension, dans l'ordre.
    final class Enregistreur: @unchecked Sendable {
        private let verrou = NSLock()
        private var tous: [String] = []
        private var lignes: [(String, String)] = []
        func noter(_ appel: String) { verrou.lock(); defer { verrou.unlock() }; tous.append(appel) }
        func journal(_ categorie: String, _ message: String) { verrou.lock(); defer { verrou.unlock() }; lignes.append((categorie, message)) }
        var appels: [String] { verrou.lock(); defer { verrou.unlock() }; return tous }
        var journaux: [String] { verrou.lock(); defer { verrou.unlock() }; return lignes.map { "\($0.0) \($0.1)" } }
    }

    static func traiter(_ notification: NotificationAttente?, _ e: Enregistreur) async -> String? {
        let maintenant = Self.maintenant
        let resultat = RafraichisseurPartage.Resultat(etat: EtatZone(), lien: .lu(maintenant), lu: true, change: true)
        return await TraitementNotification.traiter(
            notification,
            rafraichir: { e.noter("rafraichir"); return resultat },
            livrees: { e.noter("livrees"); return [NotificationLivree(identifiant: "N-1", nomAttente: "A-1", date: maintenant.addingTimeInterval(-120))] },
            retirer: { e.noter("retirer:" + $0.joined(separator: ",")) },
            rechargerWidgets: { e.noter("recharger") },
            horloge: { maintenant },
            journal: { e.journal($0, $1) })
    }

    static let complete = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")

    @Test func theExtensionReadsThenRemovesThenReloads() async {
        let e = Enregistreur()
        let texte = await Self.traiter(Self.complete, e)
        #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
        #expect(texte == TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"))
        #expect(e.journaux == ["notification attente=A-1 champs=oui", "retrait nombre=1", "notification widgets=recharges"])
    }

    @Test func withoutANotificationOnlyTheWidgetsReload() async {
        let e = Enregistreur()
        let texte = await Self.traiter(nil, e)
        #expect(texte == nil)
        #expect(e.appels == ["recharger"])
    }

    @Test func withoutFieldsTheCloudKitTextStays() async {
        let sansTitre = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: nil, question: "Choisir a ou b ?")
        let sansQuestion = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Verger d'essai", question: nil)
        for notification in [sansTitre, sansQuestion] {
            let e = Enregistreur()
            #expect(await Self.traiter(notification, e) == nil)
            // La lecture et le retrait ont lieu quand même.
            #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
            #expect(e.journaux.first == "notification attente=A-1 champs=non")
        }
    }
}
