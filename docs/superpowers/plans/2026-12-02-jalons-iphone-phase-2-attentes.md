# Jalons sur l'iPhone, phase 2 : attentes des sessions sur le Mac

> **Voie courte** (« Prototype direct ou plan complet », instructions de Djoko) : la conception est validée (spec, § 2 ;
> choix du constructeur validés le 03/12/2026, Tâche 1). Une tâche par étape de la voie courte, pour que Jalons suive
> la phase. Le prototype se fait d'un tenant dans une copie de travail, puis se reporte sur `main` en quelques commits.

**But :** la Jalons du Mac montre les sessions de l'app Claude qui attendent Djoko : main violette sur la frise (plan
précis ou feuille entière), lunettes violettes pour « à relire », point violet dans la barre des menus, section « En
attente de toi » dans le menu.

**Architecture :**

- `Sources/JalonsCore/Sessions.swift` : lecture défensive d'une fiche (`SessionFile.parse`) et du dossier
  (`SessionsScanner`, qui ne relit que les fiches changées : date de modification et taille). Foundation seul.
- `Sources/JalonsCore/Waits.swift` : rattachement des sessions aux feuilles suivies (`WaitBoard.assign`), fonction pure.
- `Sources/Jalons/SessionsMonitor.swift` : surveillance FSEvents du dossier (réutilise `FileWatcher`), relecture hors du
  fil principal, fiche en échec relue une seconde plus tard, horloge à la minute pour l'âge.
- Affichage : `TimelineView.swift` (en-tête, ligne de phase, plan), `MenuBarIcon.swift` (point), `MenuContent.swift`
  (section), `Presentation` et `Wording` (textes).

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` (§ 2, « Propriétés perçues », « Risques »,
« Laissé au constructeur »).

## Contraintes globales

- Jalons lit et n'écrit jamais ; rien n'est écrit dans le dossier de l'app Claude, banc compris.
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète : dossier absent ou refusé, fiche illisible,
  format inconnu donnent l'avertissement « État des sessions illisible » (anti-but de la spec).
- Canaux : violet = attente (seul canal libre), orange = avertissements seulement, vert = fait, accent = en cours,
  gris = à venir ou reporté (§ 2).
- `JalonsCore` n'importe que Foundation (§ 1 : le partage avec l'app iOS, phase 3).
- Tests, README et captures : fiches et chemins inventés. Le dépôt est public : aucun chemin vers un dossier personnel,
  aucun nom réel, aucune question réelle.
- Format des fiches, vérifié le 02/12/2026 sur 158 fiches (16 Mo en tout, 110 Ko en médiane) par un relevé en comptes
  seulement : `isArchived` booléen ; `cwd` chaîne ; `lastActivityAt` entier en millisecondes ; `postTurnSummary` absent
  ou objet à `status_category` (`completed`, `blocked`, `review_ready`), `needs_action`, `status_detail`,
  `summarizes_uuid` ; `shellFolders` absent ou liste de chaînes ; `title` chaîne.
- Identifiant de l'app Claude, pour le clic : `com.anthropic.claudefordesktop` (vérifié le 03/12/2026 par
  `osascript -e 'id of app "Claude"'`).

## Points de relecture

1. Une fiche lue pendant que l'app Claude l'écrit (JSON tronqué) : relue une seconde plus tard ; l'avertissement ne
   clignote pas.
2. Une session dans une copie où la frise lit deux plans : la main va dans l'en-tête, jamais sur l'un des deux au
   hasard.
3. Dossier des sessions absent ou refusé par le système : avertissement sur chaque frise, jamais une frise sans attente.
4. Un `status_category` inconnu (par exemple `waiting_for_input`) : format inconnu, avertissement ; jamais ignoré en
   silence.
5. L'âge avance sans événement de fichier : une attente de 59 min passe à « depuis 1 h » à la minute suivante.

---

### Tâche 1 : choix du constructeur, validés avec Djoko

- [x] Relevé des fiches réelles, en comptes seulement (02/12/2026) : 45 attentes non archivées ; le `cwd` d'une fiche
  ne suit pas un `cd` (une session lancée depuis `~/Dev` garde ce dossier) ; `shellFolders` garde le dossier où elle
  s'est placée ; `lastActivityAt` égale `lastTurnEdgeAt` pour les 31 attentes qui ont les deux.
- [x] Quatre choix validés par Djoko le 03/12/2026, sur schéma et maquette : rattachement par `cwd` puis
  `shellFolders` ; une attente rattachée à un plan précis ne va pas dans l'en-tête des autres feuilles du même dépôt ;
  « à relire » en lunettes violettes, avec le point ; le reste de la maquette tel quel (phase qui attend dépliée
  d'office, section « En attente de toi » en tête du menu, clic qui ouvre l'app Claude, avertissement orange en pied de
  chaque frise).
- [x] Spec mise à jour (§ 2 et Risques), dans le même commit que ce plan.

### Tâche 2 : prototype dans `.superpowers/wt-attentes`

- [x] **Étape 1 :** copie de travail `.superpowers/wt-attentes`, branche `attentes`, partie de `main` ; garde du dépôt
  actif dans la copie (hooks du dossier git commun).
- [x] **Étape 2 :** lecteur de fiches et ses tests, sur des fiches inventées : statuts retenus, fiche archivée,
  `postTurnSummary` absent, formats inconnus (statut inconnu, `cwd` qui n'est pas une chaîne, `shellFolders` qui n'est
  pas une liste), JSON tronqué, dossier absent ; le cache ne relit que les fiches changées.
- [x] **Étape 3 : premier essai, le seul supposé de la phase.** La Jalons du prototype (identifiant
  `io.github.djoko-cli.jalons.essai`), signée Developer ID avec le runtime renforcé, lancée par `open` comme à
  l'ouverture de session, lit-elle le dossier de l'app Claude ? Témoin négatif d'abord : la même app, lancée de même
  sur un dossier protégé par l'accès complet au disque (`-sessionsDir ~/Library/Safari`), doit être refusée. Trois
  issues : dossier lu (supposé levé, noté dans la spec) ; refus ou demande d'autorisation (retour à Djoko, mesure en
  main) ; témoin négatif lisible (droits hérités : essai à refaire autrement).
  Issue du 03/12/2026 : dossier lu. Signature vérifiée (chaîne Developer ID, runtime renforcé, horodatage) ; témoin
  négatif refusé (EPERM) ; 159 fiches lues sans problème, sans demande d'autorisation. Spec mise à jour (§ 2).
- [x] **Étape 4 :** tableau des attentes (`WaitBoard`) et ses tests : plan précis, feuille entière, copie à deux plans,
  dossier parent rattaché par `shellFolders`, hors dépôt, autre feuille du même dépôt, spec hors git. Chaque cas
  « aucune attente » dit sa raison. Règles fines prouvées par 8 mutations, toutes tuées (03/12/2026).
- [x] **Étape 5 :** moniteur de sessions : surveillance du dossier, relecture hors du fil principal, fiche en échec
  relue une seconde plus tard, horloge à la minute ; option `-sessionsDir <dossier>`.
- [x] **Étape 6 :** affichage : en-tête, ligne de phase et plan sur la frise ; point violet et triangle orange sur
  l'icône ; section du menu et clic vers l'app Claude ; avertissement en pied de frise ; captures claire et sombre sur
  des fiches inventées (`-sessionsDir`).
- [x] **Étape 7 :** README, anglais puis français ; `swift test` vert ; tests de la publication
  (`python3 -m unittest discover -s scripts/tests`) verts. Le 03/12/2026 : 228 tests Swift (157 au départ) et 87 tests
  de la publication verts ; prototype en six commits sur la branche `attentes`.

### Tâche 3 : relecture du prototype

- [x] Fiche de relecture sur une révision figée : la spec, ce plan, le diff de la branche ; contrôle de risque nommé :
  le lecteur lancé en lecture seule sur les vraies fiches, ses comptes comparés au relevé indépendant du 02/12.
  Le 03/12/2026 : révision `e2611e8` relue par un agent neuf (Sonnet) ; contrôle fait par le contrôleur, pour ne
  pas ouvrir de fenêtres sur l'écran de Djoko : lecteur Swift et comptage Python indépendant identiques sur les vraies
  fiches (159 lues, 63 archivées ; non archivées : 33 t'attend, 6 à relire, 48 terminées, 9 sans résumé).
- [x] Rapport rangé dans `.superpowers/sdd/2026-12-02-jalons-iphone-phase-2-attentes/` ; chaque constat traité, ou
  écarté avec sa raison. Le 03/12/2026 : aucun critique ; trois importants traités (fiches hors de leur place
  signalées, avis sur la frise en échec et README juste, tests de la relecture après la grâce, du rang des lectures et
  de l'arrêt) ; mineurs traités ou écartés avec leur raison (`relecture-suites.md`) ; arbitrage validé par Djoko :
  pour chaque feuille, le dossier le plus récent de la session qui tombe dans son dépôt décide ; 240 tests verts,
  14 mutants sur 14 tués.

### Tâche 4 : banc avec Djoko

Écarts du banc avec le réel : la Jalons d'essai a son propre identifiant (réglages vides, décisions d'autorisation à
part) ; elle suit la spec par `-specPath`, sans toucher aux réglages de la vraie Jalons.

Banc du 03/12/2026 : la Jalons d'essai de `1113a20`, signée Developer ID, lancée par `open` sur une copie des réglages
de la vraie (suite `jalons-banc`, toutes les feuilles suivies), la vraie quittée le temps du banc.

- [x] Témoin : la frise de Jalons sans main tant qu'aucune session du dépôt n'attend Djoko. Avant la fin du tour de
  banc, une seule attente sur la frise de Jalons : la session parente, « à relire » (lunettes), lue dans les fiches.
- [x] Une vraie session qui attend Djoko fait apparaître la main violette sur la bonne frise (feuille entière ou plan),
  avec sa question et son âge ; le point violet s'allume. À la fin du tour de banc, deux blocs dans l'en-tête de la
  frise de Jalons, « depuis moins d'une minute » (capture de Djoko) : la session de la phase 2, que l'app Claude a
  classée « à relire » (lunettes), et la session parente, passée « t'attend » (main, avec sa question). Le délai
  d'apparition comprend le classement par l'app Claude, qui écrit le résumé après la fin du tour.
- [x] Djoko répond : la main disparaît ; noter si elle part dès la réponse ou à la fin du tour. Dès la réponse : la
  fiche perd son résumé à l'envoi du message (fiche lue), et le bloc quitte la frise « aussitôt », en une ou deux
  secondes (Djoko, sur la session parente) : la surveillance FSEvents marche sur le vrai dossier depuis l'app signée.
- [-] Une session archivée : son attente disparaît. Étape facultative passée par Djoko ; prouvée par les tests
  `anArchivedSessionIsArchivedEvenIfItWaits` et `anArchivedSessionIsReadWithoutJudgingItsSummary`.
- [x] Avertissement : une fiche illisible dans un dossier d'essai (`-sessionsDir`, jamais le dossier de l'app Claude)
  donne l'avertissement orange, et les autres attentes restent. Sur la capture de fiches inventées
  (`demo/v1/captures-avertissement/`), validée par Djoko.

Correction après le banc (03/12/2026) : une attente sans plan précis était recopiée dans l'en-tête de chaque feuille de
son dépôt (maison-ha, trois feuilles suivies). Djoko a choisi qu'elle ne se montre qu'une fois, sur la première frise du
dépôt dans l'ordre du menu, les autres frises y renvoyant ; vu par Djoko sur la Jalons d'essai de `536d7e6`.

### Tâche 5 : report sur `main`

- [x] Quelques commits clairs (lecteur, rattachement, moniteur et affichage, README) ; garde `pre-push` passé ; poussés.
  Le 03/12/2026 : `ae8cd24`, `632fdab`, `da428d9`, `ad06a25`, chacun compilé avec ses tests ; code identique à la
  tête du prototype (`536d7e6`) ; 243 tests Swift et 87 Python verts sur `main`.

### Tâche 6 : relecture finale et clôture

- [x] Relecture finale par Opus sur une révision figée ; constats traités. Le 03/12/2026 : révision `32d3d49`, aucun
  critique ; l'important (une feuille illisible accueillait des attentes invisibles) et quatre mineurs traités, deux
  mineurs acceptés et écrits dans le README (`relecture-suites.md`) ; correctifs `afe056b`, 247 tests Swift et 87
  Python verts, mutants M17 à M19 tués.
- [x] Case « Phase 2 » cochée dans la spec ; contrôle Jalons (frise et barre des menus).
- [x] Inventaire de tout l'arbre ignoré de la copie (`git status --porcelain --ignored`) ; ce qui doit rester est copié
  sans écraser (`cp -pn`), prouvé par `diff -rq`. Le 03/12/2026 : `.build/` et `build/` seulement, produits de
  compilation ; rien à copier (le code est sur `main`, identique à la tête de la copie ; les preuves sont dans
  `.superpowers/sdd/2026-12-02-jalons-iphone-phase-2-attentes/`).
- [x] Remontée et suppression de la copie et de l'espace de la phase soumises à Djoko dans une même question ;
  suppression dans un appel à part. Le 03/12/2026, avec l'accord de Djoko : copie `.superpowers/wt-attentes` et branche
  locale `attentes` supprimées (code identique sur `main`), copie des réglages du banc (`jalons-banc`) vidée ; l'espace
  des preuves gardé, comme pour la phase 1 ; passation des phases suivantes dans les notes partagées.
