# Jalons sur l'iPhone, phase 6b : le volume des notifications, les mineurs et la version unique — plan

> **Pour les agents :** sous-skill requise : superpowers:subagent-driven-development (recommandée) ou
> superpowers:executing-plans. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` : l'extracteur de fiches
> de subagent-driven-development ne les reconnaît pas. La fiche d'un implémenteur est donc la section de sa tâche
> recopiée telle quelle, suivie des sections « Contraintes globales » et « Points de relecture » (plans-djoko, règle 8).

**But :** l'iPhone ne prévient plus Djoko quand il est devant le Mac, ni pour une attente qui se règle en moins de 2 min,
et il ne sonne pas plus d'une fois par quart d'heure : une seule notification, tenue à jour en silence, compte ce qui
attend. Puis les mineurs que Djoko retient se corrigent, et la version unique 0.7.0 sort : phases 1 à 6, et les
correctifs reportés sur `main` depuis la 0.6.0.

**Architecture :**

- `Sources/JalonsCore/` reçoit la règle, testée par `swift test` :
  - `Presence.evaluer`, qui dit si Djoko est devant le Mac ;
  - `DecideurAlertes` : quelle alerte, sonore ou silencieuse, avec sa table de scénarios ;
  - le genre `alerte` du planificateur de publication.
- `Sources/Jalons/` (le Mac) reçoit `PresenceMac` (inactivité, verrou de session) et `AlertesMac`, qui tient la règle à
  jour et garde sa mémoire dans les réglages du Mac. L'éditeur publie l'alerte voulue comme un enregistrement `Alerte`
  de la zone, avec le magasin existant.
- `Sources/JalonsLecture/` et `iPhone/` : l'abonnement `jalons-alertes` remplace `jalons-attentes`. L'extension de
  notification compose le texte et le niveau (sonore ou silencieux) depuis les champs de l'alerte ; une notification
  livrée sait si elle est une attente ou une alerte, et l'iPhone ne garde que l'alerte la plus récente.
- Les mineurs retenus avec Djoko se corrigent en trois lots, définis par le tri (Tâche 5).
- La version 0.7.0 du Mac se publie sur GitHub ; l'app de l'iPhone se réinstalle par Xcode.

**Pile :** celle du plan 6a, vérifiée le 08/12/2026, plus AppKit (`DistributedNotificationCenter`) et CoreGraphics
(`CGEventSource`, `CGSessionCopyCurrentDictionary`) dans la cible de l'app du Mac.

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` : « Buts » 3, « Propriétés perçues », § 4, 5 et
7, « Risques », « Feuille de route ». Le commit des deux plans y reporte la règle du volume (D5, D10, D11),
l'enregistrement `Alerte`, et le changement des propriétés « une notification par attente » et « en moins de 1 min ».

**Validation :** validé par Djoko le 08/12/2026 : exécution en sous-agents ; Sonnet pour chaque tâche et sa relecture,
Opus pour la relecture finale (Tâche 9) ; la voie des mineurs (lourde ou légère) se choisit au tri (Tâche 5).

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-08-jalons-iphone-phase-6b-volume-mineurs-version/`, ignoré
par git. Les vérifications du rédacteur et la relecture des deux plans, communes, sont dans l'espace de 6a
(`verifications/`, `relecture-plans/`), gardé jusqu'à la clôture de 6b.

## Décisions de Djoko (08/12/2026)

- **D5, pourquoi il a coupé les notifications le 07/12** (85 en quatre heures) : les quatre raisons à la fois, soit des
  « à relire » inutiles, des attentes brèves, sa présence devant le Mac et trop de sessions en même temps. D'où la règle,
  validée sur le schéma du 08/12 :
  - devant le Mac (activité il y a moins de 5 min, session ouverte) : rien sur l'iPhone, le Mac le prévient déjà ;
  - absent : une attente qui dure 2 min se notifie ;
  - au plus une alerte sonore toutes les 15 min ; entre deux, une mise à jour silencieuse du même compte ;
  - en quittant le Mac, ce qui attend depuis 2 min part en une alerte (sonore si le quart d'heure est passé).

  Le correctif « à relire », déjà sur `main`, retire la première raison ; il part avec cette version.
- **D6, les mineurs.** Tous les mineurs reportés des phases 3 à 5 se pointent contre la tête, puis Djoko choisit par
  paquet (comportement, tests, style) ce qui se corrige.
- **D7, la version.** Une seule version, la 0.7.0, à la fin de 6b ; la publication sur GitHub se confirme avec Djoko au
  moment de la faire.
- **D10, pas de rappel.** Une attente annoncée en silence ne sonne jamais plus tard : un son ne vient qu'avec une attente
  nouvelle, passé le quart d'heure.
- **D11, le compte qui baisse.** Quand une attente annoncée se règle pendant que d'autres attendent encore, la
  notification se met à jour en silence au bon compte, avec la question de la plus récente qui attend.

## Faits relevés (08/12/2026)

Dans l'espace de 6a (`verifications/sondes-apns.txt`, `verifications/apple/`) :

- `UNMutableNotificationContent.interruptionLevel` est en lecture et en écriture dans le SDK iOS 27.2 : une extension de
  service peut le changer. Qu'iOS honore `.passive` posé par l'extension reste **supposé**, à constater à la Tâche 1.
- Présence sur le Mac, sans autorisation : `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType:
  ~0)` (1 s mesurée, session active) ; `CGSessionCopyCurrentDictionary()`, dont la clé `CGSSessionScreenIsLocked` est
  absente quand la session est ouverte. macstatusd (`~/Documents/Dev/swift/macstatusd`) lit le même verrou par cette clé
  et par la notification distribuée `com.apple.screenIsLocked` (`…screenIsUnlocked` au retour).
- Un abonnement de requête CloudKit naît en Development, puis passe en Production après un déploiement du schéma, même à
  vide (constaté en phase 5). Un type d'enregistrement neuf se déploie de la même façon (plan 6a, Tâche 1).
- Un enregistrement d'un type inconnu est ignoré par la lecture de l'iPhone (`ignores`) et par le miroir du Mac : une
  `Alerte` ne trouble ni l'app installée ni la Jalons installée.
- L'app de l'iPhone installée (phase 5) est abonnée à `jalons-attentes`, qui notifie chaque création d'`Attente`. La
  nouvelle app le retire à son lancement : tant qu'elle n'est pas installée, l'ancienne continue de notifier chaque
  attente, sans double notification ni silence (l'ordre de pose est dans « Écarts du banc »).
- `NotificationLivree` ne porte aujourd'hui que `nomAttente`, rempli par `NotificationsAttente.lire`, qui ne reconnaît que
  `jalons-attentes` (`NotificationsAttente.swift`, l. 37-46 et 51-57, lu le 08/12) : une notification d'alerte ne serait
  ni reconnue ni retirée sans le changement de la Tâche 4.
- `TraitementNotification.traiter` prend une `NotificationAttente?` et rend le texte (`String?`), que l'extension pose dans
  le corps. À l'expiration, l'extension livre le contenu de CloudKit tel quel (`ServiceNotification.swift`, l. 47-49 et
  64-69, lu le 08/12) : sans la fonction de secours de I3, une alerte silencieuse y sonnerait.
- `AttenteLue`, l'attente lue par l'iPhone, porte `depuis` (`EtatZone.swift`, l. 20-26, lu le 08/12) : l'iPhone sait dire
  si une attente a 2 min.
- **Supposé** : qu'une clé APNs restreinte au sujet de l'app couvre les push `alert` de l'essai E2 (aucune page ne le
  dit) ; que la console CloudKit sache retirer un abonnement de la base privée (Tâche 1, étape 3).

## Choix du constructeur

### Ce que Djoko voit (validé avec le plan)

- **V1, la règle** (D5, D10, D11, schéma du 08/12). Une attente « annoncée » ne sonne plus. Sont comptées les questions et
  les relectures, comme aujourd'hui, mais seulement celles qui attendent depuis 2 min : une attente plus jeune n'est ni
  comptée ni nommée. Un départ du Mac moins de 15 min après une alerte sonore s'annonce en silence.
- **V2, le texte.** Une seule attente : « Un plan t'attend — <feuille> : <question> », comme aujourd'hui. Plusieurs :
  « 3 plans t'attendent — <feuille> : <question> », avec la feuille et la question de la plus récente qui attend.
- **V3, la mise à jour silencieuse.** Le centre de notifications garde une seule notification d'alerte de Jalons, la
  plus récente. Une mise à jour silencieuse ne fait ni son, ni bandeau, ni écran allumé : elle suit une attente
  nouvelle dans le quart d'heure, ou une attente réglée (D11).
- **V4, toucher.** La notification ouvre la frise de la feuille de l'attente la plus récente.
- **V5, le réglage.** L'interrupteur « Me prévenir quand un plan m'attend » reste, et coupe l'abonnement aux alertes.
- **V6, le retrait.** Quand plus aucune attente n'a 2 min, la notification quitte le centre à la lecture suivante, plus
  de 60 s après son arrivée, comme une attente résolue aujourd'hui. Une attente plus jeune ne la garde pas : si elle
  dure, elle revient à ses 2 min, en silence dans le quart d'heure (V1).

### Ce que Djoko ne voit pas (pris par le constructeur, observation 0281)

- **I1, l'enregistrement.** Type `Alerte`, zone `Jalons`, nom `alerte-<millisecondes de sa création>`. Champs :
  `niveau` (String : `actif` ou `passif`), `nombre` (Int64), `feuille`, `titreFeuille`, `question` et `mac` (String),
  `depuis` (Date/Time). Le Mac n'en garde qu'une : la nouvelle s'écrit, la précédente s'efface (un effacement ne notifie
  pas). Une alerte ne se réécrit jamais au battement et, comme une attente, ne s'efface pas sur une lecture incomplète des
  fiches.
- **I2, l'abonnement.** `jalons-alertes` : `CKQuerySubscription` sur `Alerte`, prédicat vrai, création seulement.
  - `alertLocalizationKey` `ALERTE`, avec les arguments `titreFeuille` et `question` ;
  - `desiredKeys` : `niveau`, `nombre`, `feuille`, `titreFeuille`, `question` ;
  - `soundName` `default`, `shouldSendMutableContent` vrai.

  Il naît en Development à la Tâche 1. `jalons-attentes` se retire au premier lancement de la nouvelle app, retrait
  rattrapé s'il échoue, et l'abonnement de zone silencieux `jalons-zone` reste.
- **I3, l'extension.** Pour une notification d'alerte, dans cet ordre :
  1. le texte de V2, composé depuis les champs ;
  2. `interruptionLevel` à `.passive` pour `passif` ; sinon le niveau de CloudKit reste (actif) ;
  3. la lecture partagée de la zone, bornée à 15 s ;
  4. sur une lecture réussie, les retraits : toute alerte déjà livrée (l'entrante est la plus récente), puis ceux de V6 ;
  5. le rechargement des widgets, puis la livraison.

  La règle de la phase 5 (rendre le contenu une seule fois) tient. À l'expiration, l'extension livre le texte et le
  niveau des étapes 1 et 2, composés par une fonction pure : une alerte silencieuse ne sonne jamais par défaut.
- **I4, la présence.** `Presence.evaluer(inactivite:verrouillee:)` : absent si la session est verrouillée, ou après
  300 s ou plus sans entrée. `PresenceMac` relit l'inactivité au bord des 300 s et suit le verrou par la notification
  distribuée (un centre de notifications injecté pour les tests). Absent, il relit toutes les 30 s, pour voir Djoko
  revenir.
- **I5, la décision.** `DecideurAlertes`, pure. Elle part des attentes de la publication (nom, feuille, titre, question,
  depuis), de la présence, de sa mémoire (attentes annoncées, dernière alerte sonore, alerte courante) et de l'heure. Elle
  rend la mémoire suivante, dont l'alerte voulue, et l'instant de la prochaine réévaluation, que `AlertesMac` minute. Sa
  table de scénarios est écrite dans la Tâche 2 et reprise en tests.
- **I6, la mémoire.** `MemoireAlertes` est `Codable` ; `AlertesMac` la range à chaque changement dans les réglages de
  l'app du Mac (clé `alertesMemoire`, suite des réglages en usage, `-settingsSuite` compris) et la relit au départ : un
  redémarrage de Jalons ne fait ni sonner ni réannoncer.
- **I7, la transition.** La Jalons 0.7.0 du Mac écrit des `Alerte`. L'ancienne app de l'iPhone les ignore, et continue de
  notifier chaque `Attente` par `jalons-attentes` jusqu'à sa réinstallation.
- **I8, la version.** `VERSION="0.7.0"` (déjà posée par la Tâche 9 de 6a). Notes en anglais puis en français, depuis la
  0.6.0. Clone de publication propre : une copie de travail de `main` à la tête publiée. L'étiquette `v0.7.0` et la page
  GitHub partent sur la confirmation de Djoko.

## Contraintes globales

Elles reprennent la liste du plan 6a par différence (plans-djoko, règle 16). Les retraits sont justifiés en fin de liste.

- Jalons du Mac : comme en 6a, plus l'écriture et l'effacement des enregistrements `Alerte`, et sa mémoire des alertes
  dans ses réglages ; elle lit l'inactivité et le verrou de la session, jamais le contenu de l'écran ni une frappe. L'app
  iOS écrit et efface le seul enregistrement `suivi`, plus ses abonnements, le cache partagé et son journal ; les
  extensions restent en lecture seule. *(changée)*
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète des fiches ; une lecture en échec ne vide rien et
  ne retire aucune notification. *(inchangée)*
- Canaux : violet pour une attente, orange pour les avertissements seulement, vert pour fait, accent pour en cours, gris
  pour à venir ou reporté, par la table de `JalonsSignes`. *(inchangée)*
- Imports : ceux de 6a ; AppKit et CoreGraphics pour la présence vivent seulement dans la cible de l'app du Mac.
  *(complétée)*
- Tests, README et captures n'emploient que des valeurs inventées ; aucun secret, aucun nom ni identifiant réel dans un
  fichier du dépôt, un journal, une capture ou un message de commit (liste complète de 6a). *(inchangée)*
- Schéma CloudKit de Production, nommé dans `CloudSchema` : celui de 6a, plus `Alerte` (`niveau`, `feuille`,
  `titreFeuille`, `question`, `mac` : String ; `nombre` : Int64 ; `depuis` : Date/Time), né en Development à la Tâche 1
  et déployé par Djoko. *(changée)*
- Sorties de `xcodebuild`, `codesign`, `security`, `idevicesyslog`, `/usr/bin/log` par `masquer`, après toute coupe ;
  `devicectl` en JSON champ par champ ; onglets derrière une liste blanche essayée sur chaque forme. *(inchangée)*
- Aucun `CKContainer` dans un test ni en mode `-fixture` ; sur le Mac, `AlertesMac` ne touche pas CloudKit (l'éditeur
  publie). *(complétée)*
- Journaux : les lignes `alertes` du Mac ne portent ni titre, ni question, ni nom de feuille, ni durée d'inactivité
  exacte : des comptes, la présence (`devant`, `absent`), le niveau et des noms d'enregistrements. Les lignes
  `notification` de l'extension de même : le genre, le niveau, des noms d'enregistrements. *(complétée)*
- Dates et heures : celles de 6a ; les tests fixent la date et le fuseau `Asia/Tokyo`. *(inchangée)*
- Aucun verrou de fichier dans le conteneur du groupe d'apps. *(inchangée)*
- L'extension de notification rend toujours un contenu, une seule fois. *(inchangée)*
- Vérification de chaque tâche : six bilans (`swift test`, le compte au départ de 6b se relève à la Tâche 1, après le
  report de 6a), 102 tests Python au moins, `iPhone/verifier.sh` au code 0. *(changée : base relevée au départ)*
- Commandes longues détachées, motif sans crochet ; bilans par cible ; `description` en français ; tests d'abord ;
  mutations posées sur fichier commité et défaites ; simulateur partagé ; équipe dans `Local.xcconfig`. *(inchangées)*
- Conformes et `switch` exhaustifs d'un protocole ou d'une énumération élargis, relevés par
  `git grep -n -E ': *(any )?<Proto>( |,|\{)|case \.<cas>'` ; une absence affirmée a son témoin positif. *(inchangée)*
- Les commits de la branche `volume-mineurs` restent locaux jusqu'au report sur `main` (Tâche 11). *(changée : nom de la
  branche)*
- La clé APNs, le jeton d'une Activité et le Mac seul à décider : comme en 6a. Le jeton d'appareil de l'essai E2 suit la
  même règle d'exception que le jeton de l'essai de 6a : cycle de vie écrit dans l'étape, droits relus, suppression à la
  fin de l'essai (observation 0395). *(complétée)*
- Un mineur corrigé ne change aucun comportement que la spec décrit, sauf décision de Djoko au tri ; sinon il se reporte
  dans la spec au même commit (plans-djoko, règle 19). *(nouvelle)*
- *Retirées :* aucune.

## Points de relecture

1. **Le retour devant le Mac pendant l'attente de 2 min.** L'attente ne se notifie pas tant que Djoko est là. S'il
   repart, elle part dès qu'elle a 2 min, sans attendre 2 min de plus. Test : `anAttenteSeenWhilePresentIsAnnouncedWhenLeaving`.
2. **Les bornes** : 120 s, 300 s et 900 s, chacune à l'instant et une seconde avant (observation 0351). Tests :
   `anAttenteIsDueAtTwoMinutes`, `absenceStartsAtFiveMinutesOfInactivity`, `theNextSoundWaitsFifteenMinutes`.
3. **Une lecture incomplète des fiches.** L'alerte en place ne s'efface pas, et aucune alerte neuve n'annonce une attente
   tant qu'on ne sait pas. Test : `anIncompleteReadingKeepsTheAlertAndAnnouncesNothing`.
4. **Deux processus de l'iPhone** (l'app et l'extension) qui retirent les anciennes notifications. Il reste exactement
   une alerte, la plus récente, et les notifications d'attente d'avant la mise à jour suivent leur propre règle. Tests :
   `theExtensionRemovesEveryDeliveredAlert`, `theAppKeepsOnlyTheNewestAlert`, `otherNotificationsAreLeftAlone`.
5. **Un redémarrage de Jalons pendant une absence.** Il ne fait ni sonner ni réannoncer. Test :
   `aRestartNeitherRingsAgainNorReannounces`.

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** Comme en 6a : une candidate notarisée du Mac (`0.7.0-candidate-2`), la vraie app de l'iPhone.
- **Producteur (observation 0328).** Le dépôt de banc `~/Dev/jalons-banc` (6a) et des sessions témoins de Djoko, qui
  posent des questions ; les trois relevés de 6a avant chaque geste, plus la présence, lue dans le journal du Mac.
- **La présence est Djoko lui-même.** Sa présence se décide par sa main sur le Mac ou son départ (session verrouillée),
  et le journal du Mac (`alertes | presence …`) la confirme avant la lecture de chaque mesure. Pour répondre sans
  redevenir présent, Djoko répond aux sessions témoins depuis l'iPhone, par le contrôle à distance de l'app Claude
  (supposé possible session verrouillée, essayé à l'étape 1 de la Tâche 10). À défaut, il répond au Mac puis repart : la
  baisse du compte n'arrive qu'à son départ (règle 6), et le registre le note.
- **Ordre de pose (I7).** Le Mac d'abord, puis l'iPhone ; une mesure prouve qu'entre les deux, chaque attente notifie
  encore une fois.
- **Hôte.** Une notification se juge sur l'iPhone : bandeau, son, centre de notifications, écran verrouillé. L'état de
  l'app se nomme à chaque passage, et l'app se ferme avant un passage « fermée » (observation 0383). La réception se date
  par le journal de l'extension, le regard de Djoko par la ligne `toucher` quand il touche la notification
  (observation 0370). Le journal système et les rapports de plantage se relèvent comme en 6a.
- **Temps.** Les seuils de 2, 5 et 15 min sont réels au banc, sans raccourci : la règle se tient sur une heure de banc.

## Coût estimé

Tours × contexte relu, comme en 6a :

- Tâches 2 à 4 (règle, Mac, iPhone) : environ 4,5 à 6 M chacune avec leur relecture, soit 14 à 18 M ;
- Tâches 6 à 8 (lots de mineurs), selon le tri :
  - voie lourde, un implémenteur et un relecteur par lot : 3,5 à 5 M par lot ;
  - voie légère, un implémenteur par lot et la seule relecture finale : 2,5 à 3,5 M par lot ;
- relecture finale Opus (Tâche 9) : 3 à 4 M.

Soit 27 à 37 M de jetons d'agents (voie lourde), ou 24 à 33 M (voie légère), plus la session de pilotage.

---

### Tâche 1 : copie de travail, essai témoin des alertes et de la présence (contrôleur et Djoko)

Elle prouve, avant toute construction :

1. l'enregistrement `Alerte` et l'abonnement `jalons-alertes` en Production ;
2. une mise à jour silencieuse posée par l'extension (`.passive`), sur une charge de la forme de CloudKit ;
3. les deux sondes de présence du Mac.

**Fichiers :**
- Créer : `iPhone/Jalons/TemoinAlerte.swift` (squelette, retiré à la Tâche 4).
- Modifier : `iPhone/Notifications/ServiceNotification.swift` (témoin : lecture du champ `niveau` de la charge, remplacée
  à la Tâche 4).
- Espace du plan : `outils/sonde-presence.swift`, et dans l'outil d'essai de 6a la sous-commande `alerte <actif|passif>`
  (push `apns-push-type: alert`, sujet l'identifiant de l'app, au jeton d'appareil de l'app). Sa charge reprend les clés
  de `Tests/JalonsLectureTests/Fixtures/charge-attente.json` (dictionnaire `ck`, `aps` avec clé localisée, `sound` et
  `mutable-content`), valeurs inventées, plus le champ `niveau`.

- [x] **Étape 1 : copie de travail.** `git -C ~/Dev/jalons worktree add .superpowers/wt-volume-mineurs -b
  volume-mineurs main`, `main` au report de 6a ou après (relu, observation 0346). `Local.xcconfig` par `cp -n`. Suite de
  départ : compter les bilans (six) et les tests, noter les nombres au registre ; ils remplacent ceux des contraintes.
- [x] **Étape 2 : le témoin.** L'argument `-temoinAlerte` :
  - écrit une `Alerte` (champs de I1, valeurs inventées, `mac` inventé) ;
  - enregistre `jalons-alertes` dans l'environnement de la construction ;
  - écrit le jeton d'appareil de l'app en hexadécimal dans `Library/Caches/jeton-appareil.txt` du groupe ;
  - écrit au journal `alerte-temoin enregistrement=<etat> abonnement=<etat>`, sans jeton.

  L'argument `-temoinAlerteFin` efface le fichier du jeton et les `Alerte` témoins de l'environnement de la
  construction, et l'écrit au journal. L'extension témoin lit `niveau` dans les champs de la charge et pose `.passive`
  pour `passif`. `verifier.sh` au code 0, commit.
- [x] **Étape 3 (Djoko) : E1, le schéma.**
  - `construire.sh --development` puis `-temoinAlerte` : `enregistrement=enregistre abonnement=enregistre` en
    Development.
  - Console CloudKit : *Deploy Schema Changes* (`Alerte` et ses sept champs). Djoko y retire aussi l'abonnement
    `attentes:requete`, reste de la phase 1 (backlog), si la console le permet (à vérifier) ; sinon le témoin le retire
    par `modifySubscriptions` en Development.
  - Puis `construire.sh` (Production) et `-temoinAlerte` : deux issues, accepté, ou refus avec code, qu'on lit dans le
    journal système (observation 0353).

  Relevé des plantages.
- [x] **Étape 4 (Djoko) : E2, le niveau.** Jeton d'appareil copié par `devicectl` dans l'espace du plan, droits 600
  relus par `stat`, jamais affiché ; l'outil réduit toute erreur de transport à son code. iPhone verrouillé, app fermée
  (fermée d'abord par Djoko) :
  - `essai-activite alerte actif` : question « Bandeau et son ? a) les deux ; b) bandeau sans son ; c) rien » ;
  - puis `alerte passif` : question « a) rien à l'écran, la notification est dans le centre ; b) bandeau ou son
    (lequel) ; c) absente du centre ».

  La réception se date par le journal de l'extension ; Djoko touche la dernière notification, et la ligne `toucher` du
  journal de l'app date son regard. Trois issues :
  - **tenu** ;
  - **`passif` alerte quand même :** la mise à jour silencieuse est abandonnée, et une alerte ne s'écrit qu'au rythme
    sonore. C'est un arbitrage dit à Djoko ; la Tâche 2 change en conséquence ;
  - **l'extension ne passe pas :** diagnostic avant toute suite.

  Relevé des plantages. Puis `-temoinAlerteFin` (Production et Development), et la copie du jeton d'appareil supprimée
  de l'espace du plan dans un appel à part, avec l'accord de Djoko, absence relue.
- [x] **Étape 5 : E3, la présence.** `outils/sonde-presence.swift` écrit chaque seconde l'inactivité arrondie et le
  verrou, et le registre note les heures des événements.
  - Djoko verrouille sa session puis la rouvre : le verrou paraît et disparaît, et la notification distribuée arrive.
    Question en alternatives sur ce qu'il a fait et quand.
  - Djoko laisse le Mac 6 min sans y toucher : l'inactivité franchit 300 s.
- [x] **Étape 6 : registre et cases**, chaque E avec sa mesure et sa source, commit.

### Tâche 2 : la règle (`JalonsCore`)

**Fichiers :**
- Créer : `Sources/JalonsCore/Alertes.swift` (`Presence`, `AttenteVue`, `NiveauAlerte`, `AlerteVoulue`,
  `MemoireAlertes`, `DecideurAlertes`), `Tests/JalonsCoreTests/AlertesTests.swift`.
- Modifier : `Sources/JalonsSnapshot/CloudSchema.swift` (enum `Alerte` : `type`, sept champs),
  `Sources/JalonsCore/RecordNaming.swift` (`alerte(creeeLe:)` → `alerte-<millisecondes>`). Le genre `alerte` du
  planificateur vient à la Tâche 3 : ses lecteurs sont dans la cible du Mac (observation 0381).

**Interfaces :**
- Produit :
  - `public enum Presence: Sendable, Equatable, Codable` (`devant`, `absent`), avec
    `static func evaluer(inactivite: TimeInterval, verrouillee: Bool) -> Presence` ;
  - `public struct AttenteVue: Sendable, Equatable` (`nom`, `feuille`, `titreFeuille`, `question`, `depuis`) ;
  - `public enum NiveauAlerte: String, Sendable, Codable { case actif, passif }` ;
  - `public struct AlerteVoulue: Sendable, Equatable, Codable` (`nom`, `niveau`, `nombre`, `feuille`, `titreFeuille`,
    `question`, `depuis`) ;
  - `public struct MemoireAlertes: Sendable, Equatable, Codable` (`annoncees: Set<String>`, `derniereSonore: Date?`,
    `courante: AlerteVoulue?`) ;
  - `public enum DecideurAlertes` :
    - `seuilAbsence = 300`, `dureeMinimale = 120`, `intervalleSonore = 900` ;
    - `decider(attentes: [AttenteVue], presence: Presence, lectureComplete: Bool, memoire: MemoireAlertes,
      maintenant: Date) -> MemoireAlertes` (la nouvelle mémoire, dont `courante` est l'alerte voulue) ;
    - `prochainInstant(attentes:presence:memoire:maintenant:) -> Date?`.

Définitions : une attente est **due** quand elle a 120 s ou plus. Le **compte** est le nombre d'attentes dues ; la
**plus récente** est l'attente due de `depuis` le plus grand.

Règles de `decider`, dans cet ordre :

1. Lecture incomplète : rien ne change, `courante` comprise.
2. `annoncees` se réduit aux attentes présentes.
3. Aucune attente due : `courante` à nil ; rien d'autre ne change.
4. Devant : aucune alerte neuve ; `courante` reste telle quelle, même si le compte a changé (la mise à jour attend son
   départ, règle 6).
5. Absent, et des attentes dues pas encore annoncées : une nouvelle `courante`, au compte et au nom de la plus récente.
   Son nom est `RecordNaming.alerte(creeeLe: maintenant)`.
   - Le niveau est `actif` sans alerte sonore depuis 900 s ou plus (ou jamais) ; `passif` sinon.
   - Les attentes dues s'ajoutent à `annoncees` ; `derniereSonore` prend maintenant pour un `actif`.
6. Absent, aucune attente due nouvelle, et une `courante` dont le compte ou le nom diffère de ceux d'aujourd'hui (une
   attente annoncée s'est réglée) : une nouvelle `courante`, `passif`, au bon compte et au bon nom (D11).
7. Sinon, rien ne change.

`prochainInstant` : absent, le plus proche `depuis + 120` des attentes pas encore dues ; nil sinon. Aucun rappel n'est
minuté (D10).

Table de scénarios, reprise en tests (secondes ; Djoko absent sauf mention ; « S » sonore, « s » silencieuse) :

| Scénario | Attendu |
|---|---|
| A. W1 à 0, Djoko devant, il verrouille à 200 | S à 200 (« Un plan t'attend »), W1 annoncée |
| B. W1 à 0, réglée à 90 | rien |
| C. W1 à 0, lecture incomplète de 110 à 140 | rien à 120 ; S à 140 |
| D. W1 à 0, W2 à 180, W3 à 360 | S à 120 (1), s à 300 (2), s à 480 (3) |
| D'. W1 à 0, W2 à 60 | S à 120, compte 1, nom W1 ; s à 180, compte 2, nom W2 |
| E. S à 120, retour à 200, W2 à 300, départ à 1 000 | s à 1 000 (880 < 900), compte 2 |
| F. W1 (feuille A) à 0, W2 (feuille B) à 30 | S à 120 (W1 seule due) ; s à 150, compte 2, nom W2 (B) |
| G. D', puis W1 réglée à 400 | s à 400, compte 1, nom W2 |
| H. D', puis Jalons redémarrée à 500 | rien de neuf (mémoire relue) |
| I. D', puis W1 et W2 réglées à 400 | `courante` nil : l'alerte s'efface |
| J. W1 à 0 (S à 120), W2 à 1 100 | S à 1 220, compte 2 (1 220 − 120 = 1 100 ≥ 900) |

- [x] **Étape 1 : écrire les tests, rouges.**
  - un test par ligne de la table : `scenarioA…` à `scenarioJ…` (noms complets choisis par l'implémenteur, la lettre en
    tête) ;
  - `presentNothingIsAnnounced` ;
  - `anAttenteIsDueAtTwoMinutes` : rien à 119 s, alerte à 120 s ;
  - `aYoungAttenteIsNeitherCountedNorNamed` ;
  - `absenceStartsAtFiveMinutesOfInactivity` : devant à 299 s, absent à 300 s ; absent aussitôt si verrouillée ;
  - `theFirstAlertSounds` ;
  - `theNextSoundWaitsFifteenMinutes` : `passif` à 899 s, `actif` à 900 s ;
  - `anAnnouncedAttenteNeverSoundsAgain` ;
  - `nothingRingsWithoutANewAttente` (D10) ;
  - `aResolvedAttenteLowersTheCountSilently` (D11) ;
  - `anAttenteSeenWhilePresentIsAnnouncedWhenLeaving` ;
  - `noAttenteClearsTheAlert` ;
  - `anIncompleteReadingKeepsTheAlertAndAnnouncesNothing` ;
  - `theNextInstantIsTheNearestDueTime` ;
  - `theMemoryRoundTripsThroughJSON` ;
  - `theAlertNameCarriesItsCreationMilliseconds` (`RecordNaming`).

  Commit, bilan rouge.
- [x] **Étape 2 : implémenter**, puis la suite verte.
- [x] **Étape 3 : mutations**, une ligne par règle numérotée et par borne. Au moins :
  - `>=` changé en `>` aux trois bornes ;
  - niveau toujours `actif` ;
  - attentes jeunes comptées ;
  - `annoncees` jamais réduite ;
  - lecture incomplète ignorée ;
  - règle 6 retirée ;
  - la plus ancienne au lieu de la plus récente.
- [x] **Étape 4 : commit.**

### Tâche 3 : la présence et les alertes sur le Mac (`Sources/Jalons`)

**Fichiers :**
- Créer : `Sources/Jalons/PresenceMac.swift`, `Sources/Jalons/AlertesMac.swift`, `Tests/JalonsAppTests/AlertesMacTests.swift`.
- Modifier :
  - le genre : `Sources/JalonsCore/PublicationPlanner.swift` (`RecordKind.alerte`, `DesiredRecord.Payload.alerte(…)`,
    alerte jamais réécrite au battement, gardée sur une lecture incomplète), `Sources/JalonsCore/PublicationInput.swift`
    (`alerte: AlerteVoulue?`, nil par défaut), `Tests/JalonsCoreTests/PublicationPlannerTests.swift` ;
  - ses lecteurs, relevés par `git grep -n -E "RecordKind|case \.attente"` le 08/12 et par la relecture (observation
    0381) :
    - `Sources/Jalons/CloudKitStore.swift` (`Alerte` dans `record(for:)` et `stored`) ;
    - `Sources/Jalons/ICloudPublisher.swift` (`inspect` compte les alertes dans la ligne `changement`, `size(of:)`) ;
    - `Sources/Jalons/ICloudSurvey.swift` (la boucle `[RecordKind.feuille, .attente]`, ligne 95, et ses deux `switch`) ;
    - `Sources/Jalons/PublicationStore.swift` ;
    - `Tests/JalonsAppTests/FakePublicationStore.swift` (son `switch save.payload`, ligne 203, lu le 08/12) ;
  - le branchement : `Sources/Jalons/PublicationSetup.swift`, `Sources/Jalons/AppModel.swift` si besoin ;
  - les tests : `Tests/JalonsAppTests/CloudKitStoreTests.swift`, `Tests/JalonsAppTests/PublicationSetupTests.swift`,
    `Tests/JalonsAppTests/ICloudSurveyTests.swift` (présent, relevé le 08/12 par `git ls-files Tests`).

**Interfaces :**
- Consomme : la Tâche 2 ; `SnapshotBuilder.waits(_:home:)` (rend `WaitEntry` : `id`, `homeKey`, `homeTitle`, `kind`,
  `detail`, `since`), `RecordNaming.feuille(mac:key:)`, `ICloudPublisher`.
- Produit :
  - `@MainActor @Observable final class PresenceMac` :
    - `init(inactivite: @escaping () -> TimeInterval, verrouillee: @escaping () -> Bool,
      notifications: NotificationCenter = DistributedNotificationCenter.default(), horloge: @escaping () -> Date = Date.init)` ;
    - `private(set) var presence: Presence`, `start()`, `stop()` ;
    - et ses lectures du système, `static func inactiviteSysteme() -> TimeInterval` et
      `static func sessionVerrouillee() -> Bool` ;
  - `@MainActor @Observable final class AlertesMac` :
    - `init(presence: PresenceMac, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
      reglages: UserDefaults, journal: PublicationJournal?, horloge: @escaping () -> Date = Date.init)` ;
    - `private(set) var voulue: AlerteVoulue?`, `start()`, `stop()`, et `func evaluer()` pour les tests.

Règles :
- `AlertesMac` observe l'entrée et la présence, et réévalue à `prochainInstant` par une minuterie. Les attentes viennent
  de `SnapshotBuilder.waits` : nom de l'attente, `RecordNaming.feuille(mac:key:)` de sa feuille, titre, détail, depuis.
  `lectureComplete` est `input.sessionsComplete`.
- La mémoire se relit au départ dans `reglages` (clé `alertesMemoire`) et s'y range à chaque changement (I6).
- L'entrée de l'éditeur devient l'entrée du modèle avec `alerte = alertes.voulue`. Une alerte voulue qui change demande
  une publication, comme tout changement.
- Journal :
  - `alertes | presence etat=<devant|absent>` au changement ;
  - `alertes | alerte niveau=<…> nombre=<N> enregistrement=<nom>` quand `courante` change ;
  - `alertes | aucune` quand elle tombe.

- [x] **Étape 1 : écrire les tests, rouges.**
  - `thePresenceFollowsTheLockAtOnce` : une notification distribuée postée sur le centre injecté ;
  - `thePresenceTurnsAbsentAtThreeHundredSeconds` ;
  - `aWaitBecomesAnAlertTwoMinutesLaterWhenAbsent` ;
  - `aRestartNeitherRingsAgainNorReannounces` : une mémoire rangée, un nouvel `AlertesMac` sur les mêmes réglages ;
  - `theWantedAlertReachesThePublisherInput` ;
  - `theJournalNamesNoTitleNorQuestion` ;
  - `aStoredAlertReadsAsAlerte` et `anAlertRecordCarriesTheSchemaFieldsOnly` (magasin) ;
  - `anAlertIsNeverRewrittenByTheHeartbeat`, `anAlertIsKeptOnAnIncompleteReading` et
    `theOlderAlertIsDeletedWhenANewOneIsWanted` (planificateur) ;
  - `theSurveyCountsAlerts` (relevé) ;
  - `theAlertsStartOnlyAfterEveryGuard`.

  Commit, bilan rouge.
- [x] **Étape 2 : implémenter**, puis la suite verte.
- [x] **Étape 3 : mutations**, une ligne par règle. Au moins :
  - présence lue sans le verrou ;
  - mémoire non relue au départ ;
  - alerte réécrite au battement ;
  - alerte effacée sur une lecture incomplète ;
  - relevé sans le genre `alerte` ;
  - suivi des alertes créé avant le verrou.

  Puis commit.

### Tâche 4 : l'iPhone — abonnement, extension, retrait (`JalonsLecture`, `iPhone/`)

**Fichiers :**
- Modifier :
  - dans `JalonsLecture` :
    - `SourceZone.swift` (`abonnerAlertes`, `desabonnerAlertes`) ;
    - `CloudKitSourceZone.swift` (`abonnementAlertesID = "jalons-alertes"`, l'abonnement de I2) ;
    - `ModeleZone.swift` (le réglage règle les alertes ; retrait de `jalons-attentes` au démarrage, rattrapé comme les
      autres abonnements) ;
    - `NotificationsAttente.swift` (`NotificationLivree.genre`, lecture des champs d'une alerte, texte de V2, niveau,
      `aRetirer` étendu) ;
  - côté iPhone :
    - `iPhone/PartageNotifications/CentreNotifications.swift` (`livrees()`, l. 28-31, remplit le genre) ;
    - `iPhone/Notifications/ServiceNotification.swift` (l. 20-69 : lecture par `lireEntrante`, contenu et niveau de I3,
      `deSecours` à l'expiration ; le témoin retiré) ;
    - `iPhone/Jalons/SourceFixture.swift` (les deux méthodes neuves de `SourceZone`) ;
    - `iPhone/Jalons/Composition.swift` ;
    - `iPhone/Jalons/fr.lproj/Localizable.strings` (`"ALERTE" = "Un plan t'attend — %1$@ : %2$@";`) ;
  - les tests, lecteurs relevés le 08/12 par `git grep -n -E 'nomAttente|jalons-attentes'` :
    - `Tests/JalonsLectureTests/SourceFactice.swift` (les deux méthodes neuves ; l. 105 et 112 pour l'ancien abonnement) ;
    - `Tests/JalonsLectureTests/NotificationsAttenteTests.swift` (abonnement l. 26-79, lecture l. 104-152, retrait
      l. 157-200, traitement l. 214 et suivantes) ;
    - `Tests/JalonsLectureTests/ModeleZoneTests.swift` (l. 515 : la ligne `abonnement-attentes` du journal) ;
    - la fixture `Tests/JalonsLectureTests/Fixtures/charge-alerte.json` (les clés de l'essai E2, valeurs inventées).
- Retirer : `iPhone/Jalons/TemoinAlerte.swift`.

**Interfaces :**
- Consomme : `NiveauAlerte` et `CloudSchema.Alerte` (Tâche 2 ; `JalonsLecture` dépend de `JalonsCore`, `Package.swift`
  l. 23, lu le 08/12).
- Produit, à côté des types existants de `NotificationsAttente.swift` :
  - `public enum GenreNotification: Sendable, Equatable { case attente(String), alerte(String), autre }`, porté par
    `NotificationLivree.genre`, qui remplace `NotificationLivree.nomAttente` (l. 23-27 ; lu l. 54, par
    `CentreNotifications.swift` l. 31 et par `NotificationsAttenteTests.swift` l. 158 et 220).
    `NotificationAttente.nomAttente`, la charge d'une attente, reste ;
  - `public struct NotificationAlerte: Sendable, Equatable` : `nom: String`, puis `niveau: NiveauAlerte?`, `nombre: Int?`,
    `feuille`, `titreFeuille` et `question: String?`, lus dans `recordFields` (un champ absent ou d'un autre type est nil,
    comme pour une attente) ;
  - `public enum NotificationEntrante: Sendable, Equatable { case attente(NotificationAttente), alerte(NotificationAlerte) }` ;
  - `NotificationsAttente.lireAlerte(_ userInfo: [AnyHashable: Any]) -> NotificationAlerte?` (abonnement `jalons-alertes`
    seulement) et `NotificationsAttente.lireEntrante(_ userInfo: [AnyHashable: Any]) -> NotificationEntrante?` (une
    attente d'abord, puis une alerte) ;
  - `TexteNotification.alerte(nombre: Int, titreFeuille: String, question: String) -> String` : pour 1, le texte
    d'aujourd'hui (`TexteNotification.attente`) ; au-delà, « N plans t'attendent — <feuille> : <question> » ;
  - `public struct ContenuNotification: Sendable, Equatable` : `texte: String?` et `niveau: NiveauAlerte?` (nil : celui de
    CloudKit reste) ;
  - `TraitementNotification.traiter(_ notification: NotificationEntrante?, …)`, mêmes fermetures qu'aujourd'hui, rend
    `ContenuNotification` au lieu de `String?` ;
  - `TraitementNotification.deSecours(_ notification: NotificationEntrante?) -> ContenuNotification`, pure, pour
    l'expiration ;
  - `NotificationsAttente.aRetirer(_ livrees: [NotificationLivree], etat: EtatZone, lien: Lien, maintenant: Date) -> [String]`
    (signature inchangée, règle étendue).

Règles de contenu et de retrait (`traiter`, `deSecours`, `aRetirer`) :
- Contenu : une attente garde la règle d'aujourd'hui. Une alerte compose son texte quand `nombre`, `titreFeuille` et
  `question` sont lus (sinon celui de CloudKit reste), et porte son niveau. `deSecours` rend le même contenu, sans
  lecture de la zone.
- Une notification d'attente (l'ancien abonnement) : la règle d'aujourd'hui (résolue, et plus de 60 s, strict).
- Les notifications d'alerte : toutes sauf la plus récente (date de livraison) se retirent. La plus récente se retire
  aussi quand la lecture ne trouve plus aucune attente de 120 s ou plus (`depuis` de `AttenteLue`), et qu'elle a plus de
  60 s (strict).
- Une notification d'un autre genre reste.
- Quand l'entrante est une alerte, `traiter` ajoute aux retraits toute alerte déjà livrée : l'entrante est la plus
  récente.
- Une lecture en échec ne retire rien, ni par `aRetirer` ni par `traiter`.

- [x] **Étape 1 : écrire les tests, rouges.**
  - `anAlertPayloadReadsItsFields` (fixture) et `aMissingAlertFieldReadsAsNil` ;
  - `aDeliveredNotificationKnowsItsKind` ;
  - `aLegacyAttenteNotificationIsStillTreated` : l'ancien abonnement, jusqu'à son retrait ;
  - `oneAttenteKeepsTodaysText` et `severalAttentesSayTheirCount` ;
  - `aPassiveAlertIsMarkedPassive` et `aMissingLevelKeepsCloudKitsLevel` ;
  - `theFallbackContentKeepsTheTextAndTheLevel` (expiration) ;
  - `theExtensionRemovesEveryDeliveredAlert` ;
  - `theAppKeepsOnlyTheNewestAlert` ;
  - `noAttenteRemovesTheAlertAfterSixtySeconds` : gardée à 60 s, retirée à 61 s ;
  - `aYoungAttenteDoesNotKeepTheAlert` : une attente de 119 s ne la garde pas, une de 120 s la garde ;
  - `aFailedReadRemovesNoNotification` (l. 186), vert au départ, étendu à une alerte entrante ;
  - `otherNotificationsAreLeftAlone` (l. 196), relu pour le nouveau genre ;
  - `theLegacySubscriptionIsRemovedAndRetried` ;
  - `turningOffUnsubscribesFromAlerts`.

  Commit, bilan rouge.
- [x] **Étape 2 : implémenter**, puis la suite verte et `verifier.sh` (code 0).
- [x] **Étape 3 : mutations**, une ligne par règle. Au moins :
  - extension qui garde l'alerte précédente ;
  - app qui garde toutes les alertes ;
  - 60 s en `>=` ;
  - attente de moins de 2 min qui garde l'alerte ;
  - retrait sur une lecture en échec ;
  - niveau ignoré à l'expiration ;
  - ancienne notification d'attente non traitée ;
  - ancien abonnement jamais retiré.

  Puis commit.

### Tâche 5 : le tri des mineurs (contrôleur et Djoko)

Les candidats, par groupe. Chacun se pointe contre la tête de `volume-mineurs` : résolu, encore là, ou mal lu. Les
sources :
- phase 3 : `.superpowers/sdd/2026-12-03-jalons-iphone-phase-3-publication/mineurs-a-la-tete.md`, lignes 1 à 38, à lire
  par `masquer` ;
- phases 4 et 5 : `docs/BACKLOG.md`.
- phase 6a : `docs/BACKLOG.md`, section « Phase 6a de l'iPhone : reste du banc et mineurs reportés (10/12/2026) ».

**A. Éditeur, planificateur, magasin, verrou (Mac)**
- 6 : un `publishedAt` nil à digest égal, sans test ;
- 7 : l'encodeur dupliqué ;
- 8 : un `publishedAt` futur bloque le battement ;
- 11 : `retryCap` et `retryAfter` sans test ;
- 12 : `status` réécrit à chaque battement ;
- 13 : `stop()` garde la zone lue ;
- 14 : un `requestTooLarge` seul devient permanent ;
- 15 : `maxInFlight` du faux ;
- 17 : `saidTooLarge` après un changement de compte ;
- 18 : un délai réel de 400 ms dans un test ;
- 19 : la logique d'`apply` sans test ;
- 20 : `partialFailure` classé permanent ;
- 21 : `mac` lu par le champ de `Feuille` pour tous les types ;
- 28 : un échec d'ouverture du verrou passe pour « une autre Jalons publie déjà » ;
- 29 : l'observateur de `CKAccountChanged` jamais retiré ;
- 30 : l'ordre des refus testé un seul à la fois ;
- 32 : le relâchement du verrou non prouvé ;
- le libellé `raison=battement` (backlog).

**B. Relevé et options (Mac)**
- 22 : l'indentation ;
- 23 : le double calcul ;
- 24 : `-releveICloud` sans valeur ;
- 25 : aucune borne de durée ;
- 27 : `UserDefaults.standard` au lieu de `-settingsSuite` ;
- 31 : `debugFlags` écrite à la main.

**C. Publication (`scripts/publication.py`)**
- 33 : le profil lu à deux moments ;
- 34 : deux mutants survivants ;
- 35 : une assertion trop large ;
- 36 : un seul certificat exigé ;
- 37 : `_FinDuCertificat` dans le dict du profil ;
- 38 : `PROFIL_APPROVISIONNEMENT` ignorée sans message.

**D. Instantané et tests**
- 1 : un témoin plein ;
- 2 : `home + "/"` ;
- 4 : un commentaire brouillé ;
- 5 : `headline` décidé sur `currentPhase == nil` ;
- 9 : une liaison qui masque une propriété ;
- 10 : un nom de test ;
- 16 : un test d'écran instable, peut-être déjà stabilisé le 06/12 ;
- 26 : une concaténation inutile.

**E. Phase 4** (backlog) : m1 à m24, Mac et iPhone.

**F. Phase 5** (backlog) :
- `refus=production` et le code 12 ;
- le `try?` de `JournalFichier.swift:42` ;
- trois points d'accessibilité des widgets ;
- la région de l'extension de notification ;
- l'OCR de la capture « ancienne » ;
- `FinDeToucher` par convention ;
- m25.

- [x] **Étape 1 : pointage.** Un agent en lecture seule (Sonnet, copie détachée à la tête, fiche nommant la révision et
  les gestes interdits) refait le pointage de chaque candidat : fichier, ligne et preuve à la tête. Rapport dans
  `mineurs-a-la-tete.md` de l'espace de 6b. Chaque « encore là » se classe en comportement, test ou style.
- [x] **Étape 2 (Djoko) : le choix.** La liste se présente par paquet, comportement d'abord, avec pour chacun l'effet
  visible et le prix. Djoko retient par paquet ou par ligne. Un mineur de comportement qui change ce que la spec décrit se
  signale comme tel (contraintes).
- [x] **Étape 3 : les lots.** Le contrôleur recopie la liste retenue dans les Tâches 6 à 8 (un item par case, fichier et
  ligne). Ce qui est écarté va en `- [-]` avec sa raison. Le backlog se met à jour au même commit.
- [-] Écartés au tri du 11/12/2026, comportement sans effet visible pour Djoko (backlog) : A12, A13, A17, A29, A-battement, B24, B25, B27, D5, m1, m15, F1, F3a, F3b, F4, G3, G4, G7, G8, G13, G3-2, G6-2, G10-2, G11-2, G12-2, G15-2, G16-2, G17-2.
- [-] Écartés au tri du 11/12/2026, tests, pour une passe de maintenance (backlog) : A6, A15, A18, A30, A32, C34, C35, D1, D2, m6, m7, m8, m9, m10, m11a, m12, m16, F5, F7 (m25), G5, G11, G9, G14-2, G14-4, G14-7, G14-8, G14-13, G14-14, G14-18, G14-22, G14-25, G-nonobs, G-instr.
- [-] Écartés au tri du 11/12/2026, style (backlog) : A7, A21, B22, B23, B31, C37, D4, D9, D10, D26, m4, m5, m19, m24, F3c, F2, F6, G14-5, G14-21, G14-26, G14-27, G12.
- [-] G1, questions posées par une carte : hors du 6b, dans un petit plan à lui après la 0.7.0 (décision de Djoko, 11/12/2026).

### Tâche 6 : lot 1 des mineurs — le Mac (groupes A, B et la part Mac de E)

Items retenus au tri du 11/12/2026 (Tâche 5) :

- [x] **A8** — `publishedAt` futur bloque le battement (`PublicationPlanner.swift:139 ; ICloudPublisher.swift:374` à `4b73b30`) : Après une horloge du Mac avancée puis recalée, une feuille inchangée n'est plus réécrite et l'âge affiché au pied de l'iPhone grandit à tort (petit).
- [x] **A14** — `requestTooLarge` d'un enregistrement seul devient permanent (`ICloudPublisher.swift:388-394` à `4b73b30`) : Un enregistrement seul trop gros est réessayé sans fin, espacé par le plafond, avec le code brut comme raison (petit).
- [x] **A20** — `partialFailure` classé `permanent("CKError 2")` (`CloudKitStore.swift:190 (`failure(for:)` 179-191)` à `4b73b30`) : Un échec partiel de requête se lit comme un échec permanent (code brut dans le menu) ; porté au banc par le registre (moyen).
- [x] **A28** — Échec d'`open` du verrou = « une autre Jalons publie déjà » (`PublicationLock.swift:28-29 ; PublicationSetup.swift:36-38` à `4b73b30`) : Un dossier non inscriptible affiche à tort « une autre Jalons publie déjà » et coupe la publication (petit).
- [-] **m2** — Place retenue relue sur un autre écran de même taille (`hors code (AppKit) ; AppModelTests.swift:234-238` à `4b73b30`) : Une frise masquée peut rouvrir sur un autre écran de même taille (moyen). Reporté au backlog au lot 1 (11/12/2026) : défaut d'AppKit (place relue par taille d'écran), la correction retiendrait l'identifiant d'écran et ne se prouve pas sans deux écrans de même taille.
- [x] **G10 (Mac)** — Dates d'un autre jour : forme datée écrite plusieurs fois, ligne du Mac sans date (`ICloudPublisher.swift:92, 98-103` à `4b73b30`) : ligne « Publication iCloud en échec depuis » sans date pour un échec d'un autre jour (moyen).
- [x] **G9-2** — Mineur hérité 9 (M8) : ACL étendues non lues (`Sources/Jalons/CleAPNs.swift` à `4b73b30`) : Une ACL héritée pourrait ouvrir la clé APNs sans que le contrôle des droits la voie (moyen).



Pour chaque item retenu :
- **comportement :** d'abord un test nommé qui échoue sur la tête (commit rouge), puis le correctif ;
- **test :** le test ou le mutant demandé, avec sa preuve par mutation ;
- **style :** la retouche seule.

Une ligne de table de mutations par item de comportement. Suite verte à la fin du lot, commit par groupe.

### Tâche 7 : lot 2 des mineurs — la publication et les tests (groupes C et D)

Items retenus au tri du 11/12/2026 (Tâche 5) :

- [x] **C33** — Profil lu à deux moments (`publication.py:725, 759, 771 (446-456)` à `4b73b30`) : Si le fichier change entre les lectures, le profil contrôlé n'est pas celui qui est embarqué (petit).
- [x] **C36** — Un seul certificat exigé (rotation) (`publication.py:395` à `4b73b30`) : Une rotation de certificat (profil à deux certificats) refuse la publication (petit).
- [x] **C38** — `PROFIL_APPROVISIONNEMENT` non exportée ignorée sans message (`publication.py:724 ; publier.sh:12` à `4b73b30`) : Une variable oubliée donne le profil par défaut sans un mot (petit).

 Même méthode que la Tâche 6. Les tests Python passent par
`env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_*.py'`.

### Tâche 8 : lot 3 des mineurs — l'iPhone (part iPhone de E, et F)

Items retenus au tri du 11/12/2026 (Tâche 5) :

- [x] **m20** — Titre de plan orphelin d'une phase à plusieurs plans, absent du Mac (`Frise.swift:138 ; TimelineView.swift:293` à `4b73b30`) : Mise en page différente entre Mac et iPhone pour ce cas (petit).
- [x] **m21** — Renvoi affiché même si sa cible n'est pas ouvrable (`FriseView.swift:156-173, 83 ; ListeView.swift:61` à `4b73b30`) : Le renvoi peut mener à tort à un écran « n'est plus publiée » (petit).
- [x] **m23** — Titre et avancement de phase non testés ; clé de dépliage positionnelle (`FriseView.swift:287 ; FriseTests.swift:57-60` à `4b73b30`) : Un dépliage manuel peut changer de tâche si un plan apparaît ou disparaît (petit).
- [x] **G2** — M8 : texte de refus trop large (`iPhone/Jalons/ModeleActivite.swift:62-66 ; ReconciliationSuivi.swift:48` à `4b73b30`) : Une limite atteinte ou un état mal formé dit à tort d'autoriser dans les Réglages (petit).
- [x] **G6** — Attente ancienne dans la compacte : ni triangle ni orange (`iPhone/PartageActivite/VuesActivite.swift:114, 168, 176` à `4b73b30`) : Dans un cas rare, la compacte ne dit pas que l'attente est ancienne ; largeur réelle non mesurée (moyen).
- [x] **G10 (iPhone)** — Dates d'un autre jour : forme datée écrite plusieurs fois, ligne du Mac sans date (`VuesActivite.swift:37-43, 136-150` à `4b73b30`) : une Activité ancienne qui passe minuit affiche l'heure sans la date (moyen). Réduit à l'unification de la forme datée (Tâche 8) : l'effet décrit venait d'un rendu absent au passage de minuit, que seule la date de péremption déclenche (arbitrage de la Tâche 8 au registre).

 Même méthode ; `verifier.sh` et `captures.sh` en fin de lot. Les
widgets se jugent posés sur l'écran d'accueil du simulateur, pas dans la galerie (observation 0366).

### Tâche 9 : relecture finale de la branche (Opus)

- [x] **Étape 1 : préparer**, comme en 6a : mineurs pointés, révision figée (`git rev-parse volume-mineurs`), copie
  détachée `.superpowers/wt-relecture-finale-6b`, gestes interdits, coût annoncé à Djoko.
- [x] **Étape 2 : la fiche demande** :
  - les cinq points de relecture et les anti-buts de la spec ;
  - la table de scénarios de la Tâche 2, rejouée ;
  - toutes les sorties de `DecideurAlertes.decider` et `prochainInstant`, `Presence.evaluer`,
    `NotificationsAttente.aRetirer`, `TraitementNotification.traiter` et `deSecours`, du planificateur pour le genre
    `alerte`, et de chaque fonction touchée par un mineur de comportement (verification-djoko, règle 3) ;
  - les journaux (aucun titre, question ni feuille dans les lignes `alertes`) ;
  - le balayage d'anonymat de chaque commit ;
  - la cohérence spec et code pour chaque mineur retenu.
- [x] **Étape 3 : rapport** dans `relecture-finale.md` de l'espace du plan ; corrections à un agent neuf, relues.
- [x] **Étape 4 : suites vertes sur la tête corrigée** : six bilans, Python, `verifier.sh`, `captures.sh`.

### Tâche 10 : banc avec Djoko (volume)

Messages en alternatives ; lecture d'une mesure et feu vert du passage suivant en deux messages (tests-djoko, règle 18).
Chaque passage nomme l'état de l'app (fermée d'abord, en arrière-plan, au premier plan) et date la réception (journal de
l'extension) et le regard (ligne `toucher`).

- [x] **Étape 1 : préparation**, comme en 6a (instruments, iPhone joignable), plus l'essai du contrôle à distance. Une
  session témoin est ouverte avec lui ; la session du Mac verrouillée, Djoko y répond depuis l'iPhone. Question :
  « a) la session a reçu la réponse ; b) refus ou rien ». L'issue choisit la voie des étapes 6 et 7 (« Écarts du banc »).
- [x] **Étape 2 : le Mac d'abord (I7).** Candidate `0.7.0-candidate-3`, construite depuis `volume-mineurs` et installée comme en 6a
  (Tâche 9, étape 2), à la place de la `0.7.0-candidate-2`, mise de côté (relecture finale, constat I1). Mesure de transition : une attente naît, l'ancienne app de
  l'iPhone notifie encore une fois (journal de l'extension). Question en alternatives.
- [x] **Étape 3 : l'iPhone.** `construire.sh`. Le journal porte `jalons-alertes` enregistré et `jalons-attentes` retiré.
- [x] **Étape 4 (Djoko) : devant le Mac.** Djoko au Mac, une session témoin lui pose une question : rien sur l'iPhone
  pendant 6 min. Le journal du Mac dit `presence etat=devant`. Question : « Quelque chose sur l'iPhone ? a) rien ;
  b) une notification (quand ?) ».
- [x] **Étape 5 (Djoko) : il s'en va.** Il verrouille sa session : `presence etat=absent` ; l'attente (plus de 2 min)
  part en une alerte sonore, « Un plan t'attend… ». Question : « a) bandeau et son ; b) silence ; c) rien ».
- [x] **Étape 6 (Djoko) : l'attente brève.** Avant de partir, Djoko demande à une session témoin d'attendre 6 min (une
  commande `sleep` en arrière-plan) puis de lui poser une question. Absent, il y répond depuis l'iPhone en moins de
  2 min : aucune notification. Sans contrôle à distance, il revient y répondre au Mac avant les 2 min, et le registre
  note que la présence a changé avant la réponse (le scénario B reste tenu par son test). Question : « a) rien ; b) une
  notification ».
- [x] **Étape 7 (Djoko) : le regroupement et la baisse.** Avant de partir, Djoko demande à trois sessions témoins de lui
  poser leur question au bout de 6, 9 et 12 min. Attendu :
  - une alerte sonore ;
  - les suivantes silencieuses dans les 15 min, avec le compte qui monte (« 3 plans t'attendent ») ;
  - une seule notification d'alerte de Jalons dans le centre ;
  - Djoko répond à l'une depuis l'iPhone : le compte baisse en silence (« 2 plans t'attendent »). Sans contrôle à
    distance, la baisse arrive à son départ suivant (règle 6).

  Questions en alternatives à chaque arrivée.
- [-] **Étape 8 (Djoko) : le retrait.** Djoko répond à tout : la notification quitte le centre à la lecture suivante.
  Question : « a) partie ; b) encore là ». *Reportée au banc du 11/12/2026 : Djoko garde volontairement des sessions
  non lues (décision « Garder »), le compte ne tombe pas à zéro ; le remplacement est constaté (une seule notification),
  le retrait à zéro est tenu par ses tests (point de relecture 4) et se constate dans l'usage.*
- [x] **Étape 9 : non-régression de 6a.** Un suivi en direct de quelques minutes, plan du banc : apparition, une tâche
  cochée, « t'attend » puis fin par attente.
- [x] **Étape 10 (Djoko) : les mineurs de l'iPhone** (ajoutée à la relecture finale, constat I1). Une question en
  alternatives par point :
  - G2 : Activités en direct coupées dans les Réglages, puis « Suivre » : le texte du refus (« Autorise-la dans les
    Réglages ») ; puis le texte d'un autre échec (`activiteImpossible`), montré dans le chat ou par une capture : Djoko
    le garde ou le reprend ;
  - G6 et M1 : la compacte et la dépliée d'une attente ancienne, par le scénario « attente ancienne » de la galerie (le
    cas réel demande un Mac muet pendant une heure) : le triangle dans la compacte, la main violette à droite dans la
    dépliée ;
  - m21 : une feuille dont la cible du renvoi ne s'ouvre pas, par une capture de la galerie : la ligne reste, en texte
    seul, sans lien (arbitrage M8) ; Djoko la garde ou préfère son retrait ;
  - G10, facultatif : une Activité qui passe minuit montre l'heure de la veille avec sa date à la mise à jour suivante.
- [x] **Étape 11 : relevés et verdict.** Plantages après chaque étape, journal système ; chaque critère avec sa mesure
  et sa source. Un écart revient à Djoko avant la Tâche 11.

Étapes 12 à 14, ajoutées après le banc le 11/12/2026 (d'abord écrites en « Tâche 10b ») : deux décisions de Djoko au
banc, l'alerte qui quitte l'iPhone quand il revient au Mac (« a) La retirer ») et le vouvoiement des apps (règle
absolue, `~/.claude/CLAUDE.md`, section « Tutoiement »).

- [x] **Étape 12 : le retrait au retour.** `DecideurAlertes.decider` : devant le Mac, l'alerte en place se retire (aucune
  alerte voulue) ; la mémoire garde le dernier son et les attentes annoncées. Absent, s'il ne reste que des attentes déjà
  annoncées et aucune alerte en place, elles se réannoncent en silence (D10 tenue : une attente annoncée ne sonne plus).
  Tests rouges d'abord, une mutation par ingrédient ; la spec (§ 4) le dit au même commit (plans-djoko, règle 19).
- [x] **Étape 13 : le vouvoiement.** Tous les textes que Jalons montre, sur le Mac et l'iPhone (écrans, menus,
  notifications, widgets, Activité, messages d'erreur, libellés d'accessibilité, descriptions d'autorisation), et le
  README côté mode d'emploi, passent au « vous » ; tests, attendus de `captures.sh` et textes cités par la spec suivent.
- [x] **Étape 14 : vérification.** Six bilans, Python, `verifier.sh`, `captures.sh` complet ; relecture ciblée (Sonnet).

### Tâche 11 : report sur `main`, spec, backlog

- [x] **Étape 1 : spec et backlog, dans la copie.**
  - Spec :
    - au § 4 et dans « Propriétés perçues », la règle et ses mesures ; « Risques » complétés ;
    - au § 6, le rappel de 6a ;
    - dans « Risques », la zone recréée qui renotifie l'alerte en cours (M7 de la relecture finale) ;
    - aux lignes du renvoi (§ 2 et § 3), la règle d'un renvoi dont la cible ne s'ouvre pas, telle que Djoko l'a validée
      au banc (m21, M8) ;
    - case « Phase 6 » cochée.
  - Backlog : « Volume des notifications » passe en « fait (JJ/MM/AAAA) », de même que chaque mineur corrigé ; les mineurs
    écartés y restent avec la raison du tri.
  - Commit sur `volume-mineurs`.
- [x] **Étape 2 : report sur `main`**, sur l'accord de Djoko, comme en 6a (tête relue, `capture-entiere` comprise ;
  avance rapide ou rebasage soumis ; suites ; balayage ; garde ; `git push`).

### Tâche 12 : la version unique 0.7.0 et la clôture de la phase 6

- [x] **Étape 1 : les numéros.** `git grep -n -E '0\.6\.0'` dans tout le dépôt, chaque occurrence classée :
  - à monter : `VERSION` de `scripts/build-app.sh` (l. 10 : 0.6.0 le 08/12), déjà à 0.7.0 depuis la Tâche 9 de 6a ;
  - historique à garder : notes, plans, spec ;
  - autre composant.

  La version de l'app de l'iPhone (`MARKETING_VERSION` de `iPhone/project.yml`, l. 22 : 0.1.0 le 08/12) se décide avec
  Djoko par une question à alternatives : a) 0.7.0, comme le Mac ; b) 0.2.0 ; c) autre.
- [x] **Étape 2 : notes et README, sur `main`.**
  - `NOTES-VERSIONS.md`, section 0.7.0, un bloc **English**, puis un bloc **Français**, au même contenu. La liste se tire
    de `git log --oneline v0.6.0..main`, relu commit par commit :
    - l'app de l'iPhone (liste, frises, notifications, widgets, Activité en direct) ;
    - côté Mac : les attentes et « à relire », les phases entamées, les dépôts à plusieurs specs, le camembert des tâches,
      la capture de la frise entière, l'Activité en direct (clé APNs à poser), la règle des notifications, les mineurs
      corrigés.
  - `README.md`, sections anglaise et française de « Jalons on the iPhone » et « Jalons sur l'iPhone » : l'Activité en
    direct (option), la pose de la clé APNs (dossier, droits 600, sans jamais l'afficher), la règle des notifications.
  - Commit, push.
- [x] **Étape 3 : le clone de publication.**
  - `git -C ~/Dev/jalons worktree add --detach .superpowers/wt-publication-0.7.0 main`.
  - `garde.local.txt` copié de la copie principale par `cp -p`, `git check-ignore`, mode relu (600).
  - Les tests du clone : six bilans, Python, `verifier.sh`.
  - Puis la répétition : `/usr/bin/env NOTARISER=0 /bin/bash scripts/publier.sh --repetition 0.7.0`. Attendu :
    « produits : build/repetition/0.7.0 », aucun refus du profil.
- [x] **Étape 4 : publication notarisée**, session déverrouillée, Djoko présent.
  - `bash scripts/publier.sh 0.7.0` dans un onglet derrière une liste blanche, attendu par `guetter.sh`.
  - Attendu : « notarisation acceptée », « app agrafée et acceptée par Gatekeeper », « produits :
    build/publication/0.7.0 ».
- [ ] **Étape 5 (Djoko) : installer.**
  - `installer-0.7.0.sh`, recopié de celui de la candidate par différence, met de côté la candidate, jamais effacée.
  - `pgrep -x Jalons`, deux fois.
  - Lignes `depart`, `publication`, `activite | depart`, `alertes | presence` au journal.
  - L'iPhone se réinstalle par `construire.sh`.
- [ ] **Étape 6 (Djoko) : publier sur GitHub.** Question : publier la 0.7.0 maintenant (étiquette `v0.7.0`, page de la
  version avec les notes en anglais puis en français, archive et `SHA256SUMS`), ou plus tard. Sur son « oui » seulement :
  - `git tag v0.7.0 main` et `git push origin v0.7.0` ;
  - `gh release create v0.7.0 build/publication/0.7.0/Jalons-0.7.0.zip build/publication/0.7.0/SHA256SUMS --title
    "Jalons 0.7.0" --notes-file <notes 0.7.0, anglais puis français>`.
- [ ] **Étape 7 : clôture de la phase 6**, liste fixe recopiée (plans-djoko, règle 20) :
  1. case « Phase 6 » cochée (Tâche 11), statut du backlog posé, contrôle Jalons (`frise.png` non vide,
     `barre-des-menus.png` lue), puis le bouton de Djoko :
     `open -g -a Jalons "$HOME/Dev/jalons/docs/superpowers/specs/2026-11-29-jalons-iphone-design.md"` ;
  2. inventaire de l'arbre ignoré des copies `wt-activite-en-direct`, `wt-volume-mineurs` et `wt-publication-0.7.0`
     (`git status --porcelain --ignored`) ; chaque fichier absent de la destination est copié sans écraser (`cp -pn`),
     prouvé par `diff -rq` au code 0 ; aucun fichier de jeton ne reste dans les espaces (recherche par forme, témoin
     planté) ;
  3. une même question à Djoko pour la copie des fichiers ignorés et le sort du dépôt de banc `~/Dev/jalons-banc` et des
     copies de travail ;
  4. suppression des deux espaces de plan, chacun dans un appel à part, chemins exacts, corbeille par défaut, accord posé
     au point 3. Les copies de travail, l'app les gère.
- [ ] **Étape 8 : coûts et fin.** Coût mesuré des agents (par `message.id` dédoublonné) à côté de l'estimé. Observations
  de la session listées. Puis la ligne « Tu peux archiver cette session ».
