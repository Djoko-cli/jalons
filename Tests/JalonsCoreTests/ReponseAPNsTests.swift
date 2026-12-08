import Foundation
import Testing
@testable import JalonsCore

/// Le classement des réponses d'APNs et le texte du journal. Valeurs inventées.
@Suite struct ReponseAPNsTests {
    @Test func everyDocumentedRefusalHasItsClass() {
        let lignes: [(Int, String?, ReponseAPNs)] = [
            (200, nil, .acceptee),
            (200, "Whatever", .acceptee),
            (400, "BadDeviceToken", .jetonInvalide("BadDeviceToken")),
            (400, "DeviceTokenNotForTopic", .jetonInvalide("DeviceTokenNotForTopic")),
            (410, "Unregistered", .jetonInvalide("Unregistered")),
            (410, "ExpiredToken", .jetonInvalide("ExpiredToken")),
            (410, nil, .jetonInvalide("")),
            (403, "ExpiredProviderToken", .authentification("ExpiredProviderToken")),
            (403, "InvalidProviderToken", .cle("InvalidProviderToken")),
            (403, "BadEnvironmentKeyIdInToken", .cle("BadEnvironmentKeyIdInToken")),
            (403, "MissingProviderToken", .cle("MissingProviderToken")),
            (403, "Forbidden", .cle("Forbidden")),
            (403, "UnrelatedKeyIdInToken", .cle("UnrelatedKeyIdInToken")),
            (403, nil, .cle("")),
            (400, "TopicDisallowed", .cle("TopicDisallowed")),
            (400, "BadTopic", .cle("BadTopic")),
            (429, "TooManyRequests", .passagere("TooManyRequests")),
            (429, "TooManyProviderTokenUpdates", .passagere("TooManyProviderTokenUpdates")),
            (429, nil, .passagere("")),
            (500, "InternalServerError", .passagere("InternalServerError")),
            (503, nil, .passagere("")),
            (400, "IdleTimeout", .passagere("IdleTimeout")),
            (400, "BadPriority", .definitive("BadPriority")),
            (400, nil, .definitive("")),
            (403, "BadCertificate", .definitive("BadCertificate")),
            (413, "PayloadTooLarge", .definitive("PayloadTooLarge")),
            (418, nil, .definitive("")),
            (404, "BadPath", .definitive("BadPath")),
        ]
        for (statut, raison, attendu) in lignes {
            #expect(ReponseAPNs.classer(statut: statut, raison: raison) == attendu, "\(statut) \(raison ?? "sans raison")")
        }
    }

    @Test func theJournalTextKeepsOnlySafeCharacters() {
        // la raison se réduit à [A-Za-z] au classement
        let sale = ReponseAPNs.classer(statut: 400, raison: "Bad Device\nToken=1234 é/..")
        #expect(sale == .definitive("BadDeviceToken"))
        let longue = ReponseAPNs.classer(statut: 400, raison: String(repeating: "x", count: 60))
        #expect(longue == .definitive(String(repeating: "x", count: 40)))
        // et le texte du journal la réduit encore, même pour un cas construit à la main
        #expect(ReponseAPNs.cle("a b\n=jwt.eyJ1").texteJournal == "classe=cle raison=abjwteyJ")
        #expect(ReponseAPNs.passagere(String(repeating: "y", count: 60)).texteJournal
                == "classe=passagere raison=" + String(repeating: "y", count: 40))
        // les sept formes
        #expect(ReponseAPNs.acceptee.texteJournal == "classe=acceptee")
        #expect(ReponseAPNs.jetonInvalide("Unregistered").texteJournal == "classe=jeton raison=Unregistered")
        #expect(ReponseAPNs.authentification("ExpiredProviderToken").texteJournal
                == "classe=authentification raison=ExpiredProviderToken")
        #expect(ReponseAPNs.definitive("BadPriority").texteJournal == "classe=definitive raison=BadPriority")
        #expect(ReponseAPNs.cle("").texteJournal == "classe=cle")
        #expect(ReponseAPNs.transport(-1004).texteJournal == "classe=transport code=-1004")
    }
}
