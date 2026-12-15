# Jalons, bancs, phase 1 : le Mac, étapes avec vous et passages sur la frise — reprise sur `main`

> **Voie courte** (CLAUDE.md de Djoko) : la conception est validée (spec du 09/12/2026) et le prototype a été relu puis
> passé au banc avec Djoko le 09/12/2026 (branche `bancs`, tête `83b9674`). Ce plan reporte ce prototype sur `main`
> après la 0.7.0, en quelques commits clairs, passe les textes de l'app au « vous », fait la relecture finale par Opus,
> un banc court sur une frise réelle, puis publie la version qui porte la phase. Le contrôleur exécute lui-même ; seuls
> la relecture finale (Opus) et, au besoin, une correction bornée partent à un agent neuf.

**Spec :** `docs/superpowers/specs/2026-12-09-jalons-bancs-design.md`, § 1 à 5 et 7, « Feuille de route », case
« Phase 1 ».

**Copie de travail :** `~/Dev/jalons/.superpowers/wt-bancs-main`, branche `bancs-main`, partie de `main` à `5dcb114`
(13/12/2026). Le report sur `main` se fait depuis `~/Dev/jalons`, la copie principale : les fichiers ignorés de la
publication n'existent que là (`build/`, `garde.local.txt`, `iPhone/Config/Local.xcconfig`).

**Espace du plan :** `~/Dev/jalons/.superpowers/bancs-main/` (journaux, fiches, rapports), ignoré par git. L'espace du
prototype, `~/Dev/jalons/.superpowers/bancs/`, reste la référence des preuves du 09/12 (mutations, comptes, captures).

## Faits relevés (13/12/2026)

- `git cherry -v main bancs` : sept commits du 09/12 (`6948deb` à `83b9674`), aucun équivalent dans `main`. Base
  commune `f872c05`.
- `git diff --stat f872c05 main` sur les fichiers des bancs : `main` n'a touché que `TimelineView.swift` (2 lignes),
  `Signes.swift` (2), `SignesTests.swift` (2), `Wording.swift` (22) et le README.
- `git merge --squash bancs` sur `main` : un seul conflit, dans `Sources/JalonsCore/Wording.swift` (la fonction
  `heureDatee` de `main` et les quatre textes des bancs, au même endroit). Résolu en gardant les deux.
- Textes au « toi » dans la reprise : `Wording.withYou` (« encore N avec toi »), `Wording.withYouRemaining`
  (VoiceOver), le libellé de `Signes.avecToi`, le README (anglais et français), et cinq commentaires.

## Décisions

- **Vouvoiement** (règle de Djoko du 11/12/2026, déjà portée dans la spec) : « encore N avec vous », « N étapes avec
  vous restent », libellé « avec vous ». Gardent le tutoiement : le marqueur lu dans les plans, « (Djoko) », la case de
  la feuille de route de la spec (« étapes avec toi », arbitrage noté au backlog), et les noms de code (`avecToi`,
  `AvecToi.swift`), qu'aucun utilisateur ne lit.
- **Commits** : la fusion se range en quatre commits, un par couche, chacun compilé et testé : le lecteur de plans
  (`PlanParsing`), les règles (`JalonsCore`), le rose framboise (`JalonsSignes`), la frise du Mac et le README.
- **Version** : le numéro (0.8.0 pour une fonction nouvelle) et le sort de l'app de l'iPhone, qui partage le numéro du
  Mac depuis la 0.7.0, se décident avec Djoko à la Tâche 5.

## Contraintes globales

- Les apps vouvoient ; ces échanges tutoient Djoko.
- Valeurs inventées dans les tests, les exemples et la documentation. Rien de la maison réelle dans le dépôt.
- Banc : une app de banc à part (identifiant `io.github.djoko-cli.jalons.banc`, suite de réglages
  `io.github.djoko-cli.jalons.banc-humain`), jamais le Jalons installé ; toute option de mise au point coupe la
  publication iCloud. Rien n'est écrit dans le dépôt maison-ha, lu seulement.
- Toute recherche récursive dans `.superpowers/` passe par `~/.claude/outils/masquer` ; `grep` s'écrit `/usr/bin/grep`.
- Une suite longue se lance par `.superpowers/bancs-main/lancer-suite.sh` dans un onglet, avec un guetteur
  `guetter.sh`.
- Le garde `pre-push` du dépôt n'est jamais contourné.

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité** : l'app de banc a son identifiant et sa suite de réglages ; elle ne voit ni la liste suivie ni le cache de
  la vraie Jalons. Couvert après publication par l'installation (Tâche 5, étape 6), qui montre la même frise dans la
  vraie app.
- **Plan réel** : la Tâche 10 du plan 6b de la refonte (maison-ha) porte « (Djoko) » sur huit étapes et n'a aucun
  passage. Les passages se voient au banc sur la feuille inventée du prototype, déjà relue le 09/12.
- **Contraste accru** : jamais vu au banc ; reste « supposé » (spec, « Risques »).

### Tâche 1 : la reprise dans la copie de travail (contrôleur)

**Fichiers :** `Sources/Jalons/TimelineView.swift` ; `Sources/JalonsCore/AvecToi.swift` (nouveau), `Presentation.swift`,
`Roadmap.swift`, `RoadmapLoader.swift`, `Wording.swift` ; `Sources/JalonsSignes/Signes.swift` ;
`Sources/PlanParsing/Markdown.swift`, `PlanParser.swift` ; leurs tests (`AvecToiTests.swift`, `SignesTests.swift`,
`PlanParserTests.swift`) ; `README.md`.

- [x] **Étape 1 : la copie.** `git worktree add -b bancs-main .superpowers/wt-bancs-main main` (tête `5dcb114`),
  `git check-ignore` sur `.superpowers/` vérifié.
- [x] **Étape 2 : la fusion.** `git merge --squash bancs` ; conflit de `Wording.swift` résolu en gardant `heureDatee` et
  les quatre textes des bancs.
- [x] **Étape 3 : rouge.** Les attentes des tests passent au « vous » (`AvecToiTests.swift`, `SignesTests.swift`), puis
  `swift test --filter 'AvecToi|Signes'` : rouge attendu sur `withYou`, `withYouRemaining` et le libellé du signe, et
  sur eux seuls.
- [x] **Étape 4 : vert.** `Wording.withYou`, `Wording.withYouRemaining` et le libellé de `Signes.avecToi` passent au
  « vous » ; les commentaires qui citent le libellé aussi ; le README dit « encore N avec vous ». Même filtre : vert.
- [x] **Étape 5 : aucun tutoiement restant** dans le texte de l'app : `git grep -n -i -E 'avec toi|\btoi\b|\bt'"'"'|\btu\b|\bton\b|\bta\b|\btes\b' -- Sources README.md`
  ne rend que le marqueur « (Djoko) » ou des noms de code, chacun relu.
- [x] **Étape 6 : quatre commits clairs**, dans l'ordre : `PlanParsing` et ses tests ; `JalonsCore` et ses tests ;
  `JalonsSignes` et ses tests ; `TimelineView.swift` et le README. Chaque commit compile seul : `swift build` après chacun
  (`git stash` interdit : les commits se font fichier par fichier, depuis l'index de la fusion).

### Tâche 2 : les suites et « rien ne bouge » (contrôleur)

- [x] **Étape 1 : suite complète** de la tête de `bancs-main` par
  `.superpowers/bancs/outils/suite-complete.sh <copie> <journal neuf>` : six bilans de `swift test`, Python, compilation
  de l'iPhone, code 0. Nombre de tests relevé à côté de celui de `main` (même commande sur `main`).
- [x] **Étape 2 : comptes des plans réels.** Le lecteur de `main` et celui de la tête, sur les mêmes plans réels, avec
  l'outil du 09/12 (`.superpowers/bancs/outils/comptes-plans/main.swift`) : diff vide des comptes. Comptes seuls, jamais
  de titre ; l'outil se rapproche d'abord de la tête (plans-djoko, règle 13).

### Tâche 3 : relecture finale par Opus (agent neuf)

- [x] **Étape 1 : la fiche**, dans l'espace du plan : révision figée (la tête de `bancs-main`), diff `main..bancs-main`,
  spec § 1 à 5, la règle du vouvoiement, la recherche des appelants de chaque fonction modifiée, les anti-buts de la spec.
  Rapport dans `relecture-finale.md`.
- [x] **Étape 2 : les constats** sont triés : ceux qui changent un comportement se corrigent (par le contrôleur, ou par
  un agent neuf pour une correction bornée), puis suite complète ; les détails se notent.
  Relecture du 13/12 (Opus, 23 tours, 2,84 M jetons relus mesurés pour 3 à 4 M estimés) : prête, 0 important, 1 mineur, 2 détails (`.superpowers/bancs-main/relecture-finale.md`). Mineur corrigé : « nommez chaque plan » au README français (`cec58c8`, phrase déjà sur `main`). Détails notés, sans correctif : la formule « ne colore jamais le texte » du README, et le compte rose d'une phase qui compte des cases hors tâche que la frise ne montre pas (conforme à la spec).

### Tâche 4 : banc court avec Djoko sur une frise réelle

- [x] **Étape 1 : l'app de banc.** `scripts/build-app.sh --sortie ~/Library/Caches/jalons-build/bancs-main-<rev>
  --identifiant io.github.djoko-cli.jalons.banc` depuis la copie, puis
  `bash .superpowers/bancs/outils/banc-direct.sh lancer <app> <spec de la refonte> <fichier PID> reelles`.
  `Jalons-banc.app` (identifiant `io.github.djoko-cli.jalons.banc`), construite à `7c98b7f`, code 0.
- [x] **Étape 2 (Djoko) : la frise de la refonte.** Question à alternatives : sur la phase 6, la Tâche 10 montre-t-elle
  a) la silhouette rose sur ses étapes marquées et « encore N avec vous » sous son titre, au bon compte, b) autre chose
  (dire quoi). Le compte attendu se lit dans le plan, en lecture seule, avant la question.
  13/12, 22 h 47 : « pas de frise » (la fenêtre de l'app de banc n'est pas venue sous les yeux de Djoko ; l'app tournait, fenêtres déplacées au journal). Repris le 15/12 à 13 h 59 par une capture `-snapshotDir` du même binaire (`frise.png` 360 × 1 875 points, frise entière) envoyée à Djoko : Tâche 10 à 5/9, silhouettes sur les étapes 1 à 8, « encore 3 avec vous » sous la tâche et sur la phase 6. Verdict de Djoko : conforme.
- [-] **Étape 3 (Djoko) : les passages**, sur la feuille inventée du prototype (`.superpowers/bancs/banc-*`) : le
  chevron déplie, « k/n » suit les cases. Puis l'app de banc s'arrête par son PID.
  Reportée : la logique des passages est celle du prototype passé au banc le 09/12 (diff identique au « vous » près, relecture finale), et le plan réel n'en a aucun. L'app de banc est arrêtée par son PID.

### Tâche 5 : report sur `main`, version et publication

- [x] **Étape 1 : report.** Depuis `~/Dev/jalons` : `git merge --ff-only bancs-main` (après un `git rebase main` dans la
  copie si `main` a bougé, suite relancée), push. Case « Phase 1 » de la spec cochée, statut du backlog posé, contrôle
  Jalons (`frise.png` non vide, `barre-des-menus.png` lue).
  15/12 : `bancs-main` rebasée sur `main` (seul le plan avait bougé), report en avance rapide `d45184b` à `a4424e6`, poussé ; depuis la suite complète, seul le README a changé (`git diff --stat 7c98b7f a4424e6`). Case et backlog : `d3bfb17`.
- [x] **Étape 2 (Djoko) : le numéro.** Question : a) 0.8.0 pour le Mac et l'iPhone, b) 0.8.0 pour le Mac seul,
  c) autre.
  Réponse de Djoko (13/12) : 0.8.0 pour le Mac et l'iPhone.
- [x] **Étape 3 : les numéros.** `git grep -n -F '0.7.0'` dans tout le dépôt, chaque occurrence classée : à monter,
  historique à garder, autre composant. Tests de l'Info.plist compris.
  15/12 : à monter `iPhone/project.yml:22` et `scripts/build-app.sh:10` ; historique, un commentaire de
  `build-app.sh:29`, les docs et les notes ; aucun test ne fige le numéro.
- [x] **Étape 4 : notes et README** : section de la version dans `NOTES-VERSIONS.md`, bloc **English** puis bloc
  **Français**, au « vous ». Commit, push.
- [x] **Étape 5 : clone de publication**, `git worktree add --detach .superpowers/wt-publication-<version> main`,
  `garde.local.txt` et `iPhone/Config/Local.xcconfig` copiés par `cp -p`, tests du clone, puis la répétition
  `NOTARISER=0 bash scripts/publier.sh --repetition <version>`.
- [x] **Étape 6 (Djoko) : publication notarisée et installation**, session déverrouillée : `bash scripts/publier.sh
  <version>`, installation sur le Mac (la frise de la refonte se relit dans la vraie app), l'iPhone selon l'étape 2.
  15/12 : clone à `306cd3a`, tests verts (951 Swift, Python 105, iPhone code 0), répétition code 0, notarisation acceptée, app agrafée et acceptée par Gatekeeper. Installée sur le Mac (0.7.0 mise de côté dans `~/Library/Caches/jalons-build/installee-avant-0.8.0`), capture de la frise de la refonte par l'app installée lue. iPhone : premier essai refusé (iPhone verrouillé), repris après déverrouillage par Djoko : numéro de compilation installé égal à l'attendu.
- [x] **Étape 7 (Djoko) : GitHub**, sur son « oui » seulement : étiquette `v<version>`, page de la version (notes en
  anglais puis en français, archive, `SHA256SUMS`).
  « Oui » de Djoko le 15/12 : étiquette `v0.8.0` sur `306cd3a`, page « Jalons 0.8.0 » avec l'archive et `SHA256SUMS` (empreinte vérifiée), notes en anglais puis en français.

### Tâche 6 : clôture (plans-djoko, règle 20)

- [x] **Étape 1** : case cochée et contrôle Jalons (Tâche 5, étape 1), relus ; bouton de Djoko donné.
  Faits le 15/12 (`d3bfb17`) : frise de la spec à 50 %, « Phase 1 : Terminée », barre des menus « Phase 2 · 0 % », sans triangle.
- [x] **Étape 2** : inventaire de l'arbre ignoré de `wt-bancs`, `wt-bancs-main` et du clone de publication
  (`git status --porcelain --ignored`) ; chaque fichier absent de la destination est copié sans écraser (`cp -pn`),
  prouvé par `diff -rq`.
  15/12 : seuls des produits régénérables dans `wt-bancs`, `wt-bancs-main`, `wt-relecture-bancs` et `wt-verif-bancs-main` ; `build/publication/0.8.0` et `build/repetition/0.8.0` du clone copiés dans `~/Dev/jalons/build/` par `cp -pRn`, `diff -rq` au code 0.
- [x] **Étape 3 (Djoko)** : une même question pour cette copie et le retrait des copies `wt-bancs`, `wt-bancs-main` et
  du clone ; la branche `bancs` est gardée.
  « Oui, copie et retire », 15/12.
- [x] **Étape 4** : retraits, chacun dans un appel à part, accord posé à l'étape 3. Observations de la session listées.
  Cinq copies retirées par `git worktree remove`, chacune dans un appel, code 0 ; branches `bancs` et `bancs-main` gardées ; espaces `.superpowers/bancs/` et `.superpowers/bancs-main/` gardés. Observations : 0450 écrite, 0321 étendue.
