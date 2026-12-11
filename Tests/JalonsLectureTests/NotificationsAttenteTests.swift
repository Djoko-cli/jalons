import CloudKit
import Foundation
import JalonsCore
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

    static func charge(_ nom: String = "charge-attente") throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/\(nom).json")
        let objet = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        return try #require(objet as? [String: Any])
    }

    /// La charge de la fixture, dont le bloc `qry` est retouché par `retouche`.
    static func charge(_ nom: String, qry retouche: (inout [String: Any]) -> Void) throws -> [String: Any] {
        var charge = try Self.charge(nom)
        var ck = try #require(charge["ck"] as? [String: Any])
        var qry = try #require(ck["qry"] as? [String: Any])
        retouche(&qry)
        ck["qry"] = qry
        charge["ck"] = ck
        return charge
    }

    /// La charge de la fixture, dont un champ de `af` est retouché (nil : retiré).
    static func charge(_ nom: String, champ: String, devient valeur: Any?) throws -> [String: Any] {
        try charge(nom, qry: { qry in
            var af = qry["af"] as? [String: Any] ?? [:]
            af[champ] = valeur
            qry["af"] = af
        })
    }

    // MARK: - L'abonnement

    @Test func theAlertSubscriptionFiresOnCreationOnly() {
        let abonnement = CloudKitSourceZone.abonnementAlertes()
        #expect(abonnement.recordType == CloudSchema.Alerte.type)
        #expect(abonnement.recordType == "Alerte")
        #expect(abonnement.subscriptionID == "jalons-alertes")
        #expect(CloudKitSourceZone.abonnementAlertesID == "jalons-alertes")
        #expect(abonnement.zoneID == Self.zone)
        #expect(abonnement.zoneID?.zoneName == "Jalons")
        #expect(abonnement.querySubscriptionOptions == [.firesOnRecordCreation])
        #expect(abonnement.predicate.predicateFormat == NSPredicate(value: true).predicateFormat)
    }

    @Test func theAlertNotificationCarriesItsTextSoundAndFields() throws {
        let info = try #require(CloudKitSourceZone.abonnementAlertes().notificationInfo)
        #expect(info.alertLocalizationKey == "ALERTE")
        #expect(info.alertLocalizationKey == TexteNotification.cleAlerte)
        #expect(info.alertLocalizationArgs == [CloudSchema.Alerte.titreFeuille, CloudSchema.Alerte.question])
        #expect(info.soundName == "default")
        #expect(info.desiredKeys == [CloudSchema.Alerte.niveau, CloudSchema.Alerte.nombre, CloudSchema.Alerte.feuille,
                                     CloudSchema.Alerte.titreFeuille, CloudSchema.Alerte.question])
        #expect(info.shouldSendMutableContent)
        #expect(info.shouldSendContentAvailable)
    }

    @Test func theLegacyWaitSubscriptionKeepsItsNameForItsRemoval() {
        #expect(CloudKitSourceZone.abonnementAttentesID == "jalons-attentes")
    }

    @Test func anAlertSubscriptionIsSavedThenReported() async throws {
        let alertes = CloudKitSourceZone.abonnementAlertes()
        let zone = CloudKitSourceZone.abonnement()
        let texte = try await CloudKitSourceZone.abonner(
            sauver: { ["jalons-alertes": .success(alertes)] }, lister: { [zone, alertes] }, pour: "jalons-alertes")
        #expect(texte == "abonnement=jalons-alertes etat=enregistre total=2 sub=jalons-zone:zone sub=jalons-alertes:requete")
        // L'ancienne forme, sans identifiant, reste celle de la zone.
        let ancien = try CloudKitSourceZone.compteRendu(saveResults: ["jalons-zone": .success(zone)], abonnements: [zone])
        #expect(ancien == "abonnement=jalons-zone etat=enregistre total=1 sub=jalons-zone:zone")
        #expect(throws: ErreurLecture.definitive("abonnement=sans_reponse")) {
            try CloudKitSourceZone.compteRendu(pour: "jalons-alertes", saveResults: ["jalons-zone": .success(zone)],
                                               abonnements: [])
        }
    }

    @Test func aRefusedAlertSubscriptionSaysProduction() async {
        let refus = CKError(.invalidArguments, userInfo: [
            "ServerErrorDescription": "attempting to create a subscription in a production container"])
        await #expect(throws: ErreurLecture.definitive("ck=12 refus=production")) {
            _ = try await CloudKitSourceZone.abonner(sauver: { ["jalons-alertes": .failure(refus)] },
                                                     lister: { [] }, pour: "jalons-alertes")
        }
    }

    @Test func unsubscribingAnAbsentSubscriptionIsASuccess() async throws {
        // Les alertes, puis l'ancien abonnement aux attentes (le nom visé).
        for id in ["jalons-alertes", "jalons-attentes"] {
            func pour(_ retirer: () async throws -> [CKSubscription.ID: Result<Void, any Error>]) async throws -> String {
                try await CloudKitSourceZone.desabonner(pour: id, retirer: retirer)
            }
            #expect(try await pour({ [id: .success(())] }) == "abonnement=\(id) etat=retire")
            #expect(try await pour({ [id: .failure(CKError(.unknownItem))] }) == "abonnement=\(id) etat=absent")
            let partiel = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.unknownItem)]])
            #expect(try await pour({ throw partiel }) == "abonnement=\(id) etat=absent")
            await #expect(throws: ErreurLecture.passagere("ck=3")) {
                _ = try await pour({ [id: .failure(CKError(.networkUnavailable))] })
            }
            await #expect(throws: ErreurLecture.definitive("abonnement=sans_reponse")) {
                _ = try await pour({ [:] })
            }
            await #expect(throws: ErreurLecture.compteAbsent) {
                _ = try await pour({ throw CKError(.notAuthenticated) })
            }
        }
    }

    // MARK: - Le câblage de l'identifiant (sans CloudKit)

    /// Garde l'identifiant que le geste donne à la fermeture qui parle à CloudKit.
    private final class Vu: @unchecked Sendable { var id: String? }

    @Test func subscribingToAlertsTargetsTheAlertsSubscription() async throws {
        let vu = Vu()
        let compte = try await CloudKitSourceZone.abonnerAuxAlertes(
            sauver: { abonnement in
                vu.id = abonnement.subscriptionID
                return [abonnement.subscriptionID: .success(abonnement)]
            },
            lister: { [CloudKitSourceZone.abonnementAlertes()] })
        #expect(vu.id == "jalons-alertes")
        #expect(compte.contains("jalons-alertes"))
        #expect(!compte.contains("jalons-attentes"))
    }

    @Test func unsubscribingFromAlertsTargetsTheAlertsSubscription() async throws {
        let vu = Vu()
        let compte = try await CloudKitSourceZone.desabonnerDesAlertes(retirer: { id in
            vu.id = id
            return [id: .success(())]
        })
        #expect(vu.id == "jalons-alertes")
        #expect(compte == "abonnement=jalons-alertes etat=retire")
    }

    @Test func removingTheLegacyTargetsTheOldAttentesSubscription() async throws {
        let vu = Vu()
        let compte = try await CloudKitSourceZone.retirerHeritage(retirer: { id in
            vu.id = id
            return [id: .success(())]
        })
        #expect(vu.id == "jalons-attentes")
        #expect(compte == "abonnement=jalons-attentes etat=retire")
    }

    // MARK: - Le texte

    @Test func theNotificationTextIsTheOneOfTheStringsFile() throws {
        let url = Self.racine.appendingPathComponent("iPhone/Jalons/fr.lproj/Localizable.strings")
        let textes = try #require(NSDictionary(contentsOf: url) as? [String: String])
        let modele = try #require(textes[TexteNotification.cle])
        let attendu = String(format: modele, "Verger d'essai", "Choisir a ou b ?")
        #expect(attendu.hasPrefix("Un plan vous attend"))
        #expect(TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?") == attendu)
    }

    @Test func theAlertTextIsTheOneOfTheStringsFile() throws {
        let url = Self.racine.appendingPathComponent("iPhone/Jalons/fr.lproj/Localizable.strings")
        let textes = try #require(NSDictionary(contentsOf: url) as? [String: String])
        let modele = try #require(textes[TexteNotification.cleAlerte])
        #expect(modele == "Un plan vous attend — %1$@ : %2$@")
        #expect(String(format: modele, "Verger d'essai", "Choisir a ou b ?")
                == TexteNotification.alerte(nombre: 1, titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"))
    }

    @Test func oneAttenteKeepsTodaysText() {
        let attendu = TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")
        #expect(attendu == "Un plan vous attend — Verger d'essai : Choisir a ou b ?")
        #expect(TexteNotification.alerte(nombre: 1, titreFeuille: "Verger d'essai", question: "Choisir a ou b ?") == attendu)
        #expect(TexteNotification.alerte(nombre: 0, titreFeuille: "Verger d'essai", question: "Choisir a ou b ?") == attendu)
    }

    @Test func severalAttentesSayTheirCount() {
        #expect(TexteNotification.alerte(nombre: 2, titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")
                == "2 plans vous attendent — Verger d'essai : Choisir a ou b ?")
        #expect(TexteNotification.alerte(nombre: 12, titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")
                == "12 plans vous attendent — Verger d'essai : Choisir a ou b ?")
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

    static let alerteLue = NotificationAlerte(nom: "alerte-1", niveau: .passif, nombre: 2, feuille: "F-1",
                                              titreFeuille: "Feuille inventée", question: "Question inventée ?")

    @Test func anAlertPayloadReadsItsFields() throws {
        let charge = try Self.charge("charge-alerte")
        // Le témoin : l'analyseur d'Apple lui-même y voit une notification de requête.
        #expect(CKNotification(fromRemoteNotificationDictionary: charge) is CKQueryNotification)
        #expect(NotificationsAttente.lireAlerte(charge) == Self.alerteLue)
        #expect(NotificationsAttente.lireEntrante(charge) == .alerte(Self.alerteLue))
        // Une alerte n'est pas une attente, et une attente n'est pas une alerte.
        #expect(NotificationsAttente.lire(charge) == nil)
        let attente = try Self.charge()
        #expect(NotificationsAttente.lireAlerte(attente) == nil)
        #expect(NotificationsAttente.lireEntrante(attente) == .attente(
            NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Feuille inventée", question: "Question inventée ?")))
        // Une alerte d'un autre abonnement, une charge de zone et une charge étrangère ne sont rien.
        let autre = try Self.charge("charge-alerte", qry: { $0["sid"] = "jalons-zone" })
        #expect(NotificationsAttente.lireAlerte(autre) == nil)
        #expect(NotificationsAttente.lireEntrante(autre) == nil)
        #expect(NotificationsAttente.lireEntrante([:]) == nil)
        #expect(NotificationsAttente.lireEntrante(["aps": ["alert": "texte"]]) == nil)
        let sansEnregistrement = try Self.charge("charge-alerte", qry: { $0["rid"] = nil })
        #expect(NotificationsAttente.lireAlerte(sansEnregistrement) == nil)
    }

    @Test func aMissingAlertFieldReadsAsNil() throws {
        let sansNiveau = try Self.charge("charge-alerte", champ: "niveau", devient: nil)
        #expect(NotificationsAttente.lireAlerte(sansNiveau) == NotificationAlerte(
            nom: "alerte-1", niveau: nil, nombre: 2, feuille: "F-1", titreFeuille: "Feuille inventée", question: "Question inventée ?"))
        // Un niveau inconnu ou d'un autre type vaut nil ; un nombre d'un autre type aussi.
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "niveau", devient: "urgent"))?.niveau == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "niveau", devient: 3))?.niveau == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "nombre", devient: "2"))?.nombre == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "nombre", devient: nil))?.nombre == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "question", devient: 7))?.question == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "titreFeuille", devient: nil))?.titreFeuille == nil)
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "feuille", devient: nil))?.feuille == nil)
        // Les autres champs restent lus quand un seul manque.
        #expect(NotificationsAttente.lireAlerte(try Self.charge("charge-alerte", champ: "feuille", devient: nil))?.question
                == "Question inventée ?")
        let sansChamps = try Self.charge("charge-alerte", qry: { $0["af"] = nil })
        #expect(NotificationsAttente.lireAlerte(sansChamps) == NotificationAlerte(
            nom: "alerte-1", niveau: nil, nombre: nil, feuille: nil, titreFeuille: nil, question: nil))
    }

    @Test func aDeliveredNotificationKnowsItsKind() throws {
        #expect(NotificationsAttente.genre(try Self.charge()) == .attente("A-1"))
        #expect(NotificationsAttente.genre(try Self.charge("charge-alerte")) == .alerte("alerte-1"))
        #expect(NotificationsAttente.genre([:]) == .autre)
        #expect(NotificationsAttente.genre(["aps": ["alert": "texte"]]) == .autre)
        let zone: [String: Any] = [
            "aps": ["content-available": 1],
            "ck": ["nid": "00000000-0000-0000-0000-000000000002", "cid": "iCloud.io.github.djoko-cli.jalons", "fet": "t",
                   "met": ["zid": "Jalons", "zoid": "_0000000000000001", "sid": "jalons-zone", "dbs": 1]]]
        #expect(NotificationsAttente.genre(zone) == .autre)
        #expect(NotificationsAttente.genre(try Self.charge("charge-alerte", qry: { $0["sid"] = "jalons-zone" })) == .autre)
    }

    @Test func anIncomingNotificationKnowsItsSheet() {
        #expect(NotificationEntrante.alerte(Self.alerteLue).feuille == "F-1")
        #expect(NotificationEntrante.attente(Self.complete).feuille == "F-1")
    }

    // MARK: - Le retrait

    static func livree(_ id: String, attente: String?, age: TimeInterval) -> NotificationLivree {
        NotificationLivree(identifiant: id, genre: attente.map(GenreNotification.attente) ?? .autre,
                           date: maintenant.addingTimeInterval(-age))
    }

    static func livreeAlerte(_ id: String, age: TimeInterval) -> NotificationLivree {
        NotificationLivree(identifiant: id, genre: .alerte("alerte-\(id)"), date: maintenant.addingTimeInterval(-age))
    }

    /// Un état où une attente dure depuis `age` secondes.
    static func etatAvecAttente(depuis age: TimeInterval, alertes: [String] = []) -> EtatZone {
        Temoin.etat([Temoin.feuille("F-1")], attentes: [Temoin.attenteLue("A-2", feuille: "F-1", depuis: maintenant.addingTimeInterval(-age))],
                    alertes: alertes.map(Temoin.alerteLue))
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

    @Test func aLegacyAttenteNotificationIsStillTreated() async {
        // L'ancien abonnement, jusqu'à son retrait : la règle d'avant (résolue, et plus de 60 s, strict).
        let ancienne = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")
        let e = Enregistreur()
        let contenu = await Self.traiter(.attente(ancienne), e)
        #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
        #expect(contenu == ContenuNotification(
            texte: TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"), niveau: nil))
        let livrees = [Self.livree("N-1", attente: "A-1", age: 61), Self.livree("N-2", attente: "A-1", age: 60)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: EtatZone(), lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
        let avecA1 = Temoin.etat([Temoin.feuille("F-1")], attentes: [Temoin.attenteLue("A-1", feuille: "F-1")])
        #expect(NotificationsAttente.aRetirer(livrees, etat: avecA1, lien: Self.lu, maintenant: Self.maintenant) == [])
    }

    @Test func theAppKeepsOnlyTheNewestAlert() {
        // Une attente de 130 s dure : la plus récente reste, les autres partent, quel que soit leur âge.
        let livrees = [Self.livreeAlerte("N-1", age: 300), Self.livreeAlerte("N-2", age: 100), Self.livreeAlerte("N-3", age: 3600)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etatAvecAttente(depuis: 130, alertes: ["alerte-N-1", "alerte-N-2", "alerte-N-3"]), lien: Self.lu, maintenant: Self.maintenant)
                == ["N-1", "N-3"])
        // La plus récente est celle de la date de livraison, pas celle de la liste.
        let melangees = [Self.livreeAlerte("N-3", age: 3600), Self.livreeAlerte("N-2", age: 100)]
        #expect(NotificationsAttente.aRetirer(melangees, etat: Self.etatAvecAttente(depuis: 130, alertes: ["alerte-N-2", "alerte-N-3"]), lien: Self.lu, maintenant: Self.maintenant)
                == ["N-3"])
        // Une alerte seule, tant qu'une attente dure, reste.
        #expect(NotificationsAttente.aRetirer([Self.livreeAlerte("N-1", age: 3600)], etat: Self.etatAvecAttente(depuis: 130, alertes: ["alerte-N-1"]),
                                              lien: Self.lu, maintenant: Self.maintenant) == [])
    }

    @Test func noAttenteRemovesTheAlertAfterSixtySeconds() {
        // Gardée à 60 s, retirée à 61 s.
        for (age, retrait) in [(0, []), (30, []), (60, []), (61, ["N-1"]), (3600, ["N-1"])] as [(TimeInterval, [String])] {
            #expect(NotificationsAttente.aRetirer([Self.livreeAlerte("N-1", age: age)], etat: EtatZone(), lien: Self.lu,
                                                  maintenant: Self.maintenant) == retrait, "une alerte de \(age) s")
        }
        // Un état sans aucune attente, mais avec une feuille : même règle.
        #expect(NotificationsAttente.aRetirer([Self.livreeAlerte("N-1", age: 61)], etat: Temoin.etat([Temoin.feuille("F-1")]),
                                              lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
    }

    @Test func aYoungAttenteDoesNotKeepTheAlert() {
        let alerte = [Self.livreeAlerte("N-1", age: 3600)]
        // 119 s : elle ne la garde pas ; 120 s et plus : elle la garde.
        for (age, retrait) in [(0, ["N-1"]), (60, ["N-1"]), (119, ["N-1"]), (120, []), (121, []), (900, [])] as [(TimeInterval, [String])] {
            #expect(NotificationsAttente.aRetirer(alerte, etat: Self.etatAvecAttente(depuis: age, alertes: ["alerte-N-1"]), lien: Self.lu,
                                                  maintenant: Self.maintenant) == retrait, "une attente de \(age) s")
        }
        // Une jeune et une vieille : la vieille garde l'alerte.
        let deux = Temoin.etat([Temoin.feuille("F-1")], attentes: [
            Temoin.attenteLue("A-1", feuille: "F-1", depuis: Self.maintenant.addingTimeInterval(-10)),
            Temoin.attenteLue("A-2", feuille: "F-1", depuis: Self.maintenant.addingTimeInterval(-200))], alertes: [Temoin.alerteLue("alerte-N-1")])
        #expect(NotificationsAttente.aRetirer(alerte, etat: deux, lien: Self.lu, maintenant: Self.maintenant) == [])
    }

    /// Le nom d'une alerte livrée, au format du Mac (`alerte-<ms>`), créée il y a `age` secondes.
    static func nomAlerte(age: TimeInterval) -> String {
        "alerte-\(Int(maintenant.addingTimeInterval(-age).timeIntervalSince1970 * 1000))"
    }

    static func alerteDeLaZone(_ nom: String, livree age: TimeInterval, id: String = "N-1") -> NotificationLivree {
        NotificationLivree(identifiant: id, genre: .alerte(nom), date: maintenant.addingTimeInterval(-age))
    }

    @Test func anAlertGoneFromTheZoneLeavesWhileAttentesAreStillDue() {
        let nom = Self.nomAlerte(age: 300)
        let livrees = [Self.alerteDeLaZone(nom, livree: 300)]
        let attentes = Self.etatAvecAttente(depuis: 130)
        // Le témoin : l'enregistrement est dans la zone, l'attente dure, la notification reste.
        let avecAlerte = Temoin.etat([Temoin.feuille("F-1")], attentes: [Temoin.attenteLue("A-2", feuille: "F-1", depuis: Self.maintenant.addingTimeInterval(-130))],
                                      alertes: [Temoin.alerteLue(nom)])
        #expect(NotificationsAttente.aRetirer(livrees, etat: avecAlerte, lien: Self.lu, maintenant: Self.maintenant) == [])
        // Le Mac l'a effacée (retour devant le Mac) : la même attente dure toujours, la notification part.
        #expect(NotificationsAttente.aRetirer(livrees, etat: attentes, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
    }

    @Test func aFreshAlertAbsentFromTheZoneIsKeptForAMinute() {
        // L'âge se lit dans le nom ; strictement plus de 60 s pour partir.
        for (age, retrait) in [(0, []), (30, []), (60, []), (61, ["N-1"]), (600, ["N-1"])] as [(TimeInterval, [String])] {
            let livrees = [Self.alerteDeLaZone(Self.nomAlerte(age: age), livree: age)]
            #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etatAvecAttente(depuis: 130), lien: Self.lu,
                                                  maintenant: Self.maintenant) == retrait, "alerte créée il y a \(age) s")
        }
        // Le nom prime sur la date de livraison : livrée à l'instant, créée il y a 5 min (retirée) ; et l'inverse (gardée).
        let ancienne = [Self.alerteDeLaZone(Self.nomAlerte(age: 300), livree: 5)]
        #expect(NotificationsAttente.aRetirer(ancienne, etat: Self.etatAvecAttente(depuis: 130), lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
        let neuve = [Self.alerteDeLaZone(Self.nomAlerte(age: 5), livree: 300)]
        #expect(NotificationsAttente.aRetirer(neuve, etat: Self.etatAvecAttente(depuis: 130), lien: Self.lu, maintenant: Self.maintenant) == [])
        // Un nom illisible : la date de livraison sert.
        for (age, retrait) in [(30, []), (61, ["N-1"])] as [(TimeInterval, [String])] {
            let illisible = [Self.alerteDeLaZone("alerte-xyz", livree: age)]
            #expect(NotificationsAttente.aRetirer(illisible, etat: Self.etatAvecAttente(depuis: 130), lien: Self.lu,
                                                  maintenant: Self.maintenant) == retrait, "nom illisible, livrée il y a \(age) s")
        }
    }

    /// De bout en bout : l'enregistrement `Alerte` lu dans la zone, puis supprimé par le Mac, puis la notification retirée.
    @Test func theAlertDeletedByTheMacIsLeftByTheNotification() {
        let nom = Self.nomAlerte(age: 300)
        var zone = EtatZone()
        let attente = Temoin.attenteLue("A-2", feuille: "F-1", depuis: Self.maintenant.addingTimeInterval(-400))
        zone.appliquer(modifies: [.feuille(Temoin.feuille("F-1")), .attente(attente), .alerte(Temoin.alerteLue(nom))], supprimes: [])
        let livrees = [Self.alerteDeLaZone(nom, livree: 300)]
        #expect(zone.alertes[nom] == Temoin.alerteLue(nom))
        #expect(NotificationsAttente.aRetirer(livrees, etat: zone, lien: Self.lu, maintenant: Self.maintenant) == [])
        // La lecture suivante apporte la suppression de l'enregistrement ; l'attente, elle, dure encore.
        zone.appliquer(modifies: [], supprimes: [nom])
        #expect(zone.alertes.isEmpty && zone.attentes["A-2"] != nil)
        #expect(NotificationsAttente.aRetirer(livrees, etat: zone, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
    }

    @Test func aFailedReadRemovesNoNotification() async {
        let livrees = [Self.livree("N-1", attente: "A-1", age: 120)]
        let liens: [Lien] = [.injoignable(depuis: Self.maintenant), .compteAbsent, .jamaisLu, .zoneAbsente]
        for lien in liens {
            #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: lien, maintenant: Self.maintenant) == [],
                    "\(lien) ne retire rien")
        }
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
        // Les alertes de même : aucune ne se retire sur une lecture en échec.
        let alertes = [Self.livreeAlerte("N-2", age: 3600), Self.livreeAlerte("N-3", age: 100)]
        for lien in liens {
            #expect(NotificationsAttente.aRetirer(alertes, etat: EtatZone(), lien: lien, maintenant: Self.maintenant) == [],
                    "\(lien) ne retire aucune alerte")
        }
        // Une alerte entrante sur une lecture en échec : `traiter` ne retire rien non plus.
        for lien in liens {
            let e = Enregistreur()
            _ = await Self.traiter(.alerte(Self.alerteLue), e, lien: lien, etat: Self.etat,
                                   livrees: alertes + [Self.livree("N-1", attente: "A-1", age: 120)])
            #expect(e.appels == ["rafraichir", "livrees", "retirer:", "recharger"], "\(lien)")
        }
    }

    @Test func otherNotificationsAreLeftAlone() {
        let livrees = [Self.livree("N-9", attente: nil, age: 3600), Self.livree("N-1", attente: "A-1", age: 120)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: Self.etat, lien: Self.lu, maintenant: Self.maintenant) == ["N-1"])
        // Une autre notification reste aussi à côté des alertes, même quand on en retire.
        let avecAlertes = [Self.livree("N-9", attente: nil, age: 3600), Self.livreeAlerte("N-1", age: 3600), Self.livreeAlerte("N-2", age: 100)]
        #expect(NotificationsAttente.aRetirer(avecAlertes, etat: EtatZone(), lien: Self.lu, maintenant: Self.maintenant) == ["N-1", "N-2"])
    }

    // MARK: - M2 : la plus récente se juge à l'instant de création que porte le nom

    static func livreeCreee(_ id: String, creeeLe: Date, livreeIlYa age: TimeInterval) -> NotificationLivree {
        NotificationLivree(identifiant: id, genre: .alerte(RecordNaming.alerte(creeeLe: creeeLe)),
                           date: maintenant.addingTimeInterval(-age))
    }

    static func alerteEntrante(creeeLe: Date) -> NotificationEntrante {
        .alerte(NotificationAlerte(nom: RecordNaming.alerte(creeeLe: creeeLe), niveau: .passif, nombre: 2, feuille: "F-1",
                                   titreFeuille: "Feuille inventée", question: "Question inventée ?"))
    }

    @Test func theNewestAlertIsTheOneCreatedLastNotTheOneDeliveredLast() {
        // Créée en premier, livrée en dernier : elle ne l'emporte pas.
        let ancienne = Self.livreeCreee("N-ancienne", creeeLe: Self.maintenant.addingTimeInterval(-300), livreeIlYa: 5)
        let recente = Self.livreeCreee("N-recente", creeeLe: Self.maintenant.addingTimeInterval(-290), livreeIlYa: 100)
        let enZone = Self.etatAvecAttente(depuis: 130, alertes: [RecordNaming.alerte(creeeLe: Self.maintenant.addingTimeInterval(-300)),
                                                                   RecordNaming.alerte(creeeLe: Self.maintenant.addingTimeInterval(-290))])
        for livrees in [[recente, ancienne], [ancienne, recente]] {
            #expect(NotificationsAttente.aRetirer(livrees, etat: enZone, lien: Self.lu,
                                                  maintenant: Self.maintenant) == ["N-ancienne"])
        }
    }

    @Test func anIncomingAlertRemovesOnlyTheAlertsCreatedBeforeIt() async {
        let t0 = Self.maintenant.addingTimeInterval(-300)
        let t1 = t0.addingTimeInterval(10)
        let enZone = Self.etatAvecAttente(depuis: 130, alertes: [RecordNaming.alerte(creeeLe: t0), RecordNaming.alerte(creeeLe: t1)])
        // La plus ancienne finit en dernier : elle voit la plus récente, déjà livrée, et la laisse.
        let e1 = Enregistreur()
        _ = await Self.traiter(Self.alerteEntrante(creeeLe: t0), e1, etat: enZone,
                               livrees: [Self.livreeCreee("N-recente", creeeLe: t1, livreeIlYa: 100)])
        #expect(e1.appels == ["rafraichir", "livrees", "retirer:", "recharger"])
        // La plus récente finit en dernier : elle retire l'ancienne.
        let e2 = Enregistreur()
        _ = await Self.traiter(Self.alerteEntrante(creeeLe: t1), e2, etat: enZone,
                               livrees: [Self.livreeCreee("N-ancienne", creeeLe: t0, livreeIlYa: 100)])
        #expect(e2.appels == ["rafraichir", "livrees", "retirer:N-ancienne", "recharger"])
        // Aucune ne voit l'autre : à la lecture suivante, la plus récente par création reste, quel que soit l'ordre de livraison.
        let livrees = [Self.livreeCreee("N-recente", creeeLe: t1, livreeIlYa: 100), Self.livreeCreee("N-ancienne", creeeLe: t0, livreeIlYa: 5)]
        #expect(NotificationsAttente.aRetirer(livrees, etat: enZone, lien: Self.lu,
                                              maintenant: Self.maintenant) == ["N-ancienne"])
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

    static let livreeParDefaut = [NotificationLivree(identifiant: "N-1", genre: .attente("A-1"), date: maintenant.addingTimeInterval(-120))]

    static func traiter(_ entrante: NotificationEntrante?, _ e: Enregistreur, lien: Lien? = nil, etat: EtatZone = EtatZone(),
                        livrees presentes: [NotificationLivree]? = nil) async -> ContenuNotification {
        let maintenant = Self.maintenant
        let resultat = RafraichisseurPartage.Resultat(etat: etat, lien: lien ?? .lu(maintenant), lu: true, change: true)
        let livrees = presentes ?? livreeParDefaut
        return await TraitementNotification.traiter(
            entrante,
            rafraichir: { e.noter("rafraichir"); return resultat },
            livrees: { e.noter("livrees"); return livrees },
            retirer: { e.noter("retirer:" + $0.joined(separator: ",")) },
            rechargerWidgets: { e.noter("recharger") },
            horloge: { maintenant },
            journal: { e.journal($0, $1) })
    }

    static func traiter(_ notification: NotificationAttente?, _ e: Enregistreur) async -> ContenuNotification {
        await traiter(notification.map(NotificationEntrante.attente), e)
    }

    static let complete = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Verger d'essai", question: "Choisir a ou b ?")

    static func alerte(niveau: NiveauAlerte? = .passif, nombre: Int? = 2, titre: String? = "Verger d'essai",
                       question: String? = "Choisir a ou b ?") -> NotificationEntrante {
        .alerte(NotificationAlerte(nom: "alerte-1", niveau: niveau, nombre: nombre, feuille: "F-1", titreFeuille: titre, question: question))
    }

    @Test func theExtensionReadsThenRemovesThenReloads() async {
        let e = Enregistreur()
        let contenu = await Self.traiter(Self.complete, e)
        #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
        #expect(contenu.texte == TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"))
        #expect(contenu.niveau == nil)
        #expect(e.journaux == ["notification attente=A-1 champs=oui", "retrait nombre=1", "notification widgets=recharges"])
    }

    @Test func withoutANotificationOnlyTheWidgetsReload() async {
        let e = Enregistreur()
        let contenu = await Self.traiter(nil, e)
        #expect(contenu == ContenuNotification(texte: nil, niveau: nil))
        #expect(e.appels == ["recharger"])
    }

    @Test func withoutFieldsTheCloudKitTextStays() async {
        let sansTitre = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: nil, question: "Choisir a ou b ?")
        let sansQuestion = NotificationAttente(nomAttente: "A-1", feuille: "F-1", titreFeuille: "Verger d'essai", question: nil)
        for notification in [sansTitre, sansQuestion] {
            let e = Enregistreur()
            #expect(await Self.traiter(notification, e) == ContenuNotification(texte: nil, niveau: nil))
            // La lecture et le retrait ont lieu quand même.
            #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
            #expect(e.journaux.first == "notification attente=A-1 champs=non")
        }
    }

    @Test func theExtensionRemovesEveryDeliveredAlert() async {
        // L'entrante est la plus récente : même l'alerte livrée il y a 10 s part, avec celles d'avant et l'attente résolue.
        let livrees = [Self.livreeAlerte("N-1", age: 10), Self.livreeAlerte("N-2", age: 3600),
                       Self.livree("N-3", attente: "A-1", age: 120), Self.livree("N-4", attente: nil, age: 3600)]
        let e = Enregistreur()
        let contenu = await Self.traiter(Self.alerte(), e, livrees: livrees)
        #expect(e.appels == ["rafraichir", "livrees", "retirer:N-2,N-3,N-1", "recharger"])
        #expect(contenu.texte == "2 plans vous attendent — Verger d'essai : Choisir a ou b ?")
        #expect(e.journaux == ["notification alerte=alerte-1 niveau=passif champs=oui", "retrait nombre=3",
                               "notification widgets=recharges"])
        // Aucun texte de feuille ni de question au journal.
        #expect(!e.journaux.joined().contains("Verger"))
        // Même alerte entrante, même alerte seule déjà livrée, même attente qui dure : elle part encore.
        let seule = Enregistreur()
        _ = await Self.traiter(Self.alerte(), seule, etat: Self.etatAvecAttente(depuis: 500), livrees: [Self.livreeAlerte("N-1", age: 10)])
        #expect(seule.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
        // Une attente entrante, elle, ne retire pas les alertes qui durent.
        let attente = Enregistreur()
        _ = await Self.traiter(.attente(Self.complete), attente, etat: Self.etatAvecAttente(depuis: 500),
                               livrees: [Self.livreeAlerte("N-1", age: 10)])
        #expect(attente.appels == ["rafraichir", "livrees", "retirer:", "recharger"])
    }

    @Test func aPassiveAlertIsMarkedPassive() async {
        let passif = await Self.traiter(Self.alerte(niveau: .passif), Enregistreur())
        #expect(passif.niveau == .passif)
        let actif = await Self.traiter(Self.alerte(niveau: .actif), Enregistreur())
        #expect(actif.niveau == .actif)
        #expect(actif.texte == passif.texte)
    }

    @Test func aMissingLevelKeepsCloudKitsLevel() async {
        let sansNiveau = await Self.traiter(Self.alerte(niveau: nil), Enregistreur())
        #expect(sansNiveau.niveau == nil)
        #expect(sansNiveau.texte == "2 plans vous attendent — Verger d'essai : Choisir a ou b ?")
        // Une attente ne porte jamais de niveau.
        #expect(await Self.traiter(Self.complete, Enregistreur()).niveau == nil)
        // Un champ du texte manque : le texte de CloudKit reste, le niveau est quand même rendu.
        for manque in [Self.alerte(nombre: nil), Self.alerte(titre: nil), Self.alerte(question: nil)] {
            let e = Enregistreur()
            let contenu = await Self.traiter(manque, e)
            #expect(contenu == ContenuNotification(texte: nil, niveau: .passif))
            #expect(e.journaux.first == "notification alerte=alerte-1 niveau=passif champs=non")
            #expect(e.appels == ["rafraichir", "livrees", "retirer:N-1", "recharger"])
        }
        let e = Enregistreur()
        _ = await Self.traiter(Self.alerte(niveau: nil), e)
        #expect(e.journaux.first == "notification alerte=alerte-1 niveau=inconnu champs=oui")
    }

    @Test func theFallbackContentKeepsTheTextAndTheLevel() async {
        let texte = "2 plans vous attendent — Verger d'essai : Choisir a ou b ?"
        #expect(TraitementNotification.deSecours(Self.alerte()) == ContenuNotification(texte: texte, niveau: .passif))
        #expect(TraitementNotification.deSecours(Self.alerte(niveau: .actif)) == ContenuNotification(texte: texte, niveau: .actif))
        #expect(TraitementNotification.deSecours(Self.alerte(niveau: nil)) == ContenuNotification(texte: texte, niveau: nil))
        #expect(TraitementNotification.deSecours(Self.alerte(nombre: 1))
                == ContenuNotification(texte: TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"),
                                       niveau: .passif))
        #expect(TraitementNotification.deSecours(Self.alerte(question: nil)) == ContenuNotification(texte: nil, niveau: .passif))
        #expect(TraitementNotification.deSecours(.attente(Self.complete))
                == ContenuNotification(texte: TexteNotification.attente(titreFeuille: "Verger d'essai", question: "Choisir a ou b ?"),
                                       niveau: nil))
        #expect(TraitementNotification.deSecours(nil) == ContenuNotification(texte: nil, niveau: nil))
        // Le même contenu que celui de la lecture.
        #expect(await Self.traiter(Self.alerte(), Enregistreur()) == TraitementNotification.deSecours(Self.alerte()))
    }

    /// Le lecteur de la zone lit l'enregistrement `Alerte` (son nom) : il n'est plus compté parmi les `ignores`.
    @Test func anAlertRecordIsReadByTheZoneReader() {
        let alerte = CKRecord(recordType: CloudSchema.Alerte.type, recordID: CKRecord.ID(recordName: "alerte-1", zoneID: Self.zone))
        alerte[CloudSchema.Alerte.niveau] = "passif"
        alerte[CloudSchema.Alerte.nombre] = 2
        alerte[CloudSchema.Alerte.feuille] = "F-1"
        alerte[CloudSchema.Alerte.titreFeuille] = "Feuille inventée"
        alerte[CloudSchema.Alerte.question] = "Question inventée ?"
        alerte[CloudSchema.Alerte.depuis] = Self.maintenant
        alerte[CloudSchema.Alerte.mac] = "MAC-1"
        #expect(CloudKitSourceZone.enregistrement(alerte) == .alerte(AlerteLue(nom: "alerte-1")))
        // Le témoin : le même enregistrement sous le type `Attente`, avec ses champs, est lu.
        let attente = CKRecord(recordType: CloudSchema.Attente.type, recordID: CKRecord.ID(recordName: "A-1", zoneID: Self.zone))
        attente[CloudSchema.Attente.feuille] = "F-1"
        attente[CloudSchema.Attente.titreFeuille] = "Feuille inventée"
        attente[CloudSchema.Attente.question] = "Question inventée ?"
        attente[CloudSchema.Attente.depuis] = Self.maintenant
        attente[CloudSchema.Attente.mac] = "MAC-1"
        #expect(CloudKitSourceZone.enregistrement(attente) != nil)
    }
}
