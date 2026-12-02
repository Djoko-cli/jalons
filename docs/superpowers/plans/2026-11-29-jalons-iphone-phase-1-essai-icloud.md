# Jalons sur l'iPhone, phase 1 : essai témoin iCloud — plan

> **Pour les agents :** sous-skill requise : superpowers:executing-plans (recommandée ici) ou
> superpowers:subagent-driven-development. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` :
> l'extracteur de fiches de subagent-driven-development ne les reconnaît pas (plans-djoko, règle 8).

**But :** prouver, mesures à l'appui, que la voie iCloud tient de bout en bout. Une Jalons signée Developer ID écrit
dans la base privée CloudKit, en Production. Une app iOS installée depuis Xcode le lit. Une notification d'abonnement
arrive sur l'iPhone. L'app peut effacer une notification livrée.

**Architecture :** essai jetable, sur la branche `essai-icloud` d'une copie de travail
`.superpowers/wt-essai-icloud`, jamais fusionné ni poussé. Une option de lancement de Jalons écrit les enregistrements
témoins ; une app iOS minimale, décrite par XcodeGen, les lit, s'abonne et tient un journal. Les verdicts vont dans la
spec (« Risques ») et dans le registre de l'essai.

**Pile :** Swift 6, CloudKit, UserNotifications, XcodeGen 2.46.0, Xcode 27.2, macOS 27.2.1 ; iPhone sous iOS 27.2, mode
développeur activé (vérifié le 29/11 : `sw_vers`, `xcodebuild -version`, `xcodegen --version`,
`xcrun devicectl list devices --json-output`). Une identité de développement iOS et une identité Developer ID au
trousseau, aucune identité de distribution (compté le 29/11, sortie masquée).

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` (validée le 29/11/2026).

## Contraintes globales

- Conteneur `iCloud.io.github.djoko-cli.jalons`. Environnement **Production** visé par les deux apps (spec § 7).
- Identifiants : Mac `io.github.djoko-cli.jalons` (la Jalons existante) ; iOS `io.github.djoko-cli.jalons.iphone` ;
  groupe d'apps `group.io.github.djoko-cli.jalons`. *(choix du plan)*
- Zone privée personnalisée `Jalons`. Deux types d'enregistrement, avec leurs seuls champs certains, parce qu'un champ
  déployé en Production ne se retire plus (les phases suivantes n'en ajouteront que d'autres) :
  - `Feuille` : `format` (Int64), `instantane` (Bytes), `mac` (String), `publieLe` (Date/Time) ;
  - `Attente` : `feuille` (String, identifiant stable), `titreFeuille` (String), `question` (String),
    `depuis` (Date/Time), `mac` (String).
- Abonnement : `CKQuerySubscription(recordType: "Attente", predicate: NSPredicate(value: true), subscriptionID:
  "attentes", options: [.firesOnRecordCreation])`, `zoneID` de `Jalons`. `NotificationInfo` :
  `alertLocalizationKey = "ATTENTE_ALERTE"`, `alertLocalizationArgs = ["titreFeuille", "question"]`,
  `soundName = "default"`, `shouldSendContentAvailable = true`, `desiredKeys = ["titreFeuille", "question"]`.
  `Localizable.strings` (fr) : `"ATTENTE_ALERTE" = "Un plan t'attend — %1$@ : %2$@";` (texte de la spec § 4).
- Profil Developer ID hors du dépôt : `~/Library/Developer/Jalons/developer-id.provisionprofile` (gardé après l'essai :
  la phase 3 s'en sert). Plist de droits de l'essai en mode 600, effacé à la clôture.
- Aucun identifiant d'équipe, nom réel ou chemin absolu du dossier personnel dans un fichier versionné, un message de
  commit ou une sortie affichée : `codesign`, `security`, `xcodebuild`, `/usr/bin/log` et `devicectl` passent par
  `~/.claude/outils/masquer`.
- Toute app compilée a son icône : l'app iOS reprend `Ressources/AppIcon.icon` de Jalons (calque
  `Assets/jalon.png`, constaté le 29/11).
- Valeurs de test inventées seulement (« Feuille témoin 1 », « Question témoin 3 »).
- Outils du contrôleur et journaux : `.superpowers/sdd/2026-11-29-jalons-iphone-phase-1-essai-icloud/` de la copie
  principale (plans-djoko, règle 14), appelé ci-dessous « l'espace de l'essai » ; registre `registre.md`.
- Code jetable : pas de TDD. La preuve est la mesure, avec ses issues et ses témoins (plans-djoko, règle 17).
- **Chaque geste de Djoko s'annonce dans un message à lui** : ce qu'il fait, ce qui doit apparaître, une question à
  alternatives. Tout essai qui affiche quelque chose chez lui s'annonce avant de tourner (observation 0271).

## Points de vigilance

Les conditions qui faussent le plus sûrement un verdict, chacune relevée au journal avant les mesures :

1. **L'environnement que chaque profil autorise.** Un profil de développement iOS géré par Xcode autorise-t-il
   Production ? (supposé ; un fil du forum d'Apple, 17499, exige que le profil porte la valeur signée). Mesuré à la
   tâche 2, avant toute mesure d'échange, avec la conduite à tenir écrite d'avance.
2. **L'environnement des notifications.** Une app de développement (`aps-environment` = `development`) abonnée en
   Production reçoit-elle les push de CloudKit ? (supposé ; un fil, 820562, rapporte des abonnements muets en Production
   sous iOS 26.4, dits corrigés en 26.5). Trois issues distinguées à la tâche 5.
3. **Compte iCloud absent** sur le Mac ou l'iPhone : chaque app note `CKContainer.accountStatus()` avant tout appel.
4. **Notifications non autorisées, non enregistrées ou non présentées** : l'app note l'autorisation, l'enregistrement
   aux push et ce que `willPresent` renvoie ; Djoko dit le mode Concentration actif au début de la tâche 5.
5. **L'appareil qui écrit ne reçoit pas sa propre notification** : toute `Attente` mesurée s'écrit depuis le Mac, ou
   depuis la console CloudKit pour le départage, jamais depuis l'iPhone.
6. **Horloges** : la latence compare l'horloge du Mac à celle de l'iPhone. L'écart du Mac se relève par
   `sntp time.apple.com` ; Djoko confirme le réglage automatique de l'heure sur l'iPhone. Écart de l'iPhone supposé
   à ±1 s, négligeable devant 1 min.
7. **Deux Jalons du même identifiant** : la copie d'essai s'exécute par son binaire, se compare une fois à un lancement
   par `open -n` (témoin du mode de lancement), et se désinscrit à la fin (`lsregister -u`).

---

### Tâche 1 : gestes de Djoko dans le portail développeur

**Fichiers :** aucun dans le dépôt. Produit : `~/Library/Developer/Jalons/developer-id.provisionprofile`.

- [x] **Étape 1 : préparer l'espace de l'essai et la copie de travail.** Créer l'espace de l'essai et son registre ;
  `git -C ~/Dev/jalons check-ignore .superpowers/` puis
  `git -C ~/Dev/jalons worktree add .superpowers/wt-essai-icloud -b essai-icloud`.
- [x] **Étape 2 (Djoko) : l'identifiant d'app du Mac.** Portail → Certificates, Identifiers & Profiles → Identifiers :
  ouvrir `io.github.djoko-cli.jalons` s'il existe, sinon le créer (App ID, macOS). Cocher iCloud, mode CloudKit, et y
  associer le conteneur `iCloud.io.github.djoko-cli.jalons`, créé au besoin (Identifiers → iCloud Containers). Le profil
  Developer ID et son certificat relèvent du titulaire du compte : c'est Djoko. Question : « identifiant créé, déjà là,
  ou refusé (message ?) ».
- [x] **Étape 3 (Djoko) : le profil Developer ID.** Profiles → nouveau profil « Developer ID » pour macOS, App ID
  `io.github.djoko-cli.jalons`, certificat Developer ID Application. Si l'identifiant existait déjà et vient de
  recevoir iCloud, le profil doit être neuf (régénéré après le changement). Le télécharger et le déposer à
  `~/Library/Developer/Jalons/developer-id.provisionprofile`.
- [x] **Étape 4 : lire le profil** (commande à lancer une première fois sur le vrai profil) :
  `security cms -D -i ~/Library/Developer/Jalons/developer-id.provisionprofile | plutil -extract Entitlements json -o - - | ~/.claude/outils/masquer`,
  puis la date `ExpirationDate` du profil. Au registre :
  - `com.apple.developer.icloud-container-identifiers` contient le conteneur ;
  - `com.apple.developer.icloud-services` contient `CloudKit` ;
  - les valeurs permises de `com.apple.developer.icloud-container-environment` (mesure du supposé « une app Developer
    ID ne vise que Production ») ;
  - la date d'expiration (le profil est évalué à chaque lancement).

### Tâche 2 : l'app iOS témoin, et ce que son profil autorise

**Fichiers (copie de travail) :**
- Créer : `iPhone/project.yml`, `iPhone/Config/Signing.xcconfig` (`CODE_SIGN_STYLE = Automatic` et
  `#include? "Local.xcconfig"`, comme Platine), `iPhone/Temoin/TemoinApp.swift`, `iPhone/Temoin/Journal.swift`,
  `iPhone/Temoin/Essai.swift`, `iPhone/Temoin/fr.lproj/Localizable.strings`, `iPhone/construire.sh`.
- Créer, non versionné : `iPhone/Config/Local.xcconfig`, avec la ligne `DEVELOPMENT_TEAM` recopiée de
  `~/Dev/platine/Config/Local.xcconfig` par `sed`, jamais affichée.
- Modifier : `.gitignore` de la branche (`iPhone/Config/Local.xcconfig`, `iPhone/build/`, `iPhone/*.xcodeproj`).

**Interfaces :**
- Produit : l'app `io.github.djoko-cli.jalons.iphone` et son journal `Library/essai-icloud.log` dans le conteneur du
  groupe d'apps, lu depuis le Mac par
  `xcrun devicectl device copy from --device <udid> --domain-type appGroupDataContainer --domain-identifier group.io.github.djoko-cli.jalons --source Library/essai-icloud.log --destination <espace de l'essai>/iphone.log`
  (options constatées le 29/11 par `xcrun devicectl device copy from --help`).
- Une ligne de journal : `<heure locale ISO 8601, millisecondes> | <événement> | <détails>`.

- [x] **Étape 1 : écrire `project.yml`.** Cible iOS 27.0, identifiant ci-dessus. Icône : `../Ressources/AppIcon.icon`
  dans les `sources` de la cible et `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`, comme Platine. `info.properties` :
  `UIBackgroundModes` = [`remote-notification`], `CFBundleDevelopmentRegion` = `fr`. `entitlements` (chemin et
  `properties`, comme Platine) : `com.apple.developer.icloud-container-identifiers` = [conteneur],
  `com.apple.developer.icloud-services` = [`CloudKit`], `com.apple.developer.icloud-container-environment` =
  `Development` (Production à la tâche 3), `aps-environment` = `development`,
  `com.apple.security.application-groups` = [groupe]. Xcode crée lui-même, par `-allowProvisioningUpdates`,
  l'identifiant iOS, le groupe d'apps et leur lien au conteneur.
- [x] **Étape 2 : écrire l'app.**
  - Au lancement, dans cet ordre, chaque résultat au journal : droits signés lus dans l'app (environnement),
    `accountStatus`, `requestAuthorization([.alert, .sound, .badge])`, `registerForRemoteNotifications()`, puis
    `didRegisterForRemoteNotifications` ou son erreur. Délégué d'app par `UIApplicationDelegateAdaptor`.
  - Délégué des notifications : `willPresent` note « reçue au premier plan » avec le nom de l'enregistrement, et
    renvoie `[.banner, .list, .sound]` ; `didReceiveRemoteNotification` note « réveil ».
  - Boutons, chacun avec sa ligne de journal :
    - « État » ;
    - « Écrire des témoins » : une `Feuille` et une `Attente`, avec tous leurs champs, dans la zone `Jalons`, créée
      au besoin ;
    - « Lire les feuilles » : requête sur `Feuille`, nom et `publieLe` de chacune ;
    - « S'abonner aux attentes » : l'abonnement des contraintes, puis `fetchAllSubscriptions`, avec le code complet ;
    - « Lister les notifications livrées » : nombre et identifiants ;
    - « Effacer les notifications livrées » : `removeDeliveredNotifications(withIdentifiers:)` avec les identifiants
      listés, puis liste à nouveau.
- [x] **Étape 3 : écrire `iPhone/construire.sh`**, calqué sur `~/Dev/platine/scripts/construire.sh` : `cd` dans
  `iPhone/` ; garde de l'icône sur `../Ressources/AppIcon.icon/Assets/jalon.png` et de l'équipe ; noms du projet et du
  schéma propres à l'essai ; compilation générique ; installation par `devicectl` sur le premier iPhone joignable ;
  sorties masquées ; code de sortie de `xcodebuild` capturé avant tout filtre.
- [x] **Étape 4 (Djoko) : brancher l'iPhone.** Câble ou même Wi-Fi, iPhone déverrouillé. Question : « joignable (oui,
  non) ? », lue ensuite par `devicectl list devices` (état du tunnel, jamais le nom de l'appareil).
- [x] **Étape 5 : construire, installer, lire le profil.** `iPhone/construire.sh` : attendu `** BUILD SUCCEEDED **`
  et `App installed`. Puis lire les droits du profil de développement embarqué
  (`security cms -D -i iPhone/build/Build/Products/Debug-iphoneos/<app>/embedded.mobileprovision | plutil -extract Entitlements json -o - -`,
  masqué) et les droits signés (`codesign -d --entitlements - <app>`, masqué). Au registre : les valeurs permises de
  `com.apple.developer.icloud-container-environment`.
- [x] **Étape 6 : conduite à tenir selon le profil.** Si le profil de développement autorise Production : suite du
  plan. Sinon, arrêt, et décision de Djoko avant toute suite, parce que la spec en change (« l'app iOS s'installe
  depuis Xcode ») :
  - **A.** Une construction Ad Hoc de l'app iOS, qui vise Production. Gestes de Djoko : un certificat de distribution
    et un profil Ad Hoc.
  - **B.** Une installation par TestFlight.

  Le registre note la décision et les décisions de la spec qui en dépendent (plans-djoko, règle 18).
- [x] **Étape 7 (Djoko) : ouvrir l'app.** Depuis son icône, autoriser les notifications, puis « État ». Lecture du
  journal depuis le Mac : environnement `Development`, compte disponible, autorisation accordée, jeton enregistré.
- [x] **Étape 8 : commit sur `essai-icloud`** (branche jetable, jamais poussée).

### Tâche 3 : schéma en Development, puis déploiement en Production

- [x] **Étape 1 : témoin du lecteur.** Sur l'iPhone, « Écrire des témoins » puis « Lire les feuilles » : la feuille
  témoin revient. L'app lit donc ce qui existe, avant qu'on lui demande de lire ce qu'écrit le Mac.
- [x] **Étape 2 (Djoko) : contrôler, indexer, déployer.** Console CloudKit, conteneur, Development. Condition : la
  console liste la zone `Jalons` et les types `Feuille` (4 champs) et `Attente` (5 champs), avec les noms et les types
  des contraintes. Index `recordName` en QUERYABLE sur les deux types. Puis « Deploy Schema Changes » vers Production.
  Question : « déploiement fait, ou refusé (message ?) ».
- [x] **Étape 3 : passer l'app en Production.** `com.apple.developer.icloud-container-environment` = `Production`,
  reconstruire, réinstaller ; « État » note `Production`. Refaire l'étape 1 en Production. Attendu : la lecture rend la
  feuille écrite en Production, et pas celle de Development, ce qui témoigne que les environnements sont séparés. Cette
  écriture crée la zone `Jalons` en Production : condition des tâches 4 et 5.

### Tâche 4 : Jalons signée Developer ID écrit en Production (critères 1 et 2)

**Fichiers (copie de travail, jetables) :** créer `Sources/Jalons/EssaiICloud.swift` ; modifier
`Sources/Jalons/LaunchOptions.swift` (option `-essaiICloud <action> <journal>`, actions `etat`, `ecrire-feuille`,
`ecrire-attente <n>`, `lire`, `effacer-temoins`) et `Sources/Jalons/JalonsApp.swift` (l'option exécute l'action, écrit
le journal, puis quitte, comme `-quitAfterSnapshot`). Espace de l'essai : `signer-essai.sh`.

- [x] **Étape 1 : écrire l'option.** Mêmes enregistrements et même format de journal que l'app iOS. `etat` note
  l'environnement des droits signés et `accountStatus`. `ecrire-attente <n>` écrit une `Attente` dont la `question`
  vaut « Question témoin <n> » et le `titreFeuille` « Feuille témoin 1 », et note l'heure de l'accusé du serveur.
- [x] **Étape 2 : écrire `signer-essai.sh`.** L'app n'embarque ni framework, ni assistant, ni extension (constaté le
  29/11 sur la 0.4.0) : on ne signe que l'app.
  1. `scripts/build-app.sh --sortie ~/Library/Caches/jalons-build/essai-icloud` (signature ad hoc) ;
  2. copier le profil dans `Contents/embedded.provisionprofile` ;
  3. écrire le plist de droits (mode 600), avec les seules clés du profil dont l'app se sert, valeurs recopiées du
     profil : `com.apple.application-identifier`, `com.apple.developer.team-identifier`,
     `com.apple.developer.icloud-container-identifiers` (le tableau du profil, tel quel),
     `com.apple.developer.icloud-services` = [`CloudKit`], `com.apple.developer.icloud-container-environment` =
     `Production` ;
  4. `codesign --force --options runtime --timestamp --entitlements <plist> --sign "Developer ID Application" <app>` ;
  5. `codesign --verify --strict <app>`. Comparer les noms des clés signées à ceux du profil : aucune clé signée hors du
     profil (listes de noms seulement, valeurs masquées).

  Écart avec le réel, à écrire au registre (plans-djoko, règle 9) : copie non notarisée. La phase 3 refait la preuve
  avec la notarisation.
- [x] **Étape 3 : témoin du mode de lancement.** Lancer `etat` par le binaire
  (`…/Jalons.app/Contents/MacOS/Jalons -essaiICloud etat <journal>`), puis une fois par
  `open -n …/Jalons.app --args -essaiICloud etat <journal-2>`. Les deux journaux doivent dire la même chose, sinon le
  mode de lancement entre dans le verdict.
- [x] **Étape 4 : mesurer le critère 1.** `ecrire-feuille`, puis `lire`. Issues :
  - **(a) écrit et relu** : critère 1 tenu ;
  - **(b) refus de signature ou de droits au lancement** : lire `/usr/bin/log show --last 5m --predicate 'process ==
    "amfid" OR process == "taskgated"'`, masqué. Une erreur -67050 sur les droits iCloud a été rapportée une fois
    (forum) ;
  - **(c) erreur CloudKit** : code complet au journal.

  Pour (b) et (c), rien n'est conclu avant d'avoir relevé les conditions (compte, environnement, profil, expiration).
- [x] **Étape 5 : critère 2.** Sur l'iPhone, « Lire les feuilles » : la feuille du Mac apparaît, avec son `publieLe`.
  Témoin : la feuille d'essai de l'iPhone en Production apparaît aussi, donc le lecteur marche même si le Mac échoue.

### Tâche 5 : notifications d'attente (critère 3)

- [x] **Étape 1 : s'abonner.** « S'abonner aux attentes » : le journal note le succès ou le code complet, puis la liste
  des abonnements. Trois issues, chacune au registre :
  1. abonnement refusé ;
  2. abonnement créé mais aucune notification ;
  3. notification livrée.
- [x] **Étape 2 (Djoko) : conditions.** Mode Concentration coupé, son activé, réglage automatique de l'heure actif, app
  au premier plan. Question : « Concentration actif, heure automatique (oui, non pour chacun) ? ».
- [x] **Étape 3 : dix essais au premier plan.** Le Mac écrit `ecrire-attente 1` à `10`, à 90 s d'intervalle.
  L'iPhone note « reçue au premier plan ». Latence = heure de réception moins heure de l'accusé du serveur. Témoin
  négatif : une fenêtre de 90 s sans écriture, où rien ne doit arriver.
- [x] **Étape 4 : trois essais app fermée, téléphone verrouillé.** Annoncer chaque écriture à Djoko ; question à
  alternatives : « la notification est arrivée en moins d'une minute, plus tard, ou pas du tout ? ». Ici, c'est la
  réponse de Djoko qui fait la mesure ; le témoin est un passage annoncé sans écriture.
- [-] **Étape 5 : départage, seulement si l'issue 2 tombe en Production.** Djoko crée une `Attente` à la main dans la
  console CloudKit (Data → Production, puis Development avec l'app repassée en Development). La console n'est pas
  l'iPhone, donc la notification doit lui revenir. On sépare ainsi « Production muet pour une app de développement »
  de « abonnement mal construit ». *(Sans objet le 02/12/2026 : l'issue 2 n'est pas tombée.)*
- [x] **Étape 6 : verdict.** Critère tenu si la latence est au plus de 60 s pour 9 essais sur 10 au premier plan, et
  si les trois essais app fermée arrivent. Sinon, la spec prévoit de passer par des push APNs envoyées par le Mac
  (spec, phase 1, critère 3).

### Tâche 6 : effacement d'une notification livrée (critère 4)

- [x] **Étape 1 (Djoko) : compter avant d'ouvrir l'app.** Question : « combien de notifications de Jalons au centre de
  notifications ? ». Attendu : au moins les trois de la tâche 5, étape 4.
- [x] **Étape 2 :** ouvrir l'app, « Lister les notifications livrées ». Attendu : le même nombre, avec les identifiants.
  Si la liste est vide alors que Djoko les voit : issue « invisibles pour l'app ».
- [x] **Étape 3 :** « Effacer les notifications livrées », puis question à Djoko : « le centre de notifications est-il
  vide de Jalons (oui, non, en partie) ? ». Une nouvelle liste rend 0.

### Tâche 7 : verdicts, report dans la spec, clôture

- [ ] **Étape 1 : registre.** Pour chaque critère, l'issue (tenu, échoué, non mesuré) et ses mesures, avec les lignes de
  journal qui les portent. Ranger `mac.log` et `iphone.log` dans l'espace de l'essai.
- [ ] **Étape 2 : spec.** Dans « Risques », passer chaque supposé mesuré en « constaté (phase 1, date) » ou en
  « démenti ». Pour tout fait démenti, lister au registre les décisions de la spec qui le supposaient, avec pour chacune
  « tient, change, ou essai à prévoir » (plans-djoko, règle 18), et le dire à Djoko.
- [ ] **Étape 3 : nettoyer iCloud.** `-essaiICloud effacer-temoins` (enregistrements témoins du Mac et de l'iPhone) ;
  l'app retire l'abonnement `attentes`. Le schéma déployé reste, c'est voulu.
- [ ] **Étape 4 : clôture** (plans-djoko, règle 20) :
  1. si les critères 1 et 2 tiennent, cocher la phase 1 de la feuille de route de la spec ; contrôle Jalons
     (`-specPath … -snapshotDir … -quitAfterSnapshot -noWatch`, puis lire `frise.png`, non vide) ;
  2. inventaire de l'arbre ignoré de la copie (`git status --porcelain --ignored`) ; copie sans écraser vers l'espace
     de l'essai (`cp -pn`), prouvée par `diff -rq` au code 0 ;
  3. soumettre à Djoko, dans une même question, la suite de la branche `essai-icloud` (gardée pour les phases 3 et 4,
     ou supprimée) et le commit de la spec ;
  4. `lsregister -u ~/Library/Caches/jalons-build/essai-icloud/Jalons.app` ; effacer le plist de droits de l'essai ;
     garder le profil Developer ID.
