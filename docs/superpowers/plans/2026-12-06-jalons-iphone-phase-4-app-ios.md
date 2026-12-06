# Jalons sur l'iPhone, phase 4 : app iOS, liste et frises — plan

> **Pour les agents :** sous-skill requise : superpowers:subagent-driven-development (recommandée) ou
> superpowers:executing-plans. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` : l'extracteur de fiches
> de subagent-driven-development ne les reconnaît pas. La fiche d'un implémenteur est donc la section de sa tâche
> recopiée telle quelle, suivie des sections « Contraintes globales » et « Points de relecture » (plans-djoko, règle 8).

**But :** une app iOS en lecture seule montre, depuis l'iCloud privé de Djoko, la liste des feuilles de route que la
Jalons du Mac publie et la frise de chacune. Elle emploie les mêmes signes que le Mac, donne l'heure de la dernière
publication et dit chaque erreur en clair, jamais comme un état vide.

**Architecture :**

- `JalonsCore` devient un produit bibliothèque, compilé aussi pour iOS : l'iPhone emploie les textes du Mac (`Wording`,
  `Presentation`) tels quels. Deux variantes sur valeurs simples s'y ajoutent, pour les attentes de l'instantané.
- `Sources/JalonsSignes/` est un module neuf, en SwiftUI, pour macOS et iOS. Il porte la table des signes (glyphe,
  teinte, libellé d'accessibilité) et les petites vues qui les dessinent. Ces vues quittent `TimelineView.swift`, et la
  frise du Mac s'en sert : un même état a le même signe des deux côtés, par construction.
- `Sources/JalonsLecture/` est un module neuf, en Foundation, Observation et CloudKit, pour macOS et iOS. Il porte tout
  ce que l'iPhone décide, testé par `swift test` sur le Mac :
  - l'état de la zone tiré des enregistrements, la liste et la frise à afficher, la fraîcheur et le pied ;
  - le lecteur à jeton de changements, le cache et le modèle observable, derrière le protocole `SourceZone` ;
  - l'adaptateur CloudKit et l'abonnement silencieux.
- `iPhone/` porte le projet XcodeGen et l'app `JalonsiPhone` :
  - les écrans en SwiftUI et le délégué qui reçoit les notifications silencieuses ;
  - le journal, et un mode de démonstration sur feuilles inventées (`-fixture`) ;
  - trois scripts : `verifier.sh`, `captures.sh` et `construire.sh`.

**Pile :** Swift 6.4.2 (outils du paquet 6.0), Xcode 27.2 (SDK iOS 27.2), XcodeGen 2.46.0, SwiftUI, Observation,
CloudKit, Swift Testing ; iOS 27.0 au minimum. Vérifié le 06/12/2026 par `swift --version`, `xcodebuild -version`,
`xcrun --sdk iphoneos --show-sdk-version` et `xcodegen --version`. Simulateur : iPhone 17 en iOS 27.0, seul runtime 27
installé (`xcrun simctl list runtimes`, 06/12). iPhone de Djoko : iOS 27.2.1, appairé (`xcrun devicectl list devices`,
lu champ par champ, 06/12).

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` : « Buts », « Anti-buts », « Propriétés
perçues », « Contraintes », § 1 à 3, 7 et 8, « Risques » et « Laissé au constructeur ». Le commit de ce plan y reporte
la décision D1, les choix P1 à P6, et quatre écarts relevés en relecture : l'heure écrite « 16:05 » (forme de
`Wording.updated`), « compte iCloud absent » pour un iCloud déconnecté, l'ancien Mac qui garde le bandeau, et le cache
d'un autre compte montré jusqu'à la première lecture.

**Validation :** plan validé par Djoko le 06/12/2026. Exécution par sous-agents (superpowers:subagent-driven-development), pilotée
par une session neuve : implémenteurs et relecteurs de tâche en Sonnet, relecture finale (Tâche 8) en Opus.

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-06-jalons-iphone-phase-4-app-ios/`, ignoré par git. Il porte
le registre, les journaux, les outils du contrôleur et les vérifications du rédacteur (`verifications/`) : chaque valeur
marquée « vérifié le 06/12 » y a sa commande et sa sortie. Les témoins du rédacteur servent de modèles :
- `verifications/temoin-ios/` : un projet XcodeGen qui référence le paquet par chemin local ; compilation pour iOS et
  pour le simulateur ; installation, lancement et capture dans le simulateur ; formes de `simctl` ;
- `verifications/lire-capture.swift` : lecture du texte d'une capture par Vision ;
- `verifications/capture-mac/ecart-pixels.swift` : écart entre deux captures de la frise du Mac ; ses sorties sont
  rangées dans `verifications/capture-mac/ecart-*.txt` (16 pixels épars entre deux passages du même binaire sur une
  feuille inventée : `ecart-e-f.txt`).

## Décision de Djoko (06/12/2026)

- **D1, dette de la phase 3.** La Tâche 1 stabilise les deux tests instables :
  - le test d'écran `aTimelineHiddenAtTheLastLaunchKeepsItsPlace`, qui lit le vrai pointeur ;
  - les bornes hautes en temps réel des tests de reprise de l'éditeur.

  Chaque tâche de cette phase se vérifie sur la suite entière, pendant que d'autres agents compilent. Les 34 autres
  mineurs et le libellé `raison=battement` restent au backlog : relus dans le code le 06/12, aucun ne change ce que
  l'iPhone lit. Le mineur de `headline`, par exemple, ne se produit jamais, car une feuille lue a toujours au moins une
  phase. Aucune version du Mac n'est publiée dans cette phase.

## Choix du constructeur

### Ce que Djoko voit (validé avec le plan)

- **P1, la liste.** Une ligne par feuille : l'anneau d'avancement (vert quand la feuille est finie, accent sinon), le
  titre, le résumé du Mac (« Phase 2 · 37 % ») et la pastille violette quand la feuille ou un de ses plans attend.
  - La principale vient en tête, puis l'ordre du menu du Mac (`rank`). Toucher une ligne ouvre sa frise.
  - Une feuille en échec montre le triangle orange, le texte d'échec du Mac et sa pastille si elle attend, jamais un
    anneau à 0 %. Elle s'ouvre sur sa frise d'échec : le texte, les attentes, le renvoi et les avis, comme sur le Mac.
  - Une feuille au format plus récent dit « Format plus récent : mets à jour l'app depuis Xcode ». Un instantané
    illisible dit « Instantané illisible ». Ces deux lignes ne s'ouvrent pas ; leurs attentes vont dans « Attentes sans
    frise » (P5).
- **P2, la frise.** Elle reprend les sections de la frise du Mac (`Sources/Jalons/TimelineView.swift`) :
  - en tête : titre, barre d'avancement, résumé, « N phases terminées sur M », attentes de la feuille entière, renvoi
    violet vers la feuille du dépôt qui porte ses attentes ;
  - les phases sur leur rail, avec le même nœud ; la phase en cours et celles qui portent une attente sont dépliées
    d'office ; puis les plans, les tâches et les étapes, celles de la prochaine tâche dépliées d'office ; les plans
    illisibles ;
  - en pied : avis des fiches, avertissements, heure.

  Toucher le renvoi ouvre la frise visée. Une attente se lit, elle ne s'ouvre pas : répondre depuis l'iPhone est un
  non-but.
- **P3, le pied de chaque écran.**
  - « Mis à jour par le Mac à 16:05 » : l'heure de publication (`publieLe`) ; un autre jour, « Mis à jour par le Mac le
    4 déc. à 16:05 ».
  - Après plus de 1 h sans publication, la ligne passe en orange : « Le Mac n'a rien publié depuis 2 h, dernière
    publication à 14:05 ». Le seuil de 1 h est celui de la spec (« Propriétés perçues ») : avec le battement de 20 min,
    trois publications manquées.
  - Quand la lecture d'iCloud échoue, « · iCloud injoignable » s'ajoute en orange, et l'écran garde le dernier état
    connu.
  - Sur la liste, l'heure est la publication la plus récente du Mac ; sur une frise, celle de sa feuille. Une zone qui
    ne porte que des attentes, sans aucune feuille, dit « Aucune feuille publiée par le Mac », en orange.
  - Au premier plan, l'écran se recalcule chaque minute, sans lire iCloud : l'âge des attentes, le passage à l'orange
    après 1 h et le changement de jour suivent l'horloge, même quand le Mac dort.
- **P4, rien à montrer : quatre états, chacun son texte**, jamais un écran blanc :
  - première lecture en cours : « Lecture d'iCloud… », en gris ;
  - compte iCloud absent : « Connecte-toi à iCloud dans les Réglages de l'iPhone », avec le triangle orange ;
  - iCloud injoignable, rien en mémoire : « iCloud injoignable : rien à montrer pour l'instant », avec le triangle
    orange ;
  - zone absente ou vide : « Le Mac n'a encore rien publié : Jalons doit tourner sur le Mac », en gris.
- **P5, les cas rares.**
  - Deux Mac : la liste se range par Mac, sous l'avertissement orange « Deux Mac publient », chaque groupe avec son
    heure.
  - Une attente dont la feuille manque dans la zone, ou ne se lit pas (format plus récent, instantané illisible) :
    section « Attentes sans frise », en violet, avec le titre de la feuille, l'âge et la question. Un enregistrement
    `Attente` ne dit pas s'il s'agit d'une relecture : la section le montre comme une question.
  - Un ancien Mac qui ne publie plus garde le bandeau « Deux Mac publient » tant que ses enregistrements restent dans la
    zone ; son groupe dit son âge en orange. Leur nettoyage viendra si le cas se présente.
  - « État des sessions illisible », en orange, en tête de la liste et en pied de chaque frise dont l'instantané dit
    `incomplete`.
- **P6, la mise à jour.** Au lancement (le cache s'affiche d'abord, puis la lecture d'iCloud), à chaque retour au
  premier plan, et à chaque notification silencieuse de la zone. Pas de relecture périodique d'iCloud : seul le calcul
  de l'écran suit l'horloge (P3). Si le banc montre que les
  notifications n'arrivent pas au premier plan, le contrôleur revient à Djoko avec les mesures. L'option prête est une
  relecture toutes les 15 s au premier plan, en complément de la notification, jamais à sa place.

### Ce que Djoko ne voit pas (pris par le constructeur, observation 0281)

- **I1, modules.** `JalonsCore` est partagé ; `JalonsSignes` et `JalonsLecture` sont neufs. Rien de l'iPhone n'entre
  dans la cible de l'app du Mac. Vérifié le 06/12 sur un témoin : un projet XcodeGen qui référence le paquet par
  `path: ..` compile `JalonsCore` et `JalonsSnapshot` pour iOS (`** BUILD SUCCEEDED **`, code 0,
  `verifications/temoin-ios/temoin.log`).
- **I2, identifiant.** L'app reprend l'identifiant, le groupe d'apps et les droits du témoin de la phase 1, lus le 06/12
  dans `.superpowers/wt-essai-icloud/iPhone/project.yml`. Installée, elle remplace le témoin sur l'iPhone, sans geste
  dans le portail. Le témoin avait retiré son abonnement de Production (registre de la phase 1) ; l'app liste les
  abonnements au lancement et les écrit au journal.
- **I3, abonnement.** Un abonnement de zone silencieux (`CKRecordZoneSubscription`, identifiant `jalons-zone`,
  `shouldSendContentAvailable`), enregistré à chaque lancement : l'enregistrer de nouveau le remplace. Constaté en
  phase 1 : CloudKit a refusé de créer un abonnement directement en Production. La recette (le créer d'abord en
  Development) est prête au banc par `construire.sh --development`.
- **I4, cache et journal.** Les enregistrements lus et le jeton vont dans `Library/jalons-zone.json` du conteneur du
  groupe d'apps, écrit de façon atomique ; les widgets de la phase 5 le liront. Le journal va dans `Library/jalons.log`
  du même conteneur, ou dans `Library/` de l'app quand le groupe manque, et toujours en mode `-fixture`.
- **I5, icône et nom.** L'icône du Mac (`Ressources/AppIcon.icon`), déjà portée par le témoin ; nom affiché « Jalons ».
- **I6, deux Mac.** Une frise s'ouvre par le nom d'enregistrement de sa feuille, jamais par sa clé : deux Mac qui suivent
  le même dépôt publient la même clé. Un renvoi se résout dans le Mac de sa feuille, par `RecordNaming.feuille(mac:key:)`.

## Contraintes globales

Elles reprennent la liste du plan de la phase 3 par différence (plans-djoko, règle 16) ; les retraits sont justifiés en
fin de liste.

- Jalons du Mac : elle n'écrit rien dans les dépôts ni dans le dossier de l'app Claude ; elle écrit seulement dans la
  zone iCloud `Jalons`, dans son journal et dans son verrou. L'app iOS est en lecture seule : elle n'écrit jamais dans
  la zone, seulement son abonnement, son cache et son journal. *(complétée)*
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète des fiches. Sur l'iPhone, une feuille dont
  l'instantané dit `sessions` = `incomplete` montre « État des sessions illisible ». Une lecture d'iCloud en échec ne
  vide jamais l'écran : elle garde le dernier état connu et le dit (P3, P4). *(complétée)*
- Canaux : violet pour une attente (le seul canal libre), orange pour les avertissements seulement, vert pour fait,
  accent pour en cours, gris pour à venir ou reporté (§ 2), par la table de `JalonsSignes` des deux côtés. Une
  publication ancienne et « iCloud injoignable » sont des avertissements. L'accent est celui du système : le Mac de
  Djoko a l'accent par défaut, bleu comme l'iPhone (`defaults read -g AppleAccentColor` : clé absente, vérifié le 06/12).
  *(complétée)*
- Imports *(changée)* :
  - `JalonsSnapshot` : Foundation seul ;
  - `JalonsCore` : inchangés (Foundation, PlanParsing, CoreGraphics, UniformTypeIdentifiers, JalonsSnapshot) ;
  - `JalonsSignes` : SwiftUI, JalonsCore, JalonsSnapshot ;
  - `JalonsLecture` : Foundation, Observation, CloudKit, JalonsCore, JalonsSnapshot ;
  - ni UIKit ni AppKit dans les modules partagés ; Security et CryptoKit ne vivent que dans la cible de l'app du Mac.
- Tests, README et captures n'emploient que des valeurs inventées. Le dépôt est public : aucun chemin vers un dossier
  personnel, aucun nom réel, aucune question réelle, aucun identifiant d'équipe, aucun nom ni identifiant d'appareil. Les
  captures du banc (vraies feuilles) restent dans l'espace du plan. *(complétée)*
- Schéma CloudKit de Production, déployé le 02/12 (registre de la phase 1) et nommé dans `CloudSchema` *(complétée)* :
  - conteneur `iCloud.io.github.djoko-cli.jalons`, zone `Jalons` ;
  - `Feuille` : `format` (Int64), `instantane` (Bytes), `mac` (String), `publieLe` (Date/Time) ;
  - `Attente` : `feuille`, `titreFeuille`, `question` (String), `depuis` (Date/Time), `mac` (String) ;
  - le Mac écrit dans `Attente.feuille` le nom d'enregistrement de la feuille, `RecordNaming.feuille(mac:key:)`
    (`Sources/JalonsCore/PublicationPlanner.swift:92`, lu le 06/12) ;
  - un champ s'ajoute en Production, jamais ne s'en retire ; cette phase n'en ajoute aucun.
- Les sorties de `xcodebuild`, `codesign`, `security` et `/usr/bin/log` passent par `~/.claude/outils/masquer`. Celle de
  `devicectl` se lit en JSON, champ par champ : jamais le nom ni l'identifiant d'un appareil dans un affichage ou un
  journal. *(changée : `notarytool`, `stapler` et `spctl` retirés, aucune publication ; `devicectl` ajouté)*
- Un `CKContainer` créé dans un processus sans droits iCloud fait planter le processus (vérifié le 03/12, code 133). Les
  tests emploient `CKRecord`, `CKRecord.ID`, `CKRecordZone.ID`, `CKRecordZoneSubscription` et `CKError(code, userInfo:)`,
  jamais `CKContainer`. L'app iOS ne crée un `CKContainer` qu'en marche normale : le mode `-fixture` n'en crée jamais,
  car l'app des captures n'est pas signée (observation 0309). *(complétée)*
- L'instantané ne porte que des chemins relatifs au dossier personnel. L'app iOS n'affiche jamais une clé de feuille.
  Son journal ne porte ni titre, ni question, ni chemin, ni nom de session : des comptes, des durées, des noms
  d'enregistrements et des codes d'erreur. *(complétée)*
- Dates de l'instantané en ISO 8601, arrondies à la seconde ; clés JSON triées (le décodage les suppose). Heures
  affichées en fr_FR : `.dateTime.hour().minute()` donne « 16:05 », et un autre jour
  `.dateTime.day().month(.abbreviated).hour().minute()` donne « 4 déc. à 16:05 » (vérifié le 06/12, sur le fuseau de
  la machine). Les fonctions qui écrivent une heure fixent la locale `fr_FR`, comme `Wording.updated`
  (`Wording.swift:77`), et reçoivent le fuseau en paramètre (défaut `.current`). Les tests fixent la date et le fuseau
  `Asia/Tokyo`, sans heure d'été et distinct de celui de la machine : une fonction qui ignorerait le fuseau échoue
  (tests-djoko, règle 17). *(complétée)*
- Vérification de chaque tâche, toutes vertes à la fin de la tâche *(changée)* :
  - `swift test` : au départ 334 tests en quatre bilans (10, 7, 217 et 100), vérifié le 06/12 sur `main` à `9b6303b`,
    en 15 s une fois compilé ; cinq bilans après la Tâche 2, six après la Tâche 3 ;
  - `env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_*.py'` : 102 tests,
    vérifié le 06/12 ;
  - à partir de la Tâche 6, `iPhone/verifier.sh` : projet généré et compilé pour le simulateur, sans signature ;
    attendu `** BUILD SUCCEEDED **` et code 0.
- La première compilation d'une copie neuve dure plus longtemps. Chez un agent, une commande qui peut dépasser 180 s se
  lance détachée, avec son code de fin dans un journal (plans-djoko, règle 11).
- Un passage de `swift test` se juge sur ses bilans par cible : une ligne « Test run with N tests » par cible (quatre au
  départ, vérifié le 06/12). Une cible absente du bilan est un plantage, pas un succès (observation 0166).
- Chaque commande Bash d'un agent porte une `description` courte en français.
- Dans chaque tâche, les tests se commitent d'abord, avec les signatures vides qui les font compiler : à ce commit, la
  suite compile et les tests neufs sont rouges (plans-djoko, règle 4). Ces tests n'accèdent à aucun élément sans garde
  (`try #require(liste.first)`) : un rouge échoue, il ne plante pas. Le commit rouge se juge sur son bilan, chaque cible
  présente (observation 0330). *(complétée)*
- Une mutation se pose sur un fichier commité (`git diff --stat` vide avant) et se prouve posée (`git diff` non vide).
  Elle se défait par `git checkout -- <fichier>`, avec `git diff --stat` vide après (tests-djoko, règle 3). La table
  d'une tâche a une ligne par exigence écrite ; un mutant ne compte pour une exigence que s'il est tué par l'assertion
  de cette exigence, citée dans son journal (observation 0333). *(nouvelle)*
- Le simulateur est une ressource partagée : `captures.sh` refuse de partir si un simulateur est déjà démarré
  (`xcrun simctl list devices booted -j` : 0 au départ, 1 pendant, vérifié le 06/12). Une relecture qui tourne en même
  temps qu'un implémenteur ne lance pas de captures (observation 0289). *(nouvelle)*
- L'équipe de développement vit dans `iPhone/Config/Local.xcconfig`, ignoré par git, jamais lu ni affiché par une
  session. Au banc, il se copie du témoin par `cp -n`, sans afficher son contenu. *(nouvelle)*
- Les commits de la branche `app-ios` restent locaux jusqu'au report sur `main` : ce sont les points d'étape d'un travail
  inachevé. `main` se pousse après le report (Tâche 10). *(changée : nom de la branche)*
- *Retirées :*
  - « Format des fiches, vérifié le 02/12 » : la phase 4 ne lit pas les fiches ;
  - « Profil Developer ID hors du dépôt » : aucune version du Mac n'est publiée (D1) ;
  - « Identifiant de l'app Claude, pour le clic » : déjà retirée en phase 3, et l'iPhone n'ouvre pas l'app Claude.

## Points de relecture

Les cinq conditions que les tests d'une tâche isolée verraient le moins, chacune avec le test qui la tient :

1. **Une lecture d'iCloud en échec pendant qu'un cache est affiché** (réseau coupé, compte changé, jeton périmé).
   L'écran garde le dernier état, avec son heure et « iCloud injoignable » ; seule une zone confirmée absente vide la
   liste, et le dit. Tests : `aFailedReadKeepsTheCachedStateAndSaysUnreachable`,
   `anExpiredTokenRereadsEverythingWithoutAnEmptyList` et `anExpiredTokenThenAFailureKeepsTheCachedList` (Tâche 4).
2. **Quatre raisons de n'avoir rien à montrer** : chacune son état et son texte, jamais le même vide (observation 0276).
   Tests : `everyEmptyReasonHasItsOwnState` (Tâche 3), puis la lecture des captures `vide-*` (Tâche 7).
3. **Un instantané qu'on ne peut pas montrer comme les autres** : format plus récent, illisible, feuille en échec ;
   jamais un anneau à 0 % ni une frise vide. Tests : `aNewerFormatAsksToUpdateTheApp`, `anUnreadableSnapshotIsSaid` et
   `aFailedRoadmapShowsItsFailureNotZero` (Tâche 3), `aFailedRoadmapKeepsItsWaitsAndPointer` (Tâche 7).
4. **Une notification qui arrive pendant une lecture, ou avant le cache.** Une seule lecture à la fois ; la
   notification donne une lecture de plus juste après, jamais perdue, jamais deux en parallèle, et son appel ne rend la
   main qu'après la lecture qui le sert. Tests : `aWakeDuringAReadGivesOneMoreReadAfterIt` et
   `aWakeBeforeTheCacheIsLoadedIsServedAfterIt` (Tâche 4).
5. **L'heure de publication.** Après plus de 1 h, un avertissement, qui arrive aussi quand l'app reste ouverte ; une
   heure dans le futur (horloge du Mac en avance) n'est jamais « ancienne » ni négative. Tests :
   `aPublicationOlderThanAnHourIsAWarning` et `aPublicationInTheFutureIsFresh` (Tâche 3),
   `theListAgesWithTheClockWithoutReading` (Tâche 4).

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** L'app du banc est la vraie, au même identifiant que le témoin, qu'elle remplace. Rien n'est à défaire
  sur le Mac, que cette phase ne publie pas.
- **Ce qui ne se provoque pas sur le vrai système** : deux Mac, format plus récent, instantané illisible, jeton périmé,
  zone effacée, compte absent. Les tests des Tâches 3 à 5 et les captures du mode `-fixture` (Tâche 7) les couvrent.
- **Temps.** Les délais valent pour cet iPhone, ce Mac et ce réseau. « Plus de 1 h sans publication » ne s'attend pas au
  banc : les tests fixent l'horloge.
- **Abonnement.** Sa création en Production est le risque connu : le banc l'essaie en premier, recette prête.
- **Témoin de la mesure.** L'heure où la case change se lit dans le journal du script qui la coche. Celle où le Mac
  publie se lit dans `~/Library/Logs/Jalons/publication.log` (ligne `publication`). Celle où l'iPhone montre se lit dans
  le journal de l'app, sur la ligne `rendu source=icloud change=oui` qui suit. Les deux horloges sont réglées par le
  réseau. Chaque instrument s'essaie sur
  une ligne connue avant le geste de Djoko (observation 0323).
- **Notifications visibles** : phase 5.

---

### Tâche 1 : copie de travail, deux tests stabilisés et produit `JalonsCore`

**Fichiers :**
- Modifier :
  - `Package.swift` ;
  - `Sources/Jalons/FloatingPanel.swift` : le placement d'une frise neuve, lignes 216 à 221 à `9b6303b`, qui lit
    `NSEvent.mouseLocation` ;
  - `Tests/JalonsAppTests/AppModelTests.swift` : `aTimelineHiddenAtTheLastLaunchKeepsItsPlace`, ligne 176 ;
  - `Tests/JalonsAppTests/ICloudPublisherTests.swift` : `aTransientFailureIsRetriedAfterTheBackoffNotInALoop`
    (ligne 271) et `aZoneMissingAgainIsNotRetriedInALoop` (ligne 590).
- Lecteurs à relire : `git grep -n -E 'mouseLocation|NSScreen\.screens' -- Sources Tests`.

**Interfaces :**
- Produit :
  - le produit `.library(name: "JalonsCore", targets: ["JalonsCore"])` ;
  - une seule source du pointeur pour le placement d'une frise neuve, que les tests remplacent. Sa forme est laissée à
    l'implémenteur, par exemple une propriété `mouseLocation: () -> CGPoint` partagée avec `FloatingPanel.swift:9`.

- [x] **Étape 1 : copie de travail.**
  - `git -C ~/Dev/jalons check-ignore .superpowers/`, puis
    `git -C ~/Dev/jalons worktree add .superpowers/wt-app-ios -b app-ios main`.
  - Le garde est actif dans la copie : `cmp -s` du `pre-commit` du dossier git commun
    (`git rev-parse --path-format=absolute --git-common-dir`) contre `.githooks/pre-commit`, et `core.hooksPath` vide.
  - Suite de départ dans la copie : `swift test` (334 tests, quatre bilans de 10, 7, 217 et 100) et les 102 tests
    Python.
  - Dire à Djoko qu'un plan coché dans la copie fait avancer la phase 4 dans Jalons, qui lit la version la plus avancée.
- [x] **Étape 2 : écrire les tests, en rouge.**
  - `aNewTimelinePlacementReadsTheInjectedPointer` (JalonsAppTests) : une source du pointeur compte ses appels et rend
    un point entier du premier écran. Après `receive` d'une feuille neuve, le compteur est non nul, et le cadre ouvert
    égale `PanelPlacement.topRight` calculé avec ce point.
  - `aTimelineHiddenAtTheLastLaunchKeepsItsPlace` pose la même source, au même point, pour sa place attendue et pour le
    modèle ; il ne lit plus `NSEvent.mouseLocation` (observation 0274 : les écrans et le pointeur sont des entrées du
    test).
  - *Écart constaté à l'exécution (06/12)* : sur trois écrans de même taille, AppKit relit la place retenue sur un autre
    écran que celui de l'enregistrement. Le test amène donc le pointeur sur l'écran de la place relue, après `start()`,
    et un `#require` vérifie que cette place est la première de son écran ; le mutant « `occupied` ignoré » le fait
    échouer (relecture de la Tâche 1).
- [x] **Étape 3 : lancer et voir rouge.** `swift test --filter AppModelTests` (forme vérifiée le 06/12 : 15 tests en une
  suite, code 0) : le test neuf échoue, compteur nul. Le commit des tests porte la source vide qui les fait compiler.
- [x] **Étape 4 : brancher la source du pointeur** dans le placement d'une frise neuve ; hors des tests, elle vaut
  `NSEvent.mouseLocation`.
- [x] **Étape 5 : écarter les bornes hautes en temps réel** de `ICloudPublisherTests`. Règle, pour une borne haute qui
  tue une valeur fautive : au moins 400 ms entre la durée attendue et elle, et autant entre elle et la valeur fautive.
  - `aZoneMissingAgainIsNotRetriedInALoop` : `retryBase` passe de 400 ms à 1 s. La deuxième écriture suit la première
    de moins de 500 ms (l'attendu est une reprise immédiate) ; la troisième attend au moins 1 s.
  - `aTransientFailureIsRetriedAfterTheBackoffNotInALoop` : `retryBase` passe de 100 à 250 ms, et les bornes basses
    suivent (250, 500 et 1 000 ms). Après la réussite, le délai suivant dure au moins 250 ms et moins de 1 250 ms ; sans
    remise à zéro du décompte, il vaudrait 2 000 ms.
  - Les autres bornes hautes du fichier sont relues contre la même règle ; le registre note le résultat. La borne de la
    ligne 341 (moins de 1,5 s) ne tue pas de valeur fautive : le délai sans plafond est tué par l'assertion du journal
    (lignes 337-338). Elle reste telle quelle.
- [x] **Étape 6 : produit `JalonsCore`** dans `Package.swift`. Compilation pour iOS, sortie masquée et code capturé
  avant le filtre : `xcodebuild -scheme JalonsCore -destination 'generic/platform=iOS' -derivedDataPath build/dd-ios build`.
  Attendu : `** BUILD SUCCEEDED **`. Forme vérifiée le 03/12 pour `JalonsSnapshot` ; `JalonsCore` compilé pour iOS le
  06/12 par le témoin XcodeGen.
- [x] **Étape 7 : lancer et voir vert** : toute la suite (quatre bilans, 335 tests) et les tests Python.
- [x] **Étape 8 : mutations**, une à la fois :
  - M1, le placement relit `NSEvent.mouseLocation` → `aNewTimelinePlacementReadsTheInjectedPointer` échoue ;
  - M2, le décompte des reprises ne repart pas de zéro après une réussite → `aTransientFailure…` échoue sur sa borne
    haute ;
  - M3, la reprise sans délai attend `retryBase` → `aZoneMissingAgain…` échoue sur sa première borne ;
  - M4, la reprise sans délai repart en boucle → `aZoneMissingAgain…` échoue sur sa seconde borne.
- [x] **Étape 9 : trente passages consécutifs** des trois tests visés (`swift test --skip-build --filter …`), pendant
  qu'une compilation tourne à côté et charge la machine comme d'autres agents le feraient :
  `swift build -c release --package-path ~/Dev/jalons --scratch-path <dossier neuf>` (options vérifiées le 06/12 par
  `swift build --help`). Attendu : 30 sur 30. Ils ne prouvent que ceci : aucune borne nouvelle n'est trop serrée. La preuve de stabilité, c'est le calcul des marges
  et les mutants M2 à M4. L'instabilité du test d'écran demandait de bouger le pointeur ; sa preuve est M1.
  Résultat (06/12, contrôleur) : 30 sur 30, tous pendant une compilation release du dépôt principal, chacune dans un
  dossier neuf ; journal dans l'espace du plan.
- [x] **Étape 10 : commit** sur `app-ios`, avec les cases de cette tâche cochées dans le plan de la copie.

Contrôle du relecteur : recalculer chaque borne contre l'attendu et la valeur fautive ; rejouer M1 à M4 ; vérifier que
`git grep -n 'NSEvent.mouseLocation' -- Sources` ne rend plus que la valeur par défaut de la source.

### Tâche 2 : signes et textes partagés, la frise du Mac s'en sert

**Fichiers :**
- Créer : `Sources/JalonsSignes/Signes.swift`, `Sources/JalonsSignes/Icones.swift`,
  `Tests/JalonsSignesTests/SignesTests.swift`.
- Modifier :
  - `Package.swift` ;
  - `Sources/JalonsCore/WaitWording.swift` ;
  - `Sources/JalonsCore/SnapshotBuilder.swift` : les conversions d'état deviennent publiques ;
  - `Sources/Jalons/TimelineView.swift` : `Node` (ligne 290), `StepIcon` (474) et `TaskIcon` (497) partent ; les
    glyphes d'attente (lignes 88-89 et 225-229), de copie (`PlanHeader`, 417), d'échec (`FailureView`, 559) et
    d'avertissement (`Footer`, 516 ; plans illisibles, 399-403) passent par `Signes` ; `ProgressBar` (171) et les
    couleurs du rail (`Rail`, 284-286) passent dans `JalonsSignes` ;
  - `Sources/Jalons/MenuBarIcon.swift:38` : le triangle de la barre des menus prend le glyphe de
    `Signes.avertissement` ; sa couleur reste `.systemOrange`, car la barre des menus dessine une `NSImage` ;
  - `Tests/JalonsCoreTests/WaitPresentationTests.swift`, `Tests/JalonsCoreTests/SnapshotBuilderTests.swift`.
- Lecteurs : `git grep -n -E 'waitGlyph|waitHeadline|TaskIcon|StepIcon|Node\(' -- Sources Tests`, relevé le 06/12 :
  `AppModel.swift` (2 lignes, 70 et 123, qui gardent la version sur `[Wait]`), `TimelineView.swift` (8),
  `WaitWording.swift` (2), `WaitPresentationTests.swift` (3) et `WaitWordingTests.swift` (2).

**Interfaces :**
- Consomme : `TaskState`, `StepState`, `PhaseState` et `WaitKind` (`JalonsSnapshot`) ; `WaitGlyph` (`JalonsCore`).
- Produit, dans `JalonsCore` :
  - `Presentation.waitGlyph(kinds: [WaitKind]) -> WaitGlyph?` et
    `Presentation.waitHeadline(kind: WaitKind, since: Date, now: Date) -> String`. Les versions sur `[Wait]` et `Wait`
    leur délèguent. `WaitSnapshot.detail` porte déjà `Presentation.waitDetail` : l'iPhone l'affiche tel quel.
  - `SnapshotBuilder.taskState(total: Int, deferred: Int, status: TaskStatus) -> TaskState`,
    `SnapshotBuilder.stepState(isChecked: Bool, isDeferred: Bool, isNext: Bool) -> StepState` et
    `SnapshotBuilder.phaseState(_ status: PhaseStatus) -> PhaseState`. Ce sont les conversions de l'instantané
    (`SnapshotBuilder.swift`, lignes 139-167), rendues publiques : la frise du Mac emploie les mêmes.
- Produit, dans `JalonsSignes` :

```swift
public enum Teinte: Sendable, Equatable, CaseIterable { case fait, enCours, avertissement, attente, discret }
public struct Signe: Sendable, Equatable { public let glyphe: String; public let teinte: Teinte; public let libelle: String }
public enum Signes {
    public static func tache(_ etat: TaskState) -> Signe
    public static func etape(_ etat: StepState) -> Signe
    public static func attente(_ types: [WaitKind]) -> Signe?
    public static let avertissement: Signe
    public static let copie: Signe
}
extension Teinte { public var couleur: Color }
public struct IconeDeTache: View { public init(_ etat: TaskState) }
public struct IconeDEtape: View { public init(_ etat: StepState) }
public struct NoeudDePhase: View { public init(_ etat: PhaseState, avancement: Double) }
public struct AnneauDAvancement: View { public init(avancement: Double, finie: Bool) }
public struct BarreDAvancement: View { public init(avancement: Double, finie: Bool) }
public enum Rail { public static func couleur(fait: Bool) -> Color }
```

Table relevée dans `TimelineView.swift` à `9b6303b` :

| Appel | Glyphe | Teinte | Libellé |
|---|---|---|---|
| `tache(.done)` | `checkmark.circle.fill` | fait | faite |
| `tache(.inProgress)` | `circle.lefthalf.filled` | enCours | en cours |
| `tache(.todo)` | `circle` | discret | à faire |
| `tache(.deferred)` | `arrow.down.right.circle` | discret | reportée |

*Écart constaté à l'exécution (06/12)* : le symbole d'origine n'existe pas dans les symboles du système ; remplacé par `arrow.down.right.circle`.

| `etape(.done)` | `checkmark` | fait | faite |
| `etape(.deferred)` | `arrow.turn.down.right` | discret | reportée |
| `etape(.next)` | `arrowtriangle.right.fill` | enCours | étape suivante |
| `etape(.todo)` | `circle` | discret | à faire |
| `attente`, au moins une question | `hand.raised.fill` (`WaitGlyph.hand`) | attente | t'attend (neuf) |
| `attente`, des relectures seules | `eyeglasses` (`WaitGlyph.glasses`) | attente | à relire (neuf) |
| `attente([])` | nil | | |
| `avertissement` | `exclamationmark.triangle.fill` | avertissement | avertissement (neuf) |
| `copie` | `arrow.triangle.branch` | discret | copie de travail (neuf) |

- Teintes : fait → `.green`, enCours → `.accentColor`, avertissement → `.orange`, attente → `.purple`, discret →
  `.secondary`.
- Les vues reprennent tels quels le dessin, la police et le cadre de `Node`, `StepIcon` et `TaskIcon` :
  - phase faite : `checkmark.circle.fill` en taille 19, palette blanc sur vert ;
  - phase en cours : anneau de fond `.secondary` à opacité 0,25 et arc `.accentColor`, trait 3 ;
  - phase à venir : cercle bordé `.secondary` à opacité 0,5, trait 1,5.
- `AnneauDAvancement` est l'anneau de la phase en cours, plein et vert quand la feuille est finie.
- La carte (`map`) de « aucune spec choisie » reste au Mac seul : l'iPhone n'a pas ce cas.
- Les libellés marqués « neuf » ne viennent pas du Mac, qui n'en pose pas sur ces glyphes.
- `BarreDAvancement` reprend `ProgressBar` : fond `.secondary` à opacité 0,2, vert quand la feuille est finie, accent
  sinon (lignes 124 et 178). `Rail.couleur(fait:)` rend le vert à opacité 0,7 pour un segment fait, `.secondary` à
  opacité 0,3 sinon (ligne 285).
- Une tâche dont toutes les cases sont reportées a le statut `.done` (`Progress.swift:15-17`) : `TaskIcon` et
  `SnapshotBuilder` la disent déjà « reportée » tous les deux, et le passage par `taskState` ne change aucun signe.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `everyTaskStateHasTheMacSign` et `everyStepStateHasTheMacSign` : chaque ligne du tableau, glyphe, teinte et
    libellé.
  - `aQuestionWinsOverAReview` : `[.review, .question]` donne la main ; `[.review]` les lunettes ; `[]` nil.
  - `theTintsAreTheChannelsOfTheSpec` : `Teinte.fait.couleur == .green`, et de même pour les cinq teintes.
  - `everyTintIsUsed` : chaque cas de `Teinte.allCases` sert dans au moins un signe du tableau.
  - `theSimpleWaitTextsMatchTheWaitOnes` (`WaitPresentationTests`) : pour une question et une relecture inventées,
    `waitHeadline(wait, now:)` égale `waitHeadline(kind:since:now:)`, et `waitGlyph([wait])` égale
    `waitGlyph(kinds:)` ; `now` vaut `since` plus 3 j, puis plus 20 min.
  - `theSnapshotStatesArePublicAndUnchanged` (`SnapshotBuilderTests`) : `taskState(total: 0, deferred: 2,
    status: .done)` rend `.deferred` ; les trois autres cas de `TaskStatus` ; les quatre cas de `stepState` ; les trois
    de `phaseState`.
- [x] **Étape 2 : lancer et voir rouge.** `swift test --filter "SignesTests|WaitPresentationTests|SnapshotBuilderTests"`
  (forme vérifiée le 03/12 avec deux suites). Le commit des tests porte les signatures vides qui les font compiler.
- [x] **Étape 3 : écrire `JalonsSignes`, les variantes et les conversions publiques.** Dans `Package.swift` :
  - la cible `JalonsSignes`, qui dépend de `JalonsCore` et de `JalonsSnapshot`, et le produit
    `.library(name: "JalonsSignes", targets: ["JalonsSignes"])` ;
  - la cible de test `JalonsSignesTests` ;
  - la cible `Jalons` dépend aussi de `JalonsSignes`.
- [x] **Étape 4 : la frise du Mac s'en sert.** `Node`, `StepIcon` et `TaskIcon` disparaissent de `TimelineView.swift`
  au profit des vues de `JalonsSignes`, appelées avec les conversions publiques. Les glyphes d'attente, de copie,
  d'échec et d'avertissement passent par `Signes`. Contrôle, relevé avant et après, résultat noté au registre (avant,
  le 06/12 : 12 lignes dans `TimelineView.swift` et 1 dans `MenuBarIcon.swift`) :
  `git grep -n -E '"(checkmark\.circle\.fill|circle\.lefthalf\.filled|arrow\.turn\.down\.right(\.circle)?|arrowtriangle\.right\.fill|arrow\.triangle\.branch|exclamationmark\.triangle\.fill|hand\.raised\.fill|eyeglasses)"' -- Sources/Jalons`
  ne rend plus rien (observation 0321 : pas de `\d` ni de `\s` dans un motif de `git grep`).
- [x] **Étape 5 : lancer et voir vert** : cinq bilans et les tests Python. Puis compilation de `JalonsSignes` pour iOS,
  masquée, code capturé : `xcodebuild -scheme JalonsSignes -destination 'generic/platform=iOS' -derivedDataPath build/dd-ios build`.
- [x] **Étape 6 : captures de la frise du Mac, avant et après.**
  - Recopier dans l'espace du plan `monter-demo.sh`
    (`.superpowers/sdd/2026-12-02-jalons-iphone-phase-2-attentes/demo/`). C'est la démo inventée de la phase 2 : un
    dépôt à quatre phases, une copie de travail et trois fiches (question sur la feuille entière, question sur un plan,
    relecture). Le chemin de l'app à capturer devient un argument.
  - Avant : la Jalons 0.6.0 installée. Ses sources égalent celles de `main` : `git diff --stat v0.6.0 main -- Sources Package.swift`
    est vide, vérifié le 06/12.
  - Après : `scripts/build-app.sh --sortie <dossier neuf> --identifiant io.github.djoko-cli.jalons.captures`, lancé
    dans la copie : il rend `Jalons-captures.app`, et son chemin sur la dernière ligne.
  - Chaque app capture deux fois la frise de la démo, en clair puis en sombre (`-appearance`). Elle tourne avec
    `-settingsSuite jalons.captures-phase4`, `-sessionsDir` sur les fiches de la démo, et `-noWatch` ; le domaine de
    réglages s'efface après.
  - La publication de chaque instance de capture est coupée : toute option de mise au point la coupe
    (`LaunchOptions.swift:42-44`, test `debugOptionsNeverPublish` de la phase 3).
  - `verifications/capture-mac/ecart-pixels.swift` mesure les écarts, sorties gardées dans l'espace du plan. L'écart
    entre les deux captures de l'avant est le bruit : 16 pixels épars sur une feuille inventée, mesuré le 06/12
    (`ecart-e-f.txt` ; deux passages d'un même binaire ne donnent pas le même fichier). Seuil : trois fois le bruit
    remesuré sur la démo, et au moins 20 pixels. Au-delà, la région se regarde et s'explique. Le relecteur lit les
    images côte à côte.
- [x] **Étape 7 : mutations** :
  - M1, `tache(.inProgress)` prend `circle` → `everyTaskStateHasTheMacSign` échoue ;
  - M2, `attente` rend les lunettes quand une question est mêlée → `aQuestionWinsOverAReview` échoue ;
  - M3, `Teinte.attente` devient `.blue` → `theTintsAreTheChannelsOfTheSpec` échoue ;
  - M4, `waitHeadline(kind:)` dit « À relire » pour une question → `theSimpleWaitTextsMatchTheWaitOnes` échoue ;
  - M5, `taskState` perd le cas « toutes reportées » → `theSnapshotStatesArePublicAndUnchanged` échoue.
- [x] **Étape 8 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : relire le tableau contre `TimelineView.swift` de `main`, ligne à ligne ; lire les captures côte
à côte ; vérifier que la cible `Jalons` n'a plus de glyphe codé en dur pour un état que l'iPhone montre aussi.

### Tâche 3 : l'état de la zone et la liste (`JalonsLecture`)

**Fichiers :**
- Créer :
  - `Sources/JalonsLecture/EtatZone.swift`, `Sources/JalonsLecture/Liste.swift`, `Sources/JalonsLecture/Pied.swift` ;
  - `Tests/JalonsLectureTests/Temoins.swift` (enregistrements et instantanés inventés) ;
  - `Tests/JalonsLectureTests/EtatZoneTests.swift`, `Tests/JalonsLectureTests/ListeTests.swift`.
- Modifier : `Package.swift` (cible `JalonsLecture`, qui dépend de `JalonsSnapshot` et de `JalonsCore` ; cible de test
  `JalonsLectureTests`).

**Interfaces :**
- Consomme : `RoadmapSnapshot.decode(_:recordFormat:)`, `Wording.waitAge(since:now:)`,
  `Presentation.waitHeadline(kind:since:now:)` (Tâche 2).
- Produit :

```swift
public struct FeuilleLue: Codable, Sendable, Equatable {
    public var nom: String; public var format: Int; public var instantane: Data; public var mac: String; public var publieLe: Date
}
public struct AttenteLue: Codable, Sendable, Equatable {
    public var nom: String; public var feuille: String; public var titreFeuille: String; public var question: String
    public var depuis: Date; public var mac: String
}
public enum EnregistrementZone: Codable, Sendable, Equatable { case feuille(FeuilleLue), attente(AttenteLue) }
public struct EtatZone: Codable, Sendable, Equatable {
    public private(set) var feuilles: [String: FeuilleLue]   // par nom d'enregistrement
    public private(set) var attentes: [String: AttenteLue]
    public init()
    public mutating func appliquer(modifies: [EnregistrementZone], supprimes: [String])
    public mutating func vider()
}
public enum Lien: Sendable, Equatable { case jamaisLu, lu(Date), injoignable(depuis: Date), compteAbsent, zoneAbsente }
public enum RaisonVide: Sendable, Equatable { case premiereLecture, compteAbsent, injoignable, rienPublie }
public struct Pied: Sendable, Equatable { public var texte: String; public var avertit: Bool }
public enum ContenuLigne: Sendable, Equatable {
    case lisible(resume: String, avancement: Double, finie: Bool, attend: Bool)
    case echec(String, attend: Bool)
    case formatPlusRecent(Int)
    case illisible
}
public struct LigneFeuille: Sendable, Equatable, Identifiable {
    public var id: String          // nom de l'enregistrement : c'est par lui qu'une frise s'ouvre (I6)
    public var titre: String
    public var contenu: ContenuLigne
    public var ouvrable: Bool      // vrai pour .lisible et .echec
    public var publieLe: Date
}
public struct GroupeMac: Sendable, Equatable { public var mac: String; public var lignes: [LigneFeuille]; public var pied: Pied }
public struct AttenteSansFrise: Sendable, Equatable, Identifiable {
    public var id: String; public var titreFeuille: String; public var enTete: String; public var question: String
}
public struct Liste: Sendable, Equatable {
    public var groupes: [GroupeMac]
    public var deuxMac: Bool
    public var attentesSansFrise: [AttenteSansFrise]
    public var sessionsIllisibles: Bool
    public var vide: RaisonVide?
    public var pied: Pied
}
public enum Lecture {
    public static let seuilAncienne: TimeInterval = 3_600
    public static func liste(_ etat: EtatZone, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> Liste
    public static func pied(publieLe: Date?, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> Pied
}
```

Règles :
- Contenu d'une ligne, par `RoadmapSnapshot.decode(instantane, recordFormat: format)` :
  - `newerFormat(n)` → `.formatPlusRecent(n)` ; `unreadable` → `.illisible` ;
  - `failure` non nil → `.echec(failure, attend:)`, avec `attend` calculé comme pour une feuille lisible : l'instantané
    d'une feuille en échec porte ses attentes et son renvoi (`SnapshotBuilder.swift:97-98`) ;
  - sinon `.lisible(resume: summary, avancement: progress, finie:, attend:)`, avec `finie` vrai quand
    `!phases.isEmpty` et toutes les phases sont `done`, comme `Roadmap.isFinished` (`Progress.swift:121`).
- `attend` : les `waits` de la feuille ne sont pas vides, ou un plan d'une de ses phases a des `waits`. Le renvoi
  (`pointer`) n'allume pas la pastille : la feuille visée porte déjà ces attentes.
- Titre : celui de l'instantané. Sans instantané lisible, le `title` lu à part dans le JSON s'il s'y trouve (lecture
  tolérante d'une seule clé), sinon « Feuille illisible ».
- Ordre : par Mac, le groupe à la publication la plus récente d'abord. Dans un groupe : `rank` croissant, puis le titre ;
  les lignes sans instantané lisible viennent à la fin, par nom d'enregistrement.
- Une attente est sans frise quand son champ `feuille` ne nomme aucune feuille de l'état, ou une feuille dont le
  contenu est `.formatPlusRecent` ou `.illisible`. Son `enTete` vaut
  `Presentation.waitHeadline(kind: .question, since: depuis, now: maintenant)`.
- `sessionsIllisibles` : un instantané lisible dit `sessions == .incomplete`.
- `vide` : nil dès qu'il y a une ligne ou une attente sans frise. Sinon, selon `lien` : `.jamaisLu` donne
  `.premiereLecture`, `.compteAbsent` donne `.compteAbsent`, `.injoignable` donne `.injoignable`, `.lu` et `.zoneAbsente`
  donnent `.rienPublie`.
- Pied (P3), sur `publieLe`, la publication la plus récente des feuilles de la liste ou du groupe, lisibles ou non :
  - même jour que `maintenant` dans `fuseau` : « Mis à jour par le Mac à 16:05 » ; un autre jour : « Mis à jour par le
    Mac le 4 déc. à 16:05 » ;
  - plus de `seuilAncienne` écoulé : « Le Mac n'a rien publié \(Wording.waitAge(since:now:)), dernière publication à
    14:05 » (ou « le 4 déc. à 16:05 »), et `avertit` ;
  - une heure dans le futur n'est jamais ancienne ;
  - `lien` `.injoignable` : « · iCloud injoignable » s'ajoute, et `avertit` ; `.compteAbsent` : « · compte iCloud
    absent » s'ajoute, et `avertit` ;
  - sans feuille, texte vide : l'état vide parle. Une liste qui n'a que des attentes sans frise, et aucune feuille,
    porte « Aucune feuille publiée par le Mac », et `avertit` ;
  - la locale est `fr_FR`, fixée par la fonction.

- [x] **Étape 1 : écrire les tests, en rouge.** Fuseau `Asia/Tokyo`, dates construites par composants dans ce fuseau.
  - `applyingModificationsAndDeletionsKeepsTheZone` : une feuille A et une attente W ajoutées ; puis A modifiée
    (`publieLe` plus récent) et W supprimée. L'état garde A modifiée, et plus aucune attente.
  - `aDeletionOfAnUnknownNameChangesNothing`, `theStateSurvivesItsCodableRoundTrip`.
  - `thePrincipalComesFirstThenTheMenuOrder` : des rangs 2, 0 et 1 sortent dans l'ordre 0, 1, 2.
  - `aLineSaysTheMacSummaryAndProgress` : `resume` égale `summary`, `avancement` égale `progress`.
  - `aWaitingPlanLightsThePurpleDot` : attente d'un plan, attente de la feuille, renvoi seul, rien ; `attend` vaut
    vrai, vrai, faux, faux.
  - `aFinishedRoadmapIsFinished`.
  - `aFailedRoadmapShowsItsFailureNotZero` : `failure` « Spec illisible (inventé) » donne `.echec`, jamais `.lisible` ;
    avec une attente de feuille, `attend` est vrai, et la ligne est `ouvrable`.
  - `aNewerFormatAsksToUpdateTheApp` : un enregistrement au format 2 donne `.formatPlusRecent(2)` ; un JSON à
    `"format":2` sous un enregistrement au format 1 aussi.
  - `anUnreadableSnapshotIsSaid` : `{}` donne `.illisible` et le titre « Feuille illisible » ; un JSON illisible qui
    porte `"title":"Titre inventé"` garde ce titre.
  - `twoMacsAreGroupedAndSaid` : deux Mac donnent `deuxMac` vrai et deux groupes ; un seul donne faux et un groupe.
  - `twoMacsWithTheSameKeyStayApart` : deux Mac publient la même clé ; chaque groupe garde sa ligne, et les deux lignes
    ont des noms d'enregistrement distincts.
  - `aWaitWithoutAReadableRoadmapIsListed` : une attente est listée quand sa feuille manque, est au format plus récent
    ou est illisible ; une attente dont la feuille se lit ne l'est pas.
  - `onlyWaitsAndNoRoadmapSaysNoRoadmap` : des attentes sans aucune feuille donnent le pied « Aucune feuille publiée par
    le Mac », qui avertit.
  - `everyEmptyReasonHasItsOwnState` : la matrice des cinq cas de `Lien`, état vide ou non, donne les quatre raisons, et
    nil dès qu'une ligne existe.
  - `aPublicationOlderThanAnHourIsAWarning` : publiée à 16:05, il est 17:06 : « Le Mac n'a rien publié depuis 1 h,
    dernière publication à 16:05 », `avertit`. À 17:04 : « Mis à jour par le Mac à 16:05 », sans avertissement.
  - `aPublicationInTheFutureIsFresh` : publiée à 19:10, il est 17:05 : « Mis à jour par le Mac à 19:10 », sans
    avertissement. L'avance dépasse le seuil : un écart pris en valeur absolue la rendrait ancienne.
  - `justAfterMidnightSaysTheDay` : publiée le 05/12 à 23:55, il est 00:10 le 06/12 : « Mis à jour par le Mac le 5 déc.
    à 23:55 », sans avertissement.
  - `unreachableAndMissingAccountAreSaidInOrange` : `.injoignable` termine le texte par « · iCloud injoignable »,
    `.compteAbsent` par « · compte iCloud absent », et les deux avertissent.
  - `incompleteSessionsAreSaidOnTheList`.
- [x] **Étape 2 : lancer et voir rouge** (`swift test --filter JalonsLectureTests`, même forme que le filtre vérifié le
  06/12), puis le commit des tests et des signatures vides : six bilans, le neuf en échec.
- [x] **Étape 3 : écrire `EtatZone`, `Liste` et `Pied`.**
- [x] **Étape 4 : lancer et voir vert** : six bilans, et les tests Python.
- [x] **Étape 5 : mutations**, une par exigence :
  - M1, ordre des rangs inversé → `thePrincipalComesFirst…` ;
  - M2, `attend` ignore les attentes de plan → `aWaitingPlan…` ;
  - M3, le renvoi allume la pastille → `aWaitingPlan…` ;
  - M4, une feuille en échec sort `.lisible` → `aFailedRoadmap…` ;
  - M5, `newerFormat` sort `.illisible` → `aNewerFormat…` ;
  - M6, le format du JSON n'est pas lu, seul celui de l'enregistrement (mutant posé dans
    `Sources/JalonsSnapshot/RoadmapSnapshot.swift`, puis défait) → `aNewerFormat…` ;
  - M7, deux Mac fondus en un groupe → `twoMacs…` ;
  - M8, les attentes sans feuille jetées → `aWaitWithout…` ;
  - M9, compte absent rendu `.injoignable` → `everyEmptyReason…` ;
  - M10, seuil de 7 200 s → `aPublicationOlder…` ;
  - M11, une heure future comptée en valeur absolue → `aPublicationInTheFuture…` ;
  - M12, le suffixe « iCloud injoignable » perdu → `unreachableAndMissing…` ;
  - M13, `sessionsIllisibles` toujours faux → `incompleteSessions…` ;
  - M14, le pied ignore `fuseau` et prend `.current` → `justAfterMidnightSaysTheDay` ;
  - M15, une feuille en échec perd sa pastille → `aFailedRoadmapShowsItsFailureNotZero` ;
  - M16, les attentes d'une feuille illisible jetées → `aWaitWithoutAReadableRoadmapIsListed`.
- [x] **Étape 6 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : vérifier chaque texte attendu contre P1 à P5 et contre une sortie réelle des formats de date ;
vérifier que chaque cas de `Lien` et de `ContenuLigne` a son test.

### Tâche 4 : le lecteur, le cache et le modèle (`JalonsLecture`)

**Fichiers :**
- Créer :
  - `Sources/JalonsLecture/SourceZone.swift`, `Sources/JalonsLecture/CacheZone.swift`,
    `Sources/JalonsLecture/ModeleZone.swift` ;
  - `Tests/JalonsLectureTests/SourceFactice.swift`, `Tests/JalonsLectureTests/CacheZoneTests.swift`,
    `Tests/JalonsLectureTests/ModeleZoneTests.swift`.

**Interfaces :**
- Consomme : `EtatZone`, `Lien`, `Liste`, `Lecture` (Tâche 3).
- Produit :

```swift
public struct PageZone: Sendable, Equatable {
    public var modifies: [EnregistrementZone]; public var supprimes: [String]; public var ignores: Int
    public var jeton: Data; public var encore: Bool
}
public enum ErreurLecture: Error, Sendable, Equatable { case jetonPerime, zoneAbsente, compteAbsent, passagere(String), definitive(String) }
/// Ne lève que des `ErreurLecture`.
public protocol SourceZone: Sendable {
    func changements(depuis jeton: Data?) async throws -> PageZone
    func abonner() async throws -> String     // compte rendu pour le journal, sans titre ni question
}
public struct CacheZone: Codable, Sendable, Equatable {
    public static let versionActuelle = 1
    public var version: Int; public var etat: EtatZone; public var jeton: Data?; public var luLe: Date?
}
public enum ErreurCache: Error, Sendable, Equatable { case absent, illisible, autreVersion(Int) }
public enum FichierCache {
    public static func lire(_ url: URL) -> Result<CacheZone, ErreurCache>
    public static func ecrire(_ cache: CacheZone, vers url: URL) throws     // écriture atomique
}
public enum RaisonLecture: String, Sendable { case lancement, premierPlan, notification }
public enum ResultatLecture: Sendable, Equatable { case changee, inchangee, echec }
@MainActor @Observable public final class ModeleZone {
    public private(set) var liste: Liste
    public private(set) var lien: Lien
    public var surPublication: ((Liste) -> Void)?   // pour les tests : chaque liste publiée
    public init(source: any SourceZone, fichierCache: URL?, journal: @escaping @Sendable (String, String) -> Void,
                horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current)
    public func demarrer() async          // cache, puis lecture, puis abonnement
    /// Rend la main quand la lecture qui couvre la demande est finie, cache écrit.
    public func rafraichir(_ raison: RaisonLecture) async -> ResultatLecture
    public func recalculer()              // republie la liste depuis l'état, à l'heure de l'horloge ; aucune lecture
    public var etat: EtatZone { get }     // pour la frise (Tâche 7)
}
```

Règles :
- `demarrer` lit le cache dans la section gardée : une demande qui arrive avant attend la fin de ce chargement. Si le
  cache est lisible, la liste qu'il donne est publiée, avec `lien` = `.lu(luLe)`. Puis `rafraichir(.lancement)`, puis
  `abonner()`, dont l'échec s'écrit au journal sans rien bloquer.
- Une seule lecture à la fois. Un `rafraichir` pendant une lecture marque « encore une » : une seule lecture de plus
  suit, quel que soit le nombre de demandes. Chaque appel rend la main quand la lecture qui couvre sa demande est finie,
  avec `.changee`, `.inchangee` ou `.echec`.
- Une lecture travaille sur une copie : un `EtatZone` neuf quand elle part de nil, une copie de l'état sinon. Elle
  appelle `changements(depuis:)` tant que `encore` est vrai, applique chaque page à la copie, et ne remplace l'état et le
  jeton qu'à la dernière page. En cas d'échec, l'ancien état et l'ancien jeton restent : une lecture partie de nil ne
  garde jamais un enregistrement qu'elle n'a pas rendu.
- `jetonPerime` : la lecture recommence aussitôt depuis nil, dans le même appel. Rien n'est publié avant la fin :
  l'écran ne passe jamais par une liste vide, et si cette relecture échoue, l'ancien état reste affiché, avec « iCloud
  injoignable ».
- `zoneAbsente` : l'état est vidé, le jeton passe à nil, `lien` = `.zoneAbsente`, et le cache est écrit.
- `compteAbsent` : état et jeton gardés, `lien` = `.compteAbsent`.
- `passagere` et `definitive` : état et jeton gardés, `lien` = `.injoignable(depuis:)`, à l'heure du premier échec de la
  série.
- Après une lecture réussie : `lien` = `.lu(maintenant)` ; le cache est écrit si l'état ou le jeton ont changé ; la
  liste est publiée.
- `recalculer()` republie la liste depuis l'état en mémoire, à l'heure de `horloge()`, sans appel à la source. L'app
  l'appelle chaque minute au premier plan (P3).
- Journal, liste fermée côté modèle :
  - `cache` (lu et compte, absent, illisible, autre version) ;
  - `lecture` (raison, pages, modifiés, supprimés, ignorés, feuilles, attentes, durée en ms) ;
  - `echec` (raison, erreur) et `abonnement` (compte rendu ou erreur) ;
  - `rendu` (`source=depart|cache|icloud|horloge`, `lignes=N`, `vide=<raison>` ou `-`, `change=oui|non`), à chaque
    publication de la liste : au départ, après chaque lecture (même sans changement), et après un recalcul de
    l'horloge qui change la liste.

- [x] **Étape 1 : écrire les tests, en rouge.** La source factice joue une suite de pages et d'erreurs, compte ses appels
  et ses appels en vol, et peut retenir un appel derrière une porte que le test ouvre.
  - `aFirstReadAppliesEveryPageAndKeepsTheLastToken` : deux pages ; l'état porte les deux, et le cache le jeton de la
    seconde.
  - `anExpiredTokenRereadsEverythingWithoutAnEmptyList` : cache [A] ; la source lève `jetonPerime`, puis rend A modifiée
    depuis nil. Aucune liste reçue par `surPublication` n'est vide ; l'état final est [A modifiée].
  - `anExpiredTokenThenAFailureKeepsTheCachedList` : cache [A] ; `jetonPerime`, puis la relecture depuis nil échoue à sa
    deuxième page. La liste garde A, le jeton reste celui du cache, et le pied porte « iCloud injoignable ».
  - `aReadFromNilDropsTheRecordsItDoesNotReturn` : cache [A, W] sans jeton ; la lecture depuis nil ne rend que A ; W
    n'est plus dans l'état.
  - `aMissingZoneEmptiesAndSaysNothingPublished`.
  - `aFailedReadKeepsTheCachedStateAndSaysUnreachable` : cache [A], erreur passagère ; la liste garde A et le pied
    porte « iCloud injoignable ».
  - `aMissingAccountKeepsTheCacheAndSaysIt` : avec un cache, les lignes restent ; sans cache, `vide` vaut
    `.compteAbsent`.
  - `aWakeDuringAReadGivesOneMoreReadAfterIt` : la porte retient la première lecture ; trois
    `rafraichir(.notification)` partent pendant, chacun dans sa `Task`. Après ouverture : deux lectures en tout, jamais
    plus d'une en vol ; aucun des trois appels ne rend la main avant la fin de la seconde lecture.
  - `aWakeBeforeTheCacheIsLoadedIsServedAfterIt` : un `rafraichir` lancé avant la fin du chargement du cache ne lit
    qu'après lui, et sa lecture part du jeton du cache, jamais d'un état vide.
  - `theCacheIsShownBeforeTheFirstRead` : cache [A], porte fermée ; pendant `demarrer()`, la liste porte déjà A.
  - `theListAgesWithTheClockWithoutReading` : l'horloge avance de 61 min ; `recalculer()` fait passer le pied en
    avertissement, sans appel à la source.
  - `everyPublicationWritesARenduLine` : un départ sans cache, une lecture qui change, une lecture sans changement, un
    recalcul qui change ; quatre lignes `rendu`, aux sources `depart`, `icloud` (`change=oui`), `icloud`
    (`change=non`) et `horloge`.
  - `anUnreadableCacheIsIgnoredAndSaid` et `aCacheOfAnotherVersionIsIgnored`.
  - `theCacheIsWrittenAtomicallyAndReadBack`.
  - `theJournalNeverCarriesATitleOrAQuestion` : après la lecture d'un instantané titré « Titre inventé ZQX » et d'une
    attente à la question « Question inventée ZQX », aucune ligne du journal ne contient « ZQX ». L'assertion ne
    recopie pas la valeur cherchée (tests-djoko, règle 8).
  - `aFailedSubscriptionBlocksNothing`.
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `SourceZone`, `CacheZone` et `ModeleZone`.**
- [x] **Étape 4 : lancer et voir vert** : six bilans, et les tests Python.
- [x] **Étape 5 : mutations** :
  - M1, le jeton de la première page gardé → `aFirstRead…` ;
  - M2, une liste publiée après le vidage du jeton périmé → `anExpiredToken…` ;
  - M3, `zoneAbsente` traitée en erreur passagère → `aMissingZone…` ;
  - M4, une erreur passagère vide l'état → `aFailedRead…` ;
  - M5, le compte absent vide l'état → `aMissingAccount…` ;
  - M6, sans « encore une » → `aWake…` (une seule lecture) ;
  - M7, sans garde de lecture unique → `aWake…` (deux en vol) ;
  - M8, le cache publié après la lecture → `theCacheIsShown…` ;
  - M9, un titre au journal → `theJournalNever…` ;
  - M10, l'échec de l'abonnement interrompt `demarrer` → `aFailedSubscription…` ;
  - M11, une relecture interrompue publie son état partiel → `anExpiredTokenThenAFailure…` ;
  - M12, une lecture partie de nil se fusionne à l'état gardé → `aReadFromNil…` ;
  - M13, le cache se charge hors de la section gardée → `aWakeBeforeTheCache…` ;
  - M14, `recalculer` ne fait rien → `theListAges…` ;
  - M15, `rafraichir` rend la main avant la lecture qui le sert → `aWake…` ;
  - M16, aucun `rendu` après une lecture sans changement → `everyPublicationWrites…`.
- [x] **Étape 6 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : lister toutes les sorties de `rafraichir` (chaque cas de `ErreurLecture`, réussite, page
partielle) et dire, pour chacune, ce que deviennent l'état, le jeton, `lien` et le cache (verification-djoko, règle 3).

### Tâche 5 : l'adaptateur CloudKit et l'abonnement (`JalonsLecture`)

**Fichiers :**
- Créer : `Sources/JalonsLecture/CloudKitSourceZone.swift`, `Tests/JalonsLectureTests/CloudKitSourceZoneTests.swift`.
- Modèle : `Sources/Jalons/CloudKitStore.swift` (lecture de la zone, ligne 42 ; champs, lignes 105 à 133).

**Interfaces :**
- Consomme : `SourceZone`, `PageZone`, `ErreurLecture` (Tâche 4) ; `EnregistrementZone` (Tâche 3) ; `CloudSchema`.
- Produit :

```swift
public final class CloudKitSourceZone: SourceZone {
    public static let abonnementID = "jalons-zone"
    public init()   // crée le CKContainer et garde sa base dans une constante : seulement en marche normale
    public func changements(depuis jeton: Data?) async throws -> PageZone
    public func abonner() async throws -> String
    public static func enregistrement(_ record: CKRecord) -> EnregistrementZone?
    public static func erreur(_ error: any Error) -> ErreurLecture
    public static func abonnement() -> CKRecordZoneSubscription
    public static func compteRendu(saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String
    public static func jeton(_ donnees: Data?) throws -> CKServerChangeToken?   // illisible : ErreurLecture.jetonPerime
    public static func donnees(_ jeton: CKServerChangeToken) -> Data?
}
```

Règles :
- `changements` appelle `privateCloudDatabase.recordZoneChanges(inZoneWith: CKRecordZone.ID(zoneName: CloudSchema.zone,
  ownerName: CKCurrentUserDefaultName), since: jeton(…))`. L'API est vérifiée le 06/12 dans l'interface Swift de CloudKit
  du SDK iOS 27.2, et le Mac l'emploie déjà. Chaque modification réussie passe par `enregistrement` ; une modification
  rendue nil compte dans `ignores`, car relire ne changera pas sa forme. Une modification en échec fait échouer la page
  (`.passagere("enregistrement en échec")`), comme le Mac (`CloudKitStore.swift:46`) : le jeton n'avance pas, et le
  changement n'est pas perdu. Les suppressions donnent leurs noms. Toute erreur passe par `erreur`. Un jeton que
  `donnees` ne sait pas archiver donne `.definitive("jeton non archivable")`.
- `enregistrement` : le type `Feuille` avec ses quatre champs donne `.feuille`, avec `format` lu en `Int64` ou `Int`.
  Le type `Attente` avec ses cinq champs donne `.attente`. Un champ absent ou d'un autre type, ou un autre type
  d'enregistrement, donne nil. Les noms viennent de `CloudSchema`, jamais écrits en dur.
- `erreur`, codes vérifiés le 06/12 dans `CKError.h` du SDK iOS 27.2 :
  - 21 `changeTokenExpired` → `.jetonPerime` ;
  - 26 `zoneNotFound` et 28 `userDeletedZone` → `.zoneAbsente` ;
  - 9 `notAuthenticated` → `.compteAbsent` ;
  - 3, 4, 6, 7, 23 et 36 → `.passagere("CKError <code>")` ;
  - 2 `partialFailure` → `.zoneAbsente` si toutes ses erreurs par élément sont 26 ou 28, sinon `.passagere` ;
  - tout autre code → `.definitive("CKError <code>")` ; une erreur hors CloudKit → `.definitive(<nom du type>)`.
- `abonnement` : `CKRecordZoneSubscription(zoneID: <zone Jalons>, subscriptionID: abonnementID)`, avec une
  `notificationInfo` à `shouldSendContentAvailable = true`, sans titre, sans texte et sans son.
- `abonner` enregistre `abonnement()` par `modifySubscriptions(saving:deleting:)`, qui rend un résultat par élément
  (interface du SDK iOS 27.2, ligne 625), puis lit `allSubscriptions()`. `compteRendu` lit `saveResults[abonnementID]` :
  un échec lève son erreur, telle quelle ; une réussite rend « jalons-zone enregistré ; abonnements : <identifiant>
  (<type>), … », identifiants et types seulement. Un refus de Production remonte ainsi au journal : c'est le signal de
  la recette du banc. Le message attendu, relevé en phase 1,
  est « attempting to create a subscription in a production container ».
- `jeton` lit par `NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from:)` : nil pour nil, et
  `ErreurLecture.jetonPerime` pour des données illisibles, ce qui mène à une relecture depuis nil (Tâche 4). `donnees`
  écrit par `NSKeyedArchiver.archivedData(withRootObject:requiringSecureCoding: true)` ; `CKServerChangeToken` est
  `NSSecureCoding` (`CKServerChangeToken.h:48`).

- *Écart constaté à l'exécution (06/12)* : les textes d'erreur et le compte rendu suivent la forme `clé=valeur` du filtre du journal (correction 1 de la Tâche 4) ; le refus de Production se lit au journal par le mot `refus=production`, jamais par le message du serveur.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `aFeuilleRecordBecomesAFeuille`, `anAttenteRecordBecomesAnAttente`.
  - `aRecordMissingAFieldIsIgnored` : pour chacun des neuf champs, l'enregistrement privé de ce seul champ rend nil.
  - `aFieldOfAnotherTypeIsIgnored` : un `publieLe` en texte rend nil. `anUnknownTypeIsIgnored`.
  - `theErrorsAreClassified` : un tableau code → classe, pour chaque code de la règle, un code hors liste (10
    `permissionFailure`) et une erreur hors CloudKit.
  - `aPartialFailureOfMissingZonesIsAMissingZone` :
    `CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [<id>: CKError(.zoneNotFound)]])` donne
    `.zoneAbsente` ; avec une erreur 4 parmi elles, `.passagere`.
  - `theSubscriptionIsSilentOnTheJalonsZone` : `abonnement()` vise la zone « Jalons », sous l'identifiant
    « jalons-zone », avec `shouldSendContentAvailable` vrai ; `title`, `alertBody` et `soundName` sont nil.
  - `garbageTokenDataIsAnExpiredToken` : `jeton(nil)` rend nil ; `jeton(Data("x".utf8))` lève `.jetonPerime`, sans
    plantage.
  - `aRefusedSubscriptionIsAnError` : `compteRendu` sur `[jalons-zone: .failure(CKError(.permissionFailure))]` lève
    cette erreur. `anAcceptedSubscriptionIsReported` : sur une réussite, il rend « jalons-zone enregistré ; … ».
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `CloudKitSourceZone`.**
- [x] **Étape 4 : lancer et voir vert** : six bilans, et les tests Python. Puis
  `git grep -n 'CKContainer' -- Tests/JalonsLectureTests` ne rend rien. Hors de ce dossier, deux lignes de
  `Tests/JalonsAppTests` citent `CKContainer` dans un commentaire qui rappelle la règle (relevé le 06/12).
- [x] **Étape 5 : mutations** :
  - M1, `publieLe` lu sous une autre clé → `aFeuilleRecord…` ;
  - M2, un champ absent remplacé par une valeur par défaut → `aRecordMissingAField…` ;
  - M3, `changeTokenExpired` classé passager → `theErrorsAreClassified` ;
  - M4, `partialFailure` toujours passager → `aPartialFailure…` ;
  - M5, un abonnement visible (`alertBody` posé) → `theSubscriptionIsSilent…` ;
  - M6, un refus par élément rendu comme une réussite → `aRefusedSubscriptionIsAnError` ;
  - M7, des données de jeton illisibles rendues nil → `garbageTokenDataIsAnExpiredToken`.
- [x] **Étape 6 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : comparer chaque nom et chaque type de champ à `CloudSchema` et à `CloudKitStore.record(for:)` du
Mac.

### Tâche 6 : le projet iOS et l'app

**Fichiers :**
- Créer :
  - `iPhone/project.yml`, `iPhone/Config/Signing.xcconfig` ;
  - `iPhone/Jalons/JalonsiPhoneApp.swift`, `iPhone/Jalons/Journal.swift`, `iPhone/Jalons/Composition.swift`,
    `iPhone/Jalons/SourceFixture.swift`, `iPhone/Jalons/Fixtures.swift` ;
  - `iPhone/verifier.sh`, `iPhone/captures.sh`, `iPhone/construire.sh`, `iPhone/lire-capture.swift`.
- Modifier : `Package.swift` (produit `.library(name: "JalonsLecture", targets: ["JalonsLecture"])`), `.gitignore`,
  `README.md`.
- Modèles, recopiés par différence (observation 0296) :
  - le témoin de la phase 1, `.superpowers/wt-essai-icloud/iPhone/` : `project.yml`, `Config/Signing.xcconfig`,
    `construire.sh`, `Temoin/Journal.swift`, `Temoin/TemoinApp.swift` ;
  - les témoins du rédacteur : `verifications/temoin-ios/temoin.sh`, `temoin-simulateur.sh` et `temoin-conteneur.sh`,
    et `verifications/lire-capture.swift`.

**Interfaces :**
- Consomme : `ModeleZone`, `SourceZone`, `CloudKitSourceZone`, `Liste` et `Lecture` (Tâches 3 à 5).
- Produit :
  - la cible `JalonsiPhone`, d'identifiant `io.github.djoko-cli.jalons.iphone`, au nom affiché « Jalons » ;
  - `Journal.partage.ecrire(_ evenement: String, _ details: String)`, avec la liste fermée d'événements `lancement`,
    `cache`, `lecture`, `echec`, `abonnement`, `push-enregistre`, `push-echec`, `reveil`, `premier-plan` et `rendu` ;
  - les arguments de lancement `-fixture <nom>` et `-ouvrir <nom d'enregistrement>` ;
  - `verifier.sh`, `captures.sh <dossier neuf> [scénario…]` et `construire.sh [--development] [--sans-installer]`.

`project.yml`, par différence avec celui du témoin :
- `name: JalonsiPhone` ; `packages: { Jalons: { path: .. } }` ; la cible `JalonsiPhone`, avec les sources `Jalons` et
  `../Ressources/AppIcon.icon`, dépend des produits `JalonsSnapshot`, `JalonsCore`, `JalonsSignes` et `JalonsLecture` ;
- `CFBundleDisplayName: Jalons` ; `MARKETING_VERSION: "0.1.0"` ;
- `com.apple.developer.icloud-container-environment: ${JALONS_ENVIRONNEMENT_CLOUDKIT}`. XcodeGen y met la variable
  d'environnement, et laisse le texte brut quand elle manque (vérifié le 06/12). Chaque script la pose (`Production` par
  défaut, `Development` avec `--development`), puis relit la valeur des droits générés par `/usr/libexec/PlistBuddy`.
- Les fichiers générés (`iPhone/Jalons/Info.plist`, `iPhone/Jalons/Jalons.entitlements`) sont ignorés par git, comme
  `iPhone/Config/Local.xcconfig`, `iPhone/build/` et `iPhone/*.xcodeproj/`.

L'app :
- `JalonsiPhoneApp` porte le délégué d'app (modèle : `TemoinApp.swift`) :
  - au lancement : `lancement` au journal, `registerForRemoteNotifications()`, puis `modele.demarrer()` ;
  - `didReceiveRemoteNotification` : `reveil`, puis `modele.rafraichir(.notification)` sous un délai de 25 s ; le
    gestionnaire de fin reçoit `.newData` pour `.changee`, `.noData` pour `.inchangee`, `.failed` pour `.echec` ou au
    bout du délai ;
  - chaque passage à `.active`, le premier compris (l'app a pu naître en arrière-plan, par une notification ou un
    préchauffage d'iOS) : `premier-plan`, puis `rafraichir(.premierPlan)` ; le garde de lecture unique absorbe un
    doublon ;
  - au premier plan, une minuterie appelle `modele.recalculer()` chaque minute ; elle s'arrête en arrière-plan.
- `Composition` : avec `-fixture <nom>`, la source `SourceFixture` (enregistrements de `Fixtures.swift`, aucun
  `CKContainer`, abonnement « fixture »). Un scénario qui part d'un état connu (`injoignable`, `ancienne`) l'écrit
  d'abord dans un cache neuf, sous `FileManager.default.temporaryDirectory`, au nom propre au lancement, et le passe à
  `ModeleZone`. Sans `-fixture` : `CloudKitSourceZone` et le cache du groupe d'apps.
- `Journal` (modèle : `Temoin/Journal.swift`) écrit dans `Library/jalons.log` du groupe, ou de l'app quand le groupe
  manque ; en mode `-fixture`, toujours dans `Library/` de l'app, où `captures.sh` le lit. Une ligne :
  `<heure locale ISO 8601, ms> | <événement> | <détails>`. Au-delà de 1 000 000 octets, il passe à
  `jalons.log.1`.
- `Fixtures.swift` porte des enregistrements inventés, aux dates relatives à maintenant (tests-djoko, règle 17), un
  scénario par état. La source factice d'un scénario peut lever l'erreur qui le fait naître.
  - `complet` : cinq feuilles (finie ; en cours avec attentes de plan, de feuille et renvoi ; en échec ; format plus
    récent ; illisible), une attente sans feuille, un instantané `incomplete` ;
  - `deux-mac` (deux Mac, dont deux feuilles à la même clé), `ancienne` (publiée il y a 2 h), `injoignable` (un cache
    de trois feuilles, puis une lecture en échec passager) ;
  - `vide-premiere-lecture` (la première lecture retenue bien au-delà de la capture), `vide-compte`, `vide-injoignable`,
    `vide-rien`.
- Écran provisoire, remplacé à la Tâche 7 : les titres de la liste, le texte de la raison du vide (P4) et le pied.

Scripts :
- `verifier.sh` : `JALONS_ENVIRONNEMENT_CLOUDKIT=Production xcodegen --quiet`, contrôle des droits générés, puis
  compilation pour `generic/platform=iOS Simulator` avec `CODE_SIGNING_ALLOWED=NO` et `-derivedDataPath build`. La sortie
  va dans `build/verifier.log`, le code est capturé, le bilan masqué (forme vérifiée le 06/12 :
  `temoin-simulateur.sh`).
- `captures.sh` :
  - refuse si un simulateur est déjà démarré ; lance `verifier.sh` ; démarre l'iPhone 17 en iOS 27.0 ; installe l'app ;
  - pour chaque scénario : lance avec `-fixture` (et `-ouvrir` pour une frise), attend 4 s, capture
    (`xcrun simctl io <appareil> screenshot`) ;
  - vérifie que l'app tourne encore : `xcrun simctl terminate` rend 0, et 3 pour une app arrêtée (vérifié le 06/12) ;
  - vérifie que son journal porte un `rendu`, avec `vide=` pour un scénario vide : `xcrun simctl get_app_container
    <appareil> <identifiant> data`, puis `Library/jalons.log` (forme vérifiée le 06/12) ;
  - lit chaque capture par `lire-capture.swift` et y cherche ses textes attendus, par mots distinctifs : la ponctuation
    se lit approximativement (« · » lu « • », « 50 % » lu « 50% », vérifié le 06/12). Des témoins négatifs prouvent
    que la lecture discrimine : « iCloud injoignable » et « Deux Mac publient » sont absents de la capture de
    `complet` ;
  - arrête le simulateur en sortant, même en erreur.
- `construire.sh` (modèle : celui du témoin) :
  - refuse sans l'icône, sans `DEVELOPMENT_TEAM` dans `Local.xcconfig` (jamais affiché), ou si les droits générés ne
    portent pas l'environnement demandé ;
  - compile signé (`-allowProvisioningUpdates`, `CURRENT_PROJECT_VERSION` = horodatage), puis installe sur le premier
    iPhone physique joignable (JSON de `devicectl`, champ par champ) ;
  - affiche le numéro de compilation installé, lu par
    `xcrun devicectl device info apps --device <appareil> --json-output <fichier>` (option vérifiée le 06/12).

- [x] **Étape 1 : la dispense de l'étape rouge, nommée.** La cible iOS n'a pas de test unitaire : sa logique vit dans
  `JalonsLecture`. Si la composition créait un `CKContainer` en mode `-fixture`, `captures.sh complet` échouerait :
  l'app non signée meurt, `terminate` rend 3 et le journal n'a pas de `rendu`. La mutation M1 de l'étape 5 le prouve.
- [x] **Étape 2 : écrire le projet, les scripts et l'app.** Puis `iPhone/verifier.sh` : `** BUILD SUCCEEDED **`, code 0 ;
  `swift test` et les tests Python verts.
- [x] **Étape 3 : premières captures.** `iPhone/captures.sh <espace du plan>/captures/t6 complet vide-rien` : deux
  captures, un `rendu` dans chaque journal (`vide=rienPublie` pour le second), et les textes attendus (les titres
  inventés du scénario ; « Le Mac n'a encore rien publié »).
- [x] **Étape 4 : README**, section « Jalons sur l'iPhone » : ce que fait l'app, l'installation depuis Xcode
  (`iPhone/construire.sh`, `Config/Local.xcconfig`), l'abonnement, et ce que montre chaque état. Valeurs inventées.
  `construire.sh` n'est pas lancé par un agent : il signe avec l'équipe et le trousseau de Djoko, et la Tâche 9 le
  lance.
- [x] **Étape 5 : mutations** :
  - M1, la composition crée `CloudKitSourceZone` en mode `-fixture` → `captures.sh complet` échoue (app morte) ;
  - M2, le journal écrit le titre d'une feuille → la recherche du titre inventé dans le journal du simulateur trouve une
    ligne ;
  - M3, `verifier.sh` sans la variable d'environnement → le contrôle des droits générés refuse.
- [x] **Étape 6 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : relire `project.yml`, `construire.sh` et `Journal.swift` contre ceux du témoin, différence par
différence, puis rejouer `captures.sh complet`. La Tâche 7 consomme l'app de la Tâche 6 : cette relecture se fait avant
l'envoi de la Tâche 7 (plans-djoko, règle 6), et le simulateur est alors libre.

### Tâche 7 : les écrans

**Fichiers :**
- Créer :
  - `Sources/JalonsLecture/Frise.swift`, `Tests/JalonsLectureTests/FriseTests.swift` ;
  - `iPhone/Jalons/ListeView.swift`, `iPhone/Jalons/FriseView.swift`, `iPhone/Jalons/AttenteView.swift`,
    `iPhone/Jalons/PiedView.swift`, `iPhone/Jalons/EtatVideView.swift`.
- Modifier : `iPhone/Jalons/JalonsiPhoneApp.swift` (l'écran provisoire part), `iPhone/captures.sh` (textes attendus par
  scénario), `Sources/JalonsLecture/ModeleZone.swift` (`frise(nom:)`).
- Modèle : `Sources/Jalons/TimelineView.swift`, sections `Header` (111), `WaitPointerRow` (147), `PhaseRow` (191),
  `Rail` (260), `TaskList` (320), `StepList` (444), `Footer` (516) et `FailureView` (559).

**Interfaces :**
- Consomme : `Presentation.waitHeadline(kind:since:now:)`, `Wording.copyHelp`, `Wording.waitingSessions`,
  `Wording.percent`, `RecordNaming.feuille(mac:key:)` ; `Lecture.pied` (Tâche 3) ; les vues et les signes de
  `JalonsSignes` (Tâche 2).
- Produit :

```swift
public struct AttenteAffichee: Sendable, Equatable, Identifiable {
    public var id: String; public var type: WaitKind; public var enTete: String; public var detail: String
}
public struct Renvoi: Sendable, Equatable { public var texte: String; public var type: WaitKind; public var nomCible: String }
public struct EtapeAffichee: Sendable, Equatable { public var libelle: String; public var etat: StepState }
public struct TacheAffichee: Sendable, Equatable {
    public var libelle: String; public var etat: TaskState; public var compte: String?; public var estSuivante: Bool
    public var etapes: [EtapeAffichee]; public var depliee: Bool
}
public struct PlanAffiche: Sendable, Equatable {
    public var titre: String; public var copie: String?; public var aideCopie: String?; public var montreTitre: Bool
    public var attentes: [AttenteAffichee]; public var taches: [TacheAffichee]
}
public struct PhaseAffichee: Sendable, Equatable, Identifiable {
    public var id: Int   // numéro de la phase
    public var titre: String; public var etat: PhaseState; public var avancement: Double
    public var sousTitre: String; public var sousTitreAvertit: Bool; public var depliee: Bool
    public var typesAttente: [WaitKind]; public var sessionsQuiAttendent: String?
    public var plans: [PlanAffiche]; public var plansIllisibles: [String]
}
public struct Frise: Sendable, Equatable {
    public var titre: String; public var avancement: Double; public var finie: Bool
    public var resume: String; public var lignePhases: String?
    public var attentes: [AttenteAffichee]; public var renvoi: Renvoi?
    public var echec: String?; public var phases: [PhaseAffichee]
    public var avis: [String]; public var avertissements: [String]; public var pied: Pied
}
extension Lecture {
    public static func frise(_ instantane: RoadmapSnapshot, mac: String, publieLe: Date, lien: Lien, maintenant: Date,
                             fuseau: TimeZone = .current) -> Frise
}
extension ModeleZone { public func frise(nom: String) -> Frise? }   // par nom d'enregistrement ; nil si non ouvrable
```

Règles, reprises de la frise du Mac (lignes de `TimelineView.swift` à `9b6303b`) :
- `depliee` d'une phase : elle est en cours, ou un de ses plans porte une attente (lignes 71-73).
- `montreTitre` d'un plan : la phase a plusieurs plans, ou le plan a été lu dans une copie (340-343). Un plan qui attend
  sans tâche montre toujours son titre (392-397). `aideCopie` vaut `Wording.copyHelp(copie)`.
- `depliee` d'une tâche : elle a des étapes, et elle est la prochaine (`isNext`, la tâche que le Mac met en avant)
  (408-411).
- `enTete` d'une attente : `Presentation.waitHeadline(kind:since:now:)` ; `detail` : celui de l'instantané.
- `sessionsQuiAttendent` : `Wording.waitingSessions(n)`, pour les n attentes des plans de la phase (228).
- `plansIllisibles` : « Plan illisible : <nom> », en orange (399-403).
- `avertissements` : la ligne « Lecture incomplète : l'avancement peut être faux », puis chaque avertissement (538-546).
- `avis` : les avis de l'instantané. S'il dit `incomplete` sans avis, « État des sessions illisible » (jamais l'absence
  d'attente à sa place).
- `echec` : une feuille en échec montre son texte et le signe d'avertissement, sans phase ; elle garde ses attentes,
  son renvoi et ses avis, comme la frise d'échec du Mac (559-588).
- `renvoi` : `nomCible` vaut `RecordNaming.feuille(mac: mac, key: pointer.homeKey)`, dans le Mac de la feuille (I6).
- `pied` : `Lecture.pied(publieLe:lien:maintenant:fuseau:)`.
- Repris aussi du Mac : le pourcentage à côté de la barre (`Wording.percent`, ligne 125), le libellé « PHASE N » au-dessus
  du titre de la phase (216), la barre (`BarreDAvancement`) et les couleurs du rail (`Rail.couleur`). Le nom du fichier
  de la spec, en pied sur le Mac (549), n'est pas repris.

Les écrans (SwiftUI, iOS) :
- `ListeView` : un `NavigationStack`. En tête, « Deux Mac publient » et « État des sessions illisible » quand il le
  faut ; une section par Mac quand deux publient. Une ligne par feuille : `AnneauDAvancement`, ou le signe
  d'avertissement, puis le titre, le résumé et la pastille `Teinte.attente`. Une ligne ouvrable pousse sa frise, par son nom d'enregistrement. Puis « Attentes sans frise », l'état vide
  (`EtatVideView`, textes de P4) et `PiedView` en bas.
- `FriseView` : un `ScrollView`, avec l'en-tête, puis les phases sur leur rail (`NoeudDePhase`), et `DisclosureGroup`
  pour les phases et les étapes. Puis les plans, les tâches (`IconeDeTache`), les étapes (`IconeDEtape`), les attentes
  (`AttenteView`, en violet) et le renvoi, qui pousse la frise de `nomCible`. Enfin les avis, les avertissements et le
  pied.
- Libellés d'accessibilité : ceux de `Signes`. Une ligne de la liste se lit « <titre>, <résumé>, un plan t'attend ».

- [x] **Étape 1 : écrire les tests de la frise, en rouge** (`FriseTests`).
  - `theHeaderSaysTheMacTexts` : `resume`, `lignePhases` (le `headline`), `avancement` et `finie`.
  - `theCurrentPhaseAndWaitingPhasesAreUnfolded` : phases faite, en cours, et à venir avec une attente de plan ;
    `depliee` vaut faux, vrai, vrai.
  - `aPlanTitleShowsWhenThePhaseHasSeveralPlansOrACopy` : un plan sans copie, faux ; deux plans, vrai ; un plan avec
    copie, vrai, et `aideCopie` égale `Wording.copyHelp(copie)`.
  - `aWaitingPlanWithoutTasksShowsItsTitle`.
  - `onlyTheNextTaskShowsItsSteps` : la tâche suivante avec étapes, une autre avec étapes, la suivante sans étape ;
    `depliee` vaut vrai, faux, faux.
  - `aWaitSaysItsAgeAndDetail` : une question depuis 3 j donne « T'attend depuis 3 j » ; une relecture depuis 20 min,
    « À relire depuis 20 min ».
  - `thePointerOpensTheHomeRoadmap` : `nomCible` égale `RecordNaming.feuille(mac:key:)` du Mac de la feuille et de
    `homeKey`, et `texte` égale celui du renvoi.
  - `twoMacsWithTheSameKeyOpenTheirOwnFrise` : deux Mac à la même clé ; `frise(nom:)` d'une ligne du Mac B rend la frise
    du Mac B, et son renvoi vise une feuille du Mac B.
  - `aFailedRoadmapKeepsItsWaitsAndPointer` : `echec` porte le texte, `phases` est vide, et `attentes`, `renvoi` et
    `avis` sont ceux de l'instantané.
  - `incompleteSessionsAreSaidInTheFooter`, avec et sans avis.
  - `theWaitingSessionsLabelIsTheMacOne` : deux attentes donnent « 2 sessions t'attendent ».
  - `unreadablePlansAreWarnings`.
- [x] **Étape 2 : lancer et voir rouge**, puis le commit des tests et des signatures vides.
- [x] **Étape 3 : écrire `Lecture.frise` et `ModeleZone.frise(nom:)`.** Lancer et voir vert.
- [x] **Étape 4 : écrire les écrans.** Puis `iPhone/verifier.sh` vert.
- [x] **Étape 5 : captures de tous les scénarios**, `captures.sh <espace du plan>/captures/t7` : la liste de chaque
  scénario, et la frise de chaque feuille lisible de `complet`. `captures.sh` y cherche les textes attendus :
  « Format plus récent », « Instantané illisible », « Deux Mac publient », « Attentes sans frise », « iCloud
  injoignable », « Le Mac n'a rien publié », « Connecte-toi à iCloud », « Lecture d'iCloud », « État des sessions
  illisible ». Le contrôleur et le relecteur regardent chaque capture.
- [x] **Étape 6 : mutations** :
  - M1, `depliee` oublie les phases à attente → `theCurrentPhaseAndWaitingPhasesAreUnfolded` ;
  - M2, les étapes de toutes les tâches dépliées → `onlyTheNextTaskShowsItsSteps` ;
  - M3, l'âge pris sur `computedAt` au lieu de `since` → `aWaitSaysItsAgeAndDetail` ;
  - M4, une frise en échec perd ses attentes → `aFailedRoadmapKeepsItsWaitsAndPointer` ;
  - M5, aucun avis sur `incomplete` → `incompleteSessionsAreSaidInTheFooter` ;
  - M6, `PiedView` n'affiche plus l'avertissement → `captures.sh injoignable` ne trouve plus « iCloud injoignable » ;
  - M7, un renvoi résolu par la seule clé → `twoMacsWithTheSameKeyOpenTheirOwnFrise`.
- [x] **Étape 7 : commit** sur `app-ios`, cases cochées.

Contrôle du relecteur : lire chaque capture contre son scénario ; comparer la frise de `complet` à la frise du Mac pour
les mêmes états (glyphes, teintes, dépliage) ; vérifier les libellés d'accessibilité.

### Tâche 8 : relecture finale de la branche (Opus)

- [x] **Étape 1 : préparer.** Le contrôleur pointe chaque mineur des relectures de tâche contre la tête et ne transmet
  que ceux qui restent (plans-djoko, règle 7). La fiche nomme en tête la révision figée (`git rev-parse app-ios`). Le
  relecteur lit une copie détachée à ce commit (`git worktree add --detach .superpowers/wt-relecture-finale <rév>`), et
  la fiche nomme les gestes interdits : checkout, switch, stash, reset, clean. Le coût du relecteur s'annonce à Djoko
  au lancement.
- [x] **Étape 2 : la fiche demande** :
  - les cinq points de relecture, et les anti-buts de la spec un à un ;
  - la table des signes contre `TimelineView.swift` de `main`, et les noms de champs contre `CloudSchema` et
    `CloudKitStore` ;
  - toutes les sorties de `ModeleZone.rafraichir` et de `CloudKitSourceZone.erreur` (verification-djoko, règle 3) ;
  - le balayage d'anonymat de chaque commit (`git log -p main..app-ios`, par les formes du garde) ;
  - la lecture des captures de la Tâche 7.
- [x] **Étape 3 : rapport** dans `relecture-finale.md` de l'espace du plan. Les corrections partent à un agent neuf, du
  plus petit modèle qui convient (plans-djoko, règle 5), et se relisent.
- [x] **Étape 4 : suites vertes sur la tête corrigée** : six bilans, Python, `verifier.sh`, `captures.sh`.

### Tâche 9 : banc avec Djoko, sur l'iPhone

Chaque message du banc dit à Djoko ce qu'il fait, quand, et ce qu'il regarde ; une question appelle des alternatives,
jamais un oui ou un non ; la lecture d'une mesure et le feu vert du passage suivant sont deux messages (tests-djoko,
règle 18).

- [x] **Étape 1 : préparation, sans Djoko.**
  - Copier `Local.xcconfig` du témoin vers `iPhone/Config/` de la copie, par `cp -n`, sans afficher son contenu ;
    `git check-ignore` le confirme.
  - L'iPhone est joignable : `xcrun devicectl list devices`, lu champ par champ (type, réalité, état du tunnel). Sinon,
    relancer `remotepairingd` et `CoreDeviceService` (mémoire du projet Jalons).
  - Chaque instrument s'essaie sur une ligne connue (observation 0323) :
    - la copie du journal de l'iPhone rend les dernières lignes du journal du témoin, encore là :
      `xcrun devicectl device copy from --device <appareil> --domain-type appGroupDataContainer --domain-identifier group.io.github.djoko-cli.jalons --source Library/essai-icloud.log --destination <espace du plan>/banc/temoin.log`
      (forme relevée en phase 1) ;
    - le lecteur de `publication.log` rend la dernière ligne `publication` du Mac ;
    - le relevé du Mac, `-releveICloud <dossier neuf>`, rend les comptes de la zone.
- [x] **Étape 2 : installation.** `iPhone/construire.sh`. L'app installée se reconnaît par sa nature : son identifiant
  et son numéro de compilation, lus par `devicectl device info apps`, égalent ceux de la compilation (observation 0303).
- [x] **Étape 3 : premier lancement et abonnement.** Djoko déverrouille l'iPhone. L'app se lance par
  `xcrun devicectl device process launch --device <appareil> --terminate-existing io.github.djoko-cli.jalons.iphone`
  (option vérifiée le 06/12). Le journal copié porte `lancement`, `lecture` et `abonnement`. Les comptes de la lecture
  (feuilles, attentes) égalent ceux du relevé du Mac, compte par compte (observation 0284).
  - Si l'abonnement est refusé en Production : `construire.sh --development`, lancement, abonnement créé en
    Development ; puis `construire.sh`, lancement, abonnement créé en Production. Le journal prouve chaque passage.
- [x] **Étape 4 : fraîcheur à l'ouverture.** Cinq lancements à froid par `devicectl … --terminate-existing`, iPhone
  déverrouillé. Attendu : le premier `rendu source=icloud` arrive moins de 3 s après `lancement`, cinq fois sur cinq ;
  le `rendu source=cache` qui le précède se note pour mémoire. Dès le deuxième lancement, la ligne `lecture` montre peu
  de modifiés : le jeton a survécu au cache, ce qu'aucun test ne garde (un vrai `CKServerChangeToken` ne se fabrique
  pas). Trois issues :
  - tenu ;
  - dépassé : la durée de la lecture (ligne `lecture`) et celle du démarrage se départagent dans le journal ;
  - autant de modifiés à chaque lancement : le jeton ne survit pas, la lecture repart de nil ; retour à la Tâche 5.
- [x] **Étape 5 : une case cochée sur le Mac, app au premier plan.** Djoko garde l'app ouverte sur la frise de « Jalons
  sur l'iPhone ». Le contrôleur coche une à une les cinq cases de mesure ci-dessous, dans le plan de la copie, par un
  script qui écrit l'heure de chaque écriture dans son journal. Pour chaque case : l'heure d'écriture, la ligne
  `publication` du Mac, les lignes `reveil`, `lecture` et `rendu` de l'iPhone. Attendu : moins de 30 s de l'écriture au
  `rendu source=icloud change=oui` qui suit, cinq fois sur cinq. Trois issues (plans-djoko, règle 17) :
  - tenu ;
  - dépassé alors qu'une notification est arrivée : la cause (lecture ou publication) se départage dans les journaux ;
  - aucune notification au premier plan : retour à Djoko avec les mesures, et l'option prête de P6.

  Cases de mesure :
  - [x] Mesure 1
  - [x] Mesure 2
  - [x] Mesure 3
  - [x] Mesure 4
  - [x] Mesure 5
- [x] **Étape 6 : en arrière-plan.** Djoko quitte l'app sans la fermer ; le contrôleur modifie la frise (case de la
  Tâche 9 cochée) ; le journal dit si un `reveil` est arrivé. Djoko rouvre l'app : `premier-plan`, puis l'état à jour.
  Mesure notée pour les widgets de la phase 5, sans critère.
- [x] **Étape 7 : hors ligne.** Djoko met l'iPhone en mode Avion et rouvre l'app. Question : « Que montre le pied ?
  a) l'heure et « iCloud injoignable » en orange, la liste gardée ; b) un écran vide ; c) autre chose (décris-le). »
  Après le mode Avion, le pied redevient « Mis à jour par le Mac à … ».
- [x] **Étape 8 : mêmes signes qu'au Mac.** La frise du Mac pour « Jalons sur l'iPhone » se capture
  (`-specPath … -snapshotDir … -quitAfterSnapshot -noWatch`) ; Djoko capture la même frise sur l'iPhone et l'envoie au
  Mac par AirDrop. L'image côte à côte reste dans l'espace du plan, jamais dans le dépôt. Le contrôleur compare chaque
  état visible (glyphe, couleur, dépliage) et note les écarts. Question à Djoko : « Les signes sont-ils les mêmes ?
  a) oui, partout ; b) un écart (lequel) ; c) la capture ne montre pas assez d'états. »
- [x] **Étape 9 : registre et verdict.** Chaque critère avec sa mesure et sa source :
  - abonnement créé en Production ;
  - fraîcheur sous 3 s, cinq fois sur cinq ; délai sous 30 s, cinq fois sur cinq ;
  - hors ligne conforme, et signes conformes ;
  - aucun plantage (journal et `devicectl`).

  Un écart revient à Djoko avant la Tâche 10.

Résultat du banc (06-07/12) : abonnement créé en Production du premier coup ; fraîcheur 0,51 s environ, cinq fois sur
cinq ; délais du Mac à l'iPhone de 1,4 à 13,2 s, cinq fois sur cinq ; hors ligne et signes conformes ; aucun plantage.
Pas de réveil en arrière-plan (mesure pour la phase 5). Écarts hors signes, corrigés avant le report : contraste des
tuiles en mode sombre, titres sur plusieurs lignes alignés comme sur le Mac.

### Tâche 10 : report sur `main`, spec, backlog et clôture

- [x] **Étape 1 : spec et backlog, dans la copie.**
  - Spec : case « Phase 4 » cochée. Dans « Risques », le fait de l'abonnement de zone en Production, constaté au banc,
    et les mesures (fraîcheur, délai, arrière-plan). Au § 3, ce que P1 à P6 ont donné au banc. Les écarts reportés au
    commit du plan (forme « 16:05 », compte absent, ancien Mac, cache d'un autre compte) se relisent contre le banc.
  - Backlog : statut de la dette de la phase 3 (deux tests stabilisés, avec la date ; le reste attend la prochaine
    version du Mac).
  - Commit sur `app-ios`.
- [x] **Étape 2 : clôture**, liste fixe recopiée (plans-djoko, règle 20) :
  1. case de la feuille de route cochée, statut du backlog posé, contrôle Jalons (`frise.png` non vide,
     `barre-des-menus.png` lue) ;
  2. inventaire de tout l'arbre ignoré de la copie (`git status --porcelain --ignored`), jamais une liste de dossiers
     nommés ; chaque fichier absent de la destination est copié sans écraser (`cp -pn`), prouvé par `diff -rq` au
     code 0 ;
  3. remontée sur `main` et copie des fichiers ignorés soumises à Djoko dans une même question ;
  4. suppression de l'espace SDD, dans un appel à part : chemin exact
     `.superpowers/sdd/2026-12-06-jalons-iphone-phase-4-app-ios/`, jamais la copie elle-même, que l'app gère ;
     corbeille par défaut ; accord posé au point 3.
- [x] **Étape 3 : report sur `main`**, sur l'accord de Djoko : `git -C ~/Dev/jalons merge --ff-only app-ios`. Puis les
  suites sur `main` (six bilans, Python, `iPhone/verifier.sh`), le balayage d'anonymat de chaque commit à pousser, le
  garde `pre-push`, et `git push`.
- [x] **Étape 4 : passation de la phase 5**, dans le dossier de notes de la session qui pilote : l'abonnement (nature,
  environnement, recette employée ou non), le cache du groupe d'apps que les widgets liront, les mesures de
  l'arrière-plan, et ce qui reste.
