# Jalons, bancs, phase 2 : l'iPhone, étapes avec vous et passages sur la frise — plan

> **Pour les agents :** voie courte (CLAUDE.md de Djoko). Le contrôleur exécute lui-même, dans une seule session, de la
> Tâche 1 à la clôture ; seules les relectures (Tâches 7 et 9) et, au besoin, une correction bornée partent à un agent
> neuf. Les étapes se cochent (`- [ ]`) au moment où leur ligne du registre (`progress.md` de l'espace du plan) les dit
> tenues. Titres en `### Tâche N` : la fiche d'un agent est la section de sa tâche recopiée telle quelle, suivie des
> « Contraintes globales » et du « Point de relecture » (plans-djoko, règle 8).

**But :** l'app de l'iPhone montre les étapes avec vous et les passages comme le Mac (silhouette rose, « encore N avec
vous » sur la tâche et la phase, « k/n » et chevron d'une étape à passages), l'app 0.8.0 lit toujours l'instantané, puis
la version 0.9.0 sort.

**Architecture :**

- `JalonsSnapshot` : `StepSnapshot` gagne `withYou` et `passageOf`, `PlanSnapshot` gagne `looseWithYou` (D1) ; tous
  facultatifs, absents du JSON quand ils sont vides ; `currentFormat` reste 1.
- `JalonsCore` : le Mac remplit ces champs par les règles de la phase 1 (`AvecToi`). Une extension de `TaskSnapshot` et
  de `PhaseSnapshot` relit les mêmes règles dans l'instantané, comme `TaskSnapshot.progress` pour le camembert, et un
  test de parité compare chaque valeur au Mac.
- `JalonsLecture` : `Lecture.frise` range les passages sous leur étape et porte les comptes.
- `JalonsSignes` : la silhouette et le compte rose deviennent des vues partagées, que le Mac reprend telles quelles.
- `iPhone/` : `FriseView` les dessine ; les feuilles inventées et `captures.sh` les mettent au banc dans le simulateur.

**Pile :** Swift 6.4.4 (`swift --version`, 15/12/2026), Swift Testing, SwiftUI (macOS et iOS), simulateur iPhone 17
(iOS 27.0, en-tête de `iPhone/captures.sh`), XcodeGen et `iPhone/construire.sh` pour l'iPhone réel.

**Spec :** `docs/superpowers/specs/2026-12-09-jalons-bancs-design.md`, § 1 à 4 et 6, « Anti-buts », « Propriétés
perçues » (ligne « iPhone »), « Feuille de route », case « Phase 2 ».

**Validation :** D1 et D6 tranchés par le rédacteur le 15/12/2026 : ce sont des choix de construction, que les règles de
Djoko et la spec règlent. Restent à Djoko le numéro de version (Tâche 8), les gestes du banc et la publication.

**Copie de travail :** `~/Dev/jalons/.superpowers/wt-bancs-iphone`, branche `bancs-iphone`, partie de `main`. La
session d'exécution s'ouvre sur `~/Dev/jalons`, sans worktree de l'app : `garde.local.txt` et
`iPhone/Config/Local.xcconfig`, ignorés par git, n'existent que là (plans-djoko, règle 15). Exécuté dans une copie, le
plan peut faire reculer la phase 2 dans Jalons tant que `main` n'a pas le travail.

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-15-jalons-bancs-phase-2-iphone/` (registre `progress.md`,
journaux, fiches, rapports), ignoré par git.

## Faits relevés (15/12/2026, `main` à `8974406`)

- `StepSnapshot` n'a que `label` et `state` (`Sources/JalonsSnapshot/RoadmapSnapshot.swift:17-24`). `PlanSnapshot` porte
  les compteurs du plan, cases hors tâche comprises (`SnapshotBuilder.swift:126-128`), mais aucune case hors tâche
  (`RoadmapSnapshot.swift:69-89`). `currentFormat` vaut 1 (`:121`) ; « un champ facultatif ajouté ne change pas le
  format » (`:115-119`).
- Un script Swift 6.4.4 du 15/12 montre trois choses :
  - `JSONEncoder` omet une clé facultative nulle : `{"label":"a","state":"todo"}` pour une étape sans marque, comme
    l'ancien type ;
  - un type sans les nouveaux champs lit un JSON qui les porte ;
  - un JSON sans eux se lit, avec des champs nuls.
- Côté iPhone, les étapes de l'instantané n'ont que deux lecteurs : `Lecture.frise` (`Sources/JalonsLecture/Frise.swift:159-160`)
  et `TaskSnapshot.progress` (`Sources/JalonsCore/Progress.swift:33-40`). Relevé par
  `git grep -n -E "\.steps([^[:alnum:]_]|$)"`, avec le témoin `Frise.swift:159` trouvé. Les widgets et l'Activité ne
  lisent pas les étapes.
- L'iPhone dessine les étapes à plat (`iPhone/Jalons/FriseView.swift:338-381`). La ligne d'une phase est
  `PhaseView.entete` (`:234-257`).
- Le Mac (`Sources/Jalons/TimelineView.swift:414-522`) :
  - la silhouette va sur la ligne de l'étape d'un groupe avec vous, jamais sur un passage ;
  - le « k/n » et le filet des passages sont roses pour un groupe avec vous ;
  - dans un groupe déplié d'office, le premier passage à faire porte le glyphe « étape suivante » ;
  - le compte d'une phase ne se montre que si elle n'est pas cochée (`:209`), celui d'une tâche toujours (`:327`) ;
  - une phase est `done` si et seulement si sa case est cochée (`Progress.swift:149-152`).
- Le précédent du camembert : deux fonctions jumelles, `ParsedTask.progress` et `TaskSnapshot.progress`, et le test de
  parité `theSnapshotShareOfATaskIsTheMacShare` (`Tests/JalonsCoreTests/SnapshotBuilderTests.swift:73-94`).
- Les plans réels (144 plans des dépôts de Djoko, le 15/12, cases comptées hors des blocs de code) portent 412 cases
  marquées dans des tâches, aucune hors tâche (témoin : 23 cases hors tâche dans 5 plans) et aucune en retrait (témoin :
  25 cases en retrait).
- L'iPhone relit iCloud à chaque passage au premier plan (`iPhone/Jalons/JalonsiPhoneApp.swift:128-155`). Son journal,
  `Library/jalons.log` dans le conteneur du groupe `group.io.github.djoko-cli.jalons`, note `premier-plan`, `lecture` et
  `rendu`, jamais une frise.
- Le Mac republie tout à son départ : « publication raison=depart enregistrees=14 » au départ de la 0.8.0, le 15/12 à
  18 h 57. Ce compte ne témoigne donc pas que rien ne bouge.
- Seule une app signée Developer ID publie dans iCloud. Le banc passe donc par une candidate notarisée au vrai
  identifiant, comme en 6a et 6b ; l'installeur modèle est `installer-0.8.0.sh`, dans `.superpowers/bancs-main/`.
- `iPhone/zone-capture.swift` mesure une zone autour d'un texte lu par Vision et imprime `orange=N ecart=M`.
  `captures.sh` lit le compte d'orange par `${mesure#orange=}` et l'écart par `${mesure##*ecart=}` (`:298`, `:316`).

- Les vérifications du rédacteur sont dans `verifications/` de l'espace du plan : le script JSON, le test jetable du
  plan inventé et ses valeurs.

## Décisions

- **D1, le compte hors tâche.**
  - Le manque : la spec, § 6, ne fait gagner des champs qu'à `StepSnapshot`. Or, sur le Mac, le compte d'une phase
    compte aussi les cases hors tâche de ses plans (§ 3), que l'instantané ne porte pas.
  - Proposition : `PlanSnapshot.looseWithYou: Int?`, les étapes avec vous hors tâche qui restent, calculées par
    `AvecToi` sur le Mac, nil quand il n'y en a aucune. Sur l'iPhone, le compte d'une phase ajoute ce nombre à celui de
    ses tâches.
  - Aucun plan réel n'en a aujourd'hui : la règle ne change rien de visible, mais elle garde « même compte » vrai.
  - Variante écartée : aucun champ, et la spec dit que l'iPhone ne compte pas les cases hors tâche.
  - D1 s'écrit dans la spec au commit de la Tâche 2.
- **D2, les champs.**
  - `withYou: Bool?` vaut `true` sur l'étape d'un groupe avec vous (sa case ou un de ses passages porte le marqueur), et
    nil partout ailleurs, passages compris. Jamais `false` : le JSON d'une étape sans marque reste celui d'avant.
  - `passageOf: Int?` est, pour un passage, le rang de son étape dans `TaskSnapshot.steps` (à partir de 0) ; nil pour
    une étape.
  - L'iPhone ne relit jamais le marqueur dans le libellé.
- **D3, une seule règle.** Les règles restent celles d'`AvecToi` (phase 1). L'iPhone les relit dans les champs (Tâche 3),
  et le test de parité compare chaque valeur à celle du Mac sur un même plan.
- **D4, les signes partagés.** `WithYouMark` et `WithYouCount`, privés dans `TimelineView.swift`, deviennent
  `MarqueAvecVous` et `CompteAvecVous`, publics dans `JalonsSignes`, avec les mêmes modificateurs. Le Mac et l'iPhone
  les emploient.
- **D5, la version :** 0.9.0 pour le Mac et l'iPhone, proposée. Le numéro se fixe avec Djoko à la Tâche 8, avant la
  candidate.
- **D6, la voie :** la voie courte de CLAUDE.md, pour un changement borné. Le contrôleur exécute lui-même, un agent
  neuf Sonnet relit le prototype (Tâche 7), puis Opus fait la relecture finale (Tâche 9).

## Contraintes globales

- Les apps vouvoient ; ces échanges tutoient Djoko. Gardent le tutoiement : le marqueur « (Djoko) » lu dans les plans,
  et les noms de code (`avecToi`, `AvecToi`).
- L'instantané garde son format :
  - ses nouveaux champs sont facultatifs et absents du JSON quand ils sont vides, et `currentFormat` reste 1 ;
  - aucun champ n'est retiré ni renommé ;
  - l'app 0.8.0 de l'iPhone le lit comme avant ;
  - le schéma CloudKit ne change pas.
- Rien ne bouge :
  - aucun compteur, camembert, avancement ni libellé de l'instantané ne change de valeur ;
  - le JSON d'un plan sans marque ni passage reste identique à l'octet.
- Valeurs inventées dans les tests, les feuilles inventées, les exemples et la documentation. Les captures réelles
  restent hors du dépôt.
- Le banc se fait sur une candidate notarisée au vrai identifiant, installée à la place de la 0.8.0. Celle-ci est mise
  de côté, jamais effacée, et l'app de l'iPhone est la vraie. Rien ne s'écrit dans un autre dépôt que Jalons.
- Les recherches :
  - toute recherche récursive dans `.superpowers/` passe par `~/.claude/outils/masquer`, et `grep` s'écrit
    `/usr/bin/grep` ;
  - un `git grep -E` n'emploie ni `\b` ni `\s`, mais une classe de caractères (observation 0321) ;
  - une absence se lit après un témoin positif.
- Une suite longue se lance par le `lancer-suite.sh` de l'espace du plan, dans un onglet, avec un guetteur `guetter.sh`.
- Le garde `pre-push` du dépôt n'est jamais contourné.

Ce qui change depuis la phase 1 (plans-djoko, règle 16) :
- La ligne « une app de banc à part … toute option de mise au point coupe la publication iCloud » devient la ligne de
  la candidate : le banc de l'iPhone a besoin d'une vraie publication.
- « Rien n'est écrit dans le dépôt maison-ha » s'élargit à tout autre dépôt.
- Trois lignes s'ajoutent : le format, « rien ne bouge », et `git grep -E` sans `\b`.
- Aucune ligne n'est retirée.

## Point de relecture

1. Un instantané d'un Mac en 0.8.0 (sans les champs) : la nouvelle app montre les étapes à plat, comme aujourd'hui,
   sans silhouette, compte ni chevron. Test `anOldSnapshotShowsTheStepsAsBefore` (Tâche 4).
2. Un `passageOf` égaré (hors de la liste, en avant, négatif, ou qui désigne un passage) : la case reste une étape
   ordinaire. Test `aStrayPassageRankLeavesAnOrdinaryStep` (Tâche 3).
3. Une phase cochée qui garde des étapes marquées ouvertes : rien sur sa ligne, et ses tâches gardent leur compte.
   Tests `aCheckedPhaseCountsNothingButItsTasksKeepTheirs` (Tâche 3) et `theCheckedPhaseBancsAreTheMacBancs` (Tâche 3).
4. Des passages tous reportés : pas de « k/n », et le chevron reste. Tests de parité (Tâche 3) et
   `allDeferredPassagesKeepTheChevronWithoutCount` (Tâche 4).
5. Le rose ne se pose jamais sur un glyphe d'état, un texte ni un fond. Il se lit en clair comme en sombre et ne se
   confond pas avec le violet des attentes. Captures de la Tâche 6 : 0 pixel framboise dans la zone du glyphe, 0 sur la
   ligne violette témoin.

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** La candidate `0.9.0-candidate-1` du Mac, au vrai identifiant, remplace la 0.8.0, mise de côté. L'app de
  l'iPhone est la vraie : en 0.8.0, puis en candidate (construite par `construire.sh`, environnement Production).
- **Producteur (observation 0328).** La feuille du banc est la frise réelle de cette spec : ce plan y porte des étapes
  « (Djoko) », et l'étape 4 de la Tâche 8 écrit ses passages en cases. Avant chaque regard, deux relevés prouvent que la
  source a émis :
  - côté Mac, une ligne `publication` dans `~/Library/Logs/Jalons/publication.log`, après le geste ;
  - côté iPhone, `premier-plan` puis `lecture` dans `Library/jalons.log`, copié par
    `xcrun devicectl device copy from --domain-type appGroupDataContainer --domain-identifier group.io.github.djoko-cli.jalons`.
- **Ancienne app.** L'iPhone, encore en 0.8.0, lit l'instantané de la candidate avant qu'on installe la nouvelle app :
  l'anti-but de la spec, mesuré sur l'appareil.
- **Hôte (observation 0366).** La frise est dessinée par l'app, pas par le système. Le simulateur couvre la mise en
  page ; l'iPhone réel couvre les données réelles.
- **Surface (observation 0450).** Avant chaque question, le contrôleur capture la frise du Mac par la candidate
  (`-snapshotDir`) et la regarde. Djoko reçoit cette capture avec la question.
- **Contraste accru.** Il reste supposé jusqu'ici. Un passage optionnel le regarde sur l'iPhone, par un geste de Djoko
  (réglage d'accessibilité).

## Coût estimé

- Relecture du prototype (Sonnet, 25 tours) : `cout-agent.py estimer 25` donne 1,96 à 2,36 M jetons relus, diff en sus.
- Relecture finale (Opus, 30 tours au plus) : 2,35 à 2,83 M estimés ; mesuré en phase 1 : 2,84 M pour 23 tours.
- Le travail du contrôleur, fait dans sa propre session, n'entre pas dans ces chiffres.

### Tâche 1 : copie de travail et suite de départ (contrôleur)

- [x] **Étape 1 : la copie.**
  - `git -C ~/Dev/jalons worktree add -b bancs-iphone .superpowers/wt-bancs-iphone main`, puis `git check-ignore` sur
    `.superpowers/`.
  - `cp -p` de `iPhone/Config/Local.xcconfig` dans la copie, pour que l'iPhone y compile ; mode relu (600).
- [x] **Étape 2 : les outils.** `lancer-suite.sh` et `suite.sh` de `.superpowers/bancs-main/` sont copiés dans l'espace
  du plan, la variable `E` de `lancer-suite.sh` pointée sur l'espace. `/bin/bash -n` sur les deux.
- [x] **Étape 3 : la suite de départ.** `suite.sh` sur la copie : six bilans Swift (951 tests à `8974406`), Python
  (105), `iPhone/verifier.sh` au code 0. Les nombres vont au registre.

### Tâche 2 : l'instantané porte la marque et les passages (`JalonsSnapshot`, `JalonsCore`)

**Fichiers :**
- `Sources/JalonsSnapshot/RoadmapSnapshot.swift` ;
- `Sources/JalonsCore/AvecToi.swift` et `SnapshotBuilder.swift` ;
- `Tests/JalonsSnapshotTests/RoadmapSnapshotTests.swift` et `Tests/JalonsCoreTests/SnapshotBuilderTests.swift` ;
- la spec (§ 6 : D1 et D2).

**Interfaces :**
- Produit, dans `JalonsSnapshot` :
  - `StepSnapshot.withYou: Bool?` et `StepSnapshot.passageOf: Int?`, avec
    `init(label:state:withYou: Bool? = nil, passageOf: Int? = nil)` ;
  - `PlanSnapshot.looseWithYou: Int?`, dernier paramètre de son `init`, `= nil`.
- Produit, dans `JalonsCore` :
  - `AvecToi.snapshotMarks(of steps: [ParsedStep]) -> [(withYou: Bool?, passageOf: Int?)]` : un élément par case, dans
    l'ordre de `steps` ;
  - `AvecToi.remainingLoose(in plan: PlanFile) -> Int` : `remaining(in plan:)` sans ses tâches.

Le plan inventé de cette tâche et de la suivante, `planBancs`, se range dans `SnapshotBuilderTests` :

```markdown
- [ ] Hors tâche (Djoko) : avant les tâches
  - [x] Son passage

### Tâche 1 : les passages
- [x] Étape 1 (Djoko) : faite, trois passages
  - [x] Passage 1
  - [ ] Passage 2
  - [-] Passage 3
- [ ] Étape 2 : seul un passage porte la marque
  - [ ] Passage (Djoko) : marqué
- [ ] Étape 3 (Djoko-cli) : pas une marque

### Tâche 2 : les cas limites
  - [ ] En retrait sans case avant elle
- [ ] Étape (Djoko, présent) : passages tous reportés
  - [-] Passage A
  - [-] Passage B

### Tâche 3 : faite
- [x] Étape (Djoko) : cochée

## Après les tâches
- [ ] Autre zone (Djoko) : hors tâche
```

- [x] **Étape 1 : les tests et les signatures vides.**
  - Les champs, `snapshotMarks` (qui rend des paires nulles) et `remainingLoose` (qui rend 0) sont posés, sans rien
    remplir. La suite compile.
  - Dans `RoadmapSnapshotTests` :
    - `aStepWithoutMarkEncodesAsBefore` : un `JSONEncoder` à clés triées donne `{"label":"a","state":"todo"}` pour
      `StepSnapshot(label: "a", state: .todo)`, et aucune clé `looseWithYou` pour un `PlanSnapshot` sans elle ;
    - `anOldJsonReadsWithoutMarks` : `{"label":"a","state":"todo"}` se lit avec `withYou == nil` et
      `passageOf == nil` ;
    - `theNewKeysDoNotStopAnOldReader` : le JSON de
      `StepSnapshot(label: "b", state: .todo, withYou: true, passageOf: 0)` se lit par un type de test figé
      `EtapeDe080: Decodable { let label: String; let state: StepState }` ;
    - `theFormatStaysOne` : `RoadmapSnapshot.currentFormat == 1`.
  - Dans `SnapshotBuilderTests` :
    - `theSnapshotCarriesTheMarksAndThePassages`, sur `planBancs` en phase 2, attend :
      - Tâche 1 : `(true, nil), (nil, 0), (nil, 0), (nil, 0), (true, nil), (nil, 4), (nil, nil)` ;
      - Tâche 2 : `(nil, nil), (true, nil), (nil, 1), (nil, 1)` ;
      - Tâche 3 : `(true, nil)` ;
      - `looseWithYou == 2` ;
    - `aPlanWithoutMarksPublishesTheSameJson`, sur `Samples.planPhase2` : le JSON encodé ne contient ni `withYou`, ni
      `passageOf`, ni `looseWithYou`, et `looseWithYou == nil` (pas 0).
- [x] **Étape 2 : rouge.** `swift test --filter 'RoadmapSnapshotTests|SnapshotBuilderTests'` : seul
  `theSnapshotCarriesTheMarksAndThePassages` est rouge. Les quatre tests de `RoadmapSnapshotTests` et
  `aPlanWithoutMarksPublishesTheSameJson` sont verts dès le départ : ce sont des gardes, prouvées par les mutations de
  l'étape 4.
- [x] **Étape 3 : vert.**
  - `snapshotMarks` parcourt `AvecToi.groups(of:)` dans l'ordre : `(group.isWithYou ? true : nil, nil)` pour l'étape,
    puis `(nil, rang de l'étape)` pour chaque passage.
  - `remainingLoose` compte les groupes des seules zones hors tâche.
  - `SnapshotBuilder.task(of:isNext:)` pose les deux champs de chaque étape ; le plan prend `looseWithYou` quand
    `remainingLoose` dépasse 0. Même filtre : vert.
- [x] **Étape 4 : spec et commit.** La spec, § 6, nomme les champs (D2) et le compte hors tâche (D1). Commit du code,
  des tests et de la spec ; `git diff --stat` vide ensuite.
- [x] **Étape 5 : mutations**, sur le travail commité. Chacune est posée (le `git diff` n'est pas vide), lancée par
  `swift test --filter` borné de l'extérieur, puis défaite (`git checkout --`, `git diff --stat` vide) :
  - M1, `withYou: false` sur une étape sans marque : `aStepWithoutMarkEncodesAsBefore` ou
    `aPlanWithoutMarksPublishesTheSameJson` doit échouer ;
  - M2, `withYou` posé aussi sur les passages : `theSnapshotCarriesTheMarksAndThePassages` doit échouer ;
  - M3, `looseWithYou: 0` au lieu de nil : `aPlanWithoutMarksPublishesTheSameJson` doit échouer.

### Tâche 3 : les règles lues dans l'instantané, et la parité avec le Mac (`JalonsCore`)

**Fichiers :**
- à créer : `Sources/JalonsCore/AvecToiInstantane.swift` et `Tests/JalonsCoreTests/AvecToiInstantaneTests.swift` ;
- à modifier : `Sources/JalonsCore/Presentation.swift` et `Tests/JalonsCoreTests/SnapshotBuilderTests.swift`.

**Interfaces :**
- Consomme les champs de la Tâche 2.
- Produit :

```swift
public struct GroupeLu: Sendable, Equatable { public var etape: Int; public var passages: [Int] }  // rangs dans steps
extension TaskSnapshot {
    public var groupes: [GroupeLu]
    public var resteAvecVous: Int
    public func comptePassages(_ groupe: GroupeLu) -> (faits: Int, comptes: Int)
    public func passagesDepliesParDefaut(_ groupe: GroupeLu) -> Bool
    public func passageSuivant(_ groupe: GroupeLu) -> Int?
}
extension PhaseSnapshot { public var resteAvecVous: Int }
extension Presentation { public static func passagesKey(taskKey: String, rank: Int) -> String }  // "\(taskKey)#\(rank)"
```

Les règles :
- **`groupes`** : une case dont `passageOf` égale le rang de l'étape du groupe en cours se range dans ses passages.
  Toute autre case ouvre un groupe, y compris une case dont `passageOf` est égaré.
- **`resteAvecVous`** : les groupes dont l'étape porte `withYou == true` et n'est ni `.done` ni `.deferred`.
- **`comptePassages`** : les passages `.done`, sur les passages qui ne sont pas `.deferred`.
- **`passagesDepliesParDefaut`** : vrai si la tâche est `isNext` et que le groupe contient une case `.next`.
- **`passageSuivant`** : dans un groupe déplié d'office, le premier passage ni `.done` ni `.deferred` ; sinon nil.
- **`PhaseSnapshot.resteAvecVous`** : 0 pour une phase `.done`. Sinon, la somme des `resteAvecVous` des tâches de ses
  plans, plus leurs `looseWithYou ?? 0`.
- **`Presentation.passagesKeys(taskKey:groups:)`** passe par `passagesKey`.

- [x] **Étape 1 : les tests et les signatures vides** (`groupes` rend une étape par case, le reste rend 0, nil ou faux).
  - `AvecToiInstantaneTests` :
    - `stepsAndPassagesGroupByTheirRank` : `[A, B(0), C(0), D, E(3)]` donne `[(0, [1, 2]), (3, [4])]` ;
    - `aStrayPassageRankLeavesAnOrdinaryStep` : `[A(5), B, C(0), D(-1), E(2)]` donne cinq groupes sans passage, et
      `[A, B(0), C(1)]` donne `[(0, [1]), (2, [])]` ;
    - `theRemainingCountReadsTheMarkedOpenSteps` : étapes marquées `.done`, `.todo`, `.deferred` et `.next`, plus une
      `.todo` sans marque : 2 ;
    - `aPassageCountIsDoneOverNotDeferred` : passages `.done`, `.todo`, `.deferred` et `.next` donnent `(1, 3)` ;
    - `passagesUnfoldOnlyInTheNextTask` : le même groupe se déplie quand la tâche est `isNext`, pas quand elle ne l'est
      pas ;
    - `theNextStepAndItsFirstPassageBothCarryTheGlyph` : `[A .next marquée, B(0) .todo, C(0) .todo]` dans la tâche
      suivante donne `passageSuivant == 1` ;
    - `aCheckedPhaseCountsNothingButItsTasksKeepTheirs` : une tâche à 1 et un `looseWithYou` de 2 donnent 0 pour une
      phase `.done`, 3 pour une phase `.current` ; la tâche garde 1 dans les deux cas.
  - `SnapshotBuilderTests` :
    - `theSnapshotBancsAreTheMacBancs`, sur `planBancs` en phase 2. Le Mac d'abord, en valeurs écrites : tâches
      `[1, 1, 0]`, phase 4, dépli d'office de la Tâche 1 `[true, false, false]`, et Passage 2 comme passage suivant.
      Ces valeurs sont vérifiées le 15/12 par un test jetable lancé sur `main` à `8974406`, avec les vraies règles
      d'`AvecToi`. Puis l'instantané égale le Mac, tâche par tâche et groupe par groupe :
      - le nombre de groupes ;
      - `comptePassages` contre `(checkedPassages, totalPassages)` ;
      - le dépli d'office contre `Presentation.passagesUnfoldByDefault` ;
      - le passage suivant contre `passagesUnfoldByDefault ? nextPassageLine : nil`, comme `TimelineView`, comparé
        par libellé : `nextPassageLine` seul rend aussi le passage d'un groupe replié ;
      - le compte de la phase contre `AvecToi.remaining(in:)`.
    - `theCheckedPhaseBancsAreTheMacBancs` : le même plan, nommé `phase-1-….md`, tombe dans la phase 1, cochée. Mac et
      instantané donnent 0 pour la phase et `[1, 1, 0]` pour les tâches.
- [x] **Étape 2 : rouge.** `swift test --filter 'AvecToiInstantaneTests|SnapshotBuilderTests'`.
  - Rouges : les six autres tests d'`AvecToiInstantaneTests`, et les deux tests de parité.
  - Vert dès le départ : `aStrayPassageRankLeavesAnOrdinaryStep`, puisque la signature vide fait déjà un groupe par
    case. C'est une garde, prouvée par M6.
- [x] **Étape 3 : vert.** Même filtre, puis la suite de `JalonsCoreTests`.
- [x] **Étape 4 : commit** ; `git diff --stat` vide ensuite.
- [x] **Étape 5 : mutations**, sur le travail commité, posées, lancées et défaites comme à la Tâche 2 :
  - M4, une étape `.deferred` comptée ouverte : `theRemainingCountReadsTheMarkedOpenSteps` doit échouer ;
  - M5, une phase `.done` qui compte quand même : `aCheckedPhaseCountsNothingButItsTasksKeepTheirs` doit échouer ;
  - M6, tout `passageOf` positif accepté : `aStrayPassageRankLeavesAnOrdinaryStep` doit échouer ;
  - M7, `passageSuivant` sans la condition du dépli : `theSnapshotBancsAreTheMacBancs` doit échouer ;
  - M8, `looseWithYou` oublié dans la somme de la phase : `theSnapshotBancsAreTheMacBancs` doit échouer.

### Tâche 4 : la frise de l'iPhone, son modèle (`JalonsLecture`)

**Fichiers :** `Sources/JalonsLecture/Frise.swift` et `Tests/JalonsLectureTests/FriseTests.swift`.

**Interfaces :**
- Consomme les fonctions de la Tâche 3, ainsi que `Wording.passageCount` et `Wording.passageCountSpoken`.
- Produit :
  - dans `EtapeAffichee`, chaque champ avec sa valeur par défaut : `avecVous: Bool = false`,
    `passages: [EtapeAffichee] = []`, `comptePassages: String? = nil`, `comptePassagesDit: String? = nil`,
    `passagesDeplies: Bool = false` et `clePassages: String = ""` ;
  - `TacheAffichee.resteAvecVous: Int = 0` et `PhaseAffichee.resteAvecVous: Int = 0`.
- Les règles :
  - `TacheAffichee.etapes` a une entrée par groupe (son étape), et les passages du groupe se rangent dedans ;
  - un passage prend l'état `.next` quand il est le `passageSuivant`, sinon celui de l'instantané ;
  - `comptePassages` vaut nil quand aucun passage n'est compté ;
  - `clePassages` vaut `Presentation.passagesKey(taskKey: cle, rank: rang)`.

- [x] **Étape 1 : les tests.**
  - `anOldSnapshotShowsTheStepsAsBefore` : un instantané sans champs garde ses étapes à plat (égales à
    `EtapeAffichee(libelle:etat:)`), sans passage, avec 0 pour la tâche et la phase.
  - `aStepShowsItsPassagesAndItsCount` : sur `[Étape 1 .done marquée, P1(0) .done, P2(0) .next, P3(0) .deferred,
    Étape 2 .todo marquée, P4(4) .todo]`, la tâche étant la suivante :
    - les libellés des étapes sont `["Étape 1", "Étape 2"]`, et les passages de la première ont pour états
      `[.done, .next, .deferred]` ;
    - `comptePassages` vaut `["1/2", "0/1"]` et `comptePassagesDit` `["1 passage fait sur 2", "0 passage fait sur 1"]` ;
    - `passagesDeplies` vaut `[true, false]`, `avecVous` `[true, true]`, et `resteAvecVous` 1.
  - `theNextStepAndItsFirstPassageBothCarryTheNextGlyph` : l'étape `.next` et son premier passage `.todo` montrent
    tous deux `.next`.
  - `allDeferredPassagesKeepTheChevronWithoutCount` : les passages ne sont pas vides, et `comptePassages == nil`.
  - `aPhaseAndItsTasksCarryWhatRemainsWithYou` : la phase `.current` vaut 3 (tâches et `looseWithYou`), la phase `.done`
    vaut 0, et ses tâches gardent leur compte.
  - `aPassageKeyIsTheTaskKeyAndTheStepRank` : les clés valent `"\(cle)#0"` et `"\(cle)#1"`, et un passage ajouté au
    premier groupe ne change pas la clé du second.
- [x] **Étape 2 : rouge, puis vert**, avec `swift test --filter FriseTests`.
  - Les champs posés sans être remplis, cinq tests sont rouges.
  - `anOldSnapshotShowsTheStepsAsBefore` est vert dès le départ : c'est une garde, prouvée par M10.
  - Les 22 tests d'avant restent verts.
- [x] **Étape 3 : commit, puis mutations** sur le travail commité, comme à la Tâche 2.
  - M9, le passage garde l'état de l'instantané au lieu de `.next` : `theNextStepAndItsFirstPassageBothCarryTheNextGlyph`
    doit échouer.
  - M10, `avecVous` vrai pour toute étape : `anOldSnapshotShowsTheStepsAsBefore` doit échouer.

### Tâche 5 : les signes partagés et la frise de l'iPhone (`JalonsSignes`, `Sources/Jalons`, `iPhone/`)

**Fichiers :**
- à créer : `Sources/JalonsSignes/AvecVous.swift` et `Tests/JalonsSignesTests/AvecVousTests.swift` ;
- à modifier : `Sources/Jalons/TimelineView.swift` et `iPhone/Jalons/FriseView.swift`.

**Interfaces :**
- `public struct MarqueAvecVous: View`, avec `public init()` et `public static let libelle = Signes.avecToi.libelle`.
- `public struct CompteAvecVous: View`, avec `public init(_ nombre: Int)`, `public var texte: String`
  (`Wording.withYou`) et `public var libelleDit: String` (`Wording.withYouRemaining`).
- Leurs corps sont ceux de `WithYouMark` et `WithYouCount`, modificateurs compris.

- [x] **Étape 1 : le test.** `theWithYouSignsReadAndSpeakAsTheMac` :
  - `CompteAvecVous(2).texte == "encore 2 avec vous"` ;
  - `CompteAvecVous(2).libelleDit == "2 étapes avec vous restent"` ;
  - `CompteAvecVous(1).libelleDit == "1 étape avec vous reste"` ;
  - `MarqueAvecVous.libelle == "avec vous"`.
  Rouge, puis vert une fois le fichier posé.
- [x] **Étape 2 : le Mac.** `TimelineView` emploie `MarqueAvecVous` et `CompteAvecVous` ; `WithYouMark` et
  `WithYouCount` disparaissent. Le diff du Mac ne montre que ce déplacement. `swift build`.
- [x] **Étape 3 : l'iPhone.** `FriseView` dessine ce que porte le modèle :
  - la ligne d'une phase : `CompteAvecVous` après « PHASE N », quand le compte dépasse 0 ;
  - la ligne d'une tâche : `CompteAvecVous` sous le titre ;
  - la ligne d'une étape : glyphe, libellé, `MarqueAvecVous` en fin de ligne, puis le « k/n » (rose pour une étape avec
    vous, gris sinon, dit par `comptePassagesDit`) et un chevron qui montre ou cache les passages ;
  - le chevron reprend les mots du Mac : « Passages de … », « dépliés » ou « repliés » ;
  - les passages, en retrait, avec un filet de 2 points à gauche (rose pour une étape avec vous, gris à 0,35 sinon) ;
  - un `@State passages: [String: Bool]`, à la clé `"\(phase.id)-\(clePassages)"`, l'emporte sur `passagesDeplies`.
- [x] **Étape 4 : vérifier et commiter.** `suite.sh` complète : six bilans Swift, Python et `iPhone/verifier.sh` au
  code 0. Puis commit.

### Tâche 6 : les feuilles inventées et les captures (`iPhone/`, README)

**Fichiers :** `iPhone/Jalons/Fixtures.swift`, `iPhone/captures.sh`, `iPhone/zone-capture.swift` et `README.md`.

- [x] **Étape 1 : la feuille de l'atelier.** Dans `planDetaille` :
  - « Monter les fermes » (la tâche suivante) prend
    `[Tracer les gabarits .done, Assembler la ferme d'essai (Djoko) .next marquée, Passage 1 : ferme de rive .done (1),
    Passage 2 : ferme centrale .todo (1), Passage 3 : reprise .deferred (1), Couper les pièces .todo,
    Vernir plus tard .deferred]`, avec le compte `2/5 · 2 reportées` ;
  - « Poser le faîtage » prend `[Fixer la poutre faîtière (Djoko) .todo marquée, Passage 1 : poutre d'essai .todo (0),
    Passage 2 : poutre finale .todo (0)]`, avec le compte `0/3`.
  - Attendu : « encore 2 avec vous » sur la phase 2 et « encore 1 avec vous » sous chacune des deux tâches ; « 1/2 » et
    passages dépliés d'office pour la ferme ; « 0/2 » et passages repliés pour la poutre.
- [x] **Étape 2 : le framboise mesuré.**
  - `zone-capture` imprime `orange=N framboise=K ecart=M`, l'écart toujours en dernier pour que `captures.sh` le lise
    sans changement.
  - Un pixel est framboise quand r ≥ 180, g ≤ 150, 80 ≤ b ≤ 200 et r − g ≥ 90. Cela couvre `#E3367F` et `#FF5C9D`, et
    écarte le violet et l'orange du système.
- [x] **Étape 3 : les attendus.** Pour `complet/atelier` :
  - attendus : « encore 2 avec vous », « encore 1 avec vous », « 1/2 », « 0/2 » et « ferme centrale », à la place
    d'« Assembler une ferme » ;
  - refusé : « poutre d'essai », puisque ces passages sont repliés.
  Les mesures :
  - le framboise de la ligne « encore 2 avec vous » dépasse un seuil, mesuré sur la première capture et écrit avec sa
    mesure ;
  - le framboise vaut 0 à gauche de « Assembler la ferme », dans la zone du glyphe ;
  - le framboise vaut 0 sur la ligne violette « Relire la charpente » (témoin).
- [x] **Étape 4 : les captures.** Simulateur arrêté au départ :
  - `bash iPhone/captures.sh <dossier neuf> complet@feuille-da6244ca7c59d863@atelier complet@feuille-c9b8317482cf7f70@verger`,
    puis la même commande avec `--sombre` ;
  - tous les contrôles passent, et chaque image est regardée.
- [x] **Étape 5 : README et commit.** Les sections « Jalons on the iPhone » et « Jalons sur l'iPhone » disent que
  l'iPhone montre les mêmes marques, comptes et passages. Puis commit.

### Tâche 7 : relecture du prototype (agent neuf, Sonnet)

- [x] **Étape 1 : la fiche**, dans l'espace du plan. Elle donne :
  - la révision figée, la tête de `bancs-iphone`, avec le diff `main..bancs-iphone` ;
  - la spec (§ 1 à 4 et 6, anti-buts) et les décisions D1 à D4 ;
  - les appelants de `SnapshotBuilder.task`, de `Lecture.frise` et des `init` de `StepSnapshot`, de `EtapeAffichee` et
    de `TacheAffichee` ;
  - les gestes interdits (checkout, switch, stash, reset, clean) et un plafond de 25 appels.
  Le rapport va dans `prototype-revue.md`.
- [x] **Étape 2 : les constats.** Ceux qui changent un comportement se corrigent : le contrôleur s'en charge, ou un
  agent neuf pour une correction bornée. Puis `suite.sh`. Les détails se notent.

### Tâche 8 : banc avec Djoko (candidate du Mac, iPhone réel)

- [x] **Étape 1 (Djoko) : le numéro.** Question : a) 0.9.0 pour le Mac et l'iPhone, b) 0.9.0 pour le Mac seul,
  c) autre.
- [x] **Étape 2 : les numéros, dans la branche.**
  - `git grep -n -F '0.8.0'` : chaque occurrence est classée à monter, historique à garder, ou autre composant.
  - `VERSION` de `scripts/build-app.sh` et `MARKETING_VERSION` de `iPhone/project.yml` passent au numéro retenu.
  - Les tests Python passent. Commit.
- [x] **Étape 3 : la candidate du Mac.**
  - `garde.local.txt` est copié dans la copie par `cp -p`, mode relu (600).
  - La répétition : `NOTARISER=0 bash scripts/publier.sh --repetition 0.9.0`.
  - Le profil répond (`notarytool history`, sortie masquée), puis `bash scripts/publier.sh 0.9.0`, session
    déverrouillée.
  - Le dossier est renommé `build/publication/0.9.0-candidate-1`.
  - `installer-0.9.0-candidate-1.sh` est tiré de `installer-0.8.0.sh` par différence ; la 0.8.0 est mise de côté dans
    `~/Library/Caches/jalons-build/installee-avant-0.9.0-candidate-1`.
  - `pgrep -x Jalons`, deux fois, puis les lignes `depart` et `publication` au journal.
  - La candidate suit cette spec (`open -g -a Jalons <spec>`), et sa capture `-snapshotDir` est regardée.
- [x] **Étape 4 (Djoko) : le banc, passage par passage.** Pour chaque passage :
  - les témoins du producteur (section « Écarts du banc ») ;
  - la capture du Mac jointe, et une question à deux issues : a) conforme, b) écart, à dire ;
  - le feu vert du passage suivant, dans un autre message.
  - [x] Passage 1 : l'iPhone en 0.8.0 lit l'instantané de la candidate : la frise des bancs s'ouvre, ses étapes à plat
    comme avant, et rien n'est « illisible ».
  - [x] Passage 2 : l'iPhone en candidate (`construire.sh`, numéro de compilation relu), en apparence claire :
    silhouettes, comptes et passages comme sur la capture du Mac.
  - [x] Passage 3 : le même regard, en apparence sombre.
  - [x] Passage 4 : le contrôleur ajoute un passage sous cette étape, puis le coche. Il paraît sur l'iPhone à la
    lecture suivante, avec le « k/n » à jour.
  - [-] Passage 5 (au choix de Djoko) : « Augmenter le contraste » sur l'iPhone ; le rose reste lisible.
  - [x] Passage 6 (ajouté) : un passage posé en route, coché d'emblée, pour le passage 4.
- [x] **Étape 5 : la mesure dans la spec.** La spec, « Propriétés perçues », reçoit un bloc « Mesuré en phase 2 ».

### Tâche 9 : relecture finale (Opus) et report sur `main`

- [x] **Étape 1 : la fiche.** Elle donne :
  - la révision figée, la tête de `bancs-iphone`, et la copie détachée du relecteur ;
  - la spec, les décisions et le rapport de la Tâche 7 ;
  - les appelants de chaque fonction modifiée ;
  - la question de l'anti-but : l'app 0.8.0 lit-elle toujours l'instantané ?
  - un plafond de 30 appels.
  Le rapport va dans `relecture-finale.md`.
- [x] **Étape 2 : les constats**, triés comme à la Tâche 7.
- [x] **Étape 3 : le report.**
  - Depuis `~/Dev/jalons` : `git merge --ff-only bancs-iphone`. Si `main` a bougé, la copie est d'abord rebasée et
    `suite.sh` relancé. Puis le push.
  - La case « Phase 2 » de la spec est cochée, le § 6 complété, et le statut du backlog posé.
  - Contrôle Jalons : `frise.png` non vide et `barre-des-menus.png` lue.

### Tâche 10 : la version 0.9.0

- [x] **Étape 1 : les notes.** Une section 0.9.0 dans `NOTES-VERSIONS.md` : un bloc **English**, puis un bloc
  **Français**, au « vous ». Commit et push.
- [ ] **Étape 2 : le clone de publication.**
  - `git worktree add --detach .superpowers/wt-publication-0.9.0 main`.
  - `garde.local.txt` et `iPhone/Config/Local.xcconfig` copiés par `cp -p`.
  - Les tests du clone, puis la répétition.
- [ ] **Étape 3 (Djoko) : publication et installation.**
  - `bash scripts/publier.sh 0.9.0`, session déverrouillée.
  - `installer-0.9.0.sh` remplace la candidate, mise de côté.
  - L'iPhone se réinstalle par `construire.sh` depuis le clone ; le numéro de compilation installé égale l'attendu.
- [ ] **Étape 4 (Djoko) : GitHub, sur son « oui » seulement.**
  - L'étiquette `v0.9.0`.
  - La page de la version, avec l'archive, `SHA256SUMS` et les notes, en anglais puis en français.
  - Puis l'annonce de la fin des bancs.

### Tâche 11 : clôture (plans-djoko, règle 20)

- [ ] **Étape 1 : la case et Jalons.** La case et le contrôle Jalons de la Tâche 9 sont relus, et le bouton est donné à
  Djoko : `open -g -a Jalons "$HOME/Dev/jalons/docs/superpowers/specs/2026-12-09-jalons-bancs-design.md"`.
- [ ] **Étape 2 : l'inventaire.**
  - L'arbre ignoré de `wt-bancs-iphone`, de `wt-publication-0.9.0` et des copies de relecture est inventorié par
    `git status --porcelain --ignored`.
  - Les produits `build/publication/0.9.0`, `0.9.0-candidate-1` et `build/repetition/0.9.0` sont copiés dans
    `~/Dev/jalons/build/` par `cp -pRn`, prouvé par `diff -rq`.
- [ ] **Étape 3 (Djoko) : une seule question** pour la copie, le retrait des copies de travail et la suppression de
  l'espace du plan (corbeille). La branche `bancs-iphone` est gardée.
- [ ] **Étape 4 : les retraits**, chacun dans un appel à part ; l'espace du plan, à son chemin exact, dans un appel à
  lui. Puis le bilan :
  - les observations de la session ;
  - les coûts mesurés des agents, à côté des estimés ;
  - la ligne « Tu peux archiver cette session ».
