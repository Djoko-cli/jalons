import Foundation
import JalonsCore
import JalonsSnapshot
import Observation

public enum RaisonLecture: String, Sendable { case lancement, premierPlan, notification }
public enum ResultatLecture: Sendable, Equatable { case changee, inchangee, echec }

/// Orchestre le cache, la lecture de la zone et la publication de la liste. Une seule lecture à la fois ; une demande
/// qui arrive pendant une lecture donne une lecture de plus, une seule, quel que soit le nombre de demandes.
@MainActor @Observable public final class ModeleZone {
    public private(set) var liste: Liste
    public private(set) var lien: Lien
    /// Pour les tests : chaque liste publiée.
    @ObservationIgnored public var surPublication: ((Liste) -> Void)?
    /// Appelé après chaque lecture, réussie ou non, avec l'état, le lien et le résultat.
    @ObservationIgnored public var apresLecture: (@MainActor (EtatZone, Lien, ResultatLecture) async -> Void)?
    /// Vrai tant que l'abonnement aux attentes voulu actif n'est pas enregistré.
    public private(set) var abonnementAlertesEnAttente = false

    // Les abonnements : le dernier voulu, ce qui est enregistré, et ce qu'il reste à refaire après un échec.
    @ObservationIgnored private var attentesVoulues = false
    @ObservationIgnored private var attentesEnregistrees = false
    @ObservationIgnored private var attentesARefaire = false
    @ObservationIgnored private var attentesEnVol = false
    /// L'ancien abonnement `jalons-attentes` : son retrait a échoué (à refaire après une lecture réussie), ou est en vol.
    @ObservationIgnored private var heritageARefaire = false
    @ObservationIgnored private var heritageEnVol = false
    @ObservationIgnored private var zoneARefaire = false

    /// Avance à chaque recalcul de l'horloge : une frise ouverte, qui lit ce compteur, se redessine sans lecture d'iCloud.
    private var pasDHorloge = 0

    /// Les enregistrements en mémoire, pour la frise.
    public var etat: EtatZone { etatCourant }
    private var etatCourant = EtatZone()

    @ObservationIgnored private var jeton: Data?
    @ObservationIgnored private var luLe: Date?
    @ObservationIgnored private var premierEchec: Date?
    @ObservationIgnored private var cacheCharge = false

    @ObservationIgnored private let source: any SourceZone
    @ObservationIgnored private let fichierCache: URL?
    /// Le fichier se lit et s'écrit hors de l'acteur principal, par un acteur qui garde l'ordre des écritures.
    @ObservationIgnored private let disque = DisqueCache()
    @ObservationIgnored private let journal: @Sendable (String, String) -> Void
    @ObservationIgnored private let horloge: @Sendable () -> Date
    @ObservationIgnored private let fuseau: TimeZone

    // La lecture unique : un drapeau, la demande en attente et les appelants qu'elle sert.
    private typealias Passager = CheckedContinuation<ResultatLecture, Never>
    @ObservationIgnored private var enCours = false
    @ObservationIgnored private var encoreUne = false
    @ObservationIgnored private var raisonSuivante = RaisonLecture.notification
    @ObservationIgnored private var suivants: [Passager] = []

    public init(source: any SourceZone, fichierCache: URL?, journal: @escaping @Sendable (String, String) -> Void,
                horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current) {
        self.source = source
        self.fichierCache = fichierCache
        self.journal = journal
        self.horloge = horloge
        self.fuseau = fuseau
        lien = .jamaisLu
        liste = Lecture.liste(EtatZone(), lien: .jamaisLu, maintenant: horloge(), fuseau: fuseau)
    }

    // MARK: - Interface

    /// Le cache, puis la lecture, puis l'abonnement de zone, puis celui des attentes (ou son retrait) : un échec
    /// s'écrit au journal, ne bloque rien et se rattrape après la première lecture réussie.
    public func demarrer(notifications: Bool) async {
        attentesVoulues = notifications
        majEnAttente()
        _ = await rafraichir(.lancement)
        await abonner()
        await appliquerAttentes()
        await retirerHeritage()
    }

    /// Enregistre ou retire l'abonnement aux attentes tout de suite, et retient le voulu pour le rattrapage.
    public func reglerNotifications(_ actives: Bool) async {
        attentesVoulues = actives
        majEnAttente()
        await appliquerAttentes()
    }

    /// Rend la main quand la lecture qui couvre la demande est finie, cache écrit.
    public func rafraichir(_ raison: RaisonLecture) async -> ResultatLecture {
        await withCheckedContinuation { passager in
            if enCours {
                encoreUne = true
                raisonSuivante = raison
                suivants.append(passager)
            } else {
                enCours = true
                Task { await self.boucle(raison, passagers: [passager]) }
            }
        }
    }

    /// Republie la liste depuis l'état en mémoire, à l'heure de l'horloge, sans lecture. Rien n'est publié si elle ne change pas.
    public func recalculer() {
        pasDHorloge &+= 1
        publier(.horloge, seulementSiChange: true)
    }

    /// La frise d'une feuille, par son nom d'enregistrement ; nil si elle n'existe pas ou ne se lit pas.
    public func frise(nom: String) -> Frise? {
        // Le pas d'horloge est lu pour que la frise ouverte vieillisse avec elle, sans lire iCloud.
        _ = pasDHorloge
        guard let feuille = etatCourant.feuilles[nom],
              case .success(let instantane) = RoadmapSnapshot.decode(feuille.instantane, recordFormat: feuille.format)
        else { return nil }
        var frise = Lecture.frise(instantane, mac: feuille.mac, publieLe: feuille.publieLe, lien: lien, maintenant: horloge(),
                                  fuseau: fuseau)
        // Un renvoi dont la cible ne s'ouvre pas (absente, illisible, d'un format plus récent) mènerait à « n'est plus publiée » :
        // la ligne reste, en texte seul, sans lien.
        if let renvoi = frise.renvoi, !liste.groupes.contains(where: { $0.lignes.contains { $0.id == renvoi.nomCible && $0.ouvrable } }) {
            frise.renvoi?.ouvrable = false
        }
        return frise
    }

    /// L'état initial de l'Activité d'un plan : celui du Mac à l'heure de la publication de la feuille.
    public func etatSuivi(nom: String, plan: String) -> EtatSuivi? {
        guard let feuille = etatCourant.feuilles[nom],
              case .success(let instantane) = RoadmapSnapshot.decode(feuille.instantane, recordFormat: feuille.format)
        else { return nil }
        return Suivi.etat(instantane, plan: plan, calculeLe: feuille.publieLe)
    }

    /// Le Mac qui publie la feuille.
    public func macDeFeuille(nom: String) -> String? { etatCourant.feuilles[nom]?.mac }

    // Pour les tests.
    var jetonCourant: Data? { jeton }
    var passagersEnAttente: Int { suivants.count }

    // MARK: - La lecture unique

    private func boucle(_ premiere: RaisonLecture, passagers: [Passager]) async {
        var raison = premiere
        var courants = passagers
        while true {
            let resultat = await lireUneFois(raison)
            for passager in courants { passager.resume(returning: resultat) }
            guard encoreUne else {
                enCours = false
                return
            }
            encoreUne = false
            courants = suivants
            suivants = []
            raison = raisonSuivante
        }
    }

    private func lireUneFois(_ raison: RaisonLecture) async -> ResultatLecture {
        await chargerCacheSiBesoin()
        let debut = ContinuousClock.now
        let journal = self.journal
        let resultat: ResultatLecture
        let reussie: Bool
        do {
            // La lecture commune : partie de nil, elle ne garde rien de l'état en mémoire ; un jeton périmé relit tout depuis nil.
            let lu = try await LectureZone.lire(source: source, etat: etatCourant, jeton: jeton, surReprise: {
                journal("lecture", "raison=\(raison.rawValue) jeton=perime relecture=depuis-zero")
            })
            resultat = await conclureSucces(lu, raison: raison, debut: debut)
            reussie = true
        } catch {
            resultat = await conclureEchec(error, raison: raison)
            reussie = false
        }
        await apresLecture?(etatCourant, lien, resultat)
        // Une lecture en échec ne rattrape rien : seule une lecture qui a trouvé la zone refait les abonnements.
        if reussie { await rattraper() }
        return resultat
    }

    private func conclureSucces(_ brouillon: LectureZone.Resultat, raison: RaisonLecture, debut: ContinuousClock.Instant) async -> ResultatLecture {
        let maintenant = horloge()
        let etatChange = brouillon.etat != etatCourant
        let modifie = etatChange || brouillon.jeton != jeton
        etatCourant = brouillon.etat
        jeton = brouillon.jeton
        lien = .lu(maintenant)
        luLe = maintenant
        premierEchec = nil
        if modifie { await ecrireCache() }
        let ms = LectureZone.millisecondes(depuis: debut)
        journal("lecture", "raison=\(raison.rawValue) pages=\(brouillon.pages) modifies=\(brouillon.modifies) supprimes=\(brouillon.supprimes) "
                + "ignores=\(brouillon.ignores) feuilles=\(etatCourant.feuilles.count) attentes=\(etatCourant.attentes.count) ms=\(ms)")
        publier(.icloud)
        // `.changee` dit que l'état de la zone a changé, pas que la liste a vieilli avec l'horloge.
        return etatChange ? .changee : .inchangee
    }

    private func conclureEchec(_ erreurBrute: Error, raison: RaisonLecture) async -> ResultatLecture {
        let erreur = LectureZone.erreurLecture(erreurBrute)
        journal("echec", "raison=\(raison.rawValue) erreur=\(LectureZone.nom(erreur))")
        let maintenant = horloge()
        switch erreur {
        case .zoneAbsente:
            etatCourant.vider()
            jeton = nil
            luLe = maintenant
            lien = .zoneAbsente
            premierEchec = nil
            await ecrireCache()
        case .compteAbsent:
            // état et jeton gardés
            lien = .compteAbsent
            premierEchec = nil
        case .passagere, .definitive, .jetonPerime:
            // état et jeton gardés ; l'heure du premier échec de la série ne bouge pas
            let depuis = premierEchec ?? maintenant
            premierEchec = depuis
            lien = .injoignable(depuis: depuis)
        }
        let change = publier(.icloud)
        if case .zoneAbsente = erreur { return change ? .changee : .inchangee }
        return .echec
    }

    // MARK: - Le cache

    /// Dans la section gardée : appelé au début de chaque lecture, donc avant toute lecture, quelle que soit la demande.
    private func chargerCacheSiBesoin() async {
        guard !cacheCharge else { return }
        cacheCharge = true
        guard let fichierCache else {
            journal("cache", "non-configure")
            publier(.depart)
            return
        }
        let lu = await disque.lire(fichierCache)
        switch lu {
        case .success(let cache):
            etatCourant = cache.etat
            jeton = cache.jeton
            luLe = cache.luLe
            lien = cache.luLe.map { Lien.lu($0) } ?? .jamaisLu
            journal("cache", "lu feuilles=\(cache.etat.feuilles.count) attentes=\(cache.etat.attentes.count) jeton=\(cache.jeton == nil ? "non" : "oui")")
            publier(.cache)
        case .failure(.absent):
            journal("cache", "absent")
            publier(.depart)
        case .failure(.illisible):
            journal("cache", "illisible")
            publier(.depart)
        case .failure(.autreVersion(let version)):
            journal("cache", "ignore autreVersion=\(version)")
            publier(.depart)
        }
    }

    /// Le couple (état, jeton) à écrire est pris avant l'attente : l'acteur du disque garde l'ordre des écritures.
    private func ecrireCache() async {
        guard let fichierCache else { return }
        let cache = CacheZone(etat: etatCourant, jeton: jeton, luLe: luLe)
        do {
            try await disque.ecrire(cache, vers: fichierCache)
        } catch {
            journal("cache", "ecriture=echec")
        }
    }

    // MARK: - L'abonnement

    @discardableResult
    private func abonner() async -> Bool {
        do {
            journal("abonnement", TexteSource.filtrer(try await source.abonner()))
            zoneARefaire = false
            return true
        } catch {
            journal("abonnement", "echec erreur=\(LectureZone.nom(LectureZone.erreurLecture(error)))")
            zoneARefaire = true
            return false
        }
    }

    /// Met l'abonnement aux attentes dans l'état du dernier voulu. Un seul appel à la fois : un réglage qui change pendant
    /// l'appel est repris aussitôt après, jamais en parallèle.
    private func appliquerAttentes() async {
        guard !attentesEnVol else {
            attentesARefaire = true
            return
        }
        attentesEnVol = true
        defer { attentesEnVol = false }
        while true {
            let voulu = attentesVoulues
            do {
                let compte = voulu ? try await source.abonnerAlertes() : try await source.desabonnerAlertes()
                journal("abonnement-alertes", TexteSource.filtrer(compte))
                attentesEnregistrees = voulu
                attentesARefaire = false
            } catch {
                journal("abonnement-alertes", "echec erreur=\(LectureZone.nom(LectureZone.erreurLecture(error)))")
                attentesARefaire = true
            }
            majEnAttente()
            guard attentesVoulues != voulu else { return }
        }
    }

    /// Après une lecture réussie : ce qui a échoué se refait, une fois, selon le dernier voulu.
    private func rattraper() async {
        if zoneARefaire { await abonner() }
        if attentesARefaire { await appliquerAttentes() }
        if heritageARefaire { await retirerHeritage() }
    }

    /// Retire l'ancien abonnement aux attentes, quel que soit le réglage ; un échec se rattrape après une lecture réussie.
    private func retirerHeritage() async {
        guard !heritageEnVol else { return }
        heritageEnVol = true
        defer { heritageEnVol = false }
        do {
            journal("abonnement-attentes", TexteSource.filtrer(try await source.desabonnerAttentes()))
            heritageARefaire = false
        } catch {
            journal("abonnement-attentes", "echec erreur=\(LectureZone.nom(LectureZone.erreurLecture(error)))")
            heritageARefaire = true
        }
    }

    private func majEnAttente() {
        let enAttente = attentesVoulues && !attentesEnregistrees
        if abonnementAlertesEnAttente != enAttente { abonnementAlertesEnAttente = enAttente }
    }

    // MARK: - La publication

    private enum Origine: String { case depart, cache, icloud, horloge }

    /// Recalcule la liste depuis l'état, l'écrit au journal (`rendu`) et la donne à `surPublication`.
    /// Rend vrai quand elle diffère de la précédente.
    @discardableResult
    private func publier(_ origine: Origine, seulementSiChange: Bool = false) -> Bool {
        let nouvelle = Lecture.liste(etatCourant, lien: lien, maintenant: horloge(), fuseau: fuseau)
        let change = nouvelle != liste
        if seulementSiChange && !change { return false }
        if change { liste = nouvelle }
        let lignes = nouvelle.groupes.reduce(0) { $0 + $1.lignes.count } + nouvelle.attentesSansFrise.count
        let vide = nouvelle.vide.map { String(describing: $0) } ?? "-"
        journal("rendu", "source=\(origine.rawValue) lignes=\(lignes) vide=\(vide) change=\(change ? "oui" : "non")")
        surPublication?(nouvelle)
        return change
    }
}

/// Tout texte venu de la source passe ici avant le journal : seule la forme `clé=valeur` (mots séparés par une espace)
/// reste, tout autre texte devient `texte=masque`.
enum TexteSource {
    static func filtrer(_ texte: String) -> String {
        let mots = texte.split(separator: " ", omittingEmptySubsequences: false)
        guard !mots.isEmpty, mots.count <= 8, mots.allSatisfy(motValide) else { return "texte=masque" }
        return texte
    }

    private static func motValide(_ mot: Substring) -> Bool {
        let morceaux = mot.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard morceaux.count == 2 else { return false }
        let cle = morceaux[0], valeur = morceaux[1]
        guard (1...24).contains(cle.utf8.count), (1...48).contains(valeur.utf8.count) else { return false }
        return cle.utf8.allSatisfy { ($0 >= 97 && $0 <= 122) || $0 == 95 }
            && valeur.utf8.allSatisfy { ($0 >= 97 && $0 <= 122) || ($0 >= 65 && $0 <= 90) || ($0 >= 48 && $0 <= 57)
                || $0 == 95 || $0 == 46 || $0 == 58 || $0 == 45 }
    }
}
