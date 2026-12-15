# Jalons : les étapes avec toi et les passages des bancs

09/12/2026. Statut : validée par Djoko le 09/12/2026. Petit chantier (spec courte), un plan par phase.

## Intention

Certaines étapes d'un plan se font toujours avec Djoko : un banc, un geste dans un portail ou sur un appareil, une
décision. Il veut les repérer d'un coup d'œil sur la frise, savoir combien il en reste par tâche et par phase, et suivre
un banc passage par passage, ceux que le plan prévoit comme ceux qui s'ajoutent en route (backlog, « Bancs d'essai »,
idée du 04/12/2026 complétée le 08/12/2026). Exemple : l'essai E2 du plan 6a de l'iPhone a compté six passages le
08/12/2026, notés seulement dans le registre de l'espace du plan, hors de vue de Jalons.

## Buts, non-buts, anti-buts

**Buts**

1. Chaque étape faite avec Djoko porte une marque rose sur la frise, et garde son état.
2. Une tâche et une phase disent combien il reste d'étapes avec lui : « encore 2 étapes avec vous ».
3. Une étape à passages se déplie par son propre chevron, après ceux de la phase et de la tâche, avec le compte de ses
   passages : « 3/6 ».
4. L'iPhone montre la même chose, avec les mêmes signes (phase 2).
5. La convention d'écriture est décrite dans le README et proposée pour les règles de rédaction des plans.

**Non-buts**

- Une liste transversale des bancs, ou un « prochain banc » en tête (choix de Djoko, 08/12/2026).
- Distinguer banc, geste et décision (choix de Djoko, 09/12/2026 : un seul « avec vous »).
- Changer l'icône de la barre des menus ou le menu : le violet y dit déjà quand une session attend Djoko.
- Réécrire les plans existants, ou écrire dans un plan : Jalons lit et n'écrit jamais.

**Anti-buts** (ce qui ferait échouer le chantier, même s'il marche)

- Le rose masque l'état d'une étape (son glyphe, son texte), ou se confond avec le violet des attentes.
- Un pourcentage, un compteur ou un camembert change de valeur sur un plan existant.
- L'app 0.7.0 de l'iPhone lit mal l'instantané, ou y voit une étape de moins qu'avant.
- Une étape comptée « avec vous » à cause de l'identité git `Djoko-cli`.

## Propriétés perçues

Les exigences sont **supposées** tenues jusqu'à leur mesure, faite dans la phase indiquée.

| Propriété | Exigence | Mesure |
|---|---|---|
| Repère d'un coup d'œil | Chaque étape marquée montre la silhouette rose en fin de ligne ; son glyphe d'état et son texte ne changent pas | Phase 1, banc sur les frises réelles |
| Compte juste | « encore N étapes avec vous » égale les étapes marquées ni cochées ni reportées ; rien quand il n'en reste aucune | Phase 1, tests et banc |
| Rien ne bouge | Pourcentages, compteurs et camemberts identiques avant et après, sur les mêmes plans | Phase 1, captures `-snapshotDir` avant et après |
| Rose lisible | La silhouette et le compte se distinguent du violet des attentes, en apparence claire et sombre, à 280 points de large | Phase 1, captures claires et sombres, regard de Djoko |
| Passages | Le chevron d'une étape à passages les déplie ; « k/n » suit leurs cases ; un passage ajouté au plan paraît dans la seconde | Phase 1, banc |
| iPhone | Mêmes marques, même compte, même dépli qu'au Mac ; l'app 0.8.0 lit toujours l'instantané | Phase 2, captures côte à côte |

**Mesuré en phase 1** (prototype de la branche `bancs`, banc avec Djoko du 09/12/2026, app de banc à part) : repère,
compte et passages tenus sur une feuille inventée et sur la frise réelle de « Jalons sur l'iPhone » ; un passage ajouté
au plan paraît aussitôt, et un dépli fait à la main tient ; rien ne bouge : comptes identiques au lecteur de `main` sur
128 plans réels, et compteurs identiques à ceux de l'app témoin sur la feuille inventée ; le rose se distingue du violet
et se lit rose en clair comme en sombre ; à la largeur minimale, tout se lit. Reste à mesurer : l'iPhone (phase 2).

**Mesuré en phase 2** (candidate `0.9.0-candidate-1` notarisée au vrai identifiant sur le Mac, iPhone réel, banc avec
Djoko du 15/12/2026 sur la frise réelle de cette spec) : l'app 0.8.0 de l'iPhone lit l'instantané de la candidate, étapes
à plat comme avant, rien d'illisible ni d'ignoré ; l'app 0.9.0 montre les mêmes marques, comptes, « k/n », passages et
dépli que le Mac, en clair comme en sombre ; un passage ajouté au plan paraît sur l'iPhone moins d'une seconde après la
publication du Mac. La parité est tenue par les tests sur un plan inventé, et les captures du simulateur ne trouvent
aucun rose sur un glyphe d'état ni sur le violet des attentes. Au banc, « encore 1 avec vous » à côté de « 4/6 » s'est lu
comme un compte de passages : le texte dit désormais son unité (§ 3) ; trop long pour la ligne « PHASE N » d'une
colonne étroite (l'iPhone), il passe entier sous le numéro, et reste sur la ligne quand il y tient (le Mac à sa largeur
ordinaire). Reste supposé : le contraste accru (passage reporté par Djoko), et la largeur minimale de 280 points du Mac,
non remesurée avec le texte allongé.

## Contraintes

- `PlanParsing` est une copie du lecteur de plans d'Orchestre (en-tête de ses fichiers). Orchestre est presque
  abandonnée (backlog, 07/12/2026) : la nouveauté n'y sera pas reportée, et l'en-tête le dira.
- La table des signes (`Sources/JalonsSignes/Signes.swift`) est commune au Mac et à l'iPhone ; elle a cinq teintes : fait
  (vert), en cours (couleur d'accent), avertissement (orange), attente (violet), discret (gris).
- Règle du format de l'instantané (`Sources/JalonsSnapshot/RoadmapSnapshot.swift`) : un champ facultatif ajouté ne
  change pas le format.
- La phase 6 de « Jalons sur l'iPhone » s'exécute en parallèle ; une seule version, 0.7.0, sortira à la fin des phases 1
  à 6 de cette spec-là (décision de Djoko du 08/12/2026).
- Banc : une app de banc à part (identité et cache propres), jamais le Jalons installé sur le Mac, et rien sur l'iPhone
  pendant la phase 6.
- Valeurs inventées dans les tests, les exemples et la documentation.

## Approches

Le marqueur, le compte et la source des passages sont les choix de Djoko du 09/12/2026, faits sur maquettes ; le reste
est la proposition du concepteur, validée avec cette spec.

1. **Retenue : la liste des étapes reste à plat, chaque case garde son retrait.** Le lecteur de plans note le retrait de
   chaque case ; `JalonsCore` en déduit les passages et la marque. Tous les compteurs lisent la même liste qu'aujourd'hui,
   et l'instantané garde sa liste à plat, avec des champs facultatifs en plus.
2. **Écartée : un arbre de passages.** Des passages sortis de la liste des étapes changeraient les comptes et la forme de
   l'instantané : l'app 0.7.0 compterait autrement que le Mac.
3. **Écartée : une règle calculée dans la vue.** L'iPhone ne l'aurait pas, et elle échapperait aux tests de `JalonsCore`.

## Ce qui est décidé

### 1. Le marqueur

- Une étape est « avec vous » quand le texte de sa case contient `(Djoko` suivi aussitôt d'une parenthèse fermante, d'une
  virgule ou d'une espace : « (Djoko) », « (Djoko, sur l'iPhone) », « (Djoko présent) ». `(Djoko-cli …)` n'en est pas
  une. Le marqueur vaut où qu'il soit dans le texte de la case : après « Étape N », en fin de titre, après le gras.
- Seules les cases portent le marqueur : ni un titre de tâche, ni la prose. Le nom est une constante de `JalonsCore`.
- Bancs, gestes et décisions comptent pareil (choix de Djoko, 09/12/2026).
- Le libellé de l'étape reste tel qu'il est écrit, « (Djoko) » compris.

### 2. Les passages

- Un passage est une case en retrait sous une case qui ne l'est pas, dans la même tâche ou hors tâche. Une case en
  retrait qui n'a pas de case avant elle reste une étape ordinaire. Un seul niveau : un retrait plus profond reste un
  passage de la même étape. Un titre de niveau 1 à 3 coupe les zones hors tâche, comme il ferme une tâche.
- Les passages restent dans la liste des étapes : ils comptent dans le compteur, le camembert et l'avancement, comme les
  « Cases de mesure » d'aujourd'hui. Rien ne change de valeur.
- Une étape à passages porte « k/n » (passages cochés sur passages non reportés, comme le compteur d'une tâche) et un
  chevron qui les déplie, que l'étape soit marquée ou non ; sans « k/n » quand tous ses passages sont reportés, le
  chevron restant. VoiceOver dit « 3 passages faits sur 6 ». Repliée par défaut ; l'étape suivante de la tâche mise en
  avant les montre d'office, comme la prochaine tâche montre ses étapes. Un clic l'emporte, gardé par la tâche et le
  rang de l'étape, jamais par sa ligne : un passage ajouté en route insère des lignes.
- Le glyphe « étape suivante » garde sa règle (la première case ni cochée ni reportée) ; dans les passages montrés de
  l'étape suivante, le premier passage à faire le porte aussi.
- Un passage s'écrit dans le plan, jamais dans un relevé à part (choix de Djoko, 09/12/2026). Les passages prévus sont
  des cases sous l'étape ; un passage ajouté en route s'ajoute sous elle au moment où il se fait, avec ses conditions et
  son verdict ; un passage raté devient une case reportée, avec sa raison et le numéro de sa reprise :

```markdown
- [ ] **Étape 9 (Djoko) : E2, les push.**
  - [x] Passage 1 : app fermée, priorité 10, tenu.
  - [-] Passage 3 : arrière-plan, échec (jeton absent), repris au passage 7.
  - [ ] Passage 4 : premier plan.
  - [x] Passage 7 (ajouté) : arrière-plan après le correctif, tenu.
```

### 3. Le compte rose

- « encore N étapes avec vous » compte les étapes marquées ni cochées ni reportées (choix de Djoko, 09/12/2026). Une étape
  compte une fois, ses passages non ; une étape dont seul un passage porte le marqueur compte aussi. L'étiquette est le
  choix de Djoko au banc du même jour : « N avec vous » se lisait « un banc avec vous », sans dire qu'il reste à faire.
  Au banc de la phase 2 (15/12/2026), « encore 1 avec vous » à côté de « 4/6 » s'est lu comme un compte de passages
  incohérent : le texte dit désormais son unité, « encore 1 étape avec vous », « encore 2 étapes avec vous », comme
  VoiceOver (choix de Djoko) ; ce qui est compté ne change pas.
- Sur une tâche, il va sous son titre. Sur une phase, il va sur la ligne « PHASE N », après le numéro, et compte les
  étapes de tous ses plans, cases hors tâche comprises.
- Rien quand il n'en reste aucune ; rien non plus sur la ligne d'une phase cochée. Les tâches d'une phase cochée gardent
  le leur, lu dans leurs cases.
- VoiceOver dit « 2 étapes avec vous restent ».

### 4. Le rose

- Une sixième teinte dans `JalonsSignes`, `avecToi` : le rose framboise, le même sur le Mac et l'iPhone, en sRGB clair
  227, 54, 127 (`#E3367F`), sombre 255, 92, 157 (`#FF5C9D`), et pour le contraste accru 194, 31, 102 et 255, 133, 184 ;
  et un signe `Signes.avecToi` (silhouette, libellé « avec vous »). Choix de Djoko au banc du 09/12/2026 : le rose du
  système (`Color.pink`) se lisait « entre rose et rouge » en apparence claire.
- Il colore la silhouette en fin de ligne d'une étape marquée, le compte « encore N étapes avec vous », le « k/n » d'une étape
  marquée, et le filet qui longe ses passages montrés.
- Il ne colore jamais le glyphe d'état, le texte d'une étape, ni un fond : le violet des attentes garde seul les fonds
  teintés.

### 5. La règle d'écriture des plans

Texte proposé pour les règles de rédaction des plans (skill de Djoko, installé par sa revue des règles) ; la même
convention entre dans le README (anglais puis français), section « Ce qu'elle lit » :

> Une étape où Djoko agit, regarde ou décide porte « (Djoko) » dans le texte de sa case, juste après son numéro :
> « **Étape 9 (Djoko) : E2, les push.** ». Les passages prévus d'un banc s'écrivent en cases sous l'étape, une par
> passage. Un passage ajouté en route s'ajoute sous elle au moment où il se fait, avec ses conditions et son verdict ; un
> passage raté passe en `- [-]`, avec sa raison et le numéro de sa reprise.

### 6. L'iPhone (phase 2)

- L'instantané garde sa liste d'étapes à plat. `StepSnapshot` gagne deux champs facultatifs, absents du JSON quand ils
  sont vides (décision D2 du plan de la phase 2, 15/12/2026) :
  - `withYou` vaut `true` sur l'étape d'un groupe avec vous (sa case ou l'un de ses passages porte le marqueur), et rien
    ailleurs, passages compris : jamais `false`, si bien qu'une étape sans marque s'écrit comme avant ;
  - `passageOf` donne, pour un passage, le rang de son étape dans la liste des étapes de la tâche, à partir de 0.

  L'iPhone ne relit jamais le marqueur dans le libellé.
- Les cases hors tâche ne sont pas dans l'instantané, alors que le compte d'une phase les compte (§ 3). `PlanSnapshot`
  gagne donc `looseWithYou` : le nombre d'étapes avec vous hors tâche qui restent, calculé sur le Mac, absent quand il
  n'y en a aucune. Sur l'iPhone, le compte d'une phase ajoute ce nombre à celui de ses tâches (décision D1, 15/12/2026).
- Le format ne monte pas : les apps 0.7.0 et 0.8.0 ignorent ces champs et lisent la même liste qu'avant.
- L'app tire le compte, les « k/n » et le dépli de ces champs, par les mêmes règles que le Mac (`AvecToi`) ; un test
  vérifie que le Mac et l'iPhone donnent les mêmes valeurs, comme pour le camembert.
- Rien ne change dans le schéma CloudKit : tout passe dans le champ `instantane` de l'enregistrement `Feuille`
  (`Sources/JalonsSnapshot/CloudSchema.swift`).

### 7. Branches et version

- La phase 1 se construit dans la copie `.superpowers/wt-bancs` (branche `bancs`). Elle reste hors de `main` jusqu'à la
  0.7.0, puis se reprend sur `main` après la fusion de la phase 6. Les documents (spec, plans) vont sur `main`.
- La version qui portera ces phases se décide avec Djoko après la 0.7.0.
- État au 09/12/2026 : prototype de la phase 1 relu par un agent neuf et passé au banc avec Djoko (branche `bancs`,
  tête `83b9674`, suite complète verte). Restent la reprise sur `main` après la 0.7.0, en quelques commits clairs, et la
  relecture finale par Opus.
- État au 15/12/2026 : phase 1 reprise sur `main` (`d45184b` à `a4424e6`, plan
  `2026-12-13-jalons-bancs-phase-1-reprise-mac.md`), textes au « vous », relecture finale par Opus prête, banc conforme
  sur la frise réelle de la refonte d'un autre dépôt ; elle sort dans la 0.8.0 (Mac et iPhone, décision de Djoko du
  13/12/2026).
- État au 15/12/2026 : phase 2 (l'iPhone) sur `main` (`264d303` à `1811eed`, plan
  `2026-12-15-jalons-bancs-phase-2-iphone.md`), relue par Sonnet puis par Opus, banc conforme sur une candidate notarisée
  et l'iPhone réel ; le compte dit son unité depuis ce banc ; elle sort dans la 0.9.0 (Mac et iPhone, choix de Djoko).

## Risques

- **Constaté** (relevé des plans des dépôts de Djoko, 09/12/2026) : environ 145 cases portent déjà le marqueur, dans six
  dépôts (36 dans Jalons, 84 dans un seul autre), sous une trentaine de formes ; elles s'allument toutes dès la phase 1.
  Deux formes citent Djoko sans qu'il agisse dans l'étape (« (Djoko l'a déjà posé … ) », « (Djoko prévenu : … ) ») :
  elles compteront « avec vous ». Accepté.
- **Constaté** (même relevé) : le marquage d'aujourd'hui est irrégulier. Des étapes où Djoko agit ne sont pas marquées
  (plan 6a, tâche 9, « Étape 6 : cinq mesures » ; plan de la phase 4, étapes 3 et 5 de son banc). Le compte sera bas sur
  ces plans ; la règle du § 5 vaut pour les plans à venir.
- **Constaté** (le lecteur lui-même, sur 128 plans réels, 09/12/2026) : 23 cases en retrait. Dans Jalons, 15 « Cases de
  mesure » (phases 4, 5 et 6a de l'iPhone) ; dans un autre dépôt, 8 vérifications à la main sous une étape. Les
  « fausses cases » des tests d'Orchestre sont dans du code, que le lecteur ignore. Comptes identiques à ceux du lecteur
  de `main` sur les 128 plans.
- **Constaté** (README) : pour chaque plan, Jalons retient la copie de travail qui a le plus d'étapes faites ou
  reportées. Un passage ajouté et coché dans une copie l'avantage, comme une case cochée aujourd'hui.
- **Constaté** (plans 6a et 6b, branche de la phase 6, 09/12/2026) : parmi les fichiers de la phase 1, seul
  `Sources/JalonsCore/Wording.swift` est nommé par ces plans ; ceux de la phase 2 (`Frise.swift`, `FriseView.swift`,
  `Fixtures.swift`, `captures.sh`) sont déjà modifiés sur la branche de la phase 6. **Supposé** : les mineurs m3 et m4
  du backlog (`TimelineView.swift`, `Signes.swift`), s'ils sont retenus au tri de la 6b, toucheront aussi des fichiers
  de la phase 1. Contrôle : `git diff --stat` de la phase 6 contre la branche `bancs`, avant la reprise sur `main`.
- **Constaté** (banc du 09/12/2026, regard de Djoko) : le framboise se distingue du violet des attentes et se lit rose,
  en clair comme en sombre. **Supposé** : les variantes de contraste accru, vérifiées seulement par leur calcul ; ce
  macOS résout les apparences à contraste accru en apparences ordinaires, et « Augmenter le contraste » n'a pas été
  essayé.
- **Constaté** (banc du 09/12/2026) : à 280 points de large, la largeur minimale de la frise, tout se lit, « encore 14
  avec vous » compris.

## Laissé au constructeur

- Le glyphe exact de la silhouette (`person.fill` proposé) et les tailles.
- Les noms des champs (lecteur, modèle, instantané) et la place exacte du « k/n » sur la ligne de l'étape.
- Les libellés VoiceOver, dans l'esprit du § 3.

## Feuille de route

- [x] Phase 1 : le Mac, étapes avec toi et passages sur la frise
- [x] Phase 2 : l'iPhone, après la 0.7.0

L'ordre tient contre les dépendances : la phase 2 lit les règles de la phase 1 (`JalonsCore`) et attend la 0.7.0, qui
touche les mêmes fichiers de l'iPhone (`Frise.swift`, `FriseView.swift`, `Fixtures.swift`, `captures.sh`). Aucune
phase ne fournit à une précédente ce dont elle a besoin. Les plans se nomment `…-jalons-bancs-phase-N-….md` : leur sujet,
« jalons-bancs », les rattache à cette spec dans le dossier partagé avec « Jalons sur l'iPhone ».
