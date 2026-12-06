import Foundation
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

    /// Le cache, puis la lecture, puis l'abonnement : son échec s'écrit au journal et ne bloque rien.
    public func demarrer() async {
        _ = await rafraichir(.lancement)
        await abonner()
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
        return Lecture.frise(instantane, mac: feuille.mac, publieLe: feuille.publieLe, lien: lien, maintenant: horloge(),
                             fuseau: fuseau)
    }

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

    /// Ce que lit une lecture avant de remplacer l'état : une copie, le jeton où elle en est et ses comptes.
    private struct Brouillon {
        var etat: EtatZone
        var jeton: Data?
        var pages = 0, modifies = 0, supprimes = 0, ignores = 0
    }

    private func lireUneFois(_ raison: RaisonLecture) async -> ResultatLecture {
        chargerCacheSiBesoin()
        let debut = ContinuousClock.now
        // Partie de nil, une lecture ne garde rien de l'état en mémoire : un enregistrement qu'elle ne rend pas disparaît.
        var brouillon = Brouillon(etat: jeton == nil ? EtatZone() : etatCourant, jeton: jeton)
        do {
            do {
                try await parcourir(&brouillon)
            } catch ErreurLecture.jetonPerime {
                journal("lecture", "raison=\(raison.rawValue) jeton=perime relecture=depuis-zero")
                brouillon = Brouillon(etat: EtatZone(), jeton: nil, pages: brouillon.pages, modifies: brouillon.modifies,
                                      supprimes: brouillon.supprimes, ignores: brouillon.ignores)
                try await parcourir(&brouillon)
            }
        } catch {
            return conclureEchec(error, raison: raison)
        }
        return conclureSucces(brouillon, raison: raison, debut: debut)
    }

    /// Appelle la source tant que `encore` est vrai, sur le brouillon seulement.
    private func parcourir(_ brouillon: inout Brouillon) async throws {
        var encore = true
        while encore {
            let page = try await source.changements(depuis: brouillon.jeton)
            brouillon.etat.appliquer(modifies: page.modifies, supprimes: page.supprimes)
            brouillon.jeton = page.jeton
            brouillon.pages += 1
            brouillon.modifies += page.modifies.count
            brouillon.supprimes += page.supprimes.count
            brouillon.ignores += page.ignores
            encore = page.encore
        }
    }

    private func conclureSucces(_ brouillon: Brouillon, raison: RaisonLecture, debut: ContinuousClock.Instant) -> ResultatLecture {
        let maintenant = horloge()
        let etatChange = brouillon.etat != etatCourant
        let modifie = etatChange || brouillon.jeton != jeton
        etatCourant = brouillon.etat
        jeton = brouillon.jeton
        lien = .lu(maintenant)
        luLe = maintenant
        premierEchec = nil
        if modifie { ecrireCache() }
        let duree = debut.duration(to: .now).components
        let ms = duree.seconds * 1000 + duree.attoseconds / 1_000_000_000_000_000
        journal("lecture", "raison=\(raison.rawValue) pages=\(brouillon.pages) modifies=\(brouillon.modifies) supprimes=\(brouillon.supprimes) "
                + "ignores=\(brouillon.ignores) feuilles=\(etatCourant.feuilles.count) attentes=\(etatCourant.attentes.count) ms=\(ms)")
        publier(.icloud)
        // `.changee` dit que l'état de la zone a changé, pas que la liste a vieilli avec l'horloge.
        return etatChange ? .changee : .inchangee
    }

    private func conclureEchec(_ erreurBrute: Error, raison: RaisonLecture) -> ResultatLecture {
        let erreur = (erreurBrute as? ErreurLecture) ?? .passagere("erreur=inattendue")
        journal("echec", "raison=\(raison.rawValue) erreur=\(nom(erreur))")
        let maintenant = horloge()
        switch erreur {
        case .zoneAbsente:
            etatCourant.vider()
            jeton = nil
            luLe = maintenant
            lien = .zoneAbsente
            premierEchec = nil
            ecrireCache()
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

    private func nom(_ erreur: ErreurLecture) -> String {
        switch erreur {
        case .jetonPerime: "jetonPerime"
        case .zoneAbsente: "zoneAbsente"
        case .compteAbsent: "compteAbsent"
        case .passagere(let code): "passagere(\(TexteSource.filtrer(code)))"
        case .definitive(let code): "definitive(\(TexteSource.filtrer(code)))"
        }
    }

    // MARK: - Le cache

    /// Dans la section gardée : appelé au début de chaque lecture, donc avant toute lecture, quelle que soit la demande.
    private func chargerCacheSiBesoin() {
        guard !cacheCharge else { return }
        cacheCharge = true
        guard let fichierCache else {
            journal("cache", "non-configure")
            publier(.depart)
            return
        }
        switch FichierCache.lire(fichierCache) {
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

    private func ecrireCache() {
        guard let fichierCache else { return }
        do {
            try FichierCache.ecrire(CacheZone(etat: etatCourant, jeton: jeton, luLe: luLe), vers: fichierCache)
        } catch {
            journal("cache", "ecriture=echec")
        }
    }

    // MARK: - L'abonnement

    @discardableResult
    private func abonner() async -> Bool {
        do {
            journal("abonnement", TexteSource.filtrer(try await source.abonner()))
            return true
        } catch {
            journal("abonnement", "echec erreur=\(nom((error as? ErreurLecture) ?? .passagere("erreur=inattendue")))")
            return false
        }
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
