# Jalons sur l'iPhone, phase 3 : publication de l'état dans iCloud — plan

> **Pour les agents :** sous-skill requise : superpowers:subagent-driven-development (recommandée) ou
> superpowers:executing-plans. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` : l'extracteur de fiches
> de subagent-driven-development ne les reconnaît pas. La fiche d'un implémenteur est donc la section de sa tâche
> recopiée telle quelle, suivie des sections « Contraintes globales » et « Points de relecture » (plans-djoko, règle 8).

**But :** la Jalons du Mac publie dans la base privée CloudKit de Djoko l'état calculé de chaque feuille suivie et les
attentes des sessions. Elle publie en Production, signée Developer ID avec son profil, et notarisée. La phase 4, l'app
iOS, lira ce qu'elle publie.

**Architecture :**

- `Sources/JalonsSnapshot/` est un module neuf, en Foundation seul, déclaré pour macOS et iOS. Il porte l'instantané d'une
  feuille (`RoadmapSnapshot` et ses parties, `Codable`, avec un numéro de format), les noms du schéma CloudKit, et le
  décodage qui refuse un format plus récent. C'est le contrat avec l'iPhone.
- `Sources/JalonsCore/` reçoit des fonctions pures :
  - l'entrée de la publication, tirée des feuilles suivies et des fiches (`PublicationInput`) ;
  - les instantanés et les attentes (`SnapshotBuilder`) ;
  - les noms des enregistrements (`RecordNaming`) ;
  - ce qu'il faut écrire et effacer (`PublicationPlanner`).
- `Sources/Jalons/` reçoit :
  - l'éditeur (`ICloudPublisher`), qui gère la fenêtre de regroupement, une publication à la fois, le nouvel essai, le
    battement et la reprise au démarrage ;
  - son magasin CloudKit (`CloudKitStore`, derrière le protocole `PublicationStore`) ;
  - les droits, l'identité du Mac, le verrou et le journal ;
  - le relevé `-releveICloud`, le branchement et la ligne du menu.
- `scripts/publication.py` embarque le profil Developer ID et le contrôle par sa nature. Il tire du profil les droits
  iCloud, et sa garde de l'archive retire le profil avant de chercher.

**Pile :** Swift 6.4.2 (outils du paquet 6.0), Xcode 27.2 (SDK macOS et iOS 27.2), CloudKit, Swift Testing, et le
Python 3 du système pour la publication. Vérifié le 03/12/2026 par `swift --version`, `xcodebuild -version` et
`xcrun --sdk iphoneos --show-sdk-version`.

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` : § 1, 2, 4, 7 et 8, « Propriétés perçues »,
« Risques » et « Laissé au constructeur ». Les décisions D1 à D3 y sont reportées dans le commit de ce plan.

**Validation :** plan validé par Djoko le 04/12/2026. Exécution par sous-agents
(superpowers:subagent-driven-development), pilotée par une session neuve : implémenteurs et relecteurs de tâche en
Sonnet, relecture finale (Tâche 8) en Opus.

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-03-jalons-iphone-phase-3-publication/`, ignoré par git. Il
porte le registre (`registre.md`), les journaux, les outils du contrôleur et les vérifications du rédacteur
(`.superpowers/sdd/2026-12-03-jalons-iphone-phase-3-publication/verifications/`). Chaque valeur marquée « vérifié le
03/12 » ci-dessous y a sa commande et son résultat.

## Décisions de Djoko (03/12/2026)

- **D1, battement.** Sans changement d'état, le Mac réécrit chaque feuille toutes les 20 min. L'heure de publication,
  que l'iPhone affiche, dit ainsi que l'état est encore juste. Elle ne dépasse 1 h que si le Mac dort, est éteint ou ne
  joint plus iCloud.
- **D2, étapes.** L'instantané porte les étapes de chaque tâche, pour que la frise de l'iPhone se déplie comme celle du
  Mac. Volume vérifié le 03/12 sur les 5 feuilles suivies, en comptes seulement : la plus grosse a 146 tâches, 702 cases
  et 95 Ko de texte de cases. On estime 125 Ko de JSON pour elle et 260 Ko pour les cinq ; la limite d'un enregistrement
  est de 1 Mo.
- **D3, « à relire ».** Une session « à relire » part dans iCloud comme une attente, au même titre qu'une question. L'app
  Claude classe parfois une vraie question « à relire » (banc de la phase 2).

## Choix du constructeur

- **Module partagé.** `JalonsSnapshot` est une cible du paquet racine, avec un produit bibliothèque. Le paquet déclare
  `.macOS(.v15)` et `.iOS("27.0")` ; la forme texte passe avec les outils 6.0. Vérifié le 03/12 sur un paquet témoin
  mixte (`verifications/mini/`) : `xcodebuild -scheme <module> -destination 'generic/platform=iOS' build` rend
  `** BUILD SUCCEEDED **`, avec une cible AppKit à côté.
- **Identité du Mac.** C'est `mac-` suivi des 16 premiers chiffres hexadécimaux du SHA-256 de `jalons-mac\n` et de
  l'UUID matériel lu par `gethostuuid`. Elle est stable, distincte d'un Mac à l'autre, et ne montre jamais l'UUID en
  clair. Vérifié le 03/12 : `gethostuuid` rend le code 0 et 16 octets, sans IOKit.
- **Noms des enregistrements.**
  - Une feuille s'appelle `feuille-` suivi de `stableHash(mac + "\n" + clé)`.
  - Une attente s'appelle `attente-<session>-<tour>` quand ces caractères sont sûrs (`[A-Za-z0-9_-]`, 200 au plus) ;
    sinon, `attente-h` suivi d'un hachage.
  - `stableHash` est FNV-1a sur 64 bits, en 16 chiffres hexadécimaux. Ne jamais employer `hashValue` ni `Hasher` : ils
    sont tirés au hasard à chaque lancement.
  - Le nom d'une attente ne dépend pas du Mac : une session n'existe que sur un Mac.
- **Fenêtre de regroupement**, provisoire à 3 s. La première modification ouvre la fenêtre et les suivantes s'y
  joignent, comme la relecture des plans (`RoadmapTracker.scheduleReload`). Elle est mesurée à la Tâche 9.
- **Écriture.**
  - Une publication à la fois, avec `savePolicy: .allKeys` et `atomically: false`, donc un résultat par enregistrement.
  - Les écritures partent par lots de 400 enregistrements et de 1,5 Mo d'instantanés au plus. Un lot refusé pour sa
    taille (`limitExceeded`) se coupe en deux et repart, comme l'exige le SDK (`CKError.h`, commentaire de
    `CKErrorLimitExceeded` : 400 éléments et 2 Mo par requête).
  - Au démarrage, puis après un changement de compte ou une zone perdue, le Mac relit toute la zone
    (`recordZoneChanges(since: nil)`, pages comprises), efface ses enregistrements qui ne sont plus voulus, puis réécrit
    tout l'état voulu. Cette relecture tient à un état explicite (`zoneRead`), jamais à un miroir vide : un Mac sans rien
    à publier ne relit pas la zone à chaque battement.
  - Une génération, incrémentée par un changement de compte, l'arrêt ou une zone perdue, marque chaque publication. Au
    retour d'une écriture, les résultats d'une génération périmée sont jetés : la réentrance d'une fonction
    `@MainActor async` ne remet jamais dans le miroir l'état d'un ancien compte.
  - Une attente déjà là, réécrite, est une mise à jour et non une création. L'abonnement de la phase 5 ne part qu'à la
    création.
- **Ce que le Mac ne touche jamais.** Les enregistrements d'un autre Mac (champ `mac`), et les attentes déjà publiées
  tant que la lecture des fiches est incomplète.
- **Taille.** Un instantané de plus de 800 000 octets n'est pas écrit. Le menu et le journal le disent ; jamais une
  coupe en silence.
- **Publication seulement en marche normale.** Aucune option de mise au point ne doit être posée : `-specPath`,
  `-snapshotDir`, `-quitAfterSnapshot`, `-appearance`, `-sessionsDir`, `-settingsSuite`, `-noWatch` et `-releveICloud`.
  Un verrou par compte macOS, gardé par l'éditeur toute sa vie, fait qu'un seul processus publie : `flock`, jamais
  `lockf` ni `fcntl`, qui laissent un même processus le prendre deux fois. Les droits signés se lisent avant tout appel à
  CloudKit.
- **Journal.**
  - Il vit dans `~/Library/Logs/Jalons/publication.log`, une ligne par événement :
    `<heure locale ISO 8601, ms> | <événement> | <détails>`.
  - Il porte des comptes, des durées, des noms d'enregistrements et des codes d'erreur. Il ne porte jamais un titre, une
    question ni un chemin.
  - Au-delà de 1 000 000 octets, il passe à `publication.log.1`.
  - Ses événements forment une liste fermée, fixée à la Tâche 4 : les Tâches 9 et 10 la lisent.
- **Zone effacée par Djoko** depuis les réglages iCloud (`userDeletedZone`, « when the user deletes a record zone using
  the Settings app », `CKError.h`). La publication s'arrête et le dit jusqu'au prochain lancement ou changement de
  compte, au lieu de recréer aussitôt ce qu'il vient d'effacer. *(choix de Djoko, 04/12/2026)*
- **Relevé `-releveICloud <dossier>`.** Il écrit deux fichiers en comptes et en heures, sans titre :
  - `instantanes.txt`, ce que ce Mac publierait maintenant ;
  - `icloud.txt`, ce que la zone contient.

  Il compare les deux, puis quitte. Il ne publie rien et n'ouvre aucune fenêtre.

## Contraintes globales

Elles reprennent la liste du plan de la phase 2 par différence (plans-djoko, règle 16) ; le retrait est justifié en fin
de liste.

- Jalons n'écrit rien dans les dépôts ni dans le dossier de l'app Claude, banc compris. Elle écrit seulement dans la zone
  iCloud `Jalons`, dans son journal (`~/Library/Logs/Jalons/`) et dans son verrou
  (`~/Library/Application Support/Jalons/`). *(changée : la phase 2 ne faisait que lire)*
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète des fiches (dossier absent ou refusé, fiche
  illisible, format inconnu). L'avertissement « État des sessions illisible » se montre à la place, et l'instantané dit
  `sessions` = `incomplete`. Une lecture incomplète ne retire aucune attente d'iCloud. *(complétée)*
- Canaux : violet pour une attente (le seul canal libre), orange pour les avertissements seulement, vert pour fait,
  accent pour en cours, gris pour à venir ou reporté (§ 2). La ligne iCloud du menu est un texte, sans couleur.
- `JalonsSnapshot` n'importe que Foundation. `JalonsCore` n'ajoute que JalonsSnapshot à ses imports (elle importe déjà
  Foundation, PlanParsing, CoreGraphics et UniformTypeIdentifiers), avec un hachage stable écrit à la main. CloudKit,
  Security et CryptoKit ne vivent que dans la cible de l'app. *(changée : le partage avec l'iPhone passe par
  `JalonsSnapshot`)*
- Tests, README et captures n'emploient que des fiches, des chemins et des valeurs inventés. Le dépôt est public : aucun
  chemin vers un dossier personnel, aucun nom réel, aucune question réelle, aucun identifiant d'équipe.
- Format des fiches, vérifié le 02/12/2026 sur 158 fiches, en comptes seulement :
  - `isArchived` booléen, `cwd` chaîne, `lastActivityAt` entier en millisecondes ;
  - `postTurnSummary` absent, ou objet à `status_category` (`completed`, `blocked`, `review_ready`), `needs_action`,
    `status_detail` et `summarizes_uuid` ;
  - `shellFolders` absent ou liste de chaînes ; `title` chaîne.
- Schéma CloudKit de Production, déployé et vérifié le 02/12 dans la console (registre de la phase 1) :
  - conteneur `iCloud.io.github.djoko-cli.jalons`, environnement Production, zone `Jalons` ;
  - `Feuille` : `format` (Int64), `instantane` (Bytes), `mac` (String), `publieLe` (Date/Time) ;
  - `Attente` : `feuille`, `titreFeuille`, `question` (String), `depuis` (Date/Time), `mac` (String).

  Un champ s'ajoute en Production, jamais ne s'en retire. Cette phase n'en ajoute aucun.
- Profil Developer ID hors du dépôt : `~/Library/Developer/Jalons/developer-id.provisionprofile`. Vérifié le 03/12 par
  `security cms -D`, en sortie masquée :
  - `ProvisionsAllDevices` vrai, `ProvisionedDevices` absent, plateforme OSX ;
  - un seul certificat, Developer ID Application, d'empreinte égale à celle de l'identité qui signe ;
  - environnement `"Production"` (une chaîne), `icloud-services` vaut `"*"`, le conteneur est présent ;
  - le fichier vaut jusqu'en 2044, le certificat jusqu'au 17/09/2031.

  Un profil de développement, Developer ID par erreur, est gardé à côté
  (`developpement-pris-par-erreur.provisionprofile`) : c'est le témoin négatif de la Tâche 7.
- Les sorties de `xcodebuild`, `codesign`, `security`, `notarytool`, `stapler`, `spctl` et `/usr/bin/log` passent par
  `~/.claude/outils/masquer` (garde de masquage). Aucune valeur d'équipe ni aucun nom réel ne s'affiche.
- Un `CKContainer` créé dans un processus sans droits iCloud fait planter le processus (vérifié le 03/12 : code 133).
  `CKRecord`, `CKRecord.ID`, `CKRecordZone.ID` et `CKError(code, userInfo:)` se construisent sans droits (vérifié le
  03/12). Les tests emploient ceux-là, jamais `CKContainer`.
- L'instantané ne porte que des chemins relatifs au dossier personnel (`~/Dev/…`). Les données réelles ne vont que dans
  l'iCloud privé de Djoko (§ 8). Le journal et les relevés ne portent ni titre, ni question, ni chemin.
- Les dates de l'instantané sont arrondies à la seconde inférieure, en ISO 8601. Les clés JSON sont triées.
- Vérification de chaque tâche, toutes deux vertes à la fin de la tâche :
  - `swift test`, au départ 10 + 186 + 51 = 247 tests, vérifié le 03/12 sur `main` à `d6b6ec9`, en 10 s une fois compilé ;
  - `env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_*.py'`, au départ
    87 tests, vérifié le 03/12.

  La première compilation d'une copie neuve dure plus longtemps. Chez un agent, une commande qui peut dépasser 180 s se
  lance détachée, avec son code de fin dans un journal (plans-djoko, règle 11).
- Un passage de `swift test` (vérifié le 03/12 : trois bilans au départ) se juge sur ses bilans par cible : une ligne
  « Test run with N tests » par cible de test,
  avec son compte. Il y en a trois au départ, quatre après la Tâche 1. Une cible absente du bilan est un plantage, pas un
  succès (observation 0166).
- Chaque commande Bash d'un agent porte une `description` courte en français.
- Dans chaque tâche, les tests se commitent d'abord, avec les signatures vides qui les font compiler : à ce commit, la
  suite compile et les tests neufs sont rouges (plans-djoko, règle 4). L'étape « lancer et voir rouge » finit par ce
  commit.
- Les commits de `publication-icloud` restent locaux jusqu'au report sur `main` : ce sont les points d'étape d'un
  travail inachevé. `main` se pousse après le report (Tâche 11).
- *Retirée :* « Identifiant de l'app Claude, pour le clic », car la phase 3 ne touche pas au clic vers l'app Claude.

## Points de relecture

Les cinq conditions que les tests d'une tâche isolée verraient le moins, chacune avec le test qui la tient :

1. **Fiches illisibles pendant que des attentes sont publiées** (dossier refusé, format inconnu). Aucune attente n'est
   effacée d'iCloud, et chaque instantané dit `incomplete`. Tests : `incompleteSessionsKeepEveryPublishedWait`
   (Tâche 3) et `incompleteSessionsDeleteNoPublishedWait` (Tâche 4).
2. **Une Jalons de mise au point lancée pendant que la vraie publie.** C'est par exemple le contrôle Jalons des sessions
   (`-specPath … -snapshotDir … -quitAfterSnapshot -noWatch`) ou une copie de banc (`-settingsSuite`). Elle ne publie
   rien et n'efface aucune feuille. Si deux processus tournent en marche normale, le verrou n'en laisse publier qu'un.
   Tests : `debugOptionsNeverPublish` et `aSecondPublisherIsRefusedByTheLock` (Tâche 6).
3. **Une modification pendant une publication en vol.** Elle est publiée juste après, jamais perdue, et jamais deux
   publications ne tournent en même temps. Une panne réseau donne un nouvel essai espacé, sans boucle serrée. Tests :
   `aChangeDuringAPublicationIsPublishedAfterItNeverAlongside` et
   `aTransientFailureIsRetriedAfterTheBackoffNotInALoop` (Tâche 4).
4. **Une attente d'un lancement à l'autre.** Le redémarrage et le battement ne la recréent jamais ; un nouveau tour de la
   même session donne un nouvel enregistrement. Tests : `attenteNameIsSessionAndTurnWhenSafe` (Tâche 2) et
   `aRestartRewritesWaitsAsUpdatesNeverCreations` (Tâche 4). Au banc : la date de création reste la même après la
   relance (Tâche 10).
5. **Une app sans profil** (`build-app.sh`, tests, bancs). Elle ne crée jamais de `CKContainer`, ce qui la ferait
   planter, et le dit. Tests : `aMissingEntitlementNeverBuildsTheStore` et
   `theTestProcessItselfHasNoICloudEntitlement` (Tâche 6). Contrôle du relecteur de la Tâche 5 : le relevé d'une app ad
   hoc, lancé pour de vrai.

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** La candidate a l'identifiant de la vraie Jalons, comme le profil l'exige. Elle s'installe à la place de
  la 0.5.0, mise de côté dans `~/Library/Caches/jalons-build/installee-avant-0.6.0/`. Le retour arrière se fait par
  `mv`, sur l'app mise de côté, jamais reconstruite.
- **Ce qui ne se provoque pas sur le vrai système** : fiches illisibles, deuxième Mac, zone effacée depuis la console,
  compte iCloud absent. Ces cas sont couverts par les tests et les mutations des Tâches 3, 4 et 6.
- **Lecture par l'iPhone et notifications** : phases 4 et 5. Un témoin facultatif passe par l'app de la phase 1
  (Tâche 10).
- **Temps.** La fenêtre se mesure en usage réel (Tâche 9). Les délais mesurés au banc valent pour ce Mac et ce réseau.
- **État promis au prochain lancement.** On quitte, puis on rouvre par `open -a Jalons` (Tâche 10, étape 5).
- **Signature changée.** La chaîne qui construit la candidate est `publier.sh`, livrée par la Tâche 7. Sa répétition
  signée Developer ID (Tâche 9) éprouve tous ses gestes neufs, sans notarisation : profil lu et contrôlé, profil
  embarqué, droits signés, garde de l'archive finale. La répétition n'est jamais lancée : son identifiant diffère de
  celui du profil. Seule la garde de l'archive de soumission attend la publication notarisée ; elle partage avec l'autre
  le retrait du profil (`copie_sans_signatures`).

---

### Tâche 1 : copie de travail et module partagé `JalonsSnapshot`

**Fichiers :**
- Créer : `Sources/JalonsSnapshot/RoadmapSnapshot.swift`, `Sources/JalonsSnapshot/CloudSchema.swift`,
  `Tests/JalonsSnapshotTests/RoadmapSnapshotTests.swift`
- Modifier : `Package.swift`

**Interfaces :**
- Produit :
  - les types `Codable, Sendable, Equatable` du contrat, dans le tableau ci-dessous ;
  - `RoadmapSnapshot.currentFormat = 1` ;
  - `func encoded() throws -> Data`, en JSON à clés triées, `.withoutEscapingSlashes`, dates `.iso8601` ;
  - `static func decode(_ data: Data, recordFormat: Int) -> Result<RoadmapSnapshot, SnapshotDecodeError>`, avec
    `enum SnapshotDecodeError: Error, Equatable { case newerFormat(Int), unreadable(String) }` ;
  - `enum CloudSchema`, qui porte `container`, `zone`, et `Feuille` et `Attente` avec leur `type` et leurs champs.

| Type | Champ | Contenu |
|---|---|---|
| `RoadmapSnapshot` | `format` | `currentFormat` |
| | `key` | chemin de la spec relatif au dossier personnel (`~/Dev/…`) ; hors du dossier personnel, le chemin tel quel |
| | `rank` | 0 pour la principale, puis l'ordre du menu |
| | `title` | titre de la spec ; nom de son fichier quand elle n'est pas lue |
| | `specName` | nom du fichier de la spec |
| | `computedAt` | lecture de la spec (`Roadmap.readAt`) ; en échec, l'heure du calcul |
| | `failure` | `Wording.failure(…)` ; nil quand la spec est lue. L'iPhone le lit avant tout : jamais un 0 % pour une erreur |
| | `progress` | avancement global, 0 en échec |
| | `summary` | `Presentation.roadmapSummary` : « Phase 2 · 37 % », « terminée », « illisible », « aucune phase » |
| | `headline` | « 3 phases terminées sur 7 » (`Wording.phasesDone`), ou « Toutes les phases sont terminées » ; nil en échec |
| | `phases` | `[PhaseSnapshot]` |
| | `warnings` | `Presentation.warnings`, puis `Wording.timelineWatchUnavailable` quand la surveillance manque |
| | `sessions` | `SessionsState` : `read`, ou `incomplete` quand la lecture des fiches signale un problème |
| | `notices` | avis des fiches (`Presentation.sessionsNotices`) |
| | `waits` | attentes de la feuille entière, `[WaitSnapshot]` |
| | `pointer` | `WaitPointerSnapshot?`, le renvoi vers la feuille du dépôt qui porte ses attentes |
| `PhaseSnapshot` | `number`, `title`, `state`, `progress`, `subtitle`, `subtitleIsWarning`, `plans`, `unreadablePlans` | `title` : `Wording.capitalizedFirst(title)`, ou « Phase N » ; `state` : `PhaseState` `done`, `current` ou `upcoming` (`Roadmap.status(of:)`) ; `subtitle` : `Presentation.phaseSubtitle` ; `unreadablePlans` : noms de fichiers |
| `PlanSnapshot` | `name`, `title`, `copyName`, `checked`, `total`, `deferred`, `tasks`, `waits` | `name` : nom du fichier ; `title` : titre du plan, sinon nom sans extension ; les compteurs comprennent les cases hors tâche ; `waits` : attentes rattachées à ce plan |
| `TaskSnapshot` | `label`, `state`, `count`, `isNext`, `steps` | `label` : `Wording.taskLabel` ; `state` : `TaskState` `done`, `inProgress`, `todo`, ou `deferred` quand toutes ses cases sont reportées ; `count` : `Wording.taskCount`, nil sans case ; `isNext` : la tâche de `Presentation.highlightedTask` |
| `StepSnapshot` | `label`, `state` | `label` : `Wording.stepLabel` ; `state` : `StepState` `done`, `deferred`, `next` (étape suivante de la tâche mise en avant) ou `todo` |
| `WaitSnapshot` | `id`, `kind`, `detail`, `sessionTitle`, `since` | `id` : nom de l'enregistrement `Attente` (`RecordNaming.attente`) ; `kind` : `WaitKind` `question` ou `review` ; `detail` : `Presentation.waitDetail` ; `since` : fin du tour qui attend |
| `WaitPointerSnapshot` | `homeKey`, `text`, `kind`, `count` | `text` : `Presentation.waitPointerText` ; `kind` : `question` dès qu'une attente renvoyée est une question |

Règle du format, écrite en commentaire du type :
- un champ facultatif ajouté ne change pas le format ;
- un cas d'énumération ajouté, un champ retiré ou un sens changé le fait monter.

Au décodage :
- un `format` plus grand que `currentFormat`, dans l'enregistrement ou dans le JSON, donne `newerFormat`, que l'iPhone
  traduira par « mets à jour l'app » ;
- un cas inconnu ou un champ obligatoire absent donne `unreadable`, jamais une valeur par défaut.

- [x] **Étape 1 : copie de travail.**
  - `git -C ~/Dev/jalons check-ignore .superpowers/`, puis
    `git -C ~/Dev/jalons worktree add .superpowers/wt-publication -b publication-icloud main`.
  - Le garde est actif dans la copie : `cmp -s` du `pre-commit` du dossier git commun
    (`git rev-parse --path-format=absolute --git-common-dir`) contre `.githooks/pre-commit`, et `core.hooksPath` vide.
  - Suite de départ dans la copie : `swift test` (247 tests, trois bilans de 10, 186 et 51) et les 87 tests Python.
  - Dire à Djoko qu'un plan coché dans la copie fait avancer la phase 3 dans Jalons, qui lit la version la plus avancée.
- [x] **Étape 2 : écrire les tests, en rouge.**
  - `roundTripKeepsEverything` : un instantané témoin qui remplit chaque champ, chaque cas d'énumération au moins une
    fois et chaque optionnel, ressort égal à lui-même après `encoded()` puis `decode(…, recordFormat: 1)`.
  - `encodingIsTheReferenceJSON` : `encoded()` du témoin égale une chaîne de référence écrite dans le test. La chaîne
    s'écrit une fois, se relit clé par clé contre le tableau ci-dessus, puis se fige. Elle tient le contrat avec
    l'iPhone : tout renommage la fait échouer.
  - `aNewerFormatSaysUpdateTheApp` : `recordFormat: 2` rend `.newerFormat(2)`. Un JSON à `"format":2` qui porte un champ
    inconnu rend aussi `.newerFormat(2)`, et jamais `unreadable`.
  - `anUnknownStateIsUnreadableNotDefaulted` : une tâche à `"state":"blocked"` rend `.unreadable`.
  - `aMissingFieldIsUnreadable` : le JSON du témoin sans `phases` rend `.unreadable`.
  - `schemaNamesMatchTheDeployedSchema` : les valeurs de `CloudSchema` égalent, lettre pour lettre, le schéma des
    Contraintes globales.
- [x] **Étape 3 : lancer et voir rouge.** `swift test --filter JalonsSnapshotTests` (forme vérifiée le 03/12, avec
  `--filter "WaitBoardTests|WaitWordingTests"` : 29 tests en 2 suites, code 0) : échec de compilation, les types
  n'existent pas. Le commit des tests porte les types vides qui les font compiler (plans-djoko, règle 4) : à ce commit,
  la suite compile et ces tests sont rouges.
- [x] **Étape 4 : écrire le module et `Package.swift`.**
  - Le paquet déclare `platforms: [.macOS(.v15), .iOS("27.0")]`.
  - Il ajoute le produit `.library(name: "JalonsSnapshot", targets: ["JalonsSnapshot"])`.
  - Il ajoute la cible `JalonsSnapshot`, sans dépendance, et la cible de test `JalonsSnapshotTests`.
  - `JalonsCore` dépend de `["PlanParsing", "JalonsSnapshot"]`, et `JalonsCoreTests` aussi de `JalonsSnapshot`.
  - `decode` lit d'abord le seul `format` du JSON, puis le reste.
- [x] **Étape 5 : lancer et voir vert.**
  - `swift test --filter JalonsSnapshotTests` (forme vérifiée le 03/12) passe, puis toute la suite : 247 + 6 tests.
  - Compilation pour iOS, sortie masquée et code capturé avant le filtre :
    `xcodebuild -scheme JalonsSnapshot -destination 'generic/platform=iOS' -derivedDataPath build/dd-ios build`. Attendu :
    `** BUILD SUCCEEDED **`.
  - `/usr/bin/grep -h '^import' Sources/JalonsSnapshot/*.swift | sort -u` rend `import Foundation` seul.
- [x] **Étape 6 : commit** sur `publication-icloud`, avec les cases de cette tâche cochées dans le plan de la copie.

Contrôle du relecteur : relire la chaîne de référence clé par clé contre le tableau, relancer la compilation iOS, et
vérifier qu'aucun test ne compare à une sortie produite par le code lui-même, hors de la chaîne figée.

### Tâche 2 : l'entrée, les instantanés, les attentes et leurs noms (`JalonsCore`)

**Fichiers :**
- Créer : `Sources/JalonsCore/PublicationInput.swift`, `Sources/JalonsCore/SnapshotBuilder.swift`,
  `Sources/JalonsCore/RecordNaming.swift`, `Tests/JalonsCoreTests/SnapshotBuilderTests.swift`,
  `Tests/JalonsCoreTests/RecordNamingTests.swift`
- Modifier :
  - `Sources/JalonsCore/Waits.swift` : `Wait.turn`, rempli par `WaitBoard` depuis `SessionRecord.turn` ;
  - `Sources/JalonsCore/Presentation.swift` : `roadmapSummary`, dont `roadmapMenuTitle` se sert désormais ;
  - `Sources/JalonsCore/WaitWording.swift` : `sessionsNotices` ;
  - `Sources/JalonsCore/Wording.swift` : `timelineWatchUnavailable` et `sessionsWatchUnavailable`, les textes repris de
    la frise et du modèle ;
  - `Sources/JalonsCore/FollowedRoadmaps.swift` : `menuOrder` ;
  - `Sources/Jalons/TimelineView.swift` et `Sources/Jalons/AppModel.swift` : ils emploient ces textes partagés, sans
    changement visible.
- Lecteurs de `Wait`, relevés par `git grep -n 'Wait(sessionID' -- Sources Tests` : `Waits.swift`,
  `WaitPresentationTests.swift` et `WaitWordingTests.swift`. Le nouveau paramètre `turn: String? = nil` les laisse
  compiler tels quels. `WaitBoardTests` compare les attentes par session et par plan, jamais en entier.

**Interfaces :**
- Consomme les types de la Tâche 1.
- Produit :
  - `struct PublicationSource: Sendable, Equatable { path: String; state: RoadmapState; place: WaitPlace; watchUnavailable: Bool }`,
    et `static func read(path: String) -> PublicationSource`. Celle-ci lit comme `RoadmapTracker.reload` : chemin réel,
    `RoadmapLoader.load`, puis `WaitPlace(specURL:roadmap:)`, avec `watchUnavailable` faux.
  - `struct PublicationInput: Sendable, Equatable { sources; layout: WaitBoard.Layout; sessionsNotices: [String]; sessionsComplete: Bool; now: Date }`,
    et `static func make(sources: [PublicationSource], sessions: SessionsSnapshot, sessionsWatchUnavailable: Bool, now: Date) -> PublicationInput`.
    Le rattachement vient de `WaitBoard.assign`, les avis de `Presentation.sessionsNotices`, et `sessionsComplete` est
    `problem == nil`.
  - `struct WaitEntry: Sendable, Equatable { id: String; homeKey: String; homeTitle: String; kind: WaitKind; detail: String; since: Date }`.
  - `enum SnapshotBuilder`, avec `static func roadmaps(_ input: PublicationInput, home: String) -> [RoadmapSnapshot]`,
    `static func waits(_ input: PublicationInput, home: String) -> [WaitEntry]` et
    `static func relativeKey(_ path: String, home: String) -> String`.
  - `enum RecordNaming`, avec `static func stableHash(_ text: String) -> String`,
    `static func feuille(mac: String, key: String) -> String` et
    `static func attente(sessionID: String, turn: String?, since: Date) -> String`.
  - `Wait.turn: String?`.
  - `Presentation.roadmapSummary(_ state: RoadmapState) -> String` et
    `Presentation.sessionsNotices(problem: SessionsProblem?, watchUnavailable: Bool) -> [String]`.
  - `FollowedRoadmaps.menuOrder: [String]`, la principale d'abord.

Règles :
- **Instantanés.** Les champs suivent le tableau de la Tâche 1. `rank` est l'indice dans `sources`. Une attente va sur son
  plan quand son `plan` est l'URL de ce plan ; sinon, dans `waits` de la feuille.
- **Attentes à publier (`waits`).** Elles suivent l'ordre du menu, comme `AppModel.menuWaits`, sur deux passages : d'abord
  les attentes sur un plan précis, puis celles de feuille entière. La première feuille qui montre une attente la porte
  (`homeKey`, `homeTitle`) ; une attente n'apparaît qu'une fois par `id`. Le tri se fait par `(since, id)`.
- **Noms.**
  - `stableHash` : FNV-1a sur 64 bits des octets UTF-8 (base `0xcbf29ce484222325`, multiplicateur `0x100000001b3`), en
    16 chiffres hexadécimaux minuscules.
  - `attente` : la fin vaut `turn`, sinon `t` suivi des millisecondes de `since`, arrondies au plus proche. Le nom est
    `attente-<sessionID>-<fin>` quand il tient en 200 caractères pris dans `[A-Za-z0-9_-]` ; sinon
    `attente-h` + `stableHash(sessionID + "\n" + fin)`.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - Dans `RecordNamingTests`, valeurs vérifiées le 03/12 par un calcul Python indépendant (registre) :
    - `stableHashMatchesTheReferenceVectors` : `""` rend `cbf29ce484222325`, `"a"` rend `af63dc4c8601ec8c`,
      `"foobar"` rend `85944171f73967e8` et `"jalons"` rend `1f5ab8918a8a0ae6` ;
    - `feuilleNameDependsOnMacAndKey` :
      `feuille(mac: "mac-0123456789abcdef", key: "~/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md")`, valeur
      vérifiée le 03/12 (registre), rend `"feuille-b017341f46451272"` ; un autre Mac ou une autre clé donne un autre nom ;
    - `attenteNameIsSessionAndTurnWhenSafe` : `("local_abc", "tour-1", …)` rend `"attente-local_abc-tour-1"`, le même
      nom à chaque appel ; un autre tour donne un autre nom ;
    - `attenteNameWithoutTurnUsesTheEndOfTheTurn` : `turn` nil et `since` à 1 700 000 000,123 s rendent
      `"attente-local_abc-t1700000000123"` ; `since` à 1 700 000 000,1236 s rend `"attente-local_abc-t1700000000124"`,
      l'arrondi au plus proche, quand la troncature donnerait 123 (vérifié le 03/12 par le relecteur du plan) ;
    - `unsafeOrLongIdentitiesAreHashed` : une session `"local_é"`, ou une session de 250 caractères, rend un nom qui
      commence par `attente-h`, fait 25 caractères en ASCII, et reste stable.
  - Dans `SnapshotBuilderTests`, avec `FixtureFolder` et `Samples` des tests existants :
    - `aLoadedRoadmapCarriesWhatTheTimelineShows` : phases, plans, tâches et étapes égalent ce que les fonctions de
      `Presentation` et `Wording` rendent pour les mêmes valeurs. Sous-titres, compteurs, états, et les cases hors tâche
      comptées au plan ;
    - `theNextTaskAndOnlyItsNextStepAreMarked` : une seule tâche `isNext`, une seule étape `next`, dans cette tâche ;
    - `aTaskWhoseStepsAreAllDeferredIsDeferred` ;
    - `aFailedRoadmapIsPublishedAsAFailureWithItsWaits` : `failure` rempli, `title` égal au nom du fichier, aucune
      phase, `headline` nil, et ses attentes d'en-tête présentes ;
    - `rankFollowsTheMenuOrder`, aussi pour `FollowedRoadmaps.menuOrder`, avec une principale qui n'est pas la
      première ajoutée ;
    - `keysAreRelativeToHomeAndNothingCarriesTheHomePath` : sources sous un faux dossier personnel inventé. Aucun
      instantané encodé ne contient ce dossier, contrôlé par `#expect(!texte.contains(maison + "/"))`, sans le recopier
       (le dossier voisin `<maison>X/…`, qui garde son chemin, contient `<maison>` mais pas `<maison>/`). La
      clé commence par `~/`. Une spec hors du dossier personnel garde son chemin, et un dossier voisin qui partage le
      préfixe (`<maison>X/…`) aussi ;
    - `datesAreFlooredToTheSecond` : `since` à 1 700 000 000,9 s et `readAt` à ,4 s donnent des dates à la seconde
      entière, et l'aller-retour de l'instantané encodé reste égal (`.iso8601` tronque les fractions) ;
    - `waitsGoOnTheirPlanOrInTheHeaderAndPointersAreCarried` ;
    - `incompleteSessionsAreSaidInEverySnapshot` : `sessionsComplete` faux donne `.incomplete`, et les avis sont dans
      chaque instantané ;
    - `oneWaitEntryPerWaitPreciseHomeFirst` : une session sur un plan précis de la feuille B, et dans l'en-tête de la
      feuille A d'un autre dépôt placée avant elle, donne une seule entrée, chez B ; une session d'en-tête sur A et C
      donne une entrée chez A ;
    - `aReviewWaitIsPublishedWithTheSessionTitle` : une attente « à relire » donne une entrée, de `kind` `review`, avec
      le titre de la session en `detail` (D3) ;
    - `watchUnavailableAddsTheTimelineWarning` ;
    - `theInputIsTheModelsLayout` : `PublicationInput.make` rend le `WaitBoard.assign` des mêmes fiches, et les avis de
      `Presentation.sessionsNotices`.
- [x] **Étape 2 : lancer et voir rouge** : `swift test --filter "RecordNamingTests|SnapshotBuilderTests"` (forme vérifiée le 03/12).
- [x] **Étape 3 : écrire le code.** `roadmapMenuTitle` rend `"\(titre) — \(roadmapSummary)"`, sauf pour `.noSpecChosen`, qui garde le
  seul nom du fichier (`roadmapSummary` y rend une chaîne vide). Ses tests existants, dans
  `PresentationTests`, doivent rester verts sans retouche : c'est la preuve que rien ne change à l'écran.
- [x] **Étape 4 : lancer et voir vert** : le filtre, puis toute la suite et les tests Python.
- [x] **Étape 5 : commit**, cases cochées.

Contrôle du relecteur : recalculer à la main un sous-titre, un compteur et l'état d'une étape du témoin. Relancer
`RecordNamingTests` contre les vecteurs du registre. Muter `stableHash` en `hashValue` : le test des vecteurs doit
échouer.

### Tâche 3 : ce qu'il faut écrire et effacer (`PublicationPlanner`, `JalonsCore`)

**Fichiers :** créer `Sources/JalonsCore/PublicationPlanner.swift` et `Tests/JalonsCoreTests/PublicationPlannerTests.swift`.

**Interfaces :**
- Consomme `PublicationInput`, `SnapshotBuilder` et `RecordNaming` (Tâche 2), ainsi que `CloudSchema` (Tâche 1).
- Produit :
  - `enum RecordKind: String, Sendable { case feuille, attente }`.
  - `struct DesiredRecord: Sendable, Equatable { name: String; payload: Payload; digest: Data }`, avec
    `var kind: RecordKind`, tiré du `payload`, et
    `enum Payload: Sendable, Equatable { case feuille(format: Int, instantane: Data, specName: String); case attente(feuille: String, titreFeuille: String, question: String, depuis: Date) }`.
    `specName` sert au menu, jamais à l'enregistrement.
    Le `digest` d'une feuille est l'instantané encodé avec `computedAt` à la date 0 ; celui d'une attente, ses quatre
    champs encodés. Le champ `mac` et l'heure de publication sont posés par le magasin.
  - `struct MirrorEntry: Sendable, Equatable { kind: RecordKind; digest: Data?; publishedAt: Date? }`, ce que le Mac sait
    de ses propres enregistrements. Le `digest` vaut nil quand il vient de la relecture de la zone.
  - `struct PublicationPlan: Sendable, Equatable { saves: [DesiredRecord]; deletes: [String]; tooLarge: [TooLargeFeuille]; keptWaits: [String] }`,
    avec des noms triés, et `struct TooLargeFeuille: Sendable, Equatable { name: String; specName: String; bytes: Int }`.
  - `enum PublicationPlanner`, avec `static let heartbeat: TimeInterval = 1200` (D1), `static let sizeLimit = 800_000`,
    `static func desired(_ input: PublicationInput, home: String, mac: String) throws -> [DesiredRecord]` et
    `static func plan(desired: [DesiredRecord], mirror: [String: MirrorEntry], sessionsComplete: Bool, now: Date) -> PublicationPlan`.

Règles de `plan`, chacune tenue par un test et une mutation :
1. Une feuille dont l'instantané dépasse `sizeLimit` va dans `tooLarge`. Elle n'est ni écrite ni effacée : la version
   d'avant reste.
2. Un enregistrement voulu s'écrit s'il est absent du miroir, si son `digest` est nil ou différent, ou, pour une feuille
   seulement, si `now - publishedAt >= heartbeat`.
3. Un enregistrement du miroir qui n'est plus voulu s'efface. Exception : une attente quand `sessionsComplete` est faux,
   qui va dans `keptWaits`.

`desired` rend l'attente avec `feuille: RecordNaming.feuille(mac:key:)` de sa feuille d'accueil, `titreFeuille` égal au
titre de cette feuille et `question` égale au `detail`.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `aNewRecordIsSaved`, `anUnchangedRecordIsNotSavedAgain`, `aChangedRecordIsSaved`.
  - `aRecordReadBackFromTheZoneIsRewritten` : `digest` nil.
  - `aFeuilleIsRewrittenAfterTwentyMinutes` : à 1 199 s, non ; à 1 200 s, oui.
  - `aWaitIsNeverRewrittenByTheHeartbeat` : une attente vieille de 3 h, inchangée, n'est pas réécrite.
  - `anOwnRecordNoLongerWantedIsDeleted` : une feuille plus suivie, une attente résolue.
  - `incompleteSessionsKeepEveryPublishedWait` : l'attente est gardée, `keptWaits` la nomme, et une feuille plus suivie
    s'efface quand même.
  - `aSnapshotOverTheLimitIsNeitherSavedNorDeleted` : instantané de 800 001 octets ; à 800 000 octets, le bord, il
    s'écrit.
  - `theDigestIgnoresTheComputationTime` : deux entrées qui ne diffèrent que par `readAt` donnent le même `digest` ; une
    principale changée donne un `digest` différent.
  - `aWaitNamesItsHomeFeuille`.
- [x] **Étape 2 : lancer et voir rouge** : `swift test --filter PublicationPlannerTests` (forme vérifiée le 03/12).
- [x] **Étape 3 : écrire le code.**
- [x] **Étape 4 : lancer et voir vert** : le filtre, puis toute la suite et les tests Python.
- [x] **Étape 5 : mutations** : chaque mutant posé et prouvé posé (`git diff` non vide) avant le verdict, chaque
  lancement borné (`perl -e 'alarm 120; exec @ARGV' swift test --filter PublicationPlannerTests`) (alarme de perl vérifiée le 03/12 par la campagne de mutation de la phase 2), le travail commité
  avant de muter. Les mutants :
  - M1, le battement retiré ;
  - M2, une attente effacée malgré des fiches incomplètes ;
  - M3, la comparaison par nom seulement, sans `digest` ;
  - M4, le battement appliqué aux attentes ;
  - M5, la garde de taille retirée ;
  - M6, `>=` changé en `>` à 1 200 s.

  Chacun doit faire échouer au moins un test nommé. Le journal de la campagne va dans le dossier `journaux/` de l'espace
  du plan.
- [x] **Étape 6 : commit**, cases cochées.

Contrôle du relecteur : rejouer deux mutants au hasard et lire leur échec.

### Tâche 4 : l'éditeur, sur un magasin factice (`ICloudPublisher`)

**Fichiers :**
- Créer : `Sources/Jalons/PublicationStore.swift`, `Sources/Jalons/ICloudPublisher.swift`,
  `Sources/Jalons/PublicationJournal.swift`, `Tests/JalonsAppTests/FakePublicationStore.swift`,
  `Tests/JalonsAppTests/ICloudPublisherTests.swift`
- Modifier :
  - `Sources/Jalons/AppModel.swift` : `publicationInput`, `orderedTrackers` par `followed.menuOrder`, et `sessionsNotices`
    par `Presentation.sessionsNotices` ;
  - `Sources/Jalons/RoadmapTracker.swift` : `reload` passe par `PublicationSource.read` ;
  - `Tests/JalonsAppTests/AppModelTests.swift`.

**Interfaces :**
- Consomme les Tâches 2 et 3.
- Produit :
  - `enum StoreFailure: Error, Equatable { case zoneMissing, zoneDeletedByUser, noAccount, requestTooLarge, transient(retryAfter: Double?), permanent(String) }`.
  - `struct StoredRecord: Sendable, Equatable { name: String; kind: RecordKind?; mac: String?; publishedAt: Date?; createdAt: Date?; format: Int?; instantane: Data? }`.
  - `protocol PublicationStore: Sendable`, avec trois méthodes :
    - `func prepare() async throws` : compte disponible et zone créée au besoin ;
    - `func fetchAll() async throws -> [StoredRecord]` : toute la zone, de tous les Mac ;
    - `func apply(saves: [DesiredRecord], deletes: [String], mac: String, publishedAt: Date) async throws -> [String: Result<Void, StoreFailure>]`.
  - `@MainActor @Observable final class ICloudPublisher` :
    - `init(store: any PublicationStore, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?, journal: PublicationJournal?, window: Duration = ICloudPublisher.defaultWindow, heartbeatCheck: Duration = .seconds(60), retryBase: Duration = .seconds(5), retryCap: Duration = .seconds(300), requestLimit: (records: Int, bytes: Int) = (400, 1_500_000), now: @escaping () -> Date = Date.init, holding resource: AnyObject? = nil)` ;
      `resource` est ce que l'éditeur garde vivant toute sa vie : le verrou de la Tâche 6 ;
    - `static let defaultWindow: Duration = .seconds(3)`, provisoire jusqu'à la Tâche 9 ;
    - `private(set) var status: Status`, avec `enum Status: Equatable { case waiting, upToDate(Date), failing(since: Date, reason: String), off(String) }` ;
    - `var menuLine: String?` ;
    - les méthodes `start()`, `stop()`, `requestPublication(reason: String)` et `accountChanged()`.
  - `final class PublicationJournal: @unchecked Sendable`, sous verrou, avec `init(url: URL, limit: Int = 1_000_000)`,
    `func write(_ event: String, _ details: String)` et `static let standard: PublicationJournal`, sur
    `~/Library/Logs/Jalons/publication.log`.
  - `AppModel.publicationInput: PublicationInput?` vaut nil tant que la première lecture des fiches n'est pas faite.

Comportement :
- `start()` écrit `depart` au journal, puis observe `input()` par `withObservationTracking`, réinscrit à chaque
  changement. Dans `onChange`, rien ne se lit : la relecture et la réinscription se font dans une tâche `@MainActor` (en
  Swift 6, `onChange` est `@Sendable` et part avant la modification ; vérifié le 03/12 par le relecteur du plan). À chaque
  changement, l'éditeur calcule les `digest`. S'ils diffèrent des derniers calculés, il écrit au journal `changement` avec le compte des
  feuilles et des attentes changées, puis appelle `requestPublication("changement")`.
- `requestPublication` ouvre la fenêtre, ou s'y joint. Si une publication tourne, elle la marque à refaire.
- Une publication à la fois :
  - si la zone n'est pas relue (`zoneRead` faux) : `prepare()`, puis `fetchAll()`, et une ligne `zone`. Le miroir reçoit
    les enregistrements dont `mac` est celui de ce Mac, avec un `digest` nil, et `zoneRead` passe à vrai ;
  - puis `PublicationPlanner.plan`. Un plan vide n'appelle pas `apply` et n'écrit pas de ligne `publication`. Sinon,
    `apply` part par lots (`requestLimit`) ; un lot refusé `requestTooLarge` se coupe en deux et repart ;
  - le miroir se met à jour enregistrement par enregistrement : réussite, il est mis à jour ; effacement, il est retiré ;
    échec, rien ne change ;
  - puis une ligne `publication` au journal : `enregistrees`, `effacees`, `octets`, `duree_ms`, `raison`, et `gardees`
    si besoin ;
  - une publication marquée à refaire repart ensuite ;
  - chaque publication porte la génération du moment : au retour d'un `apply`, les résultats d'une génération périmée
    sont jetés.
- Échecs :
  - `zoneMissing`, levé ou rendu pour un seul enregistrement, remet `zoneRead` à faux, incrémente la génération et
    refait aussitôt une seule fois ;
  - `zoneDeletedByUser` donne `off("données iCloud de Jalons effacées dans les réglages")`, jusqu'au prochain lancement
    ou à `accountChanged()` : rien n'est recréé ;
  - `noAccount` donne `off("aucun compte iCloud sur ce Mac")`, dont `accountChanged()` fait sortir ;
  - `transient` et `permanent` donnent un nouvel essai après `max(retryAfter, retryBase × 2^(n-1))`, plafonné à
    `retryCap`. Le décompte repart de zéro à la première réussite.
- Le battement : tous les `heartbeatCheck`, `requestPublication("battement")`. Le planificateur ne réécrit que les
  feuilles dues.
- `accountChanged()` vide le miroir, remet `zoneRead` à faux, incrémente la génération, quitte `off` et appelle
  `requestPublication("compte")`. `stop()` incrémente aussi la génération, et écrit `arret`.
- `menuLine` :
  - `waiting` et `upToDate` donnent nil, sauf une feuille trop grande :
    « Feuille trop grande pour iCloud, non publiée : <nom du fichier de la spec> (<n> Ko) » ;
  - `failing` donne « Publication iCloud en échec depuis <HH:mm> : <raison> » ;
  - `off` donne « iCloud indisponible, rien n'est publié : <raison> ».
- Le journal parle une liste fermée d'événements, chacun avec ses champs `clé=valeur` :
  - `depart` : `mac`, `fenetre_s`, `battement_s` ;
  - `zone` : `enregistrements`, `de_ce_mac` ;
  - `changement` : `feuilles`, `attentes` ;
  - `publication` : `raison` (`depart`, `changement`, `battement`, `compte`, `nouvel-essai` ou `zone`), `enregistrees`,
    `effacees`, `octets`, `duree_ms`, `lots`, `gardees` ;
  - `echec` : `code` (le cas de `StoreFailure`), `detail` (le code `CKError`), `nouvel_essai_s` ;
  - `refus` : `raison`, écrit par la Tâche 6 ;
  - `taille` : `feuille` (nom d'enregistrement), `octets` ; écrit une fois quand une feuille devient trop grande, même
    plan vide, et `gardees` ne compte alors que les attentes gardées (arbitrage d'exécution du 04/12) ;
  - `arret`.

- [x] **Étape 1 : écrire le faux magasin.**
  - Il est `Sendable` (un `actor`, ou une classe sous verrou).
  - Sa zone est un `[String: StoredRecord]` simulé.
  - Il compte `prepare`, `fetchAll` et `apply`, et note `inFlight` et `maxInFlight`.
  - Il distingue les créations (nom absent de la zone) des mises à jour.
  - Il a une file d'échecs à rendre, levés ou rendus pour un seul enregistrement, et une porte qui suspend `apply`
    jusqu'à son ouverture.
  - Il horodate chaque appel, et simule une limite de requête en nombre d'enregistrements.
  - Les entrées des tests passent par un objet `@Observable` de test, pour que l'observation marche.
- [x] **Étape 2 : écrire les tests, en rouge**, avec une fenêtre de 50 ms et un `retryBase` de 100 ms :
  - `nothingIsPublishedBeforeTheFirstSessionsRead` ;
  - `theFirstPublicationReadsTheZoneThenRewritesWhatIsOwned` : une feuille et une attente périmées de ce Mac sont
    effacées, l'enregistrement d'un autre Mac reste intact, et l'état voulu est écrit ;
  - `aFeuilleUnfollowedWhileQuitDisappearsAtLaunch` ;
  - `changesWithinTheWindowMakeOnePublication` ;
  - `aChangeDuringAPublicationIsPublishedAfterItNeverAlongside` : la porte fermée, une modification, puis la porte
    ouverte. Un second `apply` porte la modification, et `maxInFlight == 1` ;
  - `aTransientFailureIsRetriedAfterTheBackoffNotInALoop` : trois échecs en file. Entre les deux premiers `apply`, un
    écart d'au moins `retryBase`, lu sur les horodatages du faux magasin, puis au moins le double ; puis une réussite.
    Le statut passe par `failing`, puis `upToDate` ;
  - `aMissingZoneIsPreparedAgain`, par les deux voies : `zoneMissing` levé, et rendu pour un seul enregistrement ;
  - `noAccountTurnsPublishingOffAndSaysIt` : la ligne exacte du menu ;
  - `theHeartbeatRewritesFeuillesButNotWaits` ;
  - `aRestartRewritesWaitsAsUpdatesNeverCreations` : un second éditeur, sur la même zone factice, ne crée aucune
    attente ;
  - `incompleteSessionsDeleteNoPublishedWait` ;
  - `aFailedRecordIsRetriedAtTheNextPublication` ;
  - `accountChangeRereadsTheZone` ;
  - `anAccountChangeDuringAPublicationRereadsTheZone` : porte fermée, `accountChanged()`, porte ouverte. Un second
    `fetchAll` a lieu, et les résultats de l'écriture en vol ne reviennent pas dans le miroir ;
  - `anIdleMacDoesNotRereadTheZoneEachMinute` : sans rien à publier, un seul `fetchAll` sur dix passes du battement, et
    aucune ligne `publication` ;
  - `aLargeStartIsSplitIntoRequestsTheServerAccepts` : faux magasin limité à 2 enregistrements par requête, qui rend
    `requestTooLarge` au-delà ; les cinq feuilles s'écrivent toutes, en lots acceptés ;
  - `aSignInAfterNoAccountPublishesAgain` ;
  - `aDeletedZoneStopsUntilAnAccountChange` : `zoneDeletedByUser` donne `off`, le battement ne recrée rien, et
    `accountChanged()` republie ;
  - `theJournalSpeaksTheClosedVocabulary` : chaque événement de la liste, relu dans le fichier par sa forme ;
  - `stopEndsEveryTimer` : plus aucun `apply` après `stop()` ;
  - `theJournalCarriesCountsNeverTitlesOrQuestions` : avec un titre `Titre-ESSAI-7f3a` et une question
    `Question-ESSAI-91c2`, le journal ne contient aucun des deux. Le test les cherche par `#expect(!…contains(…))`, sans
    les recopier dans un message ;
  - `theJournalTurnsOverAtItsLimit` ;
  - `aTooLargeFeuilleIsSaidInTheMenu` ;
  - dans `AppModelTests`, `publicationInputFollowsTheMenuOrderAfterTheFirstSessionsRead`.
- [x] **Étape 3 : lancer et voir rouge** : `swift test --filter "ICloudPublisherTests|AppModelTests"` (forme vérifiée le 03/12).
- [x] **Étape 4 : écrire le code.**
- [x] **Étape 5 : lancer et voir vert.** Le filtre, lancé trois fois de suite, puisque ces tests touchent l'horloge
  (tests-djoko, règle 17). Puis toute la suite et les tests Python.
- [x] **Étape 6 : mutations**, mêmes règles qu'à la Tâche 3 :
  - P1, la garde « une publication à la fois » retirée ;
  - P2, un nouvel essai sans délai ;
  - P3, `zoneMissing` qui ne vide pas le miroir ;
  - P4, la relecture de la zone sautée au démarrage ;
  - P5, le titre écrit au journal ;
  - P6, la modification reçue pendant une publication oubliée ;
  - P7, la génération ignorée au retour d'un `apply` ;
  - P8, les lots retirés, tout en une requête.

  Chacun doit faire échouer un test nommé.
- [x] **Étape 7 : commit**, cases cochées.

Contrôle du relecteur : relire le comptage de `maxInFlight` dans le faux magasin. Un compteur posé hors de la section
suspendue ne verrait pas la course.

### Tâche 5 : CloudKit, droits, identité du Mac et relevé

**Fichiers :**
- Créer : `Sources/Jalons/CloudKitStore.swift`, `Sources/Jalons/ICloudEntitlements.swift`,
  `Sources/Jalons/MacIdentity.swift`, `Sources/Jalons/ICloudSurvey.swift`,
  `Tests/JalonsAppTests/CloudKitStoreTests.swift`, `Tests/JalonsAppTests/ICloudSurveyTests.swift`
- Modifier : `Sources/Jalons/LaunchOptions.swift` (`releveICloud`) et `Sources/Jalons/JalonsApp.swift`. Le relevé
  s'exécute au tout début de `init`, puis l'app quitte : jamais de modèle ni de fenêtre. Sa forme : une tâche détachée,
  attendue par un sémaphore comme l'essai de la phase 1 ; `write(to:)` ne repasse jamais par l'acteur principal ; puis
  `exit(code)`.

**Interfaces :**
- Consomme `PublicationStore`, `StoredRecord` et `StoreFailure` (Tâche 4), et les Tâches 1 à 3.
- Produit :
  - `final class CloudKitStore: PublicationStore, @unchecked Sendable`, avec
    `init(containerIdentifier: String = CloudSchema.container)`. Elle ne se construit qu'après
    `ICloudEntitlements.missingReason() == nil`.
    - `prepare` lit `accountStatus()` :
      - `.available` passe ;
      - `.noAccount` donne `noAccount` ;
      - `.restricted` donne `permanent("compte iCloud restreint")` ;
      - le reste donne `transient(nil)`.
      Puis elle crée la zone, `modifyRecordZones(saving:deleting:)`.
    - `fetchAll` boucle sur `recordZoneChanges(inZoneWith:since:)` tant que `moreComing`.
    - `apply` appelle `modifyRecords(saving:deleting:savePolicy: .allKeys, atomically: false)`. Un `unknownItem` sur
      un effacement compte comme une réussite. Un `zoneNotFound` rendu pour un enregistrement remonte comme
      `zoneMissing`.
  - `static func record(for desired: DesiredRecord, mac: String, publishedAt: Date) -> CKRecord`, qui porte exactement
    les champs du schéma.
  - `static func stored(_ record: CKRecord) -> StoredRecord`.
  - `static func failure(for error: Error) -> StoreFailure` :
    - `zoneNotFound` donne `zoneMissing`, et `userDeletedZone` donne `zoneDeletedByUser` ;
    - `limitExceeded` donne `requestTooLarge` ;
    - `notAuthenticated` donne `noAccount` ;
    - `networkUnavailable`, `networkFailure`, `serviceUnavailable`, `requestRateLimited`, `zoneBusy` et
      `accountTemporarilyUnavailable` donnent `transient(retryAfterSeconds)` ;
    - `quotaExceeded` donne `permanent("quota iCloud dépassé")` ;
    - un autre `CKError` donne `permanent("CKError <code>")` ;
    - une autre erreur donne `permanent("erreur inattendue")`.
  - `enum ICloudEntitlements`, avec `static func missingReason(read: (String) -> Any? = signedValue) -> String?`, et
    `signedValue`, qui lit par `SecTaskCreateFromSelf` et `SecTaskCopyValueForEntitlement`.
    - Les services doivent contenir `CloudKit`, ou valoir `"*"`, et les conteneurs doivent contenir celui du schéma.
      Sinon : « app construite sans profil ».
    - L'environnement doit valoir `Production`. Sinon : « environnement iCloud autre que Production ».
  - `enum MacIdentity`, avec `static func identifier(hostUUID: [UInt8]) -> String` (CryptoKit) et
    `static func current() -> String?` (`gethostuuid`, une attente de 1 s, nil en cas d'échec).
  - `enum ICloudSurvey`, avec deux fonctions :
    - `static func report(snapshots: [RoadmapSnapshot], desired: [DesiredRecord], stored: [StoredRecord]?, missingReason: String?, mac: String) -> (instantanes: String, icloud: String)`,
      fonction pure ;
    - `static func write(to directory: String) async -> Int32`.

    Pour `instantanes.txt`, `write` lit les feuilles suivies dans les réglages (`AppModel.followedKey`,
    `FollowedRoadmaps.menuOrder`), chacune par `PublicationSource.read`, et les fiches par `SessionsScanner`. Ce fichier
    porte une ligne par feuille : rang, nom d'enregistrement, octets, phases, plans, tâches, étapes, attentes. Il porte
    aussi une ligne par plan : `stableHash` du nom du fichier, lu dans la copie de la spec ou dans une autre, tâches,
    étapes, faites, reportées. Il finit par les totaux et le nombre d'attentes distinctes.

    Pour `icloud.txt`, sans droits, il dit « droits iCloud absents : <raison> » et rien d'autre. Avec droits, il porte une
    ligne par enregistrement : type, nom, « ce Mac » ou « autre Mac », publié et créé (date et heure locales), format,
    octets, et les comptes de l'instantané décodé. Il finit par la comparaison : feuilles et attentes de ce Mac contre
    celles calculées ici, manquantes et en trop.

    Codes de sortie : 0 en réussite, 1 si les droits manquent ou si la lecture échoue.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `recordsCarryExactlyTheDeployedFields` : `Set(allKeys())` d'une feuille égale `["format", "instantane", "mac", "publieLe"]`
    (`allKeys()` n'est pas trié, vérifié le 03/12 par le relecteur du plan),
    et celles d'une attente `["depuis", "feuille", "mac", "question", "titreFeuille"]`. Les valeurs sont relues.
  - `storedReadsBackWhatRecordWrote`.
  - `errorsAreClassified` : un tableau de `CKError(code, userInfo: [CKErrorRetryAfterKey: 7.0])` donne les
    `StoreFailure` ci-dessus, et `retryAfter` vaut 7.
  - `entitlementsWithoutCloudKitOrContainerOrProductionAreRefused` : `read` simulé, quatre cas, chacun avec sa raison.
  - `macIdentityIsStableAndHidesTheUUID` : les octets 0 à 15 donnent `"mac-6aa992a18d7a5dab"`, vérifié le 03/12 par
    Python. Le résultat ne contient pas l'UUID en hexadécimal, et d'autres octets donnent une autre identité.
  - `theSurveyCountsWithoutTitlesOrQuestions` : enregistrements inventés, dont un d'un autre Mac. Comptes et comparaison
    justes, et ni `Titre-ESSAI-7f3a` ni `Question-ESSAI-91c2` dans les deux textes.
  - `theSurveyWithoutEntitlementsSaysSoAndNothingElse`.
- [x] **Étape 2 : lancer et voir rouge** : `swift test --filter "CloudKitStoreTests|ICloudSurveyTests"` (forme vérifiée le 03/12).
- [x] **Étape 3 : écrire le code.**
- [x] **Étape 4 : lancer et voir vert** : le filtre, puis toute la suite et les tests Python.
- [x] **Étape 5 : essai sur les vraies données, en lecture seule** (tests-djoko, règle 6).
  - `scripts/build-app.sh --sortie "$(mktemp -d)"` (forme vérifiée le 02/12 par `signer-essai.sh` de la phase 1 ; sa
    dernière ligne donne le chemin de l'app), puis lancer son binaire avec
    `-releveICloud ~/Dev/jalons/.superpowers/sdd/2026-12-03-jalons-iphone-phase-3-publication/releves/adhoc-$(date '+%Y%m%d-%H%M%S')`.
  - Attendu : code 1, `icloud.txt` qui dit « droits iCloud absents : app construite sans profil », aucun plantage, et
    `instantanes.txt` rempli depuis les vraies feuilles, chacune sous 800 000 octets.
- [x] **Étape 6 : commit**, cases cochées.

Contrôle du relecteur, et contrôle de risque de la tâche :
- Le contrôleur écrit d'abord `verifications/compter-cases.py`, un compteur indépendant en Python. Pour les plans
  `phase-N` du dossier de chaque spec suivie, il compte les tâches et les étapes sous chaque titre de tâche, blocs de code
  écartés. Il les rend par `stableHash` du nom du fichier, avec le FNV du registre.
- Le relecteur compare plan par plan, pour les plans lus dans la copie de la spec, ce compteur au `instantanes.txt` de
  l'étape 5. Attendu : aucun écart.

### Tâche 6 : branchement, verrou, menu et README

**Fichiers :**
- Créer : `Sources/Jalons/PublicationLock.swift`, `Sources/Jalons/PublicationSetup.swift`,
  `Tests/JalonsAppTests/PublicationSetupTests.swift`
- Modifier :
  - `Sources/Jalons/LaunchOptions.swift` : `publishes` ;
  - `Sources/Jalons/AppModel.swift` : `publisher`, `publicationOffLine` et `publicationLine` ;
  - `Sources/Jalons/JalonsApp.swift` ;
  - `Sources/Jalons/MenuContent.swift` : une ligne après les avis des fiches ;
  - `README.md`, en anglais puis en français : la publication dans iCloud, l'option `-releveICloud`, le journal.

**Interfaces :**
- Consomme les Tâches 4 et 5.
- Produit :
  - `LaunchOptions.publishes: Bool` : vrai seulement sans `-specPath`, `-snapshotDir`, `-sessionsDir`, `-settingsSuite`,
    `-noWatch`, `-releveICloud`, `-quitAfterSnapshot` ni `-appearance`.
  - `final class PublicationLock`, avec `static func acquire(at url: URL) -> PublicationLock?`. Elle crée le dossier,
    ouvre le fichier et pose `flock(LOCK_EX | LOCK_NB)`. Le descripteur reste ouvert tant que l'objet vit (`deinit` le
    ferme), et l'éditeur garde l'objet (`holding:`). L'appel rend nil si un autre descripteur tient le verrou, même dans
    le même processus. `flock` seulement, jamais `lockf` ni `fcntl` : mesuré le 03/12 par le relecteur du plan, `lockf`
    laisse un même processus le prendre deux fois. Chemin par défaut :
    `~/Library/Application Support/Jalons/publication.verrou`.
  - `@MainActor enum PublicationSetup` :
    - `static func make(model: AppModel, options: LaunchOptions, entitlements: () -> String?, identity: () -> String?, lock: () -> PublicationLock?, store: () -> any PublicationStore, journal: PublicationJournal?) -> (publisher: ICloudPublisher?, offLine: String?)` ;
    - les valeurs par défaut sont les vraies : `ICloudEntitlements.missingReason`, `MacIdentity.current`, le verrou par
      défaut et `CloudKitStore()`.
- Ordre des refus, chacun avec sa ligne exacte. Aucun refus n'appelle `store()` :
  1. `!options.publishes` : « Publication iCloud coupée : option de mise au point » ;
  2. une raison des droits : « iCloud indisponible, rien n'est publié : <raison> » ;
  3. pas d'identité : « iCloud indisponible, rien n'est publié : identité du Mac illisible » ;
  4. verrou pris : « iCloud : une autre Jalons publie déjà, rien n'est publié ici ».

  Les refus 2 à 4, en marche normale seulement, écrivent une ligne `refus` au journal : c'est le témoin positif de la
  Tâche 10, étape 7. Un refus 1 n'écrit rien.

  Sinon, l'éditeur se crée, avec `PublicationJournal.standard`, et démarre. `NSNotification.Name.CKAccountChanged` le
  relie à `accountChanged()`.

- [x] **Étape 1 : écrire les tests, en rouge.**
  - `debugOptionsNeverPublish` : chaque option de mise au point donne `publishes == false`, et `make` n'appelle ni
    `entitlements`, ni `store`, ni `lock`. Sans option, `publishes == true`.
  - `aMissingEntitlementNeverBuildsTheStore` : la ligne exacte, et `store` jamais appelé.
  - `theTestProcessItselfHasNoICloudEntitlement` : le vrai `ICloudEntitlements.missingReason()`, dans le processus de
    test, rend une raison. C'est la preuve, dans un vrai processus sans droits, que le contrôle les lit.
  - `aSecondPublisherIsRefusedByTheLock` : deux `acquire` sur le même fichier temporaire. Le second rend nil ; une fois
    le premier libéré, l'appel réussit.
  - `theLockLivesAsLongAsThePublisher` : après un `make` qui rend un éditeur, un `acquire` sur le même chemin rend nil.
  - `aRefusalIsJournaled` : un refus des droits écrit une ligne `refus`, et une option de mise au point n'en écrit pas.
  - `theMenuShowsThePublicationLine` : `publicationLine` pour `off`, `failing` et une feuille trop grande ; nil quand
    tout va bien.
- [x] **Étape 2 : lancer et voir rouge** : `swift test --filter PublicationSetupTests` (forme vérifiée le 03/12).
- [x] **Étape 3 : écrire le code et le README.** Le README est relu contre les Contraintes globales : aucun chemin
  personnel, aucune valeur réelle.
- [x] **Étape 4 : lancer et voir vert** : toute la suite et les tests Python. Puis `scripts/build-app.sh` (vérifié le
  03/12 par la publication de la 0.5.0) :
  `codesign -d --entitlements - build/Jalons.app`, sortie masquée, ne montre aucune clé iCloud.
- [x] **Étape 5 : commit**, cases cochées.

Contrôle du relecteur : relancer le relevé de la Tâche 5 sur la tête de la tâche. Muter l'ordre de `make`, droits lus
après la construction du magasin : `aMissingEntitlementNeverBuildsTheStore` doit échouer.

### Tâche 7 : la signature avec le profil (`publication.py`)

**Fichiers :**
- Modifier :
  - `scripts/publication.py` ;
  - `scripts/tests/test_publication.py`. Ses lecteurs, à adapter :
    `test_signature_binaire_puis_paquet_sans_deep_ni_droits`, `test_droits_inattendus_refus`, le paramètre `droits` de
    `FauxOutils`, et tous les tests qui publient avec une identité Developer ID. Relevé le 03/12 par
    `git grep -n -E 'self\.publier\(|publication\.publier\(' -- scripts/tests` : 45 lignes, dont 7 en répétition ;
  - `scripts/publier.sh` : l'en-tête, avec la variable `PROFIL_APPROVISIONNEMENT` ;
  - `README.md` : « Publishing a version » et « Publier une version ».

**Interfaces :**
- `PROFIL_DEFAUT` vaut `~/Library/Developer/Jalons/developer-id.provisionprofile`. `PROFIL_APPROVISIONNEMENT` le
  remplace, et la nature du profil reste contrôlée.
- `lire_profil(o, chemin) -> dict` passe par `security cms -D -i`, par `o.lancer_muet`.
- `verifier_profil(profil, empreinte, maintenant) -> list[str]` rend les avertissements, et lève `Refus` dans ces cas :
  - `ProvisionsAllDevices` faux ou absent, ou `ProvisionedDevices` présent ;
  - plateforme sans `OSX` ;
  - autre chose qu'un certificat ;
  - SHA-1 du certificat différent de l'empreinte de l'identité qui signe ;
  - environnement autre que `"Production"` ou `["Production"]` ;
  - conteneur absent ;
  - services sans `CloudKit` ni `"*"` ;
  - `application-identifier` différent de `<team-identifier>.io.github.djoko-cli.jalons` ;
  - profil expiré, ou certificat expiré (`openssl x509 -inform DER -noout -enddate`, par
    `lancer_muet`).

  Elle avertit à moins de 90 jours de l'échéance du certificat ou du profil.
- `droits_du_profil(profil) -> dict` rend cinq clés :
  - `com.apple.application-identifier` et `com.apple.developer.team-identifier`, recopiées du profil ;
  - `com.apple.developer.icloud-container-identifiers` égale `["iCloud.io.github.djoko-cli.jalons"]` ;
  - `com.apple.developer.icloud-services` égale `["CloudKit"]` ;
  - `com.apple.developer.icloud-container-environment` égale `"Production"`.
- Ordre des gestes, hors répétition :
  1. vérifications, profil compris ;
  2. assemblage, puis `strip` ;
  3. profil copié dans `Contents/embedded.provisionprofile` ;
  4. plist des droits écrit en mode 600 dans le dossier de travail ;
  5. signature du binaire, puis du paquet, toutes deux avec `--entitlements` : signer le paquet réécrit la signature
     de son exécutable principal ;
  6. vérification : droits signés égaux aux cinq clés, ni plus ni moins, et profil embarqué identique octet pour octet à
     la source ;
  7. archive de soumission et sa garde, puis notarisation et agrafe ;
  8. archive finale et sa garde. Les deux gardes retirent `Contents/embedded.provisionprofile` de la copie avant de
     chercher (§ 7), dans `copie_sans_signatures`, qui leur est commune.
- La chaîne du profil suit l'identité, pas la répétition. Signée Developer ID (publication, ou répétition), l'app lit et
  contrôle le profil, l'embarque et signe ses droits. Signée ad hoc (répétition seulement), rien de tout cela :
  `test_ad_hoc_en_repetition_sans_notarisation` reste vrai. Une répétition n'est jamais lancée : son identifiant diffère
  de celui du profil.

- [x] **Étape 1 : adapter `Base` et `FauxOutils`.**
  - `Base.setUp` écrit un profil inventé dans le dossier d'essai, et `env()` pose `PROFIL_APPROVISIONNEMENT`.
  - `FauxOutils` rend par défaut les cinq droits tirés de ce profil.
  - Un profil inventé : équipe `ABCDE12345`, certificat `b'certificat-essai'`.
  - `EMPREINTE` devient le SHA-1 majuscule de ce certificat, toujours 40 chiffres hexadécimaux pour les tests du masque.
  - `security cms` rend le profil en plist, et `openssl … -enddate` rend une date.
- [x] **Étape 2 : écrire les tests, en rouge.**
  - `test_profil_absent_refus`, avec un message qui nomme la variable.
  - `test_profil_de_developpement_refus`, `test_profil_d_un_autre_certificat_refus`, `test_profil_hors_production_refus`,
    `test_profil_sans_conteneur_refus`, `test_profil_expire_refus`, `test_certificat_expire_refus`.
  - `test_certificat_proche_de_son_echeance_avertit` : il le dit, et la publication continue.
  - `test_profil_embarque_avant_la_signature`, qui contrôle l'ordre des gestes.
  - `test_droits_tires_du_profil_et_seuls`, `test_droits_signes_en_trop_refus` (avec `keychain-access-groups`),
    `test_plist_des_droits_en_600_hors_du_depot`.
  - `test_garde_retire_le_profil_embarque` : un profil qui porte le titulaire et l'équipe passe. Les mêmes octets dans
    une autre ressource sont refusés.
  - `test_repetition_ad_hoc_sans_profil_ni_droits` et `test_repetition_developer_id_avec_profil_et_droits`.
  - `test_garde_retire_le_profil_embarque` couvre les deux gardes, de soumission et finale.
- [x] **Étape 3 : lancer et voir rouge** :
  `env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_publication.py'`.
- [x] **Étape 4 : écrire le code.**
- [x] **Étape 5 : lancer et voir vert** : les tests Python, au départ 87, et toute la suite Swift.
- [x] **Étape 6 : mutations.** Un mutant par refus de `verifier_profil`, un pour le retrait du profil par la garde, un
  pour la comparaison des droits signés. Chacun doit faire échouer un test nommé.
- [x] **Étape 7 : témoins réels, en lecture seule, sans rien signer.**
  - Un petit script de l'espace du plan appelle `lire_profil` et `verifier_profil` sur le vrai profil, avec l'empreinte
    de la vraie identité. Attendu : accepté, sans avertissement avant 2031.
  - Le même script, sur `developpement-pris-par-erreur.provisionprofile`. Attendu : refusé, raison « profil de
    développement ».
  - Sortie masquée.
- [x] **Étape 8 : commit**, cases cochées.

Contrôle du relecteur : rejouer le témoin négatif réel, et lire dans le diff que le plist des droits naît en 600 avant
d'être rempli.

### Tâche 8 : relecture finale de la branche (Opus)

- [x] **Étape 1 : la fiche.** Le relecteur relit la branche sur une révision figée (`git worktree add --detach` à la tête
  de `publication-icloud`), avec la spec, ce plan et `git diff main...publication-icloud`. Les mineurs hérités des
  relectures de tâche sont pointés contre la tête avant l'envoi. Contrôles de risque nommés :
  - le relevé ad hoc de la Tâche 5, relancé sur la révision, contre le compteur indépendant ;
  - les deux témoins réels du profil (Tâche 7) ;
  - les campagnes de mutation des Tâches 3, 4 et 7, relues dans leurs journaux, mutant par mutant ;
  - la recherche des appelants de chaque fonction modifiée de `JalonsCore` (`git grep`).
- [x] **Étape 2 : traiter chaque constat.** Un correctif borné part à un agent neuf, avec une fiche écrite
  (plans-djoko, règle 5). Le rapport et le sort de chaque constat vont dans `relecture-finale.md` de l'espace du plan.

### Tâche 9 : candidate notarisée et mesure de la fenêtre

- [x] **Étape 1 (Djoko) : la version.** Question à alternatives : « 0.6.0, ou un autre numéro ? ». La publication sur
  GitHub se décide après le banc (Tâche 11).
- [x] **Étape 2 : la version dans la branche.**
  - `VERSION` monte dans `scripts/build-app.sh`.
  - `/usr/bin/grep -rn '0\.5\.0' --exclude-dir=.build --exclude-dir=build --exclude-dir=.superpowers --exclude-dir=.git --exclude-dir=__pycache__ . | ~/.claude/outils/masquer`,
    chaque occurrence classée : à monter, historique à garder, ou version d'un autre composant. Lancée le 03/12 sur
    `main`, hors ce plan, elle trouve trois lignes :
    - `VERSION` dans `scripts/build-app.sh`, à monter ;
    - le titre 0.5.0 de `NOTES-VERSIONS.md`, historique à garder ;
    - une valeur refusée dans `test_publication.py`, à garder.
  - `NOTES-VERSIONS.md` reçoit une section 0.6.0, anglais puis français.
  - Les deux suites passent, puis commit « Version 0.6.0 : publication de l'état dans iCloud ».
- [x] **Étape 3 : la liste de la garde.** `cp -p ~/Dev/jalons/garde.local.txt` dans la copie, `git check-ignore` du
  fichier, et son mode relu (600).
- [x] **Étape 4 : répétition.** `/usr/bin/env NOTARISER=0 /bin/bash scripts/publier.sh --repetition 0.6.0`, la forme
  employée pour la 0.5.0 : signée Developer ID, sans notarisation. Elle éprouve le profil (lu, contrôlé, embarqué), les
  droits signés et la garde finale, sans lancer l'app. Attendu : « produits : build/repetition/0.6.0 », et aucun refus
  du profil.
- [x] **Étape 5 : publication notarisée**, session déverrouillée, Djoko présent.
  - `bash scripts/publier.sh 0.6.0` se lance dans un onglet du Terminal, sortie suivie à travers la liste blanche de la
    phase 2 (`suivre-publication.sh`, `filtre-publication.txt`, recopiés dans l'espace du plan).
  - `bash ~/.claude/outils/guetter.sh` attend la fin.
  - Attendu : « notarisation acceptée », « app agrafée et acceptée par Gatekeeper », « produits :
    build/publication/0.6.0 ».
- [x] **Étape 6 (Djoko) : installer la candidate.**
  - `installer-0.6.0.sh`, recopié de `installer-0.5.0.sh` par différence : versions, dossier de mise de côté.
  - Il quitte Jalons : Djoko donne son « prêt » dans un message à lui.
  - Puis `pgrep -x Jalons`, deux fois à 10 s d'écart : la même app vit, sans refus de signature.
  - Le journal porte `depart` (droits présents, compte disponible) puis une `publication` de raison `depart`.
- [x] **Étape 7 : premier relevé.**
  - `~/Applications/Jalons.app/Contents/MacOS/Jalons -releveICloud ~/Dev/jalons/.superpowers/sdd/2026-12-03-jalons-iphone-phase-3-publication/releves/candidate-$(date '+%Y%m%d-%H%M%S')`.
  - Attendu : toutes les feuilles suivies dans `icloud.txt`, de « ce Mac » ; autant d'attentes que d'attentes
    distinctes dans `instantanes.txt` ; comparaison sans écart. Aucune ligne « autre Mac » ni « sans Mac » : la
    Production a été vidée de ses témoins à la clôture de la phase 1 (seize effacés, registre de la phase 1, T7 é3).
    Sinon, question à Djoko : effacer ces reliquats par la console, avec son accord, et le noter pour la phase 4.
  - Ce relevé refait la preuve d'écriture de la phase 1 avec une Jalons notarisée, et la consigne au registre.
- [x] **Étape 8 : témoin de l'instrument.**
  - Le contrôleur fait suivre une spec inventée de l'espace du plan (`banc/spec-essai.md` et son plan) par
    `open -g -a Jalons <spec>`.
  - Il coche trois cases à des heures notées par `date`, à 30 s d'écart.
  - Attendu : trois lignes `changement` à ces heures, à 2 s près, et les publications qui suivent.
  - Si le journal les rate, la mesure ne part pas.
- [x] **Étape 9 : mesure en usage réel.**
  - Au moins 2 h de marche, avec au moins une session d'agent qui coche un plan suivi. Critère d'arrêt : au moins 30
    lignes `changement`.
  - `fenetre.py` (espace du plan) rejoue les `changement` pour W dans {1, 2, 3, 5, 10, 20} s. Il ne compte que les
    publications non vides (`enregistrees` + `effacees` > 0), et donne leur nombre et le délai p95 entre la première modification et l'accusé. Il donne aussi la durée des écritures (p50,
    p95) et les erreurs par code.
  - Avant la mesure, `fenetre.py` passe sur un journal inventé aux réponses connues, dans la même commande que sa
    première lecture : 3 rafales espacées de 30 s donnent 3 publications à W = 3 s, et une rafale de 4 changements à
    1,5 s d'écart (0, 1,5, 3 et 4,5 s) en donne 1 à W = 5 s et 2 à W = 2 s (observation 0323).
  - Trois issues : mesure faite ; changements trop peu nombreux, et la mesure se prolonge ; erreurs (limite de débit,
    échecs), à diagnostiquer avant tout choix.
- [x] **Étape 10 : décision, par une règle écrite avant la mesure.**
  - On prend la plus petite W de {2, 3, 5, 10} s dont le nombre de publications dépasse de moins de 10 % celui de
    W = 20 s ; à défaut, 10 s.
  - Contrainte : W + p95 d'une écriture ≤ 15 s, pour garder la marge des 30 s de la phase 4.
  - Si W n'est pas 3 s : `ICloudPublisher.defaultWindow` change, avec la spec (§ 1 et « Laissé au constructeur »), un
    commit, puis les étapes 5 à 7 se refont.

### Tâche 10 : banc avec Djoko, sur la candidate notarisée

Chaque geste de Djoko s'annonce dans un message à lui, un geste par message (observation 0271). Ce message dit ce qu'il
fait, ce qu'il regarde, et pose une question à alternatives. Chaque mesure se lit dans un relevé ou au journal, avant le
verdict.

- [x] **Étape 1 : témoin du relevé.** La feuille inventée de la Tâche 9 est dans `icloud.txt`, avec ses phases ; les
  feuilles réelles aussi.
- [x] **Étape 2 : tâche cochée.** Le contrôleur coche une case du plan inventé et note l'heure. Attendu : dans W + 10 s,
  le relevé montre la case de plus et `publieLe` avancé. Délai mesuré au journal.
- [x] **Étape 3 (Djoko) : « Ne plus suivre ».** Djoko retire la feuille inventée par le menu. Attendu : l'enregistrement
  disparaît du relevé suivant.
- [x] **Étape 4 (Djoko) : une vraie attente.**
  - Le contrôleur finit un tour sur une question. Attendu : la main violette sur la frise, et un enregistrement
    `Attente` au relevé, avec son heure de création.
  - Djoko répond. Attendu : l'enregistrement disparaît, délai noté.
- [x] **Étape 5 (Djoko) : relance.**
  - Djoko quitte Jalons par le menu, puis la rouvre (`open -a Jalons`).
  - Attendu : les attentes ont les mêmes dates de création qu'avant, donc aucune recréation ; les feuilles sont
    republiées.
- [x] **Étape 6 : battement.** Après 20 min sans changement, le journal porte `raison=battement`, et le relevé montre
  `publieLe` avancé pour chaque feuille.
- [x] **Étape 7 (Djoko) : app sans profil.**
  - Le contrôleur quitte la candidate et lance le binaire ad hoc de la branche en marche normale.
  - Djoko ouvre le menu. Question : « la ligne dit “iCloud indisponible, rien n'est publié : app construite sans
    profil”, autre chose, ou pas de ligne ? ».
  - Le journal porte une ligne `refus` (raison : app construite sans profil), témoin positif, et aucune ligne `zone`,
    `publication` ni `echec` ; le processus vit toujours 10 s après.
  - On rouvre la candidate.
- [x] **Étape 8 : lecture par jeton de changements** (risque de la spec). Des relevés à 0,5, 2 et 5 s après une
  publication disent quand la modification devient visible à `recordZoneChanges`. Trois issues, au registre et dans
  « Risques ».
- [x] **Étape 9 (Djoko, facultative) : l'iPhone.** Si l'app témoin de la phase 1 est encore installée, « Lire les
  feuilles » liste les feuilles du Mac et leur `publieLe`.

### Tâche 11 : report sur `main`, spec, version et clôture

- [x] **Étape 1 : relire les correctifs.** Les correctifs nés après la Tâche 8 sont relus par un agent neuf (Sonnet)
  sur le diff depuis la révision relue.
- [x] **Étape 2 : report sur `main`**, par `git -C ~/Dev/jalons merge --ff-only publication-icloud`, décidé par ce plan.
  - Si `main` a bougé, demander à Djoko avant toute autre forme.
  - Les deux suites passent sur `main`, puis on pousse (verdict du garde `pre-push`).
- [x] **Étape 3 : spec.**
  - § 1 : la fenêtre mesurée.
  - « Risques » :
    - écriture d'une Jalons notarisée constatée ;
    - lecture par jeton de changements mesurée ;
    - tailles réelles ;
    - fait démenti « 3 feuilles », avec ses suites au registre.
  - « Laissé au constructeur » : le délai fixé.
  - Case « Phase 3 » cochée.
  - Contrôle Jalons : `frise.png` non vide et `barre-des-menus.png` lue. Puis le bouton de Djoko,
    `open -g -a Jalons "$HOME/Dev/jalons/docs/superpowers/specs/2026-11-29-jalons-iphone-design.md"`.
- [x] **Étape 4 (Djoko) : publication de la version.** Question : publier la 0.6.0 sur GitHub maintenant (étiquette,
  page de la version avec les notes en anglais puis en français, archive et `SHA256SUMS`), ou plus tard.
- [ ] **Étape 5 : clôture.** La liste de plans-djoko (règle 20), recopiée :
  1. Case de la feuille de route cochée, statut du backlog posé, contrôle Jalons.
  2. Inventaire de tout l'arbre ignoré de la copie (`git status --porcelain --ignored`, ou `find .superpowers -newer
     <repère du début du plan>`), jamais une liste de dossiers nommés. Chaque fichier absent de la destination est
     copié sans écraser (`cp -pn`), prouvé par `diff -rq` au code 0.
  3. Remontée et copie soumises à Djoko dans une même question.
  4. Suppression de l'espace SDD, dans un appel à part : chemin exact `.superpowers/sdd/<plan>/`, jamais la copie
     elle-même, que l'app gère ; corbeille par défaut ; accord posé à l'étape 3.

  Écarts, avec leur raison. L'espace du plan est gardé, comme ceux des phases 1 et 2 : il porte les preuves et sert à
  la passation de la phase 4. La copie `.superpowers/wt-publication` et sa branche, créées par ce plan et non par l'app,
  se suppriment à sa place, une fois leur code sur `main`, avec l'accord de Djoko posé à l'étape 3 et dans un appel à
  part.
- [ ] **Étape 6 : passation de la phase 4**, dans les notes partagées des sessions. Elle porte :
  - le contrat (format 1, champs, noms d'enregistrements, identité du Mac) ;
  - ce que l'iPhone doit traiter : `newerFormat`, `failure`, `sessions` `incomplete`, deux Mac, `publieLe` battu toutes
    les 20 min ;
  - la fenêtre mesurée et la latence du jeton de changements ;
  - le relevé et le journal.
