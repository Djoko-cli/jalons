import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsCore

/// La requête APNs d'une Activité : corps, en-têtes et hôte. Valeurs inventées.
@Suite struct ChargeActiviteTests {
    private let maintenant = Date(timeIntervalSince1970: 1_796_750_116)

    private func etat(titre: String = "Titre", calculeLe: Double = 1_796_750_116) -> EtatSuivi {
        EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 3, taches: 9, titreTache: titre, cochees: 12, cases: 40,
                  calculeLe: calculeLe)
    }

    private func envoi(_ evenement: EvenementSuivi = .update, etat: EtatSuivi? = nil, priorite: Int = 10,
                       retrait: TimeInterval? = nil) -> EnvoiSuivi {
        EnvoiSuivi(evenement: evenement, etat: etat ?? self.etat(), priorite: priorite,
                   perimeLe: maintenant.addingTimeInterval(3_600), expireLe: maintenant.addingTimeInterval(3_600),
                   retraitLe: retrait.map { maintenant.addingTimeInterval($0) }, raison: "changement")
    }

    private struct Corps: Decodable {
        struct Aps: Decodable {
            let contentState: EtatSuivi?
            let event: String?
            let staleDate: Int?
            let timestamp: Int?
            let dismissalDate: Int?
            enum CodingKeys: String, CodingKey {
                case contentState = "content-state", event, staleDate = "stale-date", timestamp
                case dismissalDate = "dismissal-date"
            }
        }
        let aps: Aps
    }

    private func texte(_ donnees: Data) -> String { String(decoding: donnees, as: UTF8.self) }

    @Test func theBodyCarriesTimestampEventStateAndStaleDate() throws {
        let envoye = envoi(etat: etat(titre: "Un titre « accentué » €"))
        let donnees = try ChargeActivite.corps(envoye, horodatage: maintenant.addingTimeInterval(4.9))
        let corps = try JSONDecoder().decode(Corps.self, from: donnees)
        #expect(corps.aps.contentState == envoye.etat)
        #expect(corps.aps.event == "update")
        #expect(corps.aps.timestamp == 1_796_750_120)
        #expect(corps.aps.staleDate == 1_796_753_716)
        // secondes entières, clés triées, aucune date en texte
        let brut = texte(donnees)
        #expect(brut.hasPrefix("{\"aps\":{\"content-state\":{"))
        #expect(brut.hasSuffix("\"timestamp\":1796750120}}"))
        let ordre = ["\"content-state\"", "\"event\"", "\"stale-date\"", "\"timestamp\""].compactMap { brut.range(of: $0)?.lowerBound }
        #expect(ordre.count == 4)
        #expect(ordre == ordre.sorted())
        #expect(brut.contains("\"stale-date\":1796753716,"))
        #expect(!brut.contains("T0") && !brut.contains("Z\""))
        // le `content-state` se relit par le décodeur par défaut, clés d'origine
        #expect(brut.contains("\"titreTache\":\"Un titre « accentué » €\""))
    }

    @Test func anEndCarriesItsDismissalDate() throws {
        let fin = envoi(.end, etat: EtatSuivi(etape: .fini, phase: 6, plan: "a", tache: 9, taches: 9, titreTache: "",
                                             cochees: 40, cases: 40, calculeLe: 1_796_750_116), retrait: 900)
        let donnees = try ChargeActivite.corps(fin, horodatage: maintenant)
        let corps = try JSONDecoder().decode(Corps.self, from: donnees)
        #expect(corps.aps.event == "end")
        #expect(corps.aps.dismissalDate == 1_796_751_016)
        #expect(corps.aps.contentState?.etape == .fini)
        let brut = texte(donnees)
        let ordre = ["\"content-state\"", "\"dismissal-date\"", "\"event\"", "\"stale-date\"", "\"timestamp\""]
            .compactMap { brut.range(of: $0)?.lowerBound }
        #expect(ordre.count == 5)
        #expect(ordre == ordre.sorted())
    }

    @Test func anUpdateHasNoDismissalDate() throws {
        // même si un retrait est renseigné par erreur, un `update` n'envoie jamais de `dismissal-date`
        let donnees = try ChargeActivite.corps(envoi(.update, retrait: 900), horodatage: maintenant)
        #expect(texte(donnees).contains("\"event\":\"update\""))
        #expect(!texte(donnees).contains("dismissal-date"))
        let sans = try ChargeActivite.corps(envoi(.update), horodatage: maintenant)
        #expect(texte(sans).contains("\"event\":\"update\""))
        #expect(!texte(sans).contains("dismissal-date"))
    }

    @Test func aBodyOfExactly4096BytesPassesAnd4097Fails() throws {
        let vide = try ChargeActivite.corps(envoi(etat: etat(titre: "")), horodatage: maintenant)
        let base = vide.count
        #expect(base > 100 && base < 4_096)
        let exact = try ChargeActivite.corps(envoi(etat: etat(titre: String(repeating: "a", count: 4_096 - base))),
                                             horodatage: maintenant)
        #expect(exact.count == 4_096)
        #expect(ChargeActivite.limite == 4_096)
        #expect(throws: ChargeActivite.Erreur.tropGrosse(octets: 4_097)) {
            try ChargeActivite.corps(envoi(etat: etat(titre: String(repeating: "a", count: 4_097 - base))),
                                     horodatage: maintenant)
        }
    }

    @Test func theLongestStateAndAttributesStayUnderFourKilobytes() throws {
        // les attributs statiques d'une Activité (un double de `AttributsSuivi`, mêmes champs et mêmes types, écrit pour la
        // mesure : le vrai type vit dans la cible de l'app) comptent avec le `content-state`
        struct Attributs: Encodable {
            var titreFeuille: String
            var feuille: String
            var plan: String
            var mac: String
            var debut: Date
        }
        let titre = Suivi.titre(String(repeating: "€", count: 100))
        #expect(titre.utf8.count == 240)
        let etat = EtatSuivi(etape: .attend, phase: 999, plan: "z", tache: 999, taches: 999, titreTache: titre,
                             cochees: 99_999, cases: 99_999, calculeLe: 1_796_750_116.9)
        // le titre de la feuille passe, comme dans l'app, par `Suivi.titre` : le faux suit le vrai
        let titreFeuille = Suivi.titre(String(repeating: "€", count: 200))
        #expect(titreFeuille.count <= Suivi.longueurTitre)
        #expect(titreFeuille.utf8.count <= Suivi.octetsTitre)
        let attributs = Attributs(titreFeuille: titreFeuille,
                                  feuille: "feuille-" + String(repeating: "f", count: 192),
                                  plan: String(repeating: "p", count: 197) + ".md", mac: String(repeating: "m", count: 100),
                                  debut: Date(timeIntervalSince1970: 1_796_750_116.9))
        let encodeur = JSONEncoder()
        encodeur.outputFormatting = [.sortedKeys]
        let octetsAttributs = try encodeur.encode(attributs).count
        let donnees = try ChargeActivite.corps(envoi(etat: etat), horodatage: maintenant)
        let corps = try JSONDecoder().decode(Corps.self, from: donnees)
        #expect(corps.aps.contentState == etat)
        let octetsEtat = try encodeur.encode(etat).count
        #expect(octetsAttributs + octetsEtat < 4_096)
        #expect(donnees.count < 4_096)
    }

    @Test func theHeadersNameTheLiveActivityTopic() {
        let haute = ChargeActivite.enTetes(envoi(priorite: 10), autorisation: "jwt-factice")
        #expect(haute == [
            "authorization": "bearer jwt-factice",
            "apns-push-type": "liveactivity",
            "apns-topic": "io.github.djoko-cli.jalons.iphone.push-type.liveactivity",
            "apns-priority": "10",
            "apns-expiration": "1796753716",
            "content-type": "application/json",
        ])
        #expect(ChargeActivite.sujet == "io.github.djoko-cli.jalons.iphone.push-type.liveactivity")
        let basse = ChargeActivite.enTetes(envoi(priorite: 5), autorisation: "jwt-factice")
        #expect(basse["apns-priority"] == "5")
        // une fin garde sa propre expiration
        var fin = envoi(.end, retrait: 900)
        fin.expireLe = maintenant.addingTimeInterval(28_000)
        #expect(ChargeActivite.enTetes(fin, autorisation: "x")["apns-expiration"] == "1796778116")
    }

    @Test func theHostFollowsTheEnvironment() {
        #expect(ChargeActivite.hote(.development).absoluteString == "https://api.sandbox.push.apple.com")
        #expect(ChargeActivite.hote(.production).absoluteString == "https://api.push.apple.com")
    }
}
