# Backlog de Jalons

Sujets notés en cours de route, à reprendre quand le moment s'y prête. Aucune donnée réelle ici.

## Bancs d'essai : les repérer sur la frise et les lister tous (idée de Djoko, 04/12/2026, complétée le 08/12/2026)

**Statut :** conçu, spec validée le 09/12/2026 (`docs/superpowers/specs/2026-12-09-jalons-bancs-design.md`) ; prototype du
Mac relu et passé au banc avec Djoko le 09/12/2026 (branche `bancs`), reprise sur `main` après la 0.7.0.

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
- **m20.** Titre de plan orphelin dans une phase à plusieurs plans, absent du Mac (écart de mise en page).
- **m21.** Renvoi affiché même quand sa cible n'est pas ouvrable ; l'écran poussé dit à tort « n'est plus publiée ».
- **m22.** La ligne de liste ne lit pas le libellé d'avertissement de `Signes` (le résumé lu porte déjà le texte d'échec).
- **m23.** Titre et avancement de phase non testés ; clé de dépliage des tâches positionnelle.
- **m24.** Noms d'enregistrement en dur dans `captures.sh` ; une dérive de `RecordNaming` le ferait échouer bruyamment.

## Phase 5 de l'iPhone : reste du banc et mineurs reportés (08/12/2026)

**Statut :** à reprendre avec la phase 6 ou la prochaine version. Aucun ne change ce que l'iPhone affiche ou notifie.

- **Volume des notifications.** Djoko a coupé les notifications de l'app le 07/12, après 85 notifications en quatre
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
- **M8, texte de refus trop large.** Le texte « Autorise-la dans les Réglages de l'iPhone » couvre toute erreur de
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
- **Attente ancienne dans la compacte.** Pour une attente (étape qui porte un signe), la compacte n'a ni triangle ni
  orange ; atteignable seulement si l'attente dure plus d'une heure, ce que la fin à 2 min rend improbable
  (re-relecture ; compacte ancienne hors attente corrigée par I2). Largeur réelle de la compacte avec son triangle :
  vue au banc des marges, non mesurée.
- **Jetons en `String` nus.** `SuiviEnDirect.jetonConnu` et `ModeleActivite.jetons` restent sans masque à l'impression
  ni au `dump` (seuls `DemandeSuivi` et `MemoireSuivi` sont masqués : M7).
- **M9.** Une lecture CloudKit de `suivi` par fenêtre d'entrée (une par 10 s au plus), en plus de la relecture de 60 s,
  même option coupée : jusqu'à 7 lectures par minute quand les fiches bougent (borne tirée du code, non mesurée).
  Réutiliser une lecture de moins de 60 s qui dit `absente`.
- **M10.** Un point d'accent sur un anneau à 0 % (galerie, Activité introuvable) ; comparer d'abord au rendu de
  `AnneauDAvancement` à 0 % dans les widgets.
- **Dates d'un autre jour.** Deux formes datées coexistent (`Wording.heureDatee` et `Pied.swift`), donc la règle « même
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
  M5) ; défauts `.ephemeral` et 15 s sans test (8, M6) ; ACL étendues non lues, dossier créé neuf par l'installation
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
  (observation 0413) et a été relancée par câble ; le toucher de l'Activité n'a daté aucun regard (la réception et les
  réponses de Djoko en tiennent lieu). Un guetteur relancé après le passage de l'app en arrière-plan double le suivi sans
  effet.
