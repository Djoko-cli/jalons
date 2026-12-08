# Jalons sur l'iPhone, phase 5 : notifications et widgets — plan

> **Pour les agents :** sous-skill requise : superpowers:subagent-driven-development (recommandée) ou
> superpowers:executing-plans. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` : l'extracteur de fiches
> de subagent-driven-development ne les reconnaît pas. La fiche d'un implémenteur est donc la section de sa tâche
> recopiée telle quelle, suivie des sections « Contraintes globales » et « Points de relecture » (plans-djoko, règle 8).

**But :** l'iPhone prévient Djoko quand un plan se met à l'attendre, par une notification qui ne vient qu'une fois par
attente et s'efface quand l'attente se résout. Quatre widgets montrent l'avancement de la feuille principale et les plans
qui l'attendent, toujours avec l'heure de leurs données.

**Architecture :**

- `Sources/JalonsLecture/` reçoit tout ce qui se décide, testé par `swift test` sur le Mac :
  - le résumé des widgets, tiré de l'état de la zone ;
  - la lecture commune et le rafraîchissement partagé du cache, que l'app, l'extension de notification et les widgets
    emploient tous trois ;
  - l'abonnement de requête aux attentes, son réglage et son rattrapage ;
  - le texte de la notification, la lecture de sa charge CloudKit et la règle de retrait des notifications résolues ;
  - le journal d'un processus.
- `iPhone/` reçoit deux cibles d'extension et leurs vues :
  - `JalonsNotifications`, une extension de service de notification, qui relit la zone à chaque attente notifiée,
    retire les notifications résolues et recharge les widgets ;
  - `JalonsWidgets`, une extension WidgetKit : un widget, quatre familles (rond et rectangulaire de l'écran verrouillé,
    petit et moyen de l'écran d'accueil) ;
  - l'app gagne un écran Réglages, les liens `jalons://feuille/<nom>`, la demande d'autorisation et le retrait des
    notifications résolues après chaque lecture.
- Ni le Mac ni le schéma CloudKit ne changent : la phase n'ajoute aucun champ, et aucune version du Mac n'est publiée.

**Pile :** Swift 6.4.2 (outils du paquet 6.0), Xcode 27.2 (27B52, SDK iOS 27.2), XcodeGen 2.46.0, SwiftUI, WidgetKit,
UserNotifications, CloudKit, Swift Testing ; iOS 27.0 au minimum. Vérifié le 07/12/2026 par `swift --version`,
`xcodebuild -version`, `xcrun --sdk iphoneos --show-sdk-version` et `xcodegen --version`. Simulateurs : iPhone 17 en
iOS 27.0 (et des runtimes 26.5), `xcrun simctl list runtimes`, 07/12. iPhone de Djoko : iOS 27.2.1, appairé
(`xcrun devicectl list devices`, lu champ par champ, 07/12).

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` : « Buts » 3 et 4, « Anti-buts », « Propriétés
perçues », § 3 à 5, 7 et 8, « Risques ». Le commit de ce plan y reporte les décisions N1 à N4, les choix V1 à V7, la
relecture d'iCloud par les widgets (écart au § 5), et les faits publiés par Apple relevés le 07/12 (voir
« Faits relevés »).

**Validation :** plan validé par Djoko le 07/12/2026. Exécution par sous-agents (superpowers:subagent-driven-development),
pilotée par la session qui a écrit le plan : implémenteurs et relecteurs de tâche en Sonnet, relecture finale (Tâche 7)
en Opus. La Tâche 1 est faite par le contrôleur, avec Djoko pour ses étapes sur l'iPhone.

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-07-jalons-iphone-phase-5-notifications-widgets/`, ignoré
par git. Il porte le registre, les journaux, les outils du contrôleur et les vérifications du rédacteur
(`verifications/`) : chaque valeur marquée « vérifié le 07/12 » y a sa commande et sa sortie.
- `verifications/base-main.journal` : la suite de référence sur `main` à `c9c53bc`.
- `verifications/temoin-extensions/` : un projet XcodeGen à trois cibles (app, widgets, notification) qui référence le
  paquet par chemin local. Il compile pour le simulateur sans signature (`** BUILD SUCCEEDED **`, code 0), et
  `simctl` l'installe, le lance et lui ouvre un lien `jalons://` (codes 0). C'est le modèle du `project.yml` de la
  Tâche 1. Piège relevé : un `WidgetBundle` liste des types `Widget`, jamais une `StaticConfiguration` (erreur
  `buildExpression`).

## Décisions de Djoko (07/12/2026)

- **N1, attente résolue, app fermée.** Les widgets la gardent au plus jusqu'à leur prochain rafraîchissement accordé
  par iOS (15 à 60 min), et la perdent aussitôt à l'ouverture de l'app ou à l'arrivée d'une autre attente. Chaque
  widget montre l'heure de ses données. Ni droit de filtrage demandé à Apple, ni push du Mac vers les widgets.
- **N2, widget rond.** L'anneau de la principale ; au centre, la main et le nombre d'attentes quand un plan attend,
  sinon le numéro de la phase en cours.
- **N3, widget rectangulaire.** Première ligne, les attentes (« 2 plans t'attendent ») ; deuxième ligne, la principale
  (« Atelier · Phase 3 · 42 % ») ; troisième ligne, l'heure.
- **N4, widget moyen.** À gauche, l'anneau de la principale ; à droite, deux attentes au plus (feuille, âge, question,
  main ou lunettes en violet) ; sans attente, les autres feuilles.

## Faits relevés (07/12/2026)

Pages d'Apple lues en JSON (`developer.apple.com/tutorials/data/documentation/…`), textes extraits dans
`verifications/` de l'espace du plan :

- **Notifications silencieuses** (« Pushing background updates to your App ») : basse priorité, sans garantie de
  livraison, rationnées au-delà de « deux ou trois par heure » ; iOS garde la plus récente et la livre au lancement de
  l'app ; l'app a 30 s. Cela explique la mesure du banc de la phase 4 (aucun réveil en 40 s) : Jalons republie bien plus
  souvent.
- **Rafraîchissement des widgets** (« Keeping a widget up to date ») : 40 à 70 par jour pour un widget souvent vu, soit
  toutes les 15 à 60 min ; un rechargement demandé quand l'app est au premier plan ne compte pas ; entrées espacées
  d'environ 5 min au moins ; plus de rechargements les premiers jours, le temps qu'iOS apprenne l'usage.
- **Push de widgets** (« Updating widgets with WidgetKit push notifications ») : rationnés et livrés quand le système le
  veut, comme les rafraîchissements. Écartés (N1).
- **Extension de service de notification** (« Modifying content in newly delivered notifications ») : environ 30 s pour
  rendre le contenu ; au-delà, `serviceExtensionTimeWillExpire()`, et sans réponse le système montre le contenu
  d'origine. CloudKit pose `mutable-content` par `shouldSendMutableContent` (`CKSubscription.h`, SDK iOS 27.2).
- **Droit de filtrage** (`com.apple.developer.usernotifications.filtering`) : il existe, sur demande à Apple. Écarté
  (N1).
- **Verrou de fichier dans un conteneur partagé** : iOS termine une app suspendue qui garde un verrou de fichier
  (`0xdead10cc`, page SIGKILL de la documentation d'Apple et fil 655225 du forum des développeurs). Aucun verrou de
  fichier dans cette phase (contrainte globale).

**Fait démenti et décisions qui en dépendaient (plans-djoko, règle 18).** La spec supposait que la notification
silencieuse réveille l'app en arrière-plan ; le banc de la phase 4 et la documentation d'Apple le démentent. Décisions
relues, cherchées par le fait :
- § 3, « mise à jour à chaque notification silencieuse de CloudKit » : tient au premier plan ; en arrière-plan, un
  réveil reste un bonus, mesuré au banc (Tâche 8, étape 8).
- § 4, « sa notification s'efface du centre de notifications au réveil suivant de l'app » : tient. Le réveil est
  l'ouverture de l'app ou le passage de l'extension de notification (V6).
- § 5, « données lues dans le groupe d'apps, où l'app range le dernier instantané reçu » : change. Les widgets relisent
  aussi iCloud (I4), et l'extension de notification écrit le cache (I2).
- Propriété perçue « attente résolue : disparaît de l'app et des widgets en moins de 1 min » : change (N1).
- Propriété perçue « plan qui se met à attendre : notification en moins de 1 min » : tient. La notification visible
  s'affiche app fermée et téléphone verrouillé, 3 fois sur 3 (phase 1, « Risques » de la spec).

## Choix du constructeur

### Ce que Djoko voit (validé avec le plan)

- **V1, la notification.** « Un plan t'attend — <titre de la feuille> : <question> », avec le son des notifications
  (texte de la phase 1, clé `ATTENTE_ALERTE`). Une par attente, à sa création seulement. Montrée aussi quand l'app est au
  premier plan (bandeau, centre de notifications, son), comme dans l'essai de la phase 1. Pour une session « à relire »,
  la question est le titre de la session, ce que le Mac écrit déjà (`Presentation.waitDetail`).
- **V2, le réglage.** Un bouton ⚙ en haut de la liste ouvre « Réglages ». L'interrupteur « Me prévenir quand un plan
  m'attend » est actif par défaut, et le couper retire l'abonnement. Sous l'interrupteur, une ligne d'état seulement
  quand quelque chose ne va pas :
  - « Notifications refusées : autorise-les dans les Réglages de l'iPhone », avec un bouton « Ouvrir les Réglages » ;
  - « Abonnement en attente d'iCloud », tant que l'abonnement voulu n'est pas enregistré.
- **V3, le petit widget.** L'anneau, le titre, le résumé du Mac (« Phase 3 · 42 % »), la ligne des attentes et l'heure.
- **V4, les états des widgets.** Mêmes règles que l'app, jamais un faux « rien » :
  - « Rien ne t'attend » seulement quand chaque feuille publiée dit ses sessions lues ; sinon « Sessions : état
    inconnu », avec le triangle ;
  - une publication de plus de 1 h : « publié à 14:05 », en orange avec le triangle (forme reconnaissable sur l'écran
    verrouillé, qui est monochrome) ;
  - au centre de l'anneau, l'ordre est : la main (attentes), le triangle (avertissement), la coche (feuille finie), puis
    le numéro de phase ;
  - une principale en échec montre le triangle et « en échec », jamais un anneau à 0 % ;
  - une lecture d'iCloud en échec ou un compte absent mettent aussi le triangle ; le widget garde son dernier état
    et son heure *(arbitrage de la Tâche 2, 07/12 : contrainte globale « iCloud injoignable est un avertissement »)* ;
  - rien à montrer : « Ouvre Jalons » (jamais lu), « Compte iCloud absent », « iCloud injoignable », « Rien de publié
    par le Mac ».
- **V5, toucher.** Un widget ouvre la frise de la principale. Dans le moyen, chaque attente ouvre la frise de sa feuille.
  Une notification ouvre la frise de la feuille de son attente. Une feuille absente ou qui ne s'ouvre pas laisse l'app
  sur la liste.
- **V6, l'attente résolue.** Sa notification quitte le centre de notifications à la lecture suivante de l'app ou de
  l'extension : une lecture réussie dont l'état ne porte plus l'attente, pour une notification de plus de 60 s.
- **V7, les noms.** Le widget s'appelle « Jalons », avec la description « L'avancement de ta feuille principale et les
  plans qui t'attendent ».

### Ce que Djoko ne voit pas (pris par le constructeur, observation 0281)

- **I1, abonnement aux attentes.** `CKQuerySubscription` sur `Attente`, prédicat vrai, identifiant `jalons-attentes`,
  zone `Jalons`, `firesOnRecordCreation` seulement. Ses informations de notification :
  - `alertLocalizationKey` `ATTENTE_ALERTE`, avec `alertLocalizationArgs` `titreFeuille` et `question` ;
  - `soundName` `default` ;
  - `desiredKeys` `feuille`, `titreFeuille` et `question` ;
  - `shouldSendMutableContent` et `shouldSendContentAvailable` vrais.

  C'est la forme de l'essai de la phase 1, plus `mutable-content` et le champ `feuille`. Elle naît en Development, puis
  se crée en Production (spec, § 4). Un réenregistrement d'une attente par le Mac (`.allKeys`, après un redémarrage)
  est une modification, pas une création : il ne notifie pas, et le banc le vérifie. L'abonnement de zone silencieux
  `jalons-zone` reste tel quel.
- **I2, extension de notification.** Pour chaque notification d'attente, dans cet ordre :
  1. le texte de V1, composé depuis les champs de la charge ; sans eux, le texte de CloudKit reste ;
  2. une lecture partagée de la zone, bornée à 15 s ;
  3. le retrait des notifications résolues ;
  4. le rechargement des widgets ;
  5. la livraison du contenu.

  `serviceExtensionTimeWillExpire()` livre aussitôt le contenu prêt, une seule fois.
- **I3, cache partagé sans verrou.** Le format reste `CacheZone` version 1. Chaque processus écrit de façon atomique un
  couple cohérent (état, jeton), et le dernier écrivain l'emporte. Un lecteur repart du jeton qu'il lit : un état plus
  ancien écrit après un plus récent se rattrape à la lecture suivante, sans perte. Aucun verrou de fichier (`0xdead10cc`).
- **I4, widgets.** Un seul genre, `io.github.djoko-cli.jalons.etat`, pour les quatre familles. Le fournisseur lit le
  cache. Si le fichier a plus de 2 min, il relit la zone (bornée à 10 s) et écrit le cache, puis calcule le résumé. Ses
  entrées : maintenant, puis chaque instant où le résumé change sans lecture (publication + 1 h, minuit). Sa politique :
  `.after(maintenant + 15 min)`.
- **I5, réglage stocké.** `UserDefaults(suiteName: "group.io.github.djoko-cli.jalons")`, clé `notificationsAttente`
  (absente = vraie). Au lancement et à chaque changement : vraie, l'app demande l'autorisation si elle n'est pas encore
  décidée, puis enregistre l'abonnement ; fausse, elle le retire.
- **I6, rattrapage (L1).** Chaque abonnement (zone, attentes) a son drapeau « à refaire », posé par un échec et levé par
  une réussite. Après chaque lecture réussie, le modèle refait ceux qui le portent.
- **I7, cache hors de l'acteur principal (m11b).** Lecture et écriture du fichier passent par un acteur `DisqueCache` ;
  l'état reste sur l'acteur principal.
- **I8, un journal par processus.** Dans `Library/` du conteneur du groupe : `jalons.log` (app, inchangé),
  `jalons-notification.log` et `jalons-widgets.log`. Même forme de ligne, même vocabulaire fermé, même filtre
  `clé=valeur`. La classe quitte l'app pour `JalonsLecture` (`JournalFichier`).
- **I9, rechargement des widgets par l'app** après chaque lecture qui rend `.changee` ; il est gratuit au premier plan.
- **I10, aucune version du Mac.** `CloudSchema` reste tel quel. La version de l'app iOS (`MARKETING_VERSION` 0.1.0) se
  décide avec Djoko à la clôture.

## Contraintes globales

Elles reprennent la liste du plan de la phase 4 par différence (plans-djoko, règle 16). Les retraits sont justifiés en
fin de liste.

- Jalons du Mac : elle n'écrit rien dans les dépôts ni dans le dossier de l'app Claude ; elle écrit seulement dans la
  zone iCloud `Jalons`, dans son journal et dans son verrou. L'app iOS et ses deux extensions sont en lecture seule :
  elles n'écrivent jamais dans la zone, seulement les deux abonnements (l'app), le cache partagé et leur journal.
  *(changée)*
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète des fiches. Sur l'iPhone, une feuille dont
  l'instantané dit `sessions` = `incomplete` montre « État des sessions illisible » dans l'app et « Sessions : état
  inconnu » dans les widgets. Une lecture d'iCloud en échec ne vide jamais un écran ni un widget : il garde le dernier
  état connu et son heure. Une lecture en échec ne retire aucune notification. *(complétée)*
- Canaux : violet pour une attente (le seul canal libre), orange pour les avertissements seulement, vert pour fait,
  accent pour en cours, gris pour à venir ou reporté (§ 2), par la table de `JalonsSignes` des deux côtés. Une
  publication ancienne et « iCloud injoignable » sont des avertissements. L'accent est celui du système : le Mac de
  Djoko a l'accent par défaut, bleu comme l'iPhone (`defaults read -g AppleAccentColor` : clé absente, vérifié le 06/12).
  Sur l'écran verrouillé, monochrome, l'attente passe par la main et l'avertissement par le triangle, jamais par la seule
  couleur. *(complétée)*
- Imports *(changée)* :
  - `JalonsSnapshot` : Foundation seul ;
  - `JalonsCore` : inchangés (Foundation, PlanParsing, CoreGraphics, UniformTypeIdentifiers, JalonsSnapshot) ;
  - `JalonsSignes` : SwiftUI, JalonsCore, JalonsSnapshot ;
  - `JalonsLecture` : Foundation, Observation, CloudKit, JalonsCore, JalonsSnapshot ; ni UserNotifications ni WidgetKit,
    qui ne vivent que dans les cibles de l'iPhone ;
  - ni UIKit ni AppKit dans les modules partagés ; Security et CryptoKit ne vivent que dans la cible de l'app du Mac.
- Tests, README et captures n'emploient que des valeurs inventées. Le dépôt est public : aucun chemin vers un dossier
  personnel, aucun nom réel, aucune question réelle, aucun identifiant d'équipe, aucun nom ni identifiant d'appareil. Les
  captures du banc (vraies feuilles) restent dans l'espace du plan. La charge d'une notification réelle ne s'enregistre
  que par ses clés, jamais ses valeurs. *(complétée)*
- Schéma CloudKit de Production, déployé le 02/12 (registre de la phase 1) et nommé dans `CloudSchema` :
  - conteneur `iCloud.io.github.djoko-cli.jalons`, zone `Jalons` ;
  - `Feuille` : `format` (Int64), `instantane` (Bytes), `mac` (String), `publieLe` (Date/Time) ;
  - `Attente` : `feuille`, `titreFeuille`, `question` (String), `depuis` (Date/Time), `mac` (String) ;
  - le Mac écrit dans `Attente.feuille` le nom d'enregistrement de la feuille, `RecordNaming.feuille(mac:key:)`
    (`Sources/JalonsCore/PublicationPlanner.swift:92`, lu le 06/12) ;
  - un champ s'ajoute en Production, jamais ne s'en retire ; cette phase n'en ajoute aucun. *(inchangée)*
- Les sorties de `xcodebuild`, `codesign`, `security` et `/usr/bin/log` passent par `~/.claude/outils/masquer`. Celle de
  `devicectl` se lit en JSON, champ par champ : jamais le nom ni l'identifiant d'un appareil dans un affichage ou un
  journal. *(inchangée)*
- Un `CKContainer` créé dans un processus sans droits iCloud fait planter le processus (vérifié le 03/12, code 133). Les
  tests emploient `CKRecord`, `CKRecord.ID`, `CKRecordZone.ID`, `CKRecordZoneSubscription`, `CKQuerySubscription`,
  `CKNotification(fromRemoteNotificationDictionary:)` et `CKError(code, userInfo:)`, jamais `CKContainer`. L'app iOS ne
  crée un `CKContainer` qu'en marche normale, et le mode `-fixture` jamais. Les deux extensions n'en créent un que
  dans leur vraie exécution, signée. *(complétée)*
- L'instantané ne porte que des chemins relatifs au dossier personnel. L'app iOS n'affiche jamais une clé de feuille.
  Ses trois journaux ne portent ni titre, ni question, ni chemin, ni nom de session, ni texte de notification : des
  comptes, des durées, des noms d'enregistrements et des codes d'erreur. *(complétée)*
- Dates de l'instantané en ISO 8601, arrondies à la seconde ; clés JSON triées (le décodage les suppose). Heures
  affichées en fr_FR : `.dateTime.hour().minute()` donne « 16:05 », et un autre jour
  `.dateTime.day().month(.abbreviated).hour().minute()` donne « 4 déc. à 16:05 » (vérifié le 06/12, sur le fuseau de
  la machine). Les fonctions qui écrivent une heure fixent la locale `fr_FR`, comme `Wording.updated`
  (`Wording.swift:77`), et reçoivent le fuseau en paramètre (défaut `.current`). Les tests fixent la date et le fuseau
  `Asia/Tokyo`, sans heure d'été et distinct de celui de la machine : une fonction qui ignorerait le fuseau échoue
  (tests-djoko, règle 17). *(inchangée)*
- Aucun verrou de fichier (`flock`, `lockf`, `NSLock` sur fichier, base SQLite) dans le conteneur du groupe d'apps :
  iOS termine une app suspendue qui en garde un (`0xdead10cc`). Les écritures partagées sont atomiques (fichier
  provisoire puis renommage). *(nouvelle)*
- L'extension de notification rend toujours un contenu, une seule fois : par `didReceive` dans les 15 s de sa lecture,
  ou par `serviceExtensionTimeWillExpire()`. Le fournisseur de widgets rend toujours une frise, cache compris si la
  lecture échoue ou dépasse 10 s. *(nouvelle)*
- Vérification de chaque tâche, toutes vertes à la fin de la tâche *(changée)* :
  - `swift test` : au départ 433 tests en six bilans (10, 7, 14, 78, 223 et 101 : PlanParsing, JalonsSnapshot,
    JalonsSignes, JalonsLecture, JalonsCore, JalonsApp), vérifié le 07/12 sur `main` à `c9c53bc`, en 16 s une fois
    compilé ; toujours six bilans dans cette phase ;
  - `env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_*.py'` : 102 tests,
    vérifié le 07/12 ;
  - `iPhone/verifier.sh` : projet généré et compilé pour le simulateur, sans signature ; attendu `** BUILD SUCCEEDED **`
    et code 0 (vérifié le 07/12 sur `main`) ; trois cibles à partir de la Tâche 1.
- La première compilation d'une copie neuve dure plus longtemps. Chez un agent, une commande qui peut dépasser 180 s se
  lance détachée, avec son code de fin dans un journal (plans-djoko, règle 11). Le motif guetté de la ligne de fin
  s'écrit sans crochet : `fin du travail, code 0` (`guetter.sh` et `suivi-lignes` lisent des expressions régulières ;
  observation 0348). *(complétée)*
- Un passage de `swift test` se juge sur ses bilans par cible : une ligne « Test run with N tests » par cible (six,
  vérifié le 07/12). Une cible absente du bilan est un plantage, pas un succès (observation 0166). *(changée)*
- Chaque commande Bash d'un agent porte une `description` courte en français. *(inchangée)*
- Dans chaque tâche, les tests se commitent d'abord, avec les signatures vides qui les font compiler : à ce commit, la
  suite compile et les tests neufs sont rouges (plans-djoko, règle 4). Ces tests n'accèdent à aucun élément sans garde
  (`try #require(liste.first)`) : un rouge échoue, il ne plante pas. Le commit rouge se juge sur son bilan, chaque cible
  présente (observation 0330). *(inchangée)*
- Une mutation se pose sur un fichier commité (`git diff --stat` vide avant) et se prouve posée (`git diff` non vide).
  Elle se défait par `git checkout -- <fichier>`, avec `git diff --stat` vide après (tests-djoko, règle 3). La table
  d'une tâche a une ligne par exigence écrite ; un mutant ne compte pour une exigence que s'il est tué par l'assertion
  de cette exigence, citée dans son journal. Chaque ligne de la table cite le remplacement posé, lu dans le script ou le
  journal du mutant (observation 0333). *(complétée)*
- Le simulateur est une ressource partagée : `captures.sh` refuse de partir si un simulateur est déjà démarré
  (`xcrun simctl list devices booted -j` : 0 au départ, vérifié le 07/12). Une relecture qui tourne en même temps qu'un
  implémenteur ne lance pas de captures (observation 0289). *(inchangée)*
- L'équipe de développement vit dans `iPhone/Config/Local.xcconfig`, ignoré par git, jamais lu ni affiché par une
  session. Il se copie de la copie principale vers la copie de travail par `cp -n`, sans afficher son contenu.
  *(changée : la source est la copie principale)*
- Les commits de la branche `notifications-widgets` restent locaux jusqu'au report sur `main` : ce sont les points
  d'étape d'un travail inachevé. `main` se pousse après le report (Tâche 9). *(changée : nom de la branche)*
- *Retirées :* aucune.

## Points de relecture

Les cinq conditions que les tests d'une tâche isolée verraient le moins, chacune avec le test qui la tient :

1. **Une lecture en échec, partout.** Elle ne retire aucune notification ; le widget garde le dernier état et son heure ;
   « Rien ne t'attend » n'apparaît jamais à sa place. Tests : `aFailedReadRemovesNoNotification` (Tâche 4),
   `aSharedRefreshThatFailsKeepsTheCachedState` (Tâche 3), `nothingWaitsOnlyWhenEverySessionIsRead` (Tâche 2).
2. **Une notification toute neuve dont l'attente n'est pas encore lue.** Elle reste, même si la lecture qui suit ne
   porte pas encore l'attente : seule une notification de plus de 60 s se retire. Test :
   `aFreshNotificationIsKeptEvenIfItsWaitIsUnread` (Tâche 4).
3. **Deux processus qui écrivent le cache.** Un état plus ancien écrit après un plus récent se rattrape à la lecture
   suivante, qui repart de son jeton : aucun changement perdu. Test : `anOlderPairWrittenLastIsCaughtUpWithoutLoss`
   (Tâche 3).
4. **Un abonnement qui échoue, puis un réglage qui change.** L'échec se rattrape après la première lecture réussie, et
   couper le réglage avant le rattrapage le remplace par un retrait. Tests :
   `aWaitSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone` et `turningOffBeforeTheRetryUnsubscribesInstead`
   (Tâche 4).
5. **Le temps qui passe sur un widget sans rechargement.** L'heure passe à l'orange une heure après la publication, et
   change de forme à minuit, par des entrées de la frise du widget. Test : `theTurningPointsAreTheOldHourAndMidnight`
   (Tâche 2).

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** L'app du banc est la vraie, au même identifiant. Les deux extensions naissent à la Tâche 1 sous leurs
  identifiants définitifs (`io.github.djoko-cli.jalons.iphone.widgets` et `….notifications`) : leurs profils, créés par
  la signature automatique, servent jusqu'au bout.
- **Ce qui ne se provoque pas sur le vrai système** : deux Mac, format plus récent, instantané illisible, compte absent,
  zone effacée, notification de plus de 60 s dont l'attente est encore là. Les tests des Tâches 2 à 4 et la galerie des
  widgets (Tâche 6) les couvrent.
- **Temps.** Les délais valent pour cet iPhone, ce Mac et ce réseau. La cadence des widgets se mesure sur 24 h ; iOS en
  accorde davantage pendant ses premiers jours d'apprentissage, donc la mesure est optimiste et se dit telle.
- **Producteur de l'événement (observation 0328).** Une attente naît d'une vraie session de l'app Claude dans
  `~/Dev/jalons`, une « session témoin » que Djoko ouvre et à laquelle il demande de lui poser une question. Avant
  chaque geste, trois relevés prouvent que la source peut émettre :
  - la Jalons du Mac tourne et publie (dernière ligne `publication` de `~/Library/Logs/Jalons/publication.log`) ;
  - l'autorisation des notifications est accordée (journal de l'app, ligne `notifications`) ;
  - l'abonnement `jalons-attentes` est enregistré dans l'environnement visé (journal de l'app).
- **Témoin de la mesure.** Les heures se lisent :
  - pour l'attente publiée, dans la ligne `publication` du Mac ;
  - pour l'extension, dans `jalons-notification.log` ;
  - pour le widget, dans `jalons-widgets.log` ;
  - pour l'app, dans `jalons.log`.

  Djoko dit ce qu'il voit, par des questions à alternatives. Les horloges sont réglées par le réseau. Chaque instrument
  s'essaie sur une ligne connue avant le premier geste de Djoko (observation 0323).

---

### Tâche 1 : copie de travail, cibles d'extension et essai témoin sur l'iPhone (contrôleur et Djoko)

Elle prouve sur le vrai iPhone, avant toute construction, les cinq prémisses dont la phase dépend : la signature des
deux extensions, l'abonnement aux attentes en Production, la lecture de la zone par l'extension de notification, la
lecture par le widget, et la forme réelle d'une charge de notification. Le code des extensions y est un squelette
instrumenté, remplacé aux Tâches 5 et 6.

**Fichiers :**
- Modifier : `iPhone/project.yml` (cibles `JalonsWidgets` et `JalonsNotifications`, droits, schéma d'URL `jalons`,
  ressource `fr.lproj/Localizable.strings`), `iPhone/construire.sh` et `iPhone/verifier.sh` (droits des trois cibles
  relus).
- Créer : `iPhone/Jalons/fr.lproj/Localizable.strings`, `iPhone/Notifications/ServiceNotification.swift`,
  `iPhone/Widgets/WidgetsJalons.swift`, `iPhone/Jalons/Temoin.swift` (squelettes, chacun marqué « témoin de la Tâche 1,
  remplacé à la Tâche 5 ou 6 » en tête).
- Modèle : `verifications/temoin-extensions/project.yml` de l'espace du plan.

- [x] **Étape 1 : copie de travail.** `git -C ~/Dev/jalons worktree add .superpowers/wt-notifications-widgets -b
  notifications-widgets main`, `main` à `c9c53bc` ou après (le camembert y est déjà). Copier
  `iPhone/Config/Local.xcconfig` de la copie principale par `cp -n`, sans afficher son contenu ; `git check-ignore`
  le confirme. Suite de départ dans la copie : six bilans (433 tests), 102 tests Python, `verifier.sh` au code 0.
- [x] **Étape 2 : le projet à trois cibles.**
  - `JalonsWidgets` : `type: app-extension`, sources `Widgets`, produits `JalonsLecture` et `JalonsSignes`, cadres
    `WidgetKit` et `SwiftUI`, `NSExtensionPointIdentifier` `com.apple.widgetkit-extension`, identifiant
    `io.github.djoko-cli.jalons.iphone.widgets`.
  - `JalonsNotifications` : `type: app-extension`, sources `Notifications`, produit `JalonsLecture`, cadre `WidgetKit`,
    `NSExtensionPointIdentifier` `com.apple.usernotifications.service`, `NSExtensionPrincipalClass`
    `$(PRODUCT_MODULE_NAME).ServiceNotification`, identifiant `io.github.djoko-cli.jalons.iphone.notifications`.
  - Les droits de chaque extension sont ceux de l'app sans `aps-environment` : conteneur iCloud, CloudKit,
    `com.apple.developer.icloud-container-environment` à `${JALONS_ENVIRONNEMENT_CLOUDKIT}`, groupe d'apps.
  - L'app dépend des deux cibles (intégrées par XcodeGen dans `PlugIns`, constaté sur le témoin) et déclare
    `CFBundleURLTypes` avec le schéma `jalons`.
  - `Localizable.strings` (fr) : `"ATTENTE_ALERTE" = "Un plan t'attend — %1$@ : %2$@";`, la ligne de l'essai de la
    phase 1.
  - `construire.sh` et `verifier.sh` relisent l'environnement iCloud des trois fichiers de droits générés et refusent
    au moindre écart.
- [x] **Étape 3 : les squelettes.**
  - `Temoin.swift` (app) : après `demarrer()`, demande l'autorisation des notifications et pose un délégué qui montre
    les notifications au premier plan (`[.banner, .list, .sound]`). Il enregistre l'abonnement de I1 par
    `modifySubscriptions`, puis écrit au journal :
    - `notifications autorisation=<état>` ;
    - `abonnement-attentes etat=enregistre` ou `echec erreur=<code>`, avec `refus=production` quand il y a lieu ;
    - la liste des abonnements (identifiants et genres).
  - `ServiceNotification.swift` : écrit dans `jalons-notification.log` la structure de la charge (chemins de clés jusqu'à
    trois niveaux, types des valeurs, aucune valeur) et le nom de l'attente lu par
    `CKNotification(fromRemoteNotificationDictionary:)`. Il relit ensuite la zone depuis le jeton du cache, par
    `CloudKitSourceZone().changements(depuis:)` jusqu'à `encore` faux, en 15 s au plus, et écrit `lecture ms=… pages=…
    modifies=… supprimes=…` ou `echec erreur=…`. Enfin il appelle `WidgetCenter.shared.reloadAllTimelines()`, écrit
    `widgets=recharges` et livre le contenu d'origine.
  - `WidgetsJalons.swift` : un `Widget` (jamais une configuration dans le `WidgetBundle`), genre
    `io.github.djoko-cli.jalons.etat`, quatre familles. Son fournisseur écrit `timeline famille=…` à chaque appel dans
    `jalons-widgets.log`, relit la zone comme l'extension (10 s au plus) et écrit son résultat. L'entrée affiche le
    nombre d'attentes et l'heure de lecture ; la politique est `.after(maintenant + 15 min)`.
  - Les deux journaux d'extension emploient une copie temporaire de `Journal` (nom de fichier en paramètre), remplacée
    par `JournalFichier` à la Tâche 3.
- [x] **Étape 4 : compilation.** `verifier.sh` : `** BUILD SUCCEEDED **`, code 0, trois cibles. Commit des squelettes
  sur `notifications-widgets`.
- [x] **Étape 5 : instruments essayés à blanc (observation 0323).**
  - Copie des trois journaux de l'iPhone par `devicectl device copy from --domain-type appGroupDataContainer
    --domain-identifier group.io.github.djoko-cli.jalons --source Library/<journal>` : celui de l'app rend ses dernières
    lignes de la phase 4.
  - Le lecteur de `publication.log` rend la dernière ligne `publication` du Mac.
  - `-releveICloud <dossier neuf>` rend les comptes de la zone.
- [x] **Étape 6 (Djoko) : E1, signature, et E2, abonnement.**
  - E1 : `construire.sh --development`. La signature automatique crée les profils des deux extensions. Lecture du
    journal de compilation par `masquer`, puis `codesign -d --entitlements :-` de chaque `.appex` du produit, passé par
    `masquer` : conteneur, environnement et groupe présents. Trois issues :
    - tenu ;
    - refus de profil ou de capacité : Djoko ajoute les deux identifiants dans le portail (iCloud avec le conteneur,
      groupe d'apps), pas à pas, puis on relance ;
    - autre erreur : arrêt, retour à Djoko avec le journal masqué.
  - E2 : lancement par `devicectl device process launch --terminate-existing`. Djoko accepte l'autorisation des
    notifications. Le journal porte `abonnement-attentes etat=enregistre` en Development. Puis `construire.sh`
    (Production) et un nouveau lancement : `etat=enregistre` en Production. Un refus en Production après la création en
    Development revient à Djoko avec le code ; la console CloudKit se regarde avec lui.
  - *Constaté le 07/12/2026* : refus en Production, `definitive(ck=12)`, message du serveur « Syntax error in request »
    (journal système de l'iPhone), jusqu'à un déploiement du schéma par Djoko, alors que la console ne listait aucun
    changement ; le délai seul (20 min 31 s) ne suffisait pas. Abonnement accepté une minute après le déploiement.
- [x] **Étape 7 (Djoko) : E3, l'extension de notification.** Djoko ouvre une session témoin dans `~/Dev/jalons` et lui
  demande de lui poser une question. Les trois relevés du producteur passent d'abord (« Écarts du banc »). Question à
  Djoko : « La notification est-elle arrivée sur l'iPhone ? a) oui, avec le texte attendu ; b) oui, avec un autre texte
  (lequel) ; c) non, après une minute. » Le journal de l'extension porte `lecture` ou `echec`, puis `widgets=recharges`.
  La structure de la charge va dans `verifications/charge-notification.txt` (clés seulement) : elle fixe le témoin du
  test d'adaptateur de la Tâche 4. Trois issues :
  - lecture tenue ;
  - lecture en échec ou au-delà de 15 s : l'extension ne fera que retirer et recharger depuis le cache, sans lire.
    C'est un arbitrage du registre, dit à Djoko, et la Tâche 5 change en conséquence ;
  - aucune trace de l'extension alors que la notification est arrivée : `mutable-content` absent de la charge, ou
    extension refusée par iOS. Diagnostic (debogage-djoko) avant toute suite.
  - *Tenu le 07/12/2026* : notification au texte attendu environ 0,1 s après la publication, lecture partagée en 585 ms.
    *Écart* : la structure de la charge n'est plus journalisée (le squelette est remplacé depuis la Tâche 5) ; la fixture
    est confrontée par le comportement (`attente=… champs=oui`), voir le registre.
- [x] **Étape 8 (Djoko) : E4, le widget.** Djoko pose le widget rectangulaire sur l'écran verrouillé et le petit sur
  l'écran d'accueil. Le journal des widgets porte `timeline` et `lecture`, ou `echec`. Trois issues :
  - lecture tenue ;
  - lecture en échec ou au-delà de 10 s : le widget ne lira que le cache, et sa fraîcheur dépendra de l'app et de
    l'extension. N1 change, et la question revient à Djoko avant la Tâche 6 ;
  - aucune ligne `timeline` : le widget ne se charge pas ; diagnostic.
  - *Tenu le 07/12/2026, issue non prévue* : les quatre familles sont demandées par iOS et servies depuis le cache frais
    (`lien=lu`), que les réveils de l'app en arrière-plan tiennent à jour ; la lecture d'iCloud par le widget lui-même se
    constate dans le journal de 24 h, aux heures sans publication.
- [x] **Étape 9 : E5, les mesures de 24 h.** Heure de départ notée au registre. Au banc (Tâche 8), compter les lignes
  `timeline` (cadence des widgets) et `reveil` (réveils de l'app en arrière-plan) depuis ce départ. Djoko répond ensuite
  à la session témoin : noter si quelque chose se réveille (attendu : rien, N1).
- [x] **Étape 10 : registre et cases.** Chaque E avec sa mesure et sa source, les arbitrages pris, cases cochées, commit.

### Tâche 2 : le résumé des widgets (`JalonsLecture`)

**Fichiers :**
- Créer : `Sources/JalonsLecture/ResumeWidget.swift`, `Tests/JalonsLectureTests/ResumeWidgetTests.swift`.
- Modifier : `Sources/JalonsLecture/Pied.swift` (`heure(_:maintenant:fuseau:)` passe de privée à interne, pour le
  résumé).
- Lecteurs : `Lecture.liste` (`Liste.swift`) est lu, pas changé ; `Temoins.swift` des tests fournit les feuilles
  inventées.

**Interfaces :**
- Consomme : `EtatZone`, `FeuilleLue`, `AttenteLue` (`EtatZone.swift`) ; `Lien`, `RaisonVide`, `Liste`,
  `Lecture.liste`, `Lecture.seuilAncienne` (`Liste.swift`) ; `RoadmapSnapshot.decode(_:recordFormat:)` ;
  `Wording.waitAge(since:now:)`.
- Produit :

```swift
public enum CentreAnneau: Sendable, Equatable { case attentes(Int), avertissement, finie, phase(Int), aucun }
public enum LigneAttentes: Sendable, Equatable { case nombre(Int), rien, sessionsInconnues }
public enum EtatPrincipale: Sendable, Equatable {
    case lisible(resume: String, avancement: Double, finie: Bool), echec(String), formatPlusRecent, illisible
}
public struct PrincipaleWidget: Sendable, Equatable { public var nom: String; public var titre: String; public var etat: EtatPrincipale }
public struct AttenteWidget: Sendable, Equatable, Identifiable {
    public var id: String; public var feuille: String; public var titreFeuille: String
    public var age: String; public var question: String; public var relecture: Bool
}
public struct AutreFeuilleWidget: Sendable, Equatable, Identifiable {
    public var id: String; public var titre: String; public var resume: String; public var avancement: Double; public var finie: Bool
}
public struct HeureWidget: Sendable, Equatable { public var texte: String; public var avertit: Bool }
public struct ResumeWidget: Sendable, Equatable {
    public var vide: RaisonVide?
    public var principale: PrincipaleWidget?
    public var centre: CentreAnneau
    public var ligneAttentes: LigneAttentes
    public var attentes: [AttenteWidget]        // deux au plus, la plus récente d'abord
    public var autres: [AutreFeuilleWidget]     // trois au plus, hors principale, dans l'ordre de la liste
    public var heure: HeureWidget?              // nil sans publication
    public var avertit: Bool
    public var changements: [Date]              // instants où le résumé change sans lecture, croissants
}
extension Lecture {
    public static func resumeWidget(_ etat: EtatZone, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> ResumeWidget
}
public enum TexteWidget {
    public static func attentes(_ ligne: LigneAttentes) -> String
    public static func principale(_ principale: PrincipaleWidget) -> String
    public static func vide(_ raison: RaisonVide) -> String
}
```

Règles :
- La principale est la première ligne du premier groupe de `Lecture.liste` (le Mac qui a publié le plus récemment, puis
  le rang). `EtatPrincipale` reprend son `ContenuLigne` ; `nom` est le nom d'enregistrement de la feuille, pour le lien.
- `centre`, dans cet ordre : `.attentes(n)` si l'état porte n > 0 attentes ; `.avertissement` si `avertit` ; `.finie`
  si la principale est finie ; `.phase(n)`, numéro de la phase `current` de son instantané ; `.aucun` sinon.
- `ligneAttentes` : `.nombre(n)` si n > 0 ; `.sessionsInconnues` si une feuille publiée dit `sessions` = `incomplete` ;
  `.rien` sinon.
- `attentes` : les attentes de l'état, `depuis` décroissant, puis nom croissant, deux au plus. `age` vient de
  `Wording.waitAge`. `relecture` est vrai si l'instantané de sa feuille porte une attente de même identifiant de genre
  `.review` (attentes de la feuille et de ses plans) ; sinon c'est une question.
- `autres` : les lignes lisibles de la liste hors principale, trois au plus, dans l'ordre de la liste.
- `heure` : la publication la plus récente des feuilles. Le jour même, « à 16:05 », sinon « le 4 déc. à 16:05 » (forme de
  `heure(_:maintenant:fuseau:)`). Au-delà de `Lecture.seuilAncienne` (strictement), le texte devient « publié à 14:05 »
  (ou « publié le 4 déc. à 14:05 ») et `avertit` vaut vrai. Une publication dans le futur n'est jamais ancienne.
- `avertit` : sessions illisibles, deux Mac, publication ancienne, principale en échec, illisible ou au format plus
  récent, ou lien `.injoignable` ou `.compteAbsent` (comme `Lecture.suffixe`).
- `changements` : `publication + 3 601 s`, première seconde où le seuil strict est franchi, s'il est dans le futur, et
  le minuit suivant dans `fuseau` si l'heure est affichée sous la forme du jour même.

- *Écarts constatés à l'exécution (07/12)* : la relecture a montré que `publication + 3 600 s` tombait sur le seuil
  strict, ce qui aurait fait manquer la bascule jusqu'à minuit (point de relecture 5) ; et que le lien n'entrait pas
  dans `avertit`, contre la contrainte globale. Correction 1 : bascule à `+ 3 601 s`, liée à son effet par un test, et
  `avertit` pour `.injoignable` et `.compteAbsent` (`anUnreachableICloudWarns`).
- `vide` reprend `Liste.vide`. `TexteWidget.vide` : `.premiereLecture` « Ouvre Jalons », `.compteAbsent` « Compte
  iCloud absent », `.injoignable` « iCloud injoignable », `.rienPublie` « Rien de publié par le Mac ».
- `TexteWidget.attentes` : « 1 plan t'attend », « 2 plans t'attendent », « Rien ne t'attend », « Sessions : état
  inconnu ». `TexteWidget.principale` : « Atelier · Phase 3 · 42 % » (titre, point médian, résumé du Mac), puis
  « Atelier · en échec », « Atelier · format plus récent », « Atelier · illisible ».

- [x] **Étape 1 : écrire les tests, en rouge.** Feuilles et attentes inventées (`Temoins.swift`), date fixe, fuseau
  `Asia/Tokyo` :
  - `theMainRoadmapIsTheFirstLineOfTheList` : deux feuilles de rangs 0 et 1, la principale est celle de rang 0, avec
    titre, nom et résumé ;
  - `theRingCenterFollowsItsOrder` : un tableau de cas, attentes > avertissement > finie > phase > aucun ;
  - `waitsAreCountedAndTheTwoMostRecentListed` : trois attentes, `ligneAttentes == .nombre(3)` ;
    `attentes.map(\.id)` égale les deux plus récentes, dans l'ordre ;
  - `aReviewWaitShowsTheGlasses` : l'attente dont l'instantané de la feuille porte le genre `.review` a
    `relecture == true` ; une attente inconnue de l'instantané, `false` ;
  - `nothingWaitsOnlyWhenEverySessionIsRead` : sans attente, toutes sessions lues → `.rien` ; une feuille `incomplete`
    → `.sessionsInconnues` ;
  - `aPublicationOlderThanAnHourWarns` : publiée il y a 3 601 s → texte « publié à … » et `avertit` ; il y a 3 600 s →
    « à … », sans avertissement ;
  - `aPublicationInTheFutureIsFresh` ;
  - `anotherDayShowsTheDate` : « le 4 déc. à 16:05 », fuseau `Asia/Tokyo` ;
  - `aFailedMainRoadmapIsSaidNotZero` : `.echec(texte)`, `avertit`, et `TexteWidget.principale` dit « en échec » ;
  - `theTurningPointsAreTheOldHourAndMidnight` : `changements` égale `[publication + 3 601, minuit suivant]` dans le
    fuseau reçu, sans le premier une fois passé ; le résumé évalué à la bascule est orange, une seconde avant il ne l'est
    pas ;
  - `withoutWaitsTheOtherRoadmapsAreListed` : trois autres au plus, hors principale ;
  - `theEmptyStatesHaveTheirOwnTexts` : les quatre `RaisonVide`, quatre textes distincts ;
  - `theWaitLineTexts` : 1, 2, rien, sessions inconnues.
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `ResumeWidget.swift`.**
- [x] **Étape 4 : lancer et voir vert** : six bilans, et les tests Python.
- [x] **Étape 5 : mutations** :
  - M1, une attente sans feuille lisible non comptée → `waitsAreCounted…` ;
  - M2, `.rien` sans regarder les sessions → `nothingWaitsOnly…` ;
  - M3, `>=` au lieu de `>` sur `seuilAncienne` → `aPublicationOlderThanAnHour…` ;
  - M4, l'écart pris en valeur absolue (futur ancien) → `aPublicationInTheFuture…` ;
  - M5, le fuseau ignoré (`.current`) → `anotherDayShowsTheDate` ;
  - M6, minuit absent de `changements` → `theTurningPoints…` ;
  - M7, `relecture` toujours faux → `aReviewWaitShowsTheGlasses` ;
  - M8, la phase avant la main au centre → `theRingCenterFollowsItsOrder` ;
  - M9, la principale prise en dernière ligne du groupe → `theMainRoadmapIsTheFirstLineOfTheList` ;
  - M10, une principale en échec rendue lisible à 0 % → `aFailedMainRoadmapIsSaidNotZero` ;
  - M11, la principale gardée dans `autres` → `withoutWaitsTheOtherRoadmapsAreListed`.

  Les textes de `TexteWidget` sont tenus par leurs tests d'égalité de chaîne (`theEmptyStatesHaveTheirOwnTexts`,
  `theWaitLineTexts`), sans mutant de plus.
- [x] **Étape 6 : commit** sur `notifications-widgets`, cases cochées.

Contrôle du relecteur : les textes de `TexteWidget` contre V4 et N3, et l'ordre du centre contre N2 et V4.

### Tâche 3 : la lecture commune, le cache partagé et le journal d'un processus (`JalonsLecture`)

**Fichiers :**
- Créer : `Sources/JalonsLecture/LectureZone.swift`, `Sources/JalonsLecture/RafraichisseurPartage.swift`,
  `Sources/JalonsLecture/DisqueCache.swift`, `Sources/JalonsLecture/JournalFichier.swift`, et leurs tests
  `Tests/JalonsLectureTests/RafraichisseurPartageTests.swift`, `Tests/JalonsLectureTests/JournalFichierTests.swift`.
- Modifier : `Sources/JalonsLecture/ModeleZone.swift` (lecture par `LectureZone`, fichier par `DisqueCache`),
  `iPhone/Jalons/Journal.swift` (enveloppe de `JournalFichier`, ou retiré au profit de celui-ci),
  `iPhone/Jalons/Composition.swift`, `iPhone/Jalons/JalonsiPhoneApp.swift`, et les deux squelettes d'extension
  (journal temporaire remplacé).
- Lecteurs, trouvés par `git grep -n "Journal.partage\|Journal.groupe\|SourceZone"` le 07/12 :
  `iPhone/Jalons/Composition.swift`, `iPhone/Jalons/JalonsiPhoneApp.swift`, `iPhone/Jalons/Journal.swift`,
  `Tests/JalonsLectureTests/SourceFactice.swift`, `iPhone/Jalons/SourceFixture.swift`.

**Interfaces :**
- Consomme : `SourceZone`, `PageZone`, `ErreurLecture`, `CacheZone`, `FichierCache`, `EtatZone`, `Lien`.
- Produit :

```swift
public enum LectureZone {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var jeton: Data?
        public var pages: Int; public var modifies: Int; public var supprimes: Int; public var ignores: Int
        public var reprise: Bool    // jeton périmé, relu depuis nil
    }
    /// Lit la zone depuis `jeton` jusqu'à `encore` faux, sur une copie de `etat` ; un jeton périmé relit tout depuis nil.
    public static func lire(source: any SourceZone, etat: EtatZone, jeton: Data?) async throws -> Resultat
}
public actor DisqueCache {
    public init()
    public func lire(_ url: URL) -> Result<CacheZone, ErreurCache>
    public func ecrire(_ cache: CacheZone, vers url: URL) throws
}
public enum RafraichisseurPartage {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var lien: Lien
        public var lu: Bool       // une lecture d'iCloud a été faite et réussie
        public var change: Bool   // l'état a changé
    }
    public static func rafraichir(source: any SourceZone, fichier: URL, ageMinimal: TimeInterval, delai: Double,
                                  horloge: @escaping @Sendable () -> Date,
                                  journal: @escaping @Sendable (String, String) -> Void) async -> Resultat
}
public final class JournalFichier: @unchecked Sendable {
    public static let tailleMax = 1_000_000
    public init(dossier: URL?, nom: String, horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current)
    public func ecrire(_ evenement: String, _ details: String)
    /// `Library/` du conteneur du groupe, ou celui de l'app sans groupe.
    public static func dossierDuGroupe(_ groupe: String) -> URL?
}
```

Règles :
- `LectureZone.lire` reprend `parcourir` et la reprise sur `jetonPerime` de `ModeleZone.lireUneFois`, à l'identique :
  partie de nil, une lecture ne garde rien de l'état reçu. `ModeleZone` s'en sert ; ses tests existants restent verts
  sans changement de leurs assertions (régression).
- `ModeleZone` lit et écrit le fichier par `DisqueCache` (acteur, hors de l'acteur principal). Les écritures gardent
  leur ordre, par l'acteur. L'état, le jeton et la publication de la liste restent sur l'acteur principal.
- `RafraichisseurPartage.rafraichir` :
  1. lit le cache ;
  2. si le fichier a moins de `ageMinimal` secondes (date de modification), rend son état sans lire iCloud, avec le
     lien `.lu(luLe)` ou `.jamaisLu` ;
  3. sinon lit par `LectureZone.lire` depuis le jeton du cache, la première de deux réponses l'emportant : la lecture,
     ou la fin de `delai` ;
  4. réussite : écrit le cache (atomique, `FichierCache.ecrire`) si l'état ou le jeton ont changé, et rend `.lu(maintenant)` ;
  5. échec : comme `ModeleZone.conclureEchec`. `.zoneAbsente` vide l'état et écrit ; `.compteAbsent` garde l'état ;
     les autres erreurs et la fin du délai gardent l'état avec `.injoignable(depuis: maintenant)` et n'écrivent rien.
  Il écrit au journal `lecture raison=partage …` ou `echec raison=partage erreur=…`, mêmes comptes que le modèle.
- Aucun verrou (contrainte globale) : deux écrivains écrivent chacun un couple cohérent.
- `JournalFichier` reprend `Journal` tel quel (forme de ligne, rotation au-delà de `tailleMax` vers `<nom>.1`, verrou
  du processus), avec le nom de fichier en paramètre. L'app garde `jalons.log` ; `-fixture` écrit toujours dans
  `Library/` de l'app.

- [x] **Étape 1 : écrire les tests, en rouge.** Source factice (`SourceFactice`), fichiers dans un dossier temporaire
  neuf par test :
  - `aSharedRefreshReadsFromTheCachedToken` : la source reçoit le jeton du fichier ;
  - `aFreshCacheIsNotReadAgain` : fichier modifié il y a 30 s, `ageMinimal` 120 → aucun appel à la source ;
  - `aSharedRefreshWritesTheStateAndItsTokenTogether` : après lecture, le fichier se décode en l'état et le jeton
    neufs ;
  - `aSharedRefreshThatTimesOutKeepsTheCachedState` : source qui ne répond pas, `delai` 0,2 → rendu en moins de 1 s,
    état du cache, `.injoignable`, fichier inchangé (même date de modification) ;
  - `aSharedRefreshThatFailsKeepsTheCachedState` : `.passagere` → état gardé, rien d'écrit ;
  - `aMissingZoneEmptiesTheSharedCache` ;
  - `anExpiredTokenRereadsFromNothingInTheSharedRefresh` ;
  - `anOlderPairWrittenLastIsCaughtUpWithoutLoss` : écrire (S2, J2), puis (S1, J1) plus ancien. La source factice
    rejoue de J1 les changements jusqu'à S2 ; le rafraîchissement suivant rend S2 ;
  - `theModelStillReadsThroughTheCommonReader` : un test existant du modèle relancé, inchangé (aucune nouvelle
    assertion : régression) ;
  - `eachProcessWritesItsOwnJournal` et `aJournalPastItsSizeTurnsOver` (`JournalFichierTests`).
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `LectureZone`, `DisqueCache`, `RafraichisseurPartage` et `JournalFichier`** ; brancher
  `ModeleZone`, l'app et les deux squelettes.
- [x] **Étape 4 : lancer et voir vert** : six bilans (tous les tests du modèle inchangés), Python, `verifier.sh`.
- [x] **Étape 5 : mutations** :
  - M1, le rafraîchissement lit depuis nil → `aSharedRefreshReadsFromTheCachedToken` ;
  - M2, le test de fraîcheur inversé → `aFreshCacheIsNotReadAgain` ;
  - M3, le jeton écrit à nil → `…WritesTheStateAndItsTokenTogether` ;
  - M4, le délai ignoré (la lecture attendue sans borne) → `…TimesOutKeepsTheCachedState` ;
  - M5, `.zoneAbsente` qui garde l'état → `aMissingZone…` ;
  - M6, l'état d'un échec passager vidé → `aSharedRefreshThatFailsKeepsTheCachedState` ;
  - M7, `jetonPerime` relancé au lieu d'une relecture depuis nil → `anExpiredTokenRereads…` ;
  - M8, l'état rebâti de la seule page lue, sans celui du cache → `anOlderPairWrittenLastIsCaughtUpWithoutLoss` ;
  - M9, la rotation du journal jamais déclenchée (`>` changé en `<`) → `aJournalPastItsSizeTurnsOver`.
- [x] **Étape 6 : commit**, cases cochées.

Contrôle du relecteur : toutes les sorties de `RafraichisseurPartage.rafraichir` (verification-djoko, règle 3), et la
comparaison ligne à ligne de `LectureZone.lire` avec l'ancien `parcourir` (`git show c9c53bc:Sources/JalonsLecture/ModeleZone.swift`).

### Tâche 4 : les notifications d'attente (`JalonsLecture`)

**Fichiers :**
- Créer : `Sources/JalonsLecture/NotificationsAttente.swift`, `Tests/JalonsLectureTests/NotificationsAttenteTests.swift`,
  `Tests/JalonsLectureTests/Fixtures/charge-attente.json` (charge d'une notification d'attente, clés relevées à la
  Tâche 1, valeurs inventées).
- Modifier : `Sources/JalonsLecture/SourceZone.swift` (deux méthodes), `Sources/JalonsLecture/CloudKitSourceZone.swift`
  (abonnement aux attentes), `Sources/JalonsLecture/ModeleZone.swift` (réglage, rattrapage, crochet d'après lecture),
  `Tests/JalonsLectureTests/SourceFactice.swift`, `iPhone/Jalons/SourceFixture.swift` (les deux méthodes),
  `Tests/JalonsLectureTests/ModeleZoneTests.swift` (cinq appels `demarrer()` relevés le 07/12, lignes 338, 455, 470, 483
  et 493, qui passent à `demarrer(notifications: false)`), `iPhone/Jalons/JalonsiPhoneApp.swift` (même appel).

**Interfaces :**
- Consomme : `EtatZone`, `Lien`, `ResultatLecture`, `RafraichisseurPartage.Resultat` (Tâche 3), `CloudSchema`.
- Produit :

```swift
// SourceZone
func abonnerAttentes() async throws -> String
func desabonnerAttentes() async throws -> String

// CloudKitSourceZone
public static let abonnementAttentesID = "jalons-attentes"
public static func abonnementAttentes() -> CKQuerySubscription
public static func compteRendu(pour id: CKSubscription.ID, saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                               abonnements: [CKSubscription]) throws -> String   // l'ancienne forme délègue avec abonnementID

public struct NotificationAttente: Sendable, Equatable {
    public var nomAttente: String; public var feuille: String?; public var titreFeuille: String?; public var question: String?
}
public struct NotificationLivree: Sendable, Equatable {
    public var identifiant: String; public var nomAttente: String?; public var date: Date
}
public enum NotificationsAttente {
    public static let ageMinimal: TimeInterval = 60
    public static func lire(_ userInfo: [AnyHashable: Any]) -> NotificationAttente?
    public static func aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String]
}
public enum TexteNotification {
    public static let cle = "ATTENTE_ALERTE"
    public static func attente(titreFeuille: String, question: String) -> String
}
public enum TraitementNotification {
    /// Le texte à montrer (nil : garder celui de CloudKit), après lecture, retrait et rechargement, dans cet ordre.
    public static func traiter(_ notification: NotificationAttente?,
                               rafraichir: @escaping @Sendable () async -> RafraichisseurPartage.Resultat,
                               livrees: @escaping @Sendable () async -> [NotificationLivree],
                               retirer: @escaping @Sendable ([String]) async -> Void,
                               rechargerWidgets: @escaping @Sendable () -> Void,
                               horloge: @escaping @Sendable () -> Date,
                               journal: @escaping @Sendable (String, String) -> Void) async -> String?
}

// ModeleZone
public func demarrer(notifications: Bool) async
public func reglerNotifications(_ actives: Bool) async
@ObservationIgnored public var apresLecture: (@MainActor (EtatZone, Lien, ResultatLecture) async -> Void)?
public private(set) var abonnementAttentesEnAttente: Bool   // pour la ligne d'état de V2
```

Règles :
- `abonnementAttentes()` : la forme exacte de I1 ; les noms de champs viennent de `CloudSchema.Attente`.
- `abonnerAttentes` enregistre par `modifySubscriptions(saving:deleting:)` puis lit `allSubscriptions()`, comme
  `abonner`, avec `compteRendu(pour: abonnementAttentesID, …)`. `desabonnerAttentes` retire par `deleting:` ; un
  abonnement déjà absent (`unknownItem`, code 11) est un retrait réussi. Toute erreur passe par `erreur`, donc
  `refus=production` se lit au journal.
- `NotificationsAttente.lire` : `CKNotification(fromRemoteNotificationDictionary:)` en `CKQueryNotification`, dont
  `subscriptionID` vaut `abonnementAttentesID` et qui porte un `recordID`. Les champs viennent de `recordFields`. Toute
  autre charge rend nil.
- `aRetirer` : seulement si `lien` est `.lu`. Une notification se retire si elle a un `nomAttente`, que l'état ne porte
  pas cette attente, et qu'elle a strictement plus de `ageMinimal` secondes. Toute autre notification reste.
- `TexteNotification.attente` rend « Un plan t'attend — \(titreFeuille) : \(question) », la forme de
  `Localizable.strings` de l'app.
- `TraitementNotification.traiter` :
  1. compose le texte si `titreFeuille` et `question` sont là (sinon nil) ;
  2. appelle `rafraichir`, puis `livrees`, puis `retirer(aRetirer(…))`, puis `rechargerWidgets`.
  Il écrit au journal `notification attente=<nom> champs=oui|non`, `retrait nombre=…` et `widgets=recharges`. Sans
  notification d'attente (nil), il ne fait que recharger les widgets.
- `ModeleZone` :
  - `demarrer(notifications:)` fait la lecture, puis l'abonnement de zone, puis l'abonnement aux attentes si
    `notifications`, sinon son retrait ;
  - `reglerNotifications` enregistre ou retire tout de suite et retient le voulu ;
  - un échec pose le drapeau « à refaire » de l'abonnement concerné. Après chaque lecture réussie (`.lu`), le modèle
    refait l'abonnement de zone s'il porte le drapeau, et l'abonnement aux attentes selon le dernier voulu ;
  - `apresLecture` s'appelle après chaque lecture, réussie ou non, avec l'état, le lien et le résultat ;
  - `abonnementAttentesEnAttente` est vrai tant que le voulu « actif » n'est pas enregistré.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `theWaitSubscriptionFiresOnCreationOnly` : type `Attente`, identifiant, zone `Jalons`,
    `querySubscriptionOptions == [.firesOnRecordCreation]`, prédicat vrai.
  - `theWaitNotificationCarriesItsTextSoundAndFields` : clé, arguments, son, `desiredKeys` (trois, dans l'ordre de I1),
    `shouldSendMutableContent` et `shouldSendContentAvailable`.
  - `theNotificationTextIsTheOneOfTheStringsFile` : `TexteNotification.attente(titreFeuille: "Verger d'essai",
    question: "Choisir a ou b ?")` égale la valeur `ATTENTE_ALERTE` de `iPhone/Jalons/fr.lproj/Localizable.strings`,
    lue par chemin relatif à `#filePath` et formatée avec les mêmes arguments.
  - `theWaitIsReadFromACloudKitPayload` : `charge-attente.json` rend le nom et les trois champs.
    `aZonePayloadIsNotAWait` : la charge d'un abonnement de zone rend nil. `aForeignPayloadIsIgnored` : un dictionnaire
    sans `ck` rend nil.
  - `aResolvedNotificationIsRemoved` : 120 s, attente absente, `.lu` → retirée.
  - `aFreshNotificationIsKeptEvenIfItsWaitIsUnread` : 30 s, attente absente → gardée ; à 60 s exactement, gardée.
  - `aWaitStillThereKeepsItsNotification`.
  - `aFailedReadRemovesNoNotification` : `.injoignable`, `.compteAbsent`, `.jamaisLu` → rien.
  - `otherNotificationsAreLeftAlone` : `nomAttente` nil → gardée.
  - `theExtensionReadsThenRemovesThenReloads` : un enregistreur d'appels rend l'ordre rafraîchir, livrées, retirer,
    recharger.
  - `withoutFieldsTheCloudKitTextStays` : un champ manquant → nil.
  - Modèle, source factice :
    - `startingWithNotificationsSubscribesToWaits` et `startingWithoutNotificationsUnsubscribes` ;
    - `aZoneSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone` (L1) ;
    - `aWaitSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone` ;
    - `aRetryWaitsForASuccessfulRead` ;
    - `aSubscriptionThatSucceededIsNotRepeatedAtEachRead` ;
    - `turningOffBeforeTheRetryUnsubscribesInstead` ;
    - `theHookRunsAfterEachReadWithItsResult` ;
    - `thePendingFlagFollowsTheWaitSubscription`.
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `NotificationsAttente.swift`**, l'abonnement aux attentes et les changements du modèle.
- [x] **Étape 4 : lancer et voir vert** : six bilans, Python, `verifier.sh`.
- [x] **Étape 5 : mutations** :
  - M1, `firesOnRecordUpdate` ajouté → `theWaitSubscriptionFiresOnCreationOnly` ;
  - M2, `shouldSendMutableContent` faux → `…CarriesItsTextSoundAndFields` ;
  - M3, `feuille` retiré de `desiredKeys` → même test ;
  - M4, la garde d'âge retirée → `aFreshNotificationIsKept…` ;
  - M5, le retrait permis après une lecture en échec → `aFailedReadRemovesNoNotification` ;
  - M6, le drapeau jamais levé (abonnement refait à chaque lecture) → `…NotRepeatedAtEachRead` ;
  - M7, le rattrapage lancé après une lecture en échec → `aRetryWaitsForASuccessfulRead` ;
  - M8, le dernier voulu ignoré au rattrapage → `turningOffBeforeTheRetryUnsubscribesInstead` ;
  - M9, recharger avant de lire → `theExtensionReadsThenRemovesThenReloads` ;
  - M10, un texte au tiret court → `theNotificationTextIsTheOneOfTheStringsFile` ;
  - M11, l'identifiant d'abonnement non vérifié → `aZonePayloadIsNotAWait` ;
  - M12, la présence de l'attente non regardée → `aWaitStillThereKeepsItsNotification` ;
  - M13, une notification sans `nomAttente` retirée → `otherNotificationsAreLeftAlone` ;
  - M14, le drapeau d'attente jamais posé → `thePendingFlagFollowsTheWaitSubscription` ;
  - M15, `demarrer(notifications: false)` sans retrait → `startingWithoutNotificationsUnsubscribes` ;
  - M16, le texte composé avec un champ vide → `withoutFieldsTheCloudKitTextStays` ;
  - M17, le crochet appelé après une réussite seulement → `theHookRunsAfterEachReadWithItsResult` ;
  - M18, `demarrer(notifications: true)` sans abonnement aux attentes → `startingWithNotificationsSubscribesToWaits` ;
  - M19, le drapeau de l'abonnement de zone ignoré au rattrapage → `aZoneSubscriptionThatFailedIsRetried…` ;
  - M20, `soundName` retiré → `theWaitNotificationCarriesItsTextSoundAndFields`.
- [x] **Étape 6 : commit**, cases cochées.

Contrôle du relecteur : la charge `charge-attente.json` contre `verifications/charge-notification.txt` (mêmes clés), et
les noms de champs contre `CloudSchema` et `CloudKitStore.record(for:)` du Mac.

### Tâche 5 : l'app et l'extension de notification (`iPhone/`)

**Fichiers :**
- Créer : `iPhone/Jalons/ReglagesView.swift`, `iPhone/PartageNotifications/CentreNotifications.swift` (compilé dans
  l'app et l'extension : autorisation, notifications livrées, retrait, par `UNUserNotificationCenter`).
- Modifier : `iPhone/Notifications/ServiceNotification.swift` (vrai code), `iPhone/Jalons/JalonsiPhoneApp.swift`
  (délégué des notifications, réglage au lancement), `iPhone/Jalons/Composition.swift` (réglage, crochet d'après
  lecture, arguments `-reglages` et `-lien <url>` en mode `-fixture`), `iPhone/Jalons/ListeView.swift` (bouton ⚙, liens
  par `onOpenURL`), `iPhone/project.yml` (dossier partagé), `iPhone/captures.sh` (scénarios `reglages` et lien).
- Retirer : `iPhone/Jalons/Temoin.swift`.

**Interfaces :**
- Consomme : Tâches 3 et 4 (`RafraichisseurPartage`, `JournalFichier`, `NotificationsAttente`, `TraitementNotification`,
  `ModeleZone.demarrer(notifications:)`, `reglerNotifications`, `apresLecture`, `abonnementAttentesEnAttente`).
- Produit : `CentreNotifications.livrees() async -> [NotificationLivree]`, `retirer(_ identifiants: [String])`,
  `autorisation() async -> AutorisationNotifications` (`.accordee`, `.refusee`, `.nonDecidee`),
  `demanderAutorisation() async -> Bool` ; `Composition.reglageNotifications: Bool` (lecture et écriture de I5).

Règles :
- `ServiceNotification` : `didReceive` lit la charge par `NotificationsAttente.lire`, puis appelle
  `TraitementNotification.traiter` avec :
  - `rafraichir` : `RafraichisseurPartage.rafraichir`, `ageMinimal` 0, `delai` 15 ;
  - `livrees` et `retirer` : `CentreNotifications` ;
  - `rechargerWidgets` : `WidgetCenter.shared.reloadAllTimelines()`.

  Un texte rendu remplace `body` (titre vide) ; nil garde le contenu de CloudKit. La livraison passe par un garde
  unique, partagé avec `serviceExtensionTimeWillExpire()`.
- L'app :
  - au lancement, le délégué pose `UNUserNotificationCenter.current().delegate`. Réglage vrai : demander l'autorisation
    si elle n'est pas décidée, puis `demarrer(notifications:)` avec le réglage ;
  - `willPresent` rend `[.banner, .list, .sound]` ;
  - `didReceive` lit la feuille de la charge et ouvre sa frise (V5) ;
  - le crochet `apresLecture` retire les notifications résolues (`aRetirer`) et recharge les widgets sur `.changee`.
- `ReglagesView` : l'interrupteur de V2 lié à `Composition.reglageNotifications`. Chaque changement appelle
  `reglerNotifications` (et demande l'autorisation au passage à vrai). Les deux lignes d'état et le bouton
  « Ouvrir les Réglages » (`UIApplication.openNotificationSettingsURLString`).
- Liens : `jalons://feuille/<nom>` pousse la frise si la liste porte une ligne ouvrable de ce nom, sinon ne change rien.
  `-lien <url>` (mode `-fixture` seulement) passe par la même fonction, pour les captures.
- Journal de l'app, vocabulaire ajouté : `notifications autorisation=…`, `abonnement-attentes …`, `retrait nombre=…`,
  `widgets=recharges`, `lien ouvert=oui|non`.

- [x] **Étape 1 : dispense de l'étape rouge, nommée (plans-djoko, règle 4).** La tâche branche des cadres système sans
  cible de test iOS. Ce qu'elle décide est déjà tenu par les tests des Tâches 3 et 4, que la mauvaise entrée ferait
  échouer :
  - `theExtensionReadsThenRemovesThenReloads` et `withoutFieldsTheCloudKitTextStays` : ce que fait l'extension ;
  - `aFailedReadRemovesNoNotification` et `aFreshNotificationIsKeptEvenIfItsWaitIsUnread` : ce que retire l'app ;
  - `theHookRunsAfterEachReadWithItsResult` : quand l'app retire.

  Le branchement lui-même se vérifie par les captures (étape 3) et le banc.
- [x] **Étape 2 : écrire le code** ; retirer `Temoin.swift`. `verifier.sh` : `** BUILD SUCCEEDED **`, code 0.
- [x] **Étape 3 : captures** (`captures.sh`, tous les scénarios existants, puis deux nouveaux) :
  - `reglages` : la feuille Réglages, textes attendus « Me prévenir quand un plan m'attend » ;
  - `complet` avec `-lien jalons://feuille/<atelier>` : la frise de l'atelier, ses textes attendus.

  Lecture des captures par Vision, en clair et en sombre.
- [x] **Étape 4 : suites** : six bilans, Python. Commit, cases cochées.

Contrôle du relecteur : l'unicité de la livraison dans `ServiceNotification` (les deux chemins, `didReceive` et
`serviceExtensionTimeWillExpire`), et l'absence de tout texte de notification dans les trois journaux
(`git grep` des appels `ecrire` de la tâche).

### Tâche 6 : les widgets et leur galerie (`iPhone/`)

**Fichiers :**
- Créer : `iPhone/PartageWidgets/VuesWidget.swift` (compilé dans l'app et l'extension de widgets),
  `iPhone/Jalons/GalerieView.swift`.
- Modifier : `iPhone/Widgets/WidgetsJalons.swift` (vrai fournisseur et vraies vues), `iPhone/Jalons/Composition.swift`
  (argument `-galerie` en mode `-fixture`), `iPhone/project.yml` (dossier partagé), `iPhone/captures.sh` (scénarios
  `galerie:<scénario>`).

**Interfaces :**
- Consomme : `Lecture.resumeWidget`, `ResumeWidget`, `TexteWidget` (Tâche 2) ; `RafraichisseurPartage`,
  `JournalFichier` (Tâche 3) ; `Signes`, `Teinte`, `AnneauDAvancement` (`JalonsSignes`).
- Produit :

```swift
enum FamilleWidget: CaseIterable { case rond, rectangle, petit, moyen }
struct VueWidget: View { init(resume: ResumeWidget, famille: FamilleWidget, monochrome: Bool) }
```

Règles :
- Le fournisseur appelle `RafraichisseurPartage.rafraichir` (`ageMinimal` 120, `delai` 10), puis
  `Lecture.resumeWidget`. Ses entrées : maintenant et chaque date de `changements` dans les 6 h ; chaque entrée recalcule
  le résumé à sa date, sur le même état. Sa politique : `.after(maintenant + 900)`. `placeholder` et `getSnapshot` lisent
  le cache sans iCloud. Il écrit au journal `timeline famille=… entrees=… lien=…`.
- `VueWidget` dessine N2, N3, N4, V3 et V4 :
  - attentes en violet, par `Signes` (main ou lunettes) ;
  - avertissements par le triangle de `Signes.avertissement` ;
  - anneau par `AnneauDAvancement` ;
  - `monochrome` (rendu `.vibrant` ou `.accented`) : formes seules, l'anneau et la main marqués `widgetAccentable()`.

  Le fond est `AccessoryWidgetBackground()` pour le rond, aucun pour le rectangulaire, celui du système pour l'écran
  d'accueil (`containerBackground(for: .widget)`). Les liens suivent V5 : `widgetURL`, et un `Link` par attente du moyen.
- `GalerieView` (mode `-fixture <scénario> -galerie`) : les quatre familles, rendues par `VueWidget` sur le résumé du
  scénario, à leurs tailles d'iPhone (rond 76 × 76, rectangulaire 172 × 76, petit 170 × 170, moyen 364 × 170 points).
  Les familles de l'écran verrouillé sont rendues en monochrome sur fond sombre.
- `captures.sh` : `galerie:<scénario>`, textes attendus tirés de `Fixtures.swift` et de `TexteWidget` :
  - `galerie:complet` : « plans t'attendent », « Atelier fictif » et l'heure ;
  - `galerie:ancienne` : « publié à » ;
  - les quatre `galerie:vide-*` : leurs quatre textes ;
  - `galerie:deux-mac` : le triangle (texte d'accessibilité) et la principale du Mac le plus récent.

- [x] **Étape 1 : dispense de l'étape rouge, nommée.** Ce que montrent les widgets est tenu par les tests de la Tâche 2,
  que la mauvaise entrée ferait échouer : `theRingCenterFollowsItsOrder`, `nothingWaitsOnlyWhenEverySessionIsRead`,
  `aPublicationOlderThanAnHourWarns` et `theTurningPointsAreTheOldHourAndMidnight`. Le branchement se vérifie par la
  galerie (étape 3) et le banc.
- [x] **Étape 2 : écrire le code.** `verifier.sh` : `** BUILD SUCCEEDED **`, code 0.
- [x] **Étape 3 : captures de la galerie**, en clair et en sombre, lues par Vision. Chaque capture porte ses textes et
  aucun de ceux d'un autre état.
- [x] **Étape 4 : suites** : six bilans, Python. Commit, cases cochées.

Contrôle du relecteur : la galerie contre la maquette validée le 07/12 (la principale, les attentes, les états
particuliers), et le fournisseur qui rend une frise sur chacune des sorties de `rafraichir`.

### Tâche 7 : relecture finale de la branche (Opus)

- [x] **Étape 1 : préparer.** Le contrôleur pointe chaque mineur des relectures de tâche contre la tête et ne transmet
  que ceux qui restent (plans-djoko, règle 7). La fiche nomme en tête la révision figée
  (`git rev-parse notifications-widgets`). Le relecteur lit une copie détachée à ce commit
  (`git worktree add --detach .superpowers/wt-relecture-finale-5 <rév>`), et la fiche nomme les gestes interdits :
  checkout, switch, stash, reset, clean. Le coût du relecteur s'annonce à Djoko au lancement.
- [x] **Étape 2 : la fiche demande** :
  - les cinq points de relecture, et les anti-buts de la spec un à un ;
  - toutes les sorties de `RafraichisseurPartage.rafraichir`, `NotificationsAttente.aRetirer`,
    `TraitementNotification.traiter` et `Lecture.resumeWidget` (verification-djoko, règle 3) ;
  - l'absence de verrou de fichier dans le conteneur du groupe (`git grep -n "flock\|lockf\|NSFileCoordinator"`) ;
  - les droits des trois cibles et leur environnement ;
  - le balayage d'anonymat de chaque commit (`git log -p main..notifications-widgets`, par les formes du garde) ;
  - la lecture des captures des Tâches 5 et 6.
- [x] **Étape 3 : rapport** dans `relecture-finale.md` de l'espace du plan. Les corrections partent à un agent neuf, du
  plus petit modèle qui convient (plans-djoko, règle 5), et se relisent.
- [x] **Étape 4 : suites vertes sur la tête corrigée** : six bilans, Python, `verifier.sh`, `captures.sh`.

### Tâche 8 : banc avec Djoko, sur l'iPhone

Chaque message du banc dit à Djoko ce qu'il fait, quand, et ce qu'il regarde ; une question appelle des alternatives,
jamais un oui ou un non ; la lecture d'une mesure et le feu vert du passage suivant sont deux messages (tests-djoko,
règle 18).

- [x] **Étape 1 : préparation, sans Djoko.** L'iPhone est joignable (`devicectl list devices`, lu champ par champ ;
  sinon relancer `remotepairingd` et `CoreDeviceService`). Chaque instrument s'essaie sur une ligne connue : les trois
  journaux de l'iPhone, `publication.log`, `-releveICloud`. La charge `Tests/JalonsLectureTests/Fixtures/charge-attente.json`
  se confronte aux clés relevées en E3 (`verifications/charge-notification.txt`) : un écart corrige la fixture.
- [x] **Étape 2 : installation.** `iPhone/construire.sh`. L'app installée se reconnaît par son identifiant et son
  numéro de compilation (observation 0303). Lancement : le journal porte `notifications autorisation=accordee` et les
  deux abonnements enregistrés en Production.
- [x] **Étape 3 : une attente naît.** Les trois relevés du producteur passent. Djoko fait poser une question par la
  session témoin, cinq fois, en répondant entre deux. Pour chaque fois, on relève :
  - la ligne `publication` du Mac qui écrit l'attente ;
  - l'arrivée de la notification (journal de l'extension) ;
  - le rechargement des widgets (`widgets=recharges`, puis `timeline` du widget).

  Attendu : notification moins de 1 min après la publication, cinq fois sur cinq. Les widgets montrent l'attente quand
  la notification arrive. Trois issues :
  - tenu ;
  - notification au-delà de 1 min : la cause (publication ou livraison) se départage dans les journaux ;
  - aucune notification : retour à la Tâche 1, E3.

  Cases de mesure :
  - [x] Mesure 1
  - [x] Mesure 2
  - [x] Mesure 3
  - [x] Mesure 4
  - [x] Mesure 5
- [x] **Étape 4 : une seule notification par attente.** Une attente en cours, on quitte puis relance la Jalons du Mac
  (réenregistrement complet, `.allKeys`). Puis on attend un battement de 20 min. Question à Djoko : « Combien de
  notifications pour cette attente ? a) une ; b) deux ou plus (à quels moments ?) ». Attendu : une.
- [x] **Étape 5 : l'attente se résout.** Djoko répond à la session témoin :
  - app au premier plan : l'attente quitte la liste et les widgets en moins de 30 s ;
  - app fermée : l'heure où les widgets la perdent se relève dans leur journal (N1 : au plus 15 à 60 min, aussitôt à
    l'ouverture de l'app) ;
  - à la réouverture de l'app, la notification quitte le centre de notifications (`retrait nombre=1`).

  Question à Djoko : « La notification est-elle encore dans le centre de notifications ? a) non ; b) oui. »
  Voie de l'extension (V6, relecture finale) : une attente se résout, puis une autre naît, app fermée. La notification
  de la première quitte le centre de notifications, et `jalons-notification.log` porte `retrait nombre=1`.
- [x] **Étape 6 : réglage.** Djoko coupe l'interrupteur ; une attente naît : aucune notification (journal :
  abonnement retiré). Il le rétablit : la suivante arrive. Le refus d'autorisation ne se provoque ni sur l'iPhone de
  Djoko ni en capture (le mode `-fixture` ne demande pas l'autorisation) : les lignes d'état de V2 ne sont tenues que par
  la lecture du code (relecture finale, m-4).
- [x] **Étape 7 : les widgets contre le Mac.** Djoko capture l'écran verrouillé et l'écran d'accueil avec les quatre
  widgets, et les envoie au Mac par AirDrop. Les captures restent dans l'espace du plan. Le contrôleur les compare à
  l'icône de la barre des menus et à la liste de l'app (anneau, phase, attentes, heure). Question à Djoko : « Les
  widgets disent-ils la même chose que le Mac ? a) oui ; b) un écart (lequel) ; c) un widget illisible sur l'écran
  verrouillé. » Toucher chaque widget, puis une notification : la bonne frise s'ouvre (V5).
  Décisions à prendre avec Djoko à cette étape (relecture finale) :
  - I-2 : le rond n'a pas d'heure, et sa main cache le triangle ; le triangle doit-il remplacer la main quand les
    données sont anciennes ou qu'iCloud est injoignable ?
  - deux Mac : le petit et le moyen montrent deux triangles pour la même cause (centre et principale) ;
  - m-2 : l'âge des attentes du moyen se fige entre deux rechargements ;
  - le libellé « Mis à jour à » des widgets.
- [x] **Étape 8 : mesures de 24 h.** Depuis le départ noté à la Tâche 1 : nombre de lignes `timeline` par jour (cadence
  des widgets), et de lignes `reveil` (réveils de l'app en arrière-plan). Les deux s'écrivent dans « Risques », la
  première avec la réserve des jours d'apprentissage d'iOS.
- [x] **Étape 9 : registre et verdict.** Chaque critère avec sa mesure et sa source :
  - notification sous 1 min, cinq fois sur cinq ;
  - une seule par attente ;
  - attente résolue retirée de l'app, des widgets et du centre de notifications, avec les délais mesurés ;
  - réglage conforme ; widgets conformes au Mac ; cadence et réveils mesurés ;
  - aucun plantage (journaux et `devicectl`).

  Un écart revient à Djoko avant la Tâche 9.

### Tâche 9 : report sur `main`, spec, backlog et clôture

- [x] **Étape 1 : spec et backlog, dans la copie.**
  - Spec : case « Phase 5 » cochée. Dans « Risques », les mesures du banc (délai de notification, cadence des widgets,
    réveils) ; la ligne « Supposé : le rythme de rafraîchissement des widgets » devient « constaté », avec sa mesure et
    la réserve d'apprentissage. Aux § 4 et 5, ce que N1 à N4 et V1 à V7 ont donné au banc.
  - Backlog : L1, « pas de réveil en arrière-plan » et m11b passent en « fait (JJ/MM/AAAA) » ou gardent leur reste,
    avec la mesure.
  - Commit sur `notifications-widgets`.
- [x] **Étape 2 : clôture**, liste fixe recopiée (plans-djoko, règle 20) :
  1. case de la feuille de route cochée, statut du backlog posé, contrôle Jalons (`frise.png` non vide,
     `barre-des-menus.png` lue) ;
  2. inventaire de tout l'arbre ignoré de la copie (`git status --porcelain --ignored`), jamais une liste de dossiers
     nommés ; chaque fichier absent de la destination est copié sans écraser (`cp -pn`), prouvé par `diff -rq` au
     code 0 ;
  3. remontée sur `main` et copie des fichiers ignorés soumises à Djoko dans une même question ;
  4. suppression de l'espace SDD, dans un appel à part : chemin exact
     `.superpowers/sdd/2026-12-07-jalons-iphone-phase-5-notifications-widgets/`, jamais la copie elle-même, que l'app
     gère ; corbeille par défaut ; accord posé au point 3.
- [x] **Étape 3 : report sur `main`**, sur l'accord de Djoko. Relire d'abord la tête de `main` : si une autre session
  l'a fait bouger sur les fichiers touchés, dire à Djoko ce qui change avant d'enchaîner (observation 0346). Puis
  `git -C ~/Dev/jalons merge --ff-only notifications-widgets`, ou un rebasage soumis à Djoko si l'avance rapide est
  impossible. Ensuite les suites sur `main` (six bilans, Python, `iPhone/verifier.sh`), le balayage d'anonymat de chaque
  commit à pousser, le garde `pre-push`, et `git push`.
- [x] **Étape 4 : version et passation.** *Décision de Djoko, 08/12/2026 : pas de version à la fin de la phase 5 ; une seule version quand les phases 1 à 6 seront faites. Passation écrite.* La version de l'app iOS et une éventuelle version du Mac se décident avec
  Djoko. Passation de la phase 6 dans le dossier de notes de la session qui pilote : les abonnements, les extensions,
  les mesures, et ce qui reste.
