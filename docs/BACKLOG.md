# Backlog de Jalons

Sujets notés en cours de route, à reprendre quand le moment s'y prête. Aucune donnée réelle ici.

## Bancs d'essai : les repérer sur la frise et les lister tous (idée de Djoko, 04/12/2026, complétée le 08/12/2026)

**Statut :** fait (15/12/2026). Spec validée le 09/12/2026 (`docs/superpowers/specs/2026-12-09-jalons-bancs-design.md`) ;
phase 1 (le Mac) faite le 15/12/2026, version 0.8.0 ; **phase 2 (l'iPhone) faite le 15/12/2026** : sur `main`, relue par
Opus, banc avec Djoko sur une candidate notarisée et l'iPhone réel, version 0.9.0. La liste transversale des bancs reste
un non-but (choix de Djoko, 08/12/2026).

- **Le besoin** : certaines étapes d'un plan demandent toujours la présence de Djoko : un banc, un geste dans un
  portail ou sur un appareil, une décision. Il veut les voir mises en valeur sur la frise, pour savoir d'un coup d'œil
  qu'une étape se fera avec lui.
- **Le besoin, ajout du 08/12** : voir dans Jalons la liste exhaustive des bancs d'un chantier, ceux qui sont faits et
  ceux que le plan prévoit encore, passage par passage, pour savoir où on en est. Exemple : l'essai E2 de la phase 6a
  de l'iPhone compte déjà cinq passages le 08/12 (app fermée, en arrière-plan, au premier plan, écran verrouillé ou
  non). Djoko se demande s'il faut une interface exprès pour cette liste.
- **Aujourd'hui, le marqueur** : les plans écrivent ces étapes « **Étape N (Djoko) : …** », par exemple « Étape 9
  (Djoko) : E2, les push. » dans le plan 6a. La forme revient dans cinq plans de l'iPhone (phases 1, 3, 5, 6a et 6b),
  mais aucune règle des plans ne la fixe.
- **Aujourd'hui, les passages** : dans le plan, un banc est une étape à une seule case, et les passages prévus y sont
  décrits en puces, sans case. Les passages faits ne sont notés que dans le `progress.md` de l'espace du plan
  (`.superpowers/sdd/<plan>/`, ignoré par git), une ligne libre par passage (« E2, passage 3 (conditions) : … »).
  Jalons ne voit donc ni les passages faits ni ceux qui restent.
- **Les canaux déjà pris** (spec de l'iPhone, § 2, et `Sources/JalonsSignes/Signes.swift`, commun au Mac et à
  l'iPhone) : vert = fait, couleur d'accent = en cours (le bleu du système : ni le Mac ni les apps ne la changent),
  orange = avertissements, violet = une session attend Djoko (depuis la phase 2), gris = à venir ou reporté.
- **La piste de Djoko (08/12)** : rester dans la continuité de la frise. Elle déplie déjà une phase (son chevron) et
  une tâche (« Afficher les étapes », `Sources/Jalons/TimelineView.swift`). Une étape de banc à plusieurs passages
  aurait son propre chevron, qui déplierait ses passages, avec un code couleur propre aux bancs. Teintes encore
  libres dans le code : jaune, rouge, rose, sarcelle, cyan, menthe, indigo, brun. Le jaune frôle l'orange des
  avertissements, le rouge dit une erreur, le cyan et l'indigo frôlent le bleu de l'accent et le violet : le rose est
  la candidate la plus nette.
- **La piste de Djoko, suite (08/12)** : sur chaque tâche qui en compte, une signalétique en rose qui dit combien de
  bancs se feront avec lui, par exemple « 6 bancs avec toi ». Elle donne la vue d'ensemble sans rien déplier : le
  compte sur la tâche, puis le chevron de l'étape pour ses passages. Reste à fixer ce que dit le compte quand une
  partie des bancs est faite.
- **À trancher à la conception** :
  1. le niveau où la frise le montre : phase, plan, tâche ou étape ;
  2. la convention d'écriture qui marque, dans un plan, une étape faite avec Djoko, et sa reprise dans les règles de
     rédaction des plans. Le marqueur « (Djoko) » d'aujourd'hui couvre aussi des gestes (la clé APNs, le portail
     développeur) et des décisions (le tri des mineurs, la publication) : le compte dira « N avec toi », ou la
     convention distinguera le banc du geste ;
  3. la différence avec le violet des attentes : le violet dit « on t'attend maintenant », le marqueur dira « cette
     étape se fera avec toi » ;
  4. l'iPhone : l'instantané publié dans iCloud (phase 3) devra porter le marqueur, et la liste des bancs, pour que
     l'app iOS les montre aussi ;
  5. la liste, **tranché par Djoko le 08/12** : sa piste, un troisième dépli dans la frise (la phase, la tâche, puis
     les passages de l'étape), avec le compte des bancs sur chaque tâche, remonté aussi sur la phase (par exemple
     « 18 avec toi » pour la phase 6). Pas de liste transversale (tous les bancs du chantier sur une seule liste, à
     côté de la frise) : elle ne reviendrait que pour un « prochain banc » en tête de liste, sur le Mac comme sur
     l'iPhone ;
  6. la source des passages : ceux que le plan prévoit peuvent y devenir des cases sous l'étape du banc ; ceux qui
     s'ajoutent en route (une reprise après un correctif) demandent un relevé à forme fixe (numéro, conditions,
     verdict), que Jalons sait lire, à la place des lignes libres de `progress.md` ;
  7. la portée : les bancs d'un chantier (une spec et ses plans), ou ceux de tous les dépôts suivis ;
  8. la teinte des bancs : une sixième `Teinte` dans `JalonsSignes`, donc la même sur le Mac et l'iPhone, et ce
     qu'elle colore (glyphe, chevron, fond de la ligne). L'étape garde ses teintes d'état (vert fait, accent en cours,
     gris à venir) : la couleur du banc dit « avec toi », pas « où on en est ».

## Une frise par backlog, à côté des feuilles de route (idée de Djoko, 07/12/2026)

**Statut :** à concevoir, après la spec « Jalons sur l'iPhone ».

- **Le besoin** : les frises montrent où en sont les conceptions (specs, plans, phases). Djoko veut aussi une frise
  dédiée au backlog de chaque projet, pour voir d'un coup d'œil tout ce qui reste à accomplir et les idées encore à
  examiner ou à faire.
- **Aujourd'hui** :
  - les projets de Djoko tiennent leur backlog dans un `backlog.md` (casse libre), à la racine ou dans `docs/`, en
    sections `## <sujet>` ouvertes par une ligne `**Statut :** …`, « fait (JJ/MM/AAAA) » pour un sujet terminé ;
  - Orchestre, une autre app de Djoko, quasi abandonnée (07/12/2026), lit déjà ces fichiers
    (`OrchestreCore/Work/WorkTracker.swift`, analyseur couvert par `BacklogParserTests`) : son code peut servir de
    référence, sans contrainte de compatibilité. Jalons devient l'endroit où Djoko suit ses backlogs.
- **À trancher à la conception** :
  1. ce que la frise d'un backlog montre à la place des phases : les sujets dans l'ordre du fichier, ou regroupés par
     statut (fait, en cours, en attente, idée) ;
  2. comment Jalons trouve les backlogs : ajoutés à la main comme une spec, ou repérés dans les dépôts déjà suivis ;
  3. les statuts écrits librement (« à concevoir », « à reprendre avec la prochaine version du Mac ») : les états
     reconnus, et le sort des autres ;
  4. l'iPhone : les frises de backlog passent-elles aussi dans l'instantané publié dans iCloud ?

## « À relire » trop fréquent : la relecture d'un agent n'est pas une relecture pour Djoko (retour de Djoko, 08/12/2026)

**Statut :** fait (08/12/2026). Règle validée par Djoko : « à relire » se tait dès qu'il a ouvert la session après la
fin de son tour, ou tant que la session attend son propre travail (son tour, une session annexe, un agent de fond,
4 h au plus) ; « t'attend » ne change pas ; un tour en échec attend Djoko ; le statut se lit comme l'app le montre.
Détail : spec de l'iPhone, § 2. Piste restante (relecture finale) : tenir pour perdu un agent lancé avant le démarrage
en cours de l'app Claude (sa date de lancement), plutôt que d'attendre 4 h.

- Jalons montre « à relire » quand le résumé du dernier tour d'une session, écrit par l'app Claude, dit `review_ready`
  (`Sessions.swift`). L'app le dit aussi quand une session vient de lancer la relecture d'un agent (Opus, Sonnet) et
  attend son retour : rien n'est alors à relire pour Djoko, et l'attente apparaît « très souvent ».
- Pour Djoko, « à relire » veut dire : une session lui a rendu un compte rendu à lire, et l'attente disparaît dès qu'il
  a ouvert la session ; ou une spec écrite, à relire et valider.
- Relevé du 08/12/2026 (comptes seulement) : 8 sessions non archivées « à relire », dont 6 ouvertes par Djoko après
  la fin de leur tour (`lastFocusedAt` postérieur à `lastActivityAt`) ; 38 « t'attend », dont 33 ouvertes depuis. Le
  résumé du tour porte un champ neuf, `asks_user`, dans 3 fiches sur 98.
- Pistes : « à relire » disparaît quand la session a été ouverte après la fin de son tour ; rien tant que la session
  attend son propre agent ou sa tâche de fond (signal à trouver : fiche, `asks_user`, fin de la transcription) ;
  décider si « t'attend » suit la même règle. Les notifications et widgets de l'iPhone lisent les mêmes attentes.

## Dépôts à plusieurs specs : alerte permanente, attentes sur la mauvaise frise (retour de Djoko, 07/12/2026)

**Statut :** fait (08/12/2026), banc tenu avec Djoko sur ses vraies feuilles.

Constaté sur un dépôt qui porte deux specs, dont les plans partagent le même `docs/superpowers/plans/`.

- **Fausse alerte permanente.** Les plans des autres specs du dépôt passent pour « rattachés à aucune phase » : chaque
  frise du dépôt porte le triangle orange et « Lecture incomplète : l'avancement peut être faux », sur le Mac comme
  sur l'iPhone (`JalonsLecture/Frise.swift`). Le README décrit cette limite (« Le dossier `plans/` appartient à la spec
  suivie… »), et le risque plus grave qui l'accompagne : le plan `…-phase-N` d'une autre spec est compté dans la
  phase N. Piste : rattacher un plan à sa spec par le sujet commun des noms (`<date>-<sujet>-phase-1.md` va à
  `<date>-<sujet>-design.md`), puis taire, ou signaler discrètement, les plans des autres specs.
- **Attentes sur la mauvaise frise.** Une session se rattache par son dossier (`JalonsCore/Waits.swift`) : dans un
  dépôt à plusieurs specs, rien ne dit pour laquelle elle travaille, et l'attente d'une session lancée pour une spec
  tombe sur la frise d'une autre. Piste : rattacher la session à la spec qu'elle cite (sa fiche, son brief), ou à
  celle de la session qui l'a lancée.
- **Cartes sans contexte.** La carte d'attente montre la question seule ; le titre de la session n'apparaît qu'au
  survol (`TimelineView.swift`, `.help`). Piste : le titre de la session au-dessus de la question.

Décisions de Djoko (07/12/2026), d'après un relevé des dépôts qui portent plusieurs specs :

- **Un plan va à sa spec par le sujet des noms.** Le sujet d'un plan est ce qui suit sa date, avant `phase-N` ; celui
  d'une spec, son nom sans date ni `-design` ; le plus long l'emporte. Sans sujet reconnu (les plans nommés par leur
  phase seule, comme ceux des dépôts dont les autres specs sont des specs de phase), le plan va à la seule spec du
  dossier qui a une feuille de route ; entre deux feuilles de route, il est « à rattacher », jamais compté. Les plans
  des autres specs ne sont ni comptés ni signalés.
- **Une attente va à la frise de la spec pour laquelle travaille sa session** : celle que cite son premier message
  (son brief, lu dans la transcription locale de Claude Code, dont Jalons ne garde que les noms de fichiers `.md`),
  sinon celle de sa session mère (`spawnedFrom` de la fiche), en remontant ; la copie d'un plan l'emporte, comme
  avant. Une spec que Jalons ne suit pas ne montre ses attentes nulle part. Sans spec nommée, la règle d'avant.
- **La carte d'une question porte le titre de sa session** au-dessus de la question, sur le Mac et l'iPhone.
- **Une spec suivie dans plusieurs copies** (constaté au banc du 08/12/2026, une spec suivie dans une ancienne
  copie et dans la copie principale) : la frise de la copie où travaille la session porte l'attente, les autres y
  renvoient.

## Widgets de l'iPhone : choisir la feuille affichée (idée de Djoko, 07/12/2026)

**Statut :** à concevoir ; dans la phase 5 si Djoko le décide avant son report sur `main`, sinon après.

- **Le besoin** : un widget n'affiche qu'une feuille de route, et Djoko veut choisir laquelle.
- **Aujourd'hui** : aucun réglage ne choisit la feuille d'un widget (constat de Djoko au banc de la phase 5).
  L'instantané publié porte déjà un rang de principale (spec de l'iPhone, § 1).
- **Voie native** : la configuration du widget par un appui long, « Modifier le widget », que WidgetKit offre par
  `AppIntentConfiguration`. Chaque widget posé garde sa feuille, et plusieurs widgets peuvent en montrer plusieurs.
  Un réglage dans l'app ne viendrait qu'en complément, par exemple pour la feuille d'un widget neuf.
- **À trancher à la conception** :
  1. la feuille d'un widget neuf : la principale, ou la plus récente ;
  2. ce que montre un widget dont la feuille a disparu d'iCloud ;
  3. les quatre widgets de la phase 5 : le même choix pour chacun.

## Phase 3 de l'iPhone : dette reportée au-delà de la 0.6.0 (relectures et banc, 06/12/2026)

**Statut :** les deux tests instables (le test d'écran qui lit le vrai pointeur, et les bornes hautes en temps réel des
tests de reprise de l'éditeur) ont été stabilisés le 06/12/2026, dans la Tâche 1 du plan de la phase 4. Le reste attend
la prochaine version du Mac (décision D1 : aucune version du Mac dans la phase 4) : relu dans le code, aucun de ces mineurs ne change ce que l'iPhone lit. *(décision de Djoko,
06/12/2026)*

- **Libellé du journal de publication.** Une publication portée par un changement peut sortir avec `raison=battement`.
  Le battement ouvre toutes les 60 s une fenêtre de regroupement, même sans feuille due, et un changement qui la
  rejoint garde la raison de celui qui l'a ouverte (`ICloudPublisher.requestPublication`) : environ un changement sur
  six avec la fenêtre de 10 s. La publication, son délai et iCloud sont justes ; seuls le journal et les comptes par
  raison en souffrent. Piste : passer la raison de la fenêtre à `changement` quand un changement la rejoint, avec un
  test d'un changement arrivé juste après un battement.
- **Trente-six mineurs des relectures**, reportés sans passe de correction pour que la 0.6.0 publiée soit l'archive
  passée au banc. Par thème :
  - éditeur (`ICloudPublisher`) : statut réécrit à chaque battement, `stop()` qui garde la zone lue, `requestTooLarge`
    d'un enregistrement seul devenu définitif, `saidTooLarge` gardé après un changement de compte ;
  - planificateur : un `publishedAt` dans le futur bloque le battement ; encodeur dupliqué depuis `RoadmapSnapshot` ;
  - magasin CloudKit : `partialFailure` de toute la requête classé définitif ; `mac` lu par le champ de `Feuille` pour
    tous les types ;
  - relevé : instantanés calculés deux fois, aucune borne de durée, `-releveICloud` sans valeur qui démarre l'app,
    réglages lus dans `UserDefaults.standard` au lieu de `-settingsSuite` ;
  - verrou et branchement : un échec d'ouverture du verrou passe pour « une autre Jalons publie déjà » ; l'observateur
    de `CKAccountChanged` n'est jamais retiré ;
  - instantané : `headline` décidé sur `currentPhase == nil` au lieu de `isFinished` ;
  - affichage : le README parle d'une « lecture incomplète des fiches de session » ; « en échec depuis » sans le jour ;
  - publication (`scripts/publication.py`) : profil lu à deux moments, un seul certificat exigé,
    `PROFIL_APPROVISIONNEMENT` non exportée ignorée sans message ;
  - tests : une quinzaine de retouches (témoins, noms, délais réels, deux mutants survivants, un test d'écran instable).
  - La liste complète, avec fichiers et lignes, est dans l'espace du plan de la phase 3, gardé hors du dépôt.
  - **Faits au plan 6b (11/12/2026) :** A8 (battement du planificateur), A14 (message et code lisibles d'un enregistrement
    trop gros, réessai espacé), A20 (cause la plus parlante d'un échec partiel), A28 (échec d'ouverture du verrou), C33,
    C36 et C38 (publication : profil lu une fois, rotation de certificat acceptée, ligne qui annonce le profil par
    défaut). Tri et raisons : section « Tri des mineurs du plan 6b ».

## Phase 4 de l'iPhone : mineurs de la relecture finale classés « backlog » (06/12/2026)

**Statut :** à reprendre avec la prochaine version du Mac, ou la phase 5 pour L1 et m11b. Aucun ne change ce que
l'iPhone affiche aujourd'hui ; le tri est dans l'espace du plan de la phase 4, gardé hors du dépôt.

- **L1 (phase 5) — fait (07/12/2026).** L'abonnement de zone n'est pas retenté si la zone manque au lancement. Au banc la
  zone existait. Fait en phase 5 : chaque abonnement (zone, attentes) garde un drapeau « à refaire », levé par une
  lecture qui trouve la zone (test `aZoneSubscriptionThatFailedIsRetriedAfterAReadThatFindsTheZone`).
- **Pas de réveil en arrière-plan (phase 5) — fait (08/12/2026).** Mesure du banc : aucune notification délivrée à l'app
  suspendue en 40 s, elle arrive à la réouverture. Pris en compte en phase 5 : le widget relit iCloud lui-même, et
  l'extension de notification retire les notifications résolues. Mesuré sur 24 h : 127 réveils l'après-midi, aucun
  pendant 14 h la nuit et le matin (rationnement d'iOS), compensés par les lectures du widget (spec, « Risques »).
- **m2 (app du Mac).** AppKit relit la place retenue d'une frise sur un autre écran de même taille : défaut possible de
  l'app du Mac, hors du code de la phase 4.
  **Reporté (11/12/2026) :** retenu au tri du plan 6b, sorti du lot 1 à la Tâche 6 : défaut d'AppKit (place relue par
  taille d'écran) ; la correction retiendrait l'identifiant d'écran et ne se prouve pas sans deux écrans de même taille.
- **m1.** `FloatingPanel` : un tracker nil donnerait un pointeur nil (repli sur l'écran principal), sans effet hors tests.
- **m3.** `TimelineView`, attente : teinte et libellé écrits à la main, hors `Signes` (même rendu) ; à ranger dans
  `Signes` à la prochaine reprise de la ligne.
- **m4.** `TimelineView`, signe d'attente : `!` et repli mort ; le `!` ferait planter le Mac si `Signes.attente`
  changeait. À reprendre avec la prochaine version du Mac.
- **m5.** `.secondary` hiérarchique devenu `Color.secondary`, imposé par `Teinte.couleur: Color`.
- **m6.** Les captures de démonstration du Mac ne montrent ni tâche reportée, ni triangle, ni échec, ni feuille finie.
- **m7.** `clearingEmptiesTheZone` sans précondition sur l'état avant `vider()`.
- **m8.** Suffixe iCloud du pied « Aucune feuille publiée par le Mac » non testé (le suffixe l'est sur les autres pieds).
- **m9.** Seuil de 3 600 s non testé à la limite : un mutant `>=` survit (une seconde d'écart).
- **m10.** Départage des groupes par nom du Mac, à publication égale, non testé (deux Mac : cas rare).
- **m11a.** `aWakeDuring…` synchronisé par une boucle de `Task.yield` bornée (30 passages verts sous charge).
- **m11b (phase 5) — fait (07/12/2026).** Chargement et écriture du cache synchrones sur l'acteur principal ; coût
  couvert par la mesure de fraîcheur (0,06 s), à revoir avec les widgets. Fait en phase 5 : le fichier passe par un
  acteur `DisqueCache`, hors de l'acteur principal.
- **m12.** Limites de longueur du filtre du journal (24, 48, 8 mots) sans test ni mutant.
- **m15.** Ordre de `modifies` non déterministe (dictionnaire), sans effet sur l'état.
- **m16.** Aucun test d'un nom de type de plus de 48 caractères ; le plafond est tenu par `reduire`.
- **m19.** `construire.sh` : fichier temporaire hors `trap`, il ne reste que si le Python échoue.
- **m20.** Titre de plan orphelin dans une phase à plusieurs plans, absent du Mac (écart de mise en page). **Fait (11/12/2026), plan 6b, Tâche 8.**
- **m21.** Renvoi affiché même quand sa cible n'est pas ouvrable ; l'écran poussé dit à tort « n'est plus publiée ». **Fait (11/12/2026), plan 6b, Tâche 8 :** le renvoi reste en texte seul, sans lien (choix de Djoko au banc) ; premier rendu : voir « Plan 6b : reporté ».
- **m22.** La ligne de liste ne lit pas le libellé d'avertissement de `Signes` (le résumé lu porte déjà le texte d'échec).
- **m23.** Titre et avancement de phase non testés ; clé de dépliage des tâches positionnelle. **Fait (11/12/2026), plan 6b, Tâche 8.**
- **m24.** Noms d'enregistrement en dur dans `captures.sh` ; une dérive de `RecordNaming` le ferait échouer bruyamment.

## Phase 5 de l'iPhone : reste du banc et mineurs reportés (08/12/2026)

**Statut :** à reprendre avec la phase 6 ou la prochaine version. Aucun ne change ce que l'iPhone affiche ou notifie.

- **Volume des notifications — fait (11/12/2026).** Règle du volume livrée au plan 6b (D5, D10, D11) et mesurée au banc du
  11/12/2026 (spec, § 4) ; le retrait au retour et à zéro reste « à constater dans l'usage » (section « Plan 6b :
  reporté »). Djoko a coupé les notifications de l'app le 07/12, après 85 notifications en quatre
  heures, dont 22 dans la dernière demi-heure (une par attente, de toutes les sessions). Raison à recueillir ; pistes :
  regrouper, ou ne notifier qu'au-delà d'une attente de quelques minutes.
- **Abonnement de l'essai de la phase 1.** Un abonnement `attentes:requete` reste dans l'environnement Development : à
  retirer depuis la console CloudKit.
- **Journal.** `refus=production` ne reconnaît pas le refus « Syntax error in request » (code 12) d'un abonnement de
  requête non déployé ; avertissement de compilation `try?` inutilisé dans `JournalFichier.swift:42`.
- **Widgets.** `texteAccessible` ne dit pas l'âge des attentes ; la ligne d'attente du moyen n'est pas regroupée en un
  élément d'accessibilité, ni éprouvée à l'exécution ; la réserve « 00 minutes » dépend de la région `fr` de l'extension
  sans commentaire qui les relie ; aucune assertion automatique sur la forme de l'âge (tenue par les captures).
- **Extension de notification.** Pas de région déclarée, sans effet connu.
- **Captures.** L'attendu OCR du scénario `ancienne` lit une phrase qui porte l'heure du passage, et sa lecture varie.
- **Toucher d'une notification.** L'appel unique de la complétion tient par convention (`FinDeToucher`), pas par le type ;
  le réveil de fond n'a pas de sonde de fil (son isolation se lit dans le code).
- **m25.** Captures deux-mac et injoignable sans le cas « finie » (fixture seule).

## Phase 6a de l'iPhone : reste du banc et mineurs reportés (10/12/2026)

**Statut :** à reprendre avec le plan 6b (sa Tâche 5 trie ces mineurs) ou la prochaine version. Aucun ne change ce que
l'Activité en direct montre à Djoko dans l'usage courant. Sources : verdict du banc du 09/12, vérifications du 10/12,
registre du plan 6a (Tâches 8 et 9), relecture finale et re-relecture.

- **Questions invisibles pour Jalons.** Une question posée par une carte à boutons (AskUserQuestion) laisse le tour
  ouvert : ni résumé ni statut dans la fiche, alors que l'app montre la session en attente (relevé du banc ; antérieur
  à 6a). Djoko a décidé le 10/12 que le plan 6b l'étudie. Relevé le 10/12 (vérification M6) : une question écrite à
  laquelle l'app ajoute ses boutons (champ `answerBox` de la fiche) devient une relecture quand la fiche porte aussi
  une boîte de fin de tour sans question, et s'éteint dès que Djoko ouvre la session ; l'app la montre alors
  « inactive », comme Jalons. Jalons ne lit pas `answerBox` (6 fiches sur 202 depuis le 04/12).
- **M8, texte de refus trop large — fait (11/12/2026), plan 6b, Tâche 8 (G2).** Le texte « Autorise-la dans les Réglages de l'iPhone » couvre toute erreur de
  `Activity.request` (limite atteinte, attributs trop gros, état initial mal formé), pas seulement le refus de Djoko ;
  distinguer `ActivityAuthorizationError.denied` du reste. Reporté aux mineurs du plan 6b (décision du contrôleur après
  le banc). Le code de l'erreur reste au journal.
- **Double dépôt du jeton.** À l'ouverture de l'app, deux réconciliations qui se chevauchent déposent deux fois le même
  jeton (second dépôt identique quelques secondes après le premier ; sans effet visible, banc du 09/12).
- **Plantages des widgets au simulateur.** Créer un `CKContainer` sans droit iCloud (construction non signée, simulateur)
  plante l'extension (`FournisseurJalons.getTimeline` puis `CloudKitSourceZone.init`) : 26 rapports la nuit après le banc (travail d'un correcteur) ;
  préexistant (six rapports le 08/12), absent de l'iPhone.
- **Test de capture de la frise entière.** `DebugCaptureTests.theCaptureOfALongRoadmapShowsItWhole` échoue aussi sur la
  base du plan (largeur 352 au lieu de 360), selon l'environnement d'affichage ; un rouge de ce seul test se juge
  contre la base.
- **Attente ancienne dans la compacte — fait (11/12/2026), plan 6b, Tâche 8 (G6) :** triangle à la compacte et à la minimale, vu sur les captures de la galerie ; le cas réel n'a pas été provoqué.
  Entrée d'origine : Pour une attente (étape qui porte un signe), la compacte n'a ni triangle ni
  orange ; atteignable quand le Mac s'endort pendant une attente et ne peut envoyer la fin à 2 min : cas rare, que
  l'écran verrouillé dit, lui (re-relecture ; compacte ancienne hors attente corrigée par I2). Largeur réelle de la compacte avec son triangle :
  vue au banc des marges, non mesurée.
- **Jetons en `String` nus.** `SuiviEnDirect.jetonConnu` et `ModeleActivite.jetons` restent sans masque à l'impression
  ni au `dump` (seuls `DemandeSuivi` et `MemoireSuivi` sont masqués : M7).
- **M9.** Une lecture CloudKit de `suivi` par fenêtre d'entrée (une par 10 s au plus), en plus de la relecture de 60 s,
  même option coupée : jusqu'à 7 lectures par minute quand les fiches bougent (borne tirée du code, non mesurée).
  Réutiliser une lecture de moins de 60 s qui dit `absente`.
- **M10.** Un point d'accent sur un anneau à 0 % (galerie, Activité introuvable) ; comparer d'abord au rendu de
  `AnneauDAvancement` à 0 % dans les widgets.
- **Dates d'un autre jour — fait (11/12/2026), plan 6b, Tâches 6 et 8 (G10) :** la ligne d'échec du Mac porte sa date ; côté iPhone, forme datée commune (`Wording.heureDatee`), le reste non joué au banc (Activité qui passe minuit).
  Entrée d'origine : Deux formes datées coexistent (`Wording.heureDatee` et `Pied.swift`), donc la règle « même
  jour » est écrite deux fois ; la ligne « Publication iCloud en échec depuis » du Mac (`ICloudPublisher.clock`) écrit
  encore l'heure sans la date, défaut antérieur à la branche, reporté au plan 6b. Dans l'Activité, `maintenant` est
  évalué à la construction de la vue : une Activité ancienne qui passe minuit affiche l'heure sans date.
- **Tests de la correction C.** Le retrait ActivityKit de `suivre` (l'application de la liste des Activités affichées)
  n'est testé que par sa fonction pure `retraitsAuNouveauSuivi` (le code de l'app de l'iPhone n'a pas de test) ; une
  aide de test « attente née à tel écart du début » remplacerait les `debutIl: 500` (le helper `decide(attente:)` compte
  l'attente depuis l'instant, piège pour D9). Pas de test d'égalité de `calculeLe` dans `etatDeFin` (choix invisible,
  décision du contrôleur : à égalité, l'état lu et le contenu viennent du même calcul).
- **Texte historique du plan 6a.** La description de la Tâche 7 du plan dit encore « puis termine l'ancienne
  (immédiate) » ; D3, D9 et V2, qui font référence, sont à jour (décision du contrôleur : laissé tel quel).
- **Environnement APNs.** `JalonsEnvironnementAPNs` vaut `development` pour toutes les configurations : juste pour
  l'app installée par Xcode ou par le réseau local, comme au banc (demandes lues « development », envois acceptés) ;
  **supposé** pour toute autre installation, que le banc n'a pas touchée.
- **Mineurs hérités laissés** (relecture finale, section H, avec sa raison par ligne) : test des 4 Ko sans caractère que
  JSON échappe (2) ; 403 sans raison classé en clé (3) ; littéral « eyJ1 » trop court (4) ; mémoire de `apres` sans
  note de conception (5) ; horloge qui recule contre la garde des 20 min (6, M4) ; propriétaire de la clé sans test (7,
  M5) ; défauts `.ephemeral` et 15 s sans test (8, M6) ; ACL étendues non lues (**fait le 11/12/2026**, plan 6b, G9-2 ; le reste de l'entrée demeure), dossier créé neuf par l'installation
  et `ls -led` jamais relevé au banc, donc **supposé** (9, M8) ; clé SEC1 acceptée (10, M9) ; refus `corps`,
  `signature` et `taille` réécrits à chaque évaluation (11) ; JWT non refait sur un changement d'équipe seul (12) ;
  `lireSuivi` sans test (13) ; fenêtre de 700 ms de `aCheckedTaskIsSentAfterTheWindow` (14) ; `self` tenu pendant le
  sommeil de la boucle de relecture (15) ; `deposer` sans contrôle « vivante » (16) ; réglage inopérant en `-fixture`
  (17) ; chemin ActivityKit de la panne de dépôt sans test (18) ; `Liens.swift` à renommer (21) ; lien de l'Activité
  par interpolation sans aller-retour avec `Liens` (22) ; contrôle orange de `captures.sh` qui ne prouve pas le
  triangle (24) ; fixtures manquantes, dont un titre de 240 octets multi-octets (25) ; `LigneEtat`, paramètre
  `ancienne` inutilisé et durée maximale en dur (26) ; double coche de la fini dépliée (27). Numéros de
  `mineurs-a-la-tete.md`.
- **Non observé sur l'appareil (supposé).** La disparition d'une tuile finie 15 min après sa fin (D3) et le maintien
  de 15 min des fins par attente et par plan fini ; le chemin réel de l'heure ancienne (décision de Djoko, « E2
  suffit ») ; l'alerte M8, qu'aucun geste ne provoque ; les mises à jour intermédiaires de la rafale (Djoko n'était
  pas devant l'iPhone). Non relevé dans le registre lu : la réémission du jeton à la relance de l'app avec une Activité
  vivante, et ce que le Mac lit d'une Activité balayée à la main app fermée (`refus classe=jeton` ou envois jusqu'à la
  durée maximale) : à constater au prochain essai.
- **Instruments du banc.** La capture du journal système (`idevicesyslog`) s'est figée 14 min sans alerte au banc
  (observation 0413) et a été relancée par câble ; le toucher de l'Activité n'a daté aucun regard (la réception et les réponses de Djoko en tiennent lieu).

## Tri des mineurs du plan 6b (11/12/2026)

**Statut :** trié avec Djoko le 11/12/2026 (« Oui, ta sélection ») : 16 corrections retenues dans le plan 6b (Tâches 6 à 8), dont 15 faites et m2 reporté,
le reste écarté ici avec sa raison. Pointage à `4b73b30` : 105 candidats, 6 résolus (A11, A19, D16, m3, m22, mineur
hérité 24 de la 6a), 99 encore là. Identifiants : groupes A à D de la phase 3, m de la phase 4, F de la phase 5, G de la
phase 6a ; chaque ligne écartée porte son résumé et son fichier (les G ne portent pas ces identifiants dans la section
de la phase 6a).

- **Retenus (plan 6b) :** A14, A20, A28, A8, C33, C36, C38, G10, G2, G6, G9-2, m20, m21, m23 (G10 en deux parts, Mac et iPhone) ; m2 reporté à la Tâche 6
  (AppKit, deux écrans de même taille : voir son entrée, section de la phase 4).
- **Faits (11/12/2026), plan 6b, Tâches 6 à 8 :** A8, A14, A20, A28, C33, C36, C38, G10 (côté Mac et côté iPhone, ce
  dernier réduit à la forme datée commune), G9-2, m20, m21, m23, G2, G6, chacun marqué dans sa section d'origine. S'y
  ajoutent les corrections de la relecture finale et des deux relectures d'après le banc : M1 (G6 sur la dépliée), M2
  (deux passages de l'extension, pointage 122), M3 (A20, ordre entre genres), M4 (ACL illisible, pointage 144), M5 (texte
  du menu), M6 (mémoire des alertes et `-settingsSuite`, pointage 97), M8 (m21), M9 (texte de G2), M11 (`let w1`,
  pointage 77), M13 (nom du cas du verrou). M10 est tenu : m2 est dit reporté ci-dessus. Les mineurs écartés restent
  plus bas avec leur raison ; ceux que ces relectures ont laissés sont dans « Plan 6b : reporté ».
- **G1, questions posées par une carte :** un petit plan à lui après la 0.7.0 ; étude au registre du plan 6b (champ
  `interruptedAwaitingPerson` à constater par un essai).
- **Écartés, comportement sans effet visible pour Djoko :**
  - A12 — `status` réécrit à chaque battement, plan vide (`ICloudPublisher.swift:345 ; 301-302`).
  - A13 — `stop()` garde `zoneRead` et le miroir (`ICloudPublisher.swift:125-137`).
  - A17 — `saidTooLarge` non remis à zéro au changement de compte (`ICloudPublisher.swift:56, 297-300 ; 140-152`).
  - A29 — Observateur `CKAccountChanged` jamais retiré (`PublicationSetup.swift:51-53 ; test PublicationSetupTests.swift:361-376`).
  - A-battement — Libellé `raison=battement` (`ICloudPublisher.swift:119 ; BACKLOG.md:158`).
  - B24 — `-releveICloud` sans valeur démarre l'app normalement (`LaunchOptions.swift:32, 43 ; JalonsApp.swift:12`).
  - B25 — Aucune borne de durée au relevé (`JalonsApp.swift:19 ; ICloudSurvey.swift:134`).
  - B27 — Le relevé lit `UserDefaults.standard` (`ICloudSurvey.swift:139, 147`).
  - D5 — `headline` décidé sur `currentPhase == nil` (`SnapshotBuilder.swift:84`).
  - m1 — `FloatingPanel` : tracker nil, pointeur nil (`FloatingPanel.swift:225`).
  - m15 — Ordre de `modifies` non déterministe (`CloudKitSourceZone.swift:29`).
  - F1 — `refus=production` ne reconnaît pas le code 12 (`CloudKitSourceZone.swift:205-216`).
  - F3a — `texteAccessible` ne dit pas l'âge des attentes (`PartageWidgets/VuesWidget.swift:293-299`).
  - F3b — Ligne d'attente du moyen non regroupée en un élément d'accessibilité (`PartageWidgets/VuesWidget.swift:134, 229`).
  - F4 — Extension de notification sans région déclarée (`iPhone/project.yml:117-129`).
  - G3 — Double dépôt du jeton (`ModeleActivite.swift:118, 202`).
  - G4 — Plantage des widgets au simulateur (`CKContainer` sans droit) (`Sources/JalonsLecture/CloudKitSourceZone.swift:17-19`).
  - G7 — Jetons en `String` nus (`Sources/Jalons/SuiviEnDirect.swift:49 ; ModeleActivite.swift:30`).
  - G8 — M9 : lecture CloudKit de `suivi` par fenêtre d'entrée (`SuiviEnDirect.swift:97-102, 167`).
  - G13 — Environnement APNs `development` pour toutes les configurations (`iPhone/project.yml:54 ; ModeleActivite.swift:45-47`).
  - G3-2 — Mineur hérité 3 : `403` sans raison classé en clé (`JalonsCore/ReponseAPNs.swift:24`).
  - G6-2 — Mineur hérité 6 (M4) : horloge qui recule contre la garde des 20 min (`Sources/Jalons/JetonFournisseur.swift:25`).
  - G10-2 — Mineur hérité 10 (M9) : clé SEC1 acceptée (`CleAPNs.swift:46`).
  - G11-2 — Mineur hérité 11 : refus `corps`, `signature`, `taille` réécrits à chaque évaluation (`SuiviEnDirect.swift:274, 280, 287`).
  - G12-2 — Mineur hérité 12 : JWT non refait sur un changement d'équipe seul (`SuiviEnDirect.swift:227-232, 251`).
  - G15-2 — Mineur hérité 15 : `self` tenu pendant le sommeil de la boucle de relecture (`SuiviEnDirect.swift:98-102`).
  - G16-2 — Mineur hérité 16 : `deposer` sans contrôle « vivante » (`ModeleActivite.swift:132-134`).
  - G17-2 — Mineur hérité 17 : réglage inopérant en `-fixture` (`ModeleActivite.swift:10-11`).
- **Écartés, tests (passe de maintenance) :**
  - A6 — `publishedAt` nil à digest égal, écriture sans test (`PublicationPlanner.swift:138`).
  - A15 — `maxInFlight` du faux ne compte que `apply` (`FakePublicationStore.swift:189-190, 217`).
  - A18 — Un test dépend d'un délai réel (`ICloudPublisherTests.swift:324, 341-342, 610-611 ; sommeils 457, 710, 728, 901, 985`).
  - A30 — Ordre des refus testé un seul à la fois (`PublicationSetupTests.swift:151-166, 345-359`).
  - A32 — Relâchement du verrou non prouvé par l'éditeur (`PublicationSetupTests.swift:334-343`).
  - C34 — Deux mutants survivants (`publication.py:453-455, 425 ; test_publication.py:1137-1148, 1211-1217`).
  - C35 — Assertion trop large du sous-test « sans date » (`test_publication.py:1128 ; publication.py:414`).
  - D1 — Témoin plein de `RoadmapSnapshotTests` (`RoadmapSnapshotTests.swift:17`).
  - D2 — `home + "/"` au lieu de `home` (`SnapshotBuilderTests.swift:248`).
  - m6 — Captures de démonstration sans reportée, triangle, échec, finie (`BACKLOG.md:202 ; aucune fixture de démonstration trouvée par mots clés`).
  - m7 — `clearingEmptiesTheZone` sans précondition (`EtatZoneTests.swift:29-33`).
  - m8 — Suffixe iCloud du pied « Aucune feuille publiée par le Mac » (`Liste.swift:89 ; ListeTests.swift:151`).
  - m9 — Seuil de 3600 s non testé à la limite (`Pied.swift:22 ; ResumeWidgetTests.swift:123-130`).
  - m10 — Départage des groupes à publication égale non testé (`Liste.swift:56-58 ; ListeTests.swift:111-114`).
  - m11a — `aWakeDuring...` synchronisé par une boucle de `Task.yield` bornée (`ModeleZoneTests.swift:87-93, 273`).
  - m12 — Limites de longueur du filtre du journal sans test (`ModeleZone.swift:356, 364 ; ModeleZoneTests.swift:448-473`).
  - m16 — Aucun test d'un nom de type de plus de 48 caractères (`CloudKitSourceZone.swift:218-224`).
  - F5 — Attendu OCR de la capture « ancienne » (`iPhone/captures.sh:55`).
  - F7 (m25) — Captures deux-mac et injoignable sans le cas « finie » (`iPhone/captures.sh:15 ; iPhone/Jalons/Fixtures.swift`).
  - G5 — Test de capture de la frise entière, 352 au lieu de 360 (`Tests/JalonsAppTests/DebugCaptureTests.swift:67-70`).
  - G11 — Tests de la correction C (`ReconciliationSuivi.swift:86 ; DecideurSuiviTests.swift:11`).
  - G9 — M10 : point d'accent sur un anneau à 0 % (`JalonsSignes/Icones.swift:62-66`).
  - G14-2 — Mineur hérité 2 : test des 4 Ko sans caractère que JSON échappe (`ChargeActiviteTests.swift:85-92`).
  - G14-4 — Mineur hérité 4 : littéral « eyJ1 » trop court (`ReponseAPNsTests.swift:50`).
  - G14-7 — Mineur hérité 7 (M5) : propriétaire de la clé sans test (`CleAPNs.swift:41-42 ; CleAPNsTests.swift:114, 135`).
  - G14-8 — Mineur hérité 8 (M6) : défauts `.ephemeral` et 15 s sans test (`ClientAPNs.swift:22-23`).
  - G14-13 — Mineur hérité 13 : `lireSuivi` sans test (`CloudKitStore.swift:68 ; FakePublicationStore.swift:141`).
  - G14-14 — Mineur hérité 14 : fenêtre de 700 ms de `aCheckedTaskIsSentAfterTheWindow` (`SuiviEnDirectTests.swift:330-331`).
  - G14-18 — Mineur hérité 18 : chemin ActivityKit de la panne de dépôt sans test (`ModeleActivite.swift:140-146`).
  - G14-22 — Mineur hérité 22 : lien de l'Activité par interpolation, sans aller-retour avec `Liens` (`iPhone/Widgets/ActiviteJalons.swift:30`).
  - G14-25 — Mineur hérité 25 : fixtures manquantes (titre de 240 octets multi-octets...) (`iPhone/Jalons/FixtureActivite.swift`).
  - G-nonobs — « Non observé sur l'appareil (supposé) » (`BACKLOG.md (section 6a, 4e point avant la fin)`).
  - G-instr — « Instruments du banc » : capture figée sans alerte (`BACKLOG.md (section 6a, dernier point) ; observation 0413`).
- **Écartés, style :**
  - A7 — Encodeur dupliqué (`PublicationPlanner.swift:150-152 ; RoadmapSnapshot.swift:163-165`).
  - A21 — `stored` lit `mac` par `Feuille.mac` pour tous les types (`CloudKitStore.swift:170`).
  - B22 — Indentation de `distinctWaits` (`ICloudSurvey.swift:48`).
  - B23 — Double calcul des instantanés (`ICloudSurvey.swift:149, 166`).
  - B31 — `debugFlags` écrite à la main (`LaunchOptions.swift:45-47 ; PublicationSetupTests.swift:151-161`).
  - C37 — `_FinDuCertificat` dans le dict du profil (`publication.py:88, 376, 417`).
  - D4 — Commentaire de test brouillé (`SnapshotBuilderTests.swift:131`).
  - D9 — Liaison `home` qui masque la propriété de la suite (`PublicationPlannerTests.swift:163, 168`).
  - D10 — Nom de `theDigestIgnoresTheComputationTime` (`PublicationPlannerTests.swift:132`).
  - D26 — Concaténation inutile (`CloudKitStoreTests.swift:240`).
  - m4 — Signe d'attente : `!` et repli mort (`TimelineView.swift:86`).
  - m5 — `.secondary` hiérarchique devenu `Color.secondary` (`Signes.swift:68, 76 ; TimelineView.swift:105`).
  - m19 — `construire.sh` : fichier temporaire hors `trap` (`iPhone/construire.sh:74, 86 ; 29`).
  - m24 — Noms d'enregistrement en dur dans `captures.sh` (`iPhone/captures.sh:17-20`).
  - F3c — Réserve « 00 minutes » liée à la région `fr` sans commentaire (`iPhone/project.yml:100`).
  - F2 — `try?` inutilisé, `JournalFichier.swift:42` (`Sources/JalonsLecture/JournalFichier.swift:42`).
  - F6 — `FinDeToucher` tenu par convention (`iPhone/Jalons/JalonsiPhoneApp.swift:111-124`).
  - G14-5 — Mineur hérité 5 : mémoire de `apres` sans note de conception (`JalonsCore/DecideurSuivi.swift:118-128`).
  - G14-21 — Mineur hérité 21 : `Liens.swift` à renommer (`iPhone/Jalons/Liens.swift:8`).
  - G14-26 — Mineur hérité 26 : `LigneEtat.ancienne` inutilisé, durée maximale en dur (`VuesActivite.swift:55, 21 ; JalonsCore/Suivi.swift:7`).
  - G14-27 — Mineur hérité 27 : double coche dans la fini dépliée (`VuesActivite.swift:19, 95`).
  - G12 — Texte historique du plan 6a (Tâche 7) (`docs/superpowers/plans/2026-12-08-jalons-iphone-phase-6a-activite-en-direct.md:1015`).
- **Relecture finale du plan 6b, reportés (11/12/2026) :**
  - M12 : la forme datée commune garde deux décisions « même jour » (`Pied.swift:49-50` et `Wording.heureDatee`) ; une
    retouche d'un seul côté donnerait une préposition fausse (style).
  - M7, option : passer en passif une alerte recréée après une zone effacée (la note de spec se fait à la Tâche 11).

## Plan 6b : reporté (11/12/2026)

**Statut :** à reprendre avec la prochaine version du Mac ou de l'iPhone. Les deux premiers points se constatent dans
l'usage ; aucun autre ne change ce que Djoko voit ou entend aujourd'hui. Sources : relecture finale (section H et constats
M1 à M13), relectures d'après le banc, registre du plan 6b (lignes « minor (deferred) »), verdict du banc du 11/12/2026.
Le tri des mineurs (section plus haut) garde ses écartés et leurs raisons ; M7 (option « passif ») et M12 y figurent déjà.

- **À constater dans l'usage (choix de Djoko, « Non, dans l'usage »).** Le retrait de l'alerte au retour devant le Mac et
  le retrait à zéro : non mesurés sur l'appareil, tenus par les tests (appliquer la lecture, puis `aRetirer`) ; aucune
  fixture ne publie d'`Alerte` au simulateur. À noter au premier retour au Mac avec une alerte livrée. Essais proposés
  par la relecture, non joués : retour devant le Mac moins d'une minute après le départ, puis plus d'une minute après.
- **Présence de départ non journalisée** (`Sources/Jalons/AlertesMac.swift:54, 62`) : le journal n'écrit « presence
  etat=devant » qu'au premier changement ; une ligne au démarrage aiderait le diagnostic.
- **Journal vide intermittent de `captures.sh`** sur `galerie:activite-attente-ancienne/ecran` (`iPhone/captures.sh`) : vu
  une fois au lot du vouvoiement, rejoué seul sans échec ; les passages complets suivants sont sans échec.
- **Alerte effacée moins d'une minute après sa création** (`aRetirer`, `Sources/JalonsLecture/NotificationsAttente.swift`) :
  elle reste jusqu'à la lecture suivante (garde de 60 s). Écrit dans la spec ; ne pas retirer la garde sans essai.
- **Extension qui lit un cache partagé de moins de 60 s sans relire iCloud** : doute de l'implémenteur jugé non fondé à la
  lecture du code (`ServiceNotification.swift:37` passe `ageMinimal: 0`). Ne deviendrait réel que si cet âge passait
  au-dessus de 0 : une ligne de commentaire sur le paramètre, au choix.
- **Widgets « jamais lu » après la mise à jour** (cache en version 2) : transitoire, jusqu'à la première lecture. Option
  écartée : laisser le widget lire la version 1 en lecture seule.
- **A20, deux causes du même genre** (`Sources/Jalons/CloudKitStore.swift`) : deux `transient` de `retryAfter` différents,
  ou deux `permanent` de codes différents, restent départagés par l'ordre du dictionnaire. Effet : délai ou code affiché
  variable, jamais une cause fausse (relecture ciblée, doute accepté).
- **Sites d'appel de `-settingsSuite`** (`JalonsApp`, relevé `ICloudSurvey`) non testés : la logique l'est à `LaunchOptions`,
  un oubli futur d'un site ne serait pas attrapé (relecture ciblée, réserve acceptée).
- **Renvoi en texte seul** : trait d'accessibilité « statique » non explicite (`iPhone/Jalons/FriseView.swift`,
  `LigneRenvoi`) ; le renvoi manque tant que la liste n'a pas lu sa cible, puis revient au rafraîchissement
  (`Sources/JalonsLecture/ModeleZone.swift`) ; le scénario `renvoi-orphelin` est aussi rendu par la galerie des widgets,
  sans attendu (`iPhone/captures.sh:15`).
- **`creation($0)!` de `aRetirer`** (`NotificationsAttente.swift`) : sûr, car précédé de `allSatisfy`, mais fragile à une
  retouche.
- **Une alerte neuve par départ** (`Sources/JalonsCore/Alertes.swift`, règle 6 bis) : voulu (décision de Djoko) ; à revoir si
  le va-et-vient devient bruyant.
- **Tests des alertes, laissés** (relecture finale, section H) : scénario H qui mord peu au redémarrage (registre 75, tenu au Mac
  par `aRestartNeitherRingsAgainNorReannounces`) ; deux tests partis d'une mémoire calculée par `decider` (76) ; quatre des
  sept champs d'`Alerte` sans mutant, témoin lu juste après la première application, effacement sans mutant propre, mutant
  composite M03, invariant du journal de l'extension sans mutant (100, 108, 109, 124, 125) : tous tenus par d'autres
  preuves ; `ServiceNotification.contenu` et `CentreNotifications.livrees()` sans test ni mutation (123, niveau passif vu au
  banc) ; `noAttenteRemovesTheAlertAfterSixtySeconds` ne prouve plus seul l'ancienne règle, tenue par
  `aYoungAttenteDoesNotKeepTheAlert`.
- **Comportements laissés** (relecture finale, section H) : horloge reculée non traitée et égalité de `Date` comme identité
  d'une attente (`Sources/JalonsCore/Alertes.swift`, 78 et 79 : échec silencieux, aller-retour JSON exact) ; paramètre
  horloge de `PresenceMac` non lu (`PresenceMac.swift`, 90, style) ; `ICloudSurvey.write` sans test ni mutant
  (`ICloudSurvey.swift:134`, 91, hors comportement de Djoko) ; mémoire des alertes illisible ou non encodable ignorée en
  silence (`AlertesMac.swift:89-93, 145-148`, 98 : une ligne de journal « mémoire illisible » serait bon marché) ;
  `retirerHeritage` refait un appel réseau à chaque lancement (`ModeleZone.swift:319`, 121 : pourrait s'arrêter après
  « absent ») ; échec de `flock` autre que `EWOULDBLOCK` lu comme « impossible à ouvrir » (`PublicationLock.swift`, 143,
  juste pour `EOPNOTSUPP` et les autres) ; test du verrou en dossier fermé qui suppose un utilisateur non root (145) ;
  mutant A8-2 survivant, borne du battement non testée à l'instant exact (147 : une assertion à 1 200 s à la passe de
  maintenance).
- **Spec des bancs** (`docs/superpowers/specs/2026-12-09-jalons-bancs-design.md`) : le libellé de case « étapes avec toi »
  reste au tutoiement, titre de phase écrit par Djoko et non texte de l'app (arbitrage du plan, 11/12/2026) ; les textes
  montrés par l'app y sont passés au « vous ».
- **Tutoiement restant dans les documents internes** : sections anciennes de ce backlog, `NOTES-VERSIONS.md` publiées
  (historique) ; seul le bloc Français de la 0.7.0 devra vouvoyer.
