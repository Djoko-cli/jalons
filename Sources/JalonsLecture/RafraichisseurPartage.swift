import Foundation

/// Le rafraîchissement du cache partagé, le même pour l'app, l'extension de notification et les widgets.
/// Aucun verrou : deux écrivains écrivent chacun un couple (état, jeton) cohérent, par un renommage atomique ; un couple
/// plus ancien écrit en dernier se rattrape à la lecture suivante, qui repart de son jeton.
public enum RafraichisseurPartage {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var lien: Lien
        public var lu: Bool       // une lecture d'iCloud a été faite et réussie
        public var change: Bool   // l'état a changé
    }

    private enum Course: Sendable {
        case lecture(Result<LectureZone.Resultat, ErreurLecture>)
        case delai
    }

    public static func rafraichir(source: any SourceZone, fichier: URL, ageMinimal: TimeInterval, delai: Double,
                                  horloge: @escaping @Sendable () -> Date,
                                  journal: @escaping @Sendable (String, String) -> Void) async -> Resultat {
        // 1. Le cache : absent, illisible ou d'une autre version, il équivaut à une zone jamais lue.
        var cache = CacheZone(etat: EtatZone(), jeton: nil, luLe: nil)
        var cacheLu = false
        if case .success(let trouve) = FichierCache.lire(fichier) {
            cache = trouve
            cacheLu = true
        }
        let debut = ContinuousClock.now
        let avant = horloge()

        // 2. Un fichier récent se rend tel quel, sans lire iCloud. Un fichier daté dans le futur (horloge reculée) n'est pas récent.
        if cacheLu, let modifie = dateDeModification(fichier) {
            let age = avant.timeIntervalSince(modifie)
            if age >= 0 && age < ageMinimal {
                return Resultat(etat: cache.etat, lien: cache.luLe.map { Lien.lu($0) } ?? .jamaisLu, lu: false, change: false)
            }
        }

        // 3. La première de deux réponses l'emporte : la lecture, ou la fin du délai. La lecture perdante n'est pas attendue ;
        // elle n'écrit rien, car seul ce qui suit écrit.
        let (flux, suite) = AsyncStream.makeStream(of: Course.self)
        let jeton = cache.jeton
        let etatCache = cache.etat
        let lecture = Task {
            do {
                let resultat = try await LectureZone.lire(source: source, etat: etatCache, jeton: jeton, surReprise: {
                    journal("lecture", "raison=partage jeton=perime relecture=depuis-zero")
                })
                suite.yield(.lecture(.success(resultat)))
            } catch {
                suite.yield(.lecture(.failure(LectureZone.erreurLecture(error))))
            }
        }
        let minuterie = Task {
            try? await Task.sleep(for: .seconds(delai))
            suite.yield(.delai)
        }
        var premiere = Course.delai
        for await reponse in flux {
            premiere = reponse
            break
        }
        lecture.cancel()
        minuterie.cancel()

        let maintenant = horloge()
        switch premiere {
        case .lecture(.success(let lue)):
            // 4. Réussite : l'état et le jeton s'écrivent ensemble, seulement si l'un des deux a changé.
            let change = lue.etat != cache.etat
            if change || lue.jeton != cache.jeton {
                ecrire(CacheZone(etat: lue.etat, jeton: lue.jeton, luLe: maintenant), vers: fichier, journal: journal)
            }
            journal("lecture", "raison=partage pages=\(lue.pages) modifies=\(lue.modifies) supprimes=\(lue.supprimes) "
                    + "ignores=\(lue.ignores) feuilles=\(lue.etat.feuilles.count) attentes=\(lue.etat.attentes.count) "
                    + "ms=\(LectureZone.millisecondes(depuis: debut))")
            return Resultat(etat: lue.etat, lien: .lu(maintenant), lu: true, change: change)
        case .lecture(.failure(let erreur)):
            return conclureEchec(erreur, cache: cache, fichier: fichier, maintenant: maintenant, journal: journal)
        case .delai:
            journal("echec", "raison=partage erreur=delai")
            return Resultat(etat: cache.etat, lien: .injoignable(depuis: maintenant), lu: false, change: false)
        }
    }

    /// 5. Comme `ModeleZone.conclureEchec` : `.zoneAbsente` vide l'état et l'écrit ; `.compteAbsent` garde l'état ; les autres
    /// gardent l'état avec `.injoignable` et n'écrivent rien.
    private static func conclureEchec(_ erreur: ErreurLecture, cache: CacheZone, fichier: URL, maintenant: Date,
                                      journal: @Sendable (String, String) -> Void) -> Resultat {
        journal("echec", "raison=partage erreur=\(LectureZone.nom(erreur))")
        switch erreur {
        case .zoneAbsente:
            ecrire(CacheZone(etat: EtatZone(), jeton: nil, luLe: maintenant), vers: fichier, journal: journal)
            return Resultat(etat: EtatZone(), lien: .zoneAbsente, lu: false, change: cache.etat != EtatZone())
        case .compteAbsent:
            return Resultat(etat: cache.etat, lien: .compteAbsent, lu: false, change: false)
        case .passagere, .definitive, .jetonPerime:
            return Resultat(etat: cache.etat, lien: .injoignable(depuis: maintenant), lu: false, change: false)
        }
    }

    private static func ecrire(_ cache: CacheZone, vers fichier: URL, journal: @Sendable (String, String) -> Void) {
        do {
            try FichierCache.ecrire(cache, vers: fichier)
        } catch {
            journal("cache", "ecriture=echec")
        }
    }

    private static func dateDeModification(_ fichier: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: fichier.path))?[.modificationDate] as? Date
    }
}
