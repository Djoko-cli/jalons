# Jalons sur l'iPhone, phase 6a : l'Activité en direct — plan

> **Pour les agents :** sous-skill requise : superpowers:subagent-driven-development (recommandée) ou
> superpowers:executing-plans. Les étapes se cochent (`- [ ]`). Les titres sont en `### Tâche N` : l'extracteur de fiches
> de subagent-driven-development ne les reconnaît pas. La fiche d'un implémenteur est donc la section de sa tâche
> recopiée telle quelle, suivie des sections « Contraintes globales » et « Points de relecture » (plans-djoko, règle 8).

**But :** Djoko choisit un plan dans la frise de l'iPhone et le suit sur l'écran verrouillé et dans la Dynamic Island :
« Phase 6 · plan 6a · tâche 5 sur 9 », tenu à jour par des push que la Jalons du Mac envoie. L'Activité est une option,
coupée par défaut. Elle dit « t'attend » dès que le plan attend Djoko, et finit d'elle-même : plan fini, attente de plus
de 2 min, ou 7 h 50.

**Architecture :**

- `Sources/JalonsSnapshot/` reçoit le contrat : `EtatSuivi` (l'état de contenu de l'Activité, encodé par le Mac et décodé
  par iOS), `DemandeSuivi` (ce que l'iPhone dépose dans iCloud) et les noms de l'enregistrement `Suivi`.
- `Sources/JalonsCore/` reçoit ce qui se décide, testé par `swift test` sur le Mac :
  - `Suivi` : l'état d'un plan tiré d'un instantané, sa ligne, l'âge de son attente ;
  - `DecideurSuivi` : quand envoyer, quoi, avec quelle priorité, et quand réévaluer ;
  - `ChargeActivite` : le corps et les en-têtes d'une push ;
  - `ReponseAPNs` : le classement des réponses d'APNs.
- `Sources/Jalons/` (le Mac) reçoit la clé (`CleAPNs`), l'équipe lue dans la signature (`EquipeSignature`), le jeton
  d'authentification (`JetonFournisseur`, JWT ES256 par CryptoKit), l'envoi (`ClientAPNs`, URLSession en HTTP/2) et le
  suivi lui-même (`SuiviEnDirect` : relecture de la demande, décision, envoi, journal, ligne du menu).
- `Sources/JalonsLecture/` reçoit le dépôt et le retrait de la demande (`DepotZone`, à part de `SourceZone`), les plans
  suivables d'une frise et les règles de réconciliation de l'app.
- `iPhone/` reçoit `PartageActivite/` (attributs et vues, compilés dans l'app et l'extension des widgets),
  `ModeleActivite` (ActivityKit : démarrer, arrêter, jeton, fin), le réglage, le menu de la frise, l'Activité des
  captures (`FixtureActivite`) et le widget `ActiviteJalons` dans le faisceau des widgets.
- Aucune version n'est publiée dans ce plan. Le banc tourne sur une candidate notarisée, locale (Tâche 9).

**Pile :** Swift 6.4.2 (outils du paquet 6.0), Xcode 27.2 (27B52, SDK iOS 27.2), XcodeGen 2.46.0, SwiftUI, ActivityKit,
WidgetKit, CloudKit, CryptoKit, Security, URLSession, Swift Testing ; iOS 27.0 au minimum. Vérifié le 08/12/2026 par
`swift --version`, `xcodebuild -version`, `xcrun --sdk iphoneos --show-sdk-version` et `xcodegen --version`. iPhone de
Djoko : iOS 27.2.1, appairé (`devicectl`, lu champ par champ). `idevicesyslog` : `/opt/homebrew/bin`.

**Spec :** `docs/superpowers/specs/2026-11-29-jalons-iphone-design.md` : « Buts » 5, « Anti-buts », « Propriétés
perçues », § 6 et 7, « Risques ». Le commit de ce plan y reporte les décisions D1 à D4, D8 et D9, les choix V1 à V7,
l'enregistrement `Suivi` et les faits relevés le 08/12.

**Validation :** validé par Djoko le 08/12/2026 : exécution en sous-agents ; Sonnet pour chaque tâche et sa relecture,
Opus pour la relecture de la Tâche 4 et la relecture finale (Tâche 8).

**Espace du plan :** `~/Dev/jalons/.superpowers/sdd/2026-12-08-jalons-iphone-phase-6a-activite-en-direct/`, ignoré par
git. Il porte le registre, les journaux, les outils du contrôleur et les vérifications du rédacteur (`verifications/`) :
chaque valeur marquée « vérifié le 08/12 » y a sa commande et sa sortie. Le plan 6b s'en sert aussi : l'espace se garde
jusqu'à la clôture de 6b.

- `verifications/base-main-867ca37.suivi` : la suite de référence sur `main` à `867ca37` (08/12, 18 h 25, heure de son
  journal) ; `base-main.suivi`, la même à `12febf4`, avant les trois commits de la capture de la frise entière.
- `verifications/apple/` : les pages d'Apple lues le 08/12 (extracteur `outils/page-apple.py`).
- `verifications/sondes-apns.txt` : les sondes du rédacteur (signature, clé, JWT, réponse réelle d'APNs, présence, SDK).
  L'équipe et la clé de la sonde y sont inventées (`ABCDE12345`, clé générée par openssl).
- `outils/releve-plantages.sh` : relevé des rapports de plantage de l'iPhone, lancé le 08/12 (475 rapports listés, un
  seul de Jalons : `JalonsiPhone-2026-12-07-160715.ips`, retiré).
- `relecture-plans/` : la fiche et le rapport de la relecture Opus des plans 6a et 6b (08/12 : 0 critique, 17
  importants, 27 mineurs, tous repris dans cette version ; 3,09 M de jetons mesurés pour 3,38 à 3,78 M estimés).

## Décisions de Djoko (08/12/2026)

- **D1, la clé APNs.** Une clé neuve, propre à Jalons : limitée au bac à sable (Sandbox) et au sujet de l'app de
  l'iPhone (`io.github.djoko-cli.jalons.iphone`). La clé du relais de Platine n'est pas employée.
- **D2, les attentes qui comptent.** Celles du plan suivi seulement (`PlanSnapshot.waits`). L'attente d'une autre session
  du même dépôt, rangée sans plan précis, ou celle d'un autre plan, ne touche pas l'Activité ; sa notification arrive
  selon la règle du volume (plan 6b).
- **D3, la disparition.** À sa fin, l'Activité quitte la Dynamic Island aussitôt et reste 15 min sur l'écran verrouillé.
  Le Mac la termine lui-même à 7 h 50, avec la même règle, au lieu des 4 h qu'iOS laisse après sa limite de 8 h.
  Un nouveau suivi retire aussitôt (retrait immédiat) toutes les autres tuiles, vivantes ou finies d'un suivi précédent :
  la tuile finie ne reste pas 15 min au-dessus de la nouvelle *(décision de Djoko, 10/12/2026)*.
- **D4, le périmètre.** La phase 6 prend aussi le volume des notifications, les mineurs reportés et la version unique :
  ce sont l'objet du plan 6b, qui suit celui-ci dans la même session.
- **D8, les priorités.** Priorité 10 (immédiate, dans le budget d'Apple) pour un changement de tâche, de phase ou d'étape
  et pour toute fin ; priorité 5 (hors budget) quand seules les cases cochées changent, et pour le battement de 20 min.
  Le budget se mesure au banc sur une rafale de cases.
- **D9, l'attente.** Dès que le plan suivi attend Djoko (une question, ou un compte rendu à relire), l'Activité dit
  « t'attend ». Réglée en moins de 2 min, le suivi reprend ; au-delà, l'Activité se termine (D3). La règle du volume
  (6b) ne notifie pas une attente de moins de 2 min : l'Activité ne finit donc jamais avant que la notification puisse
  prendre le relais. Les 2 min comptent depuis le plus tardif de la naissance de l'attente et du début du suivi : suivre un
  plan qui attend déjà depuis longtemps laisse 2 min avant la fin *(décision de Djoko, 10/12/2026)*.

## Faits relevés (08/12/2026)

Pages d'Apple lues en JSON, textes dans `verifications/apple/` :

- **Push d'ActivityKit** (« Starting and updating Live Activities with ActivityKit push notifications ») :
  - en-têtes `apns-push-type: liveactivity`, `apns-topic: <identifiant>.push-type.liveactivity`, `apns-priority` 5 ou
    10 ;
  - `aps` : `timestamp` (secondes depuis 1970), `event` (`update`, `end`), `content-state`, `stale-date`,
    `dismissal-date` (une date passée retire l'Activité aussitôt de l'écran verrouillé ; sinon dans les 4 h) ;
  - le système décode `content-state` avec les stratégies par défaut : aucune stratégie particulière à l'encodage ;
  - la priorité 10 compte dans un budget horaire, dont Apple ne publie aucun chiffre ; la priorité 5 n'y compte pas et
    arrive « selon l'énergie » de l'appareil ;
  - une push arrivée après la fin de l'Activité est ignorée ; le jeton de l'Activité peut changer en cours de route ;
    Apple conseille de mettre aussi l'Activité à jour par l'app.
- **Activités en direct** (« Displaying live data with Live Activities ») : 8 h au plus, puis la Dynamic Island se vide
  aussitôt et l'écran verrouillé la garde jusqu'à 4 h ; données statiques et dynamiques : 4 Ko au plus ensemble ;
  démarrage par l'app au premier plan ; `NSSupportsLiveActivities` dans l'`Info.plist` de l'app ; `isStale` après
  `staleDate`.
- **Jeton d'authentification** (« Establishing a token-based connection to APNs ») : JWT ES256, `kid` (identifiant de
  la clé, 10 caractères), `iss` (équipe, 10 caractères), `iat` ; renouvelé au plus une fois toutes les 20 min et au moins
  une fois par heure. Clés d'équipe limitées à un environnement (deux au plus par environnement), ou clés propres à un
  sujet (200 au plus par environnement, 400 sujets par clé).
- **Réponses d'APNs** : 400 `BadDeviceToken` (jeton invalide ou d'un autre environnement), `DeviceTokenNotForTopic`,
  `TopicDisallowed`, `BadTopic` ; 403 `ExpiredProviderToken`, `InvalidProviderToken`, `BadEnvironmentKeyIdInToken`,
  `UnrelatedKeyIdInToken` ; 410 `Unregistered`, `ExpiredToken` ; 413 `PayloadTooLarge` ; 429 `TooManyRequests`,
  `TooManyProviderTokenUpdates` ; 5xx à réessayer après 15 min. Corps limité à 4 096 octets. `apns-expiration` : APNs
  garde la push jusqu'à cette date si l'appareil est injoignable.

**Supposé, à constater à la Tâche 1** : qu'une clé restreinte au sujet `io.github.djoko-cli.jalons.iphone` couvre le
sujet `….push-type.liveactivity` (aucune page ne le dit) ; qu'une fin envoyée par push vide la Dynamic Island aussitôt
(la page le dit pour la limite de 8 h) ; qu'une priorité 5 arrive écran verrouillé. La réponse 400 `BadDeviceToken` à un
faux jeton (E0) n'est qu'un essai de fumée : Apple ne documente pas l'ordre de ses contrôles.

Sondes du rédacteur, vérifiées le 08/12 (`verifications/sondes-apns.txt`) :

- L'équipe se lit dans la signature de la Jalons installée (`SecStaticCodeCreateWithPath`,
  `SecCodeCopySigningInformation`, `kSecCodeInfoTeamIdentifier`) : 10 caractères `[A-Z0-9]`, jamais affichés.
- CryptoKit lit une clé P-256 au format PKCS#8 (`-----BEGIN PRIVATE KEY-----`, la forme d'un `.p8`) par
  `P256.Signing.PrivateKey(pemRepresentation:)` ; sa signature ES256 brute fait 64 octets et se vérifie.
- Une requête URLSession vers `api.sandbox.push.apple.com`, JWT d'une clé inventée : protocole `h2`, statut 403, corps
  `{"reason":"InvalidProviderToken"}`, en-tête `apns-id`.
- SDK iOS 27.2 : `request(attributes:…)`, `pushTokenUpdates`, `activityStateUpdates`, `activityEnablementUpdates`,
  `areActivitiesEnabled`, `ActivityContent`, `ActivityConfiguration`, `DynamicIsland` et `isStale` présents.

L'existant (conception-djoko, règle 1) :

- **Platine** (`~/Dev/platine`, spec `docs/specs/2026-10-31-push-nowplaying.md`, `relais/apns.go`) envoie déjà des push
  par APNs. Il en vient trois acquis :
  - un JWT renouvelé toutes les 50 min ;
  - l'erreur de transport réduite à sa cause, car l'adresse cite le jeton ;
  - un essai témoin à la main avant tout relais.
  Platine a aussi constaté qu'une date en texte ISO 8601 fait rejeter la charge : l'état de l'Activité ne porte donc que
  des nombres et des textes.
- La lecture de l'iPhone compte un enregistrement d'un type inconnu dans `ignores`, sans échec
  (`CloudKitSourceZone.changements`) ; le Mac ne fait entrer dans son miroir aucun enregistrement sans genre connu
  (`ICloudPublisher.ingest`). Un enregistrement `Suivi` dans la zone `Jalons` ne trouble donc ni l'app installée, ni les
  widgets, ni l'extension de notification, ni la Jalons 0.6.0 installée. Le relevé `-releveICloud` le range en
  « Autre », sans écart compté.

## Choix du constructeur

### Ce que Djoko voit (validé avec le plan ; maquette montrée le 08/12)

- **V1, le réglage.** Dans Réglages, une section « Activité en direct » : l'interrupteur « Suivre un plan en direct »,
  coupé par défaut. Pied : « Le plan choisi s'affiche sur l'écran verrouillé et dans la Dynamic Island, 7 h 50 au plus.
  Il se choisit dans sa frise. » Lignes d'état, seulement quand il y a lieu :
  - « Activités en direct refusées : autorise-les dans les Réglages de l'iPhone », avec « Ouvrir les Réglages » ;
  - « Suivi en cours : Plan 6a — <titre> », avec « Arrêter le suivi ».
  Couper l'interrupteur termine l'Activité aussitôt et retire la demande.
- **V2, le choix du plan.** Interrupteur actif, la frise porte en haut à droite un bouton (`dot.radiowaves.left.and.right`,
  « Suivre en direct ») qui ouvre un menu : un élément par plan non fini de la feuille, dans l'ordre des phases (« Plan
  6a — Activité en direct » ; « Phase 6 — <titre> » quand le nom du plan n'a pas de lettre) ; s'il y a un suivi en cours
  sur cette feuille, « Arrêter le suivi ». Un nouveau suivi remplace l'ancien, même d'un plan à l'autre sans arrêt
  entre deux : une seule Activité à la fois. Un « Suivre » qui échoue (plan introuvable dans l'état publié par le Mac,
  ou Activité refusée par iOS) ouvre une alerte dans la frise, titrée « Le suivi n'a pas pu démarrer », avec la raison en
  quelques mots ; pour le refus d'iOS : l'Activité en direct a été refusée et s'autorise dans les Réglages de l'iPhone
  *(décision de Djoko, 10/12/2026)*.
- **V3, le contenu.** Écran verrouillé : l'anneau du plan (part de ses cases cochées), le titre de la feuille, « Phase 6
  · plan 6a · tâche 5 sur 9 », le titre de la tâche en cours (80 caractères et 240 octets au plus) et « Mac à 16:05 ».
  Dynamic Island : compacte, l'anneau à gauche et « 5/9 » à droite, précédé du triangle d'avertissement quand l'état est ancien ; minimale, l'anneau, remplacé par le triangle quand l'état est ancien ; dépliée, l'anneau et « 6a »,
  « Phase 6 · plan 6a », « 5/9 », puis le titre de la tâche et l'heure. Un plan sans tâche dit « 12 cases sur 40 ».
  Toucher l'Activité ouvre la frise de sa feuille (`jalons://feuille/<nom>?source=activite`).
- **V4, l'attente et les fins (D9).** Pendant une attente : la main violette et « Plan 6a t'attend » à la place de la
  ligne, la tâche en dessous. Fins : « Plan 6a fini » avec la coche verte ; « Plan 6a t'attend » avec la main violette,
  après 2 min d'attente ; « Plan introuvable sur le Mac » avec le triangle orange ; « Suivi arrêté après 7 h 50 ». Sans
  lettre de plan : « Phase 1 : plan fini », « Phase 1 : le plan t'attend ». Toutes les fins restent 15 min sur l'écran
  verrouillé (D3).
- **V5, l'heure ancienne.** Une heure après le dernier envoi du Mac, « Mac à 14:05 » passe à l'orange, avec le
  triangle : l'Activité ne montre jamais un état ancien sans le dire.
- **V6, le Mac.** Le menu de la Jalons du Mac porte une ligne « Activité en direct : … » seulement quand une demande
  existe et que l'envoi est empêché : « clé APNs absente », « clé APNs aux droits trop ouverts (600 ou 400 attendus) »,
  « clé APNs illisible », « plusieurs clés APNs, une seule attendue », « Jalons n'est pas signée », « Apple refuse la
  clé », « Apple refuse l'envoi » (un refus définitif d'APNs : la ligne dure autant que l'arrêt de ce jeton, un jeton
  mort n'en pose pas), « envoi en échec depuis 16:05 » (un autre jour que celui de l'échec : « depuis 4 déc. à 16:05 »).
  Pas de triangle dans la barre des menus.
- **V7, les noms.** L'Activité s'appelle « Jalons » ; le journal de l'app et celui du Mac écrivent `activite`.

### Ce que Djoko ne voit pas (pris par le constructeur, observation 0281)

- **I1, l'enregistrement.** Type `Suivi`, un seul enregistrement, nommé `suivi`, dans la zone `Jalons`. Champs :
  - `jeton` (String, hexadécimal minuscule) ;
  - `feuille` (String, nom d'enregistrement `feuille-…`) ;
  - `mac` (String, le Mac qui publie la feuille, lu dans `FeuilleLue.mac`) ;
  - `plan` (String, nom du fichier du plan) ;
  - `debut` (Date/Time) ;
  - `environnement` (String : `development` ou `production`) ;
  - `activite` (String, identifiant de l'Activité).
  L'iPhone l'écrit et l'efface ; le Mac le lit, et ignore une demande qui vise un autre Mac. Le type naît en Development
  (Tâche 1), puis Djoko le déploie.
- **I2, la relecture par le Mac.** `SuiviEnDirect` relit `suivi` par son identifiant (`CKDatabase.record(for:)`) au
  départ puis toutes les 60 s (la « relecture »). Une entrée qui change déclenche une évaluation 10 s plus tard, comme la
  publication. Une minuterie la déclenche aussi à `DecideurSuivi.prochainInstant` : attente de 2 min, 7 h 50, battement.
- **I3, les envois (D8).** Priorité 10 à chaque changement de tâche, de phase ou d'étape et à chaque fin ; priorité 5
  quand seules les cases changent, et toutes les 20 min sans changement (le « battement » : l'heure avance,
  `stale-date` aussi). `stale-date` : envoi + 1 h. `apns-expiration` : la `stale-date` pour un `update` ; `debut` + 8 h
  pour une fin, que APNs garde ainsi tant que l'Activité peut vivre. `dismissal-date` d'une fin : envoi + 15 min.
- **I4, l'état initial et la fin locale.** L'app démarre l'Activité avec l'état que la même fonction (`Suivi.etat`) tire
  de l'instantané publié, à l'heure de sa publication, et un `staleDate` d'une heure après. Quand l'app tourne, elle
  termine elle-même (retrait de 15 min) une Activité dont l'état tiré du dernier instantané est une fin, ou dont `debut`
  + 7 h 50 est passé : une push de fin perdue ne la laisse pas traîner. L'iPhone ne décide toujours rien : il applique
  l'état publié par le Mac.
- **I5, la clé et l'équipe.** `~/Library/Application Support/Jalons/APNs/AuthKey_<10 caractères>.p8`, dossier 700,
  fichier 600 ou 400, propriétaire l'utilisateur. Jalons refuse toute autre forme (V6). L'identifiant de la clé vient du
  nom du fichier, l'équipe de la signature de Jalons : aucun des deux n'est écrit ailleurs. `CleAPNs` ne se montre ni
  par `description` ni par `dump`.
- **I6, le JWT.** Réutilisé 50 min, puis refait ; après `ExpiredProviderToken`, refait à la prochaine push, jamais moins
  de 20 min après le précédent.
- **I7, le transport.** URLSession éphémère, délai 15 s, refaite quand la clé change (une connexion HTTP/2 reste liée à
  la clé de sa première push). Une erreur de transport se réduit à son code `URLError` : le chemin de l'URL porte le
  jeton. Un jeton qui n'est pas hexadécimal n'est jamais envoyé.
- **I8, la réconciliation.** Au lancement et à chaque passage au premier plan, l'app accorde ce qui tourne au réglage :
  au plus une Activité ; une Activité qui a un jeton redépose sa demande (une écriture idempotente) ; sans Activité, la
  demande déposée se retire. Ce qu'elle a déposé se garde dans le groupe d'apps : l'identifiant de l'Activité seul,
  jamais le jeton. La fin d'une Activité ne retire la demande que si aucune autre Activité ne tourne : la fin de
  l'ancienne ne peut pas effacer la demande de la nouvelle.
- **I9, la candidate du banc.** La Tâche 9 monte `VERSION` à 0.7.0 dans la branche et construit une candidate notarisée,
  rangée en `build/publication/0.7.0-candidate-1`, installée à la place de la 0.6.0 mise de côté. Rien ne part sur
  GitHub.

## Contraintes globales

Elles reprennent la liste du plan de la phase 5 par différence (plans-djoko, règle 16). Les retraits sont justifiés en fin
de liste.

- Jalons du Mac : elle n'écrit rien dans les dépôts ni dans le dossier de l'app Claude ; elle écrit seulement dans la
  zone iCloud `Jalons`, dans son journal et dans son verrou. Elle relit l'enregistrement `suivi` et envoie des push à APNs.
  L'app iOS écrit et efface le seul enregistrement `suivi`, plus les deux abonnements, le cache partagé et son journal ;
  les deux extensions restent en lecture seule. *(changée)*
- « Rien ne t'attend » ne s'affiche jamais sur une lecture incomplète des fiches. Sur l'iPhone, une feuille dont
  l'instantané dit `sessions` = `incomplete` montre « État des sessions illisible » dans l'app et « Sessions : état
  inconnu » dans les widgets. L'Activité, elle, ne dit rien des attentes inconnues : elle montre l'avancement, et la frise
  dit l'inconnu. Une lecture d'iCloud en échec ne vide jamais un écran ni un widget, et ne retire aucune notification.
  *(complétée)*
- Canaux : violet pour une attente (le seul canal libre), orange pour les avertissements seulement, vert pour fait,
  accent pour en cours, gris pour à venir ou reporté (§ 2), par la table de `JalonsSignes` des deux côtés, Activité
  comprise. Une publication ancienne, « iCloud injoignable » et une Activité ancienne sont des avertissements. L'accent
  est celui du système. Sur l'écran verrouillé, monochrome, l'attente passe par la main et l'avertissement par le
  triangle, jamais par la seule couleur. *(complétée)*
- Imports *(changée)* :
  - `JalonsSnapshot` : Foundation seul ;
  - `JalonsCore` : inchangés (Foundation, PlanParsing, CoreGraphics, UniformTypeIdentifiers, JalonsSnapshot) ;
  - `JalonsSignes` : SwiftUI, JalonsCore, JalonsSnapshot ;
  - `JalonsLecture` : Foundation, Observation, CloudKit, JalonsCore, JalonsSnapshot ; ni UserNotifications, ni WidgetKit,
    ni ActivityKit, qui ne vivent que dans les cibles de l'iPhone ;
  - ni UIKit ni AppKit dans les modules partagés ; Security et CryptoKit ne vivent que dans la cible de l'app du Mac.
- Tests, README et captures n'emploient que des valeurs inventées. Le dépôt est public : aucun chemin vers un dossier
  personnel, aucun nom réel, aucune question réelle, aucun identifiant d'équipe, aucun nom ni identifiant d'appareil. La
  charge d'une notification réelle ne s'enregistre que par ses clés, jamais ses valeurs. Une clé APNs, son identifiant,
  un jeton de push et un JWT n'entrent dans aucun fichier du dépôt, aucun journal, aucune capture, aucun message de
  commit. Une clé de test se génère dans le test lui-même (`P256.Signing.PrivateKey()`). *(complétée)*
- Schéma CloudKit de Production, nommé dans `CloudSchema` *(changée)* :
  - conteneur `iCloud.io.github.djoko-cli.jalons`, zone `Jalons` ;
  - `Feuille` : `format` (Int64), `instantane` (Bytes), `mac` (String), `publieLe` (Date/Time) ;
  - `Attente` : `feuille`, `titreFeuille`, `question` (String), `depuis` (Date/Time), `mac` (String) ;
  - `Suivi` : `jeton`, `feuille`, `mac`, `plan`, `environnement`, `activite` (String), `debut` (Date/Time) ; né en
    Development à la Tâche 1, déployé par Djoko ;
  - un champ s'ajoute en Production, jamais ne s'en retire.
- Les sorties de `xcodebuild`, `codesign`, `security`, `idevicesyslog` et `/usr/bin/log` passent par
  `~/.claude/outils/masquer`, qui se place après toute coupe de ligne, jamais avant (observation 0389). Celle de
  `devicectl` se lit en JSON, champ par champ : jamais le nom ni l'identifiant d'un appareil dans un affichage ou un
  journal. Un onglet du Terminal qui suit un journal passe par un filtre en liste blanche essayé sur chaque forme de
  ligne (observations 0323 et 0392). Le flux brut d'`idevicesyslog` ne s'écrit jamais sur le disque sans son filtre.
  *(complétée)*
- Un `CKContainer` créé dans un processus sans droits iCloud fait planter le processus (vérifié le 03/12, code 133). Les
  tests emploient `CKRecord`, `CKRecord.ID`, `CKRecordZone.ID`, `CKRecordZoneSubscription`, `CKQuerySubscription`,
  `CKNotification(fromRemoteNotificationDictionary:)` et `CKError(code, userInfo:)`, jamais `CKContainer`. Sur le Mac,
  `SuiviEnDirect` reçoit le magasin que `PublicationSetup` ne crée qu'après le contrôle des droits. L'app iOS ne crée un
  `CKContainer` qu'en marche normale, jamais en mode `-fixture`. *(complétée)*
- L'instantané ne porte que des chemins relatifs au dossier personnel. L'app iOS n'affiche jamais une clé de feuille. Ses
  journaux, et les lignes `activite` du journal du Mac, ne portent ni titre, ni question, ni chemin, ni nom de plan, ni
  jeton, ni JWT : des comptes, des durées, des noms d'enregistrements, des codes et des raisons d'APNs. *(complétée)*
- Dates de l'instantané en ISO 8601, arrondies à la seconde ; clés JSON triées. `EtatSuivi` ne porte aucune `Date` :
  l'heure du calcul y est un `Double` de secondes depuis 1970 (`calculeLe`), encodé et décodé sans stratégie. Heures
  affichées en fr_FR (`.dateTime.hour().minute()` : « 16:05 » ; un autre jour, « 4 déc. à 16:05 »), fuseau en paramètre
  (défaut `.current`). Les tests fixent la date et le fuseau `Asia/Tokyo`. *(complétée)*
- Aucun verrou de fichier (`flock`, `lockf`, `NSLock` sur fichier, base SQLite) dans le conteneur du groupe d'apps.
  *(inchangée)*
- L'extension de notification rend toujours un contenu, une seule fois. Le fournisseur de widgets rend toujours une
  frise. *(inchangée)*
- Vérification de chaque tâche, toutes vertes à la fin de la tâche *(changée)* :
  - `swift test` : au départ 636 tests en six bilans (10, 7, 14, 147, 344 et 114 : PlanParsing, JalonsSnapshot,
    JalonsSignes, JalonsLecture, JalonsCore, JalonsApp), vérifié le 08/12 sur `main` à `867ca37` ; toujours six bilans ;
  - `env -i PATH=/usr/bin:/bin HOME="$HOME" python3 -m unittest discover -s scripts/tests -p 'test_*.py'` : 102 tests,
    vérifié le 08/12 ;
  - `iPhone/verifier.sh` : attendu `** BUILD SUCCEEDED **` et code 0, vérifié le 08/12 sur `main`.
- La première compilation d'une copie neuve dure plus longtemps. Chez un agent, une commande qui peut dépasser 180 s se
  lance détachée, avec son code de fin dans un journal (plans-djoko, règle 11). Le motif guetté de la ligne de fin
  s'écrit sans crochet : `fin du travail, code 0`. *(inchangée)*
- Un passage de `swift test` se juge sur ses bilans par cible : une ligne « Test run with N tests » par cible. Une cible
  absente du bilan est un plantage, pas un succès (observation 0166). *(inchangée)*
- Chaque commande Bash d'un agent porte une `description` courte en français. *(inchangée)*
- Dans chaque tâche, les tests se commitent d'abord, avec les signatures vides qui les font compiler : à ce commit, la
  suite compile et les tests neufs sont rouges. Ces tests n'accèdent à aucun élément sans garde : un rouge échoue, il ne
  plante pas. Le commit rouge se juge sur son bilan, chaque cible présente (observation 0330). *(inchangée)*
- Une mutation se pose sur un fichier commité et se prouve posée (`git diff` non vide), puis se défait par
  `git checkout -- <fichier>`. La table d'une tâche a une ligne par exigence écrite ; un mutant ne compte que s'il est tué
  par l'assertion de cette exigence, citée dans son journal (observation 0333). *(inchangée)*
- Une exigence ajoutée à un protocole ou un cas ajouté à une énumération se suit chez tous ses conformes et tous ses
  `switch` exhaustifs, cibles de l'iPhone comprises : `git grep -n -E ': *(any )?<Proto>( |,|\{)|case \.<cas>'`
  (observation 0290). Une absence affirmée dans un test ou un journal a son témoin positif (observation 0284). *(nouvelle)*
- Le simulateur est une ressource partagée : `captures.sh` et le banc d'hôte de la Tâche 7 refusent de partir si un
  simulateur est déjà démarré. Une relecture qui tourne en même temps qu'un implémenteur ne lance pas de captures.
  *(complétée)*
- L'équipe de développement vit dans `iPhone/Config/Local.xcconfig`, ignoré par git, jamais lu ni affiché par une
  session ; il se copie de la copie principale vers la copie de travail par `cp -n`. *(inchangée)*
- Les commits de la branche `activite-en-direct` restent locaux jusqu'au report sur `main` : ce sont les points d'étape
  d'un travail inachevé. `main` se pousse après le report (Tâche 10). *(changée : nom de la branche)*
- La clé APNs ne se lit que par Jalons et par l'outil d'essai du contrôleur, qui n'en affichent rien ; aucune session ni
  aucun agent n'en lit le contenu ; elle ne se copie nulle part ailleurs. Ses droits se vérifient sur le disque après
  chaque écriture (`stat`), jamais seulement annoncés. *(nouvelle)*
- Le jeton d'une Activité ne vit que dans l'enregistrement `suivi`, la mémoire de Jalons et le chemin de la requête à
  APNs. Seule exception, l'essai témoin de la Tâche 1, dont l'étape écrit le cycle de vie : fichier sur l'iPhone, copie
  dans l'espace du plan (droits relus par `stat`), enregistrement témoin, tous supprimés à la fin de l'essai
  (observation 0395). Toute erreur qui pourrait le citer se réduit à son code, et un test provoque la vraie panne puis
  cherche le jeton dans le journal (`~/.claude/CLAUDE.md`, « Saisie des identifiants »). *(nouvelle)*
- Le Mac décide seul de l'état. L'iPhone dépose jeton, feuille, Mac, plan, début, environnement et identifiant de
  l'Activité, rien d'autre ; l'état initial et la fin locale viennent de l'instantané publié, par la même fonction que
  celle du Mac. *(nouvelle)*
- *Retirées :* aucune.

## Points de relecture

Les cinq conditions que les tests d'une tâche isolée verraient le moins, chacune avec le test qui la tient :

1. **Le Mac endormi, arrêté ou sans réseau.** L'Activité dit qu'elle est ancienne une heure après le dernier envoi ; une
   erreur de transport se réessaie à la relecture suivante, sans jamais citer le jeton ; une fin non livrée reste chez
   APNs jusqu'à 8 h, et l'app la termine elle-même à son prochain passage. Tests : `theStaleDateIsOneHourAfterTheSending`
   et `anEndIsKeptByAPNsUntilEightHours` (Tâche 3), `theJournalNeverHoldsTheTokenEvenOnARealFailure` et
   `aTransportFailureIsRetriedAtTheNextRead` (Tâche 5), `anEndedStateEndsTheActivityLocally` (Tâche 6).
2. **Une Activité finie ou remplacée sur l'iPhone sans que le Mac le sache.** Le Mac s'arrête au premier refus du jeton ;
   l'app retire la demande à son prochain lancement ; la fin de l'ancienne n'efface jamais la demande de la nouvelle.
   Tests : `aDeadTokenStopsTheFollow` (Tâche 3), `noActivityButADepositWithdrawsIt` et
   `endingTheOldActivityNeverWithdrawsTheNewDemande` (Tâche 6).
3. **La clé absente, ouverte, illisible, en double, ou Jalons non signée.** Rien ne part, le menu le dit seulement quand
   une demande existe, et rien ne plante. Tests : `aKeyReadableByOthersIsRefused` (Tâche 4),
   `aMissingKeySaysSoInTheMenuOnlyWhenADemandeExists` (Tâche 5).
4. **Le plan suivi qui disparaît** : renommé, feuille retirée du suivi ou en échec, ou feuille d'un autre Mac. L'Activité
   finit aussitôt, ou la demande est ignorée. Tests : `aMissingPlanOrAFailedSnapshotIsUnfound` (Tâche 2),
   `anUnfoundPlanEnds` (Tâche 3), `aDemandeForAnotherMacIsIgnored` (Tâche 5).
5. **Les bornes de temps** : battement, attente de 2 min, 7 h 50 et 8 h. Chacune se teste à l'instant même et une
   seconde avant (observation 0351). Tests : `anUnchangedStateWaitsForTheHeartbeat`, `aWaitEndsTheFollowAtTwoMinutes`,
   `theMacEndsTheActivityAtSevenHoursFifty`, `nothingIsSentPastEightHours` (Tâche 3).

## Écarts du banc avec le réel (plans-djoko, règle 9)

- **Identité.** Au banc, la Jalons du Mac est une candidate notarisée de la 0.7.0, au vrai identifiant, installée à la
  place de la 0.6.0, qui reste mise de côté. L'app de l'iPhone est la vraie. La clé APNs est la vraie (D1).
- **Producteur de l'événement (observation 0328).** Un dépôt de banc local, `~/Dev/jalons-banc` : une spec inventée à une
  phase, un seul plan à quatre tâches de deux cases, sans dépôt distant. La candidate le suit ; le contrôleur coche les
  cases à des heures notées. Une attente sur le plan vient d'une session témoin ouverte par Djoko dans ce dépôt. Avant
  chaque geste, trois relevés prouvent que la source peut émettre :
  - la Jalons du Mac publie (dernière ligne `publication` de `~/Library/Logs/Jalons/publication.log`) ;
  - la demande est lue (`activite | demande etat=lue`) ;
  - la clé est chargée (`activite | cle etat=ok`, écrite par la Tâche 5).
  Le rattachement de l'attente au plan, et non à l'en-tête de la feuille, se constate sur la frise du Mac avant la mesure.
- **Hôte (observation 0366).** L'Activité est dessinée par le système, à partir de l'extension des widgets. La galerie de
  l'app ne couvre que la mise en page. La Tâche 7 met les vues au banc dans le simulateur, Activité démarrée ; la Tâche 9
  le fait sur l'iPhone, écran verrouillé et Dynamic Island.
- **États de l'app (observation 0383).** Chaque push se reçoit app fermée, en arrière-plan et au premier plan, écran
  verrouillé puis déverrouillé ; l'étape nomme l'état de chaque passage, et l'app se ferme avant une mesure « fermée ».
- **Dates.** La réception d'une push se date par les lignes filtrées de `liveactivitiesd` et `chronod` ; le regard de
  Djoko, par la ligne `lien source=activite` quand il touche l'Activité (observation 0370).
- **Temps.** Les délais valent pour cet iPhone, ce Mac et ce réseau. La limite de 7 h 50 ne s'attend pas au banc :
  `theMacEndsTheActivityAtSevenHoursFifty` et `nothingIsSentPastEightHours` la tiennent (observation 0359), et une
  Activité gardée 8 h par Djoko la constate si elle a lieu. L'heure ancienne se constate par le chemin réel (Jalons
  quittée 61 min, avec l'accord de Djoko), ou se dit prouvée par E2 et la galerie seulement.
- **Instruments (observations 0353 et 0383).** Le journal système de l'iPhone (`idevicesyslog`, processus
  `liveactivitiesd`, `apsd`, `chronod`, `JalonsiPhone`, `JalonsWidgets`) est prêt avant le premier geste, derrière son
  filtre en liste blanche. Les rapports de plantage se relèvent après chaque étape du banc, et avant toute nouvelle
  installation.

## Coût estimé

Estimé par tours × contexte relu (socle d'un agent : 80 000 à 90 000 jetons ; `~/.claude/CLAUDE.md`, « Coût des
sous-agents ») :

- implémenteur Sonnet d'une tâche (Tâches 2 à 7) : 25 à 35 tours de 110 000 à 140 000 jetons, soit 3 à 4,5 M ;
- relecteur Sonnet : 12 à 15 tours de 120 000 jetons, soit 1,5 à 2 M ; Opus pour la Tâche 4 (la clé et le jeton),
  2 à 3 M ;
- corrections bornées : environ 1 M par tâche ;
- relecture finale Opus (Tâche 8) : 15 à 20 tours de 200 000 jetons, soit 3 à 4 M.

Soit 34 à 48 M de jetons d'agents pour 6a, plus la session de pilotage. Le chiffre mesuré se donne à la clôture, à côté
de l'estimé.

---

### Tâche 1 : copie de travail, clé APNs, squelettes et essai témoin sur l'iPhone (contrôleur et Djoko)

Elle prouve sur le vrai iPhone, avant toute construction, les six prémisses du plan :

1. APNs accepte la clé neuve ;
2. une app installée par Xcode démarre une Activité et reçoit son jeton ;
3. une push `update` signée sur le Mac change l'Activité, `content-state` en nombres et en textes ;
4. la priorité 5 arrive écran verrouillé ;
5. `stale-date` et `dismissal-date` font ce qu'Apple décrit, et une fin par push vide la Dynamic Island ;
6. l'enregistrement `Suivi` s'écrit en Development puis en Production.

Le code de l'Activité y est un squelette, remplacé aux Tâches 6 et 7 : si l'ordre change, les attendus de l'essai se
refont au moment du changement (observation 0355).

**Fichiers :**
- Modifier : `iPhone/project.yml` (`NSSupportsLiveActivities: true` dans l'`Info.plist` de l'app ; dossier
  `PartageActivite` dans les sources de l'app et de `JalonsWidgets`), `iPhone/Widgets/WidgetsJalons.swift` (le faisceau
  reçoit le widget témoin).
- Créer : `iPhone/PartageActivite/AttributsSuivi.swift`, `iPhone/Jalons/TemoinActivite.swift`,
  `iPhone/Widgets/ActiviteTemoin.swift` (squelettes, chacun marqué « témoin de la Tâche 1, remplacé à la Tâche 6 » ou
  « … à la Tâche 7 » en tête).
- Espace du plan : `outils/installer-cle-apns.sh`, `outils/essai-activite.swift` (compilé en `outils/essai-activite`),
  `outils/syslog-iphone.sh` et `outils/filtre-syslog.py`, `outils/releve-plantages.sh` (déjà vérifié).

- [x] **Étape 1 : copie de travail.** `git -C ~/Dev/jalons worktree add .superpowers/wt-activite-en-direct -b
  activite-en-direct main`, `main` au commit de ce plan ou après. Relire d'abord la tête de `main` et la liste des copies
  de travail : la session « capture de la frise » travaille dans `wt-capture-entiere`, sur sa branche (observation 0346).
  Copier `iPhone/Config/Local.xcconfig` de la copie principale par `cp -n`, sans afficher son contenu ;
  `git check-ignore` le confirme. Suite de départ dans la copie : six bilans (636 tests, ou le compte de la tête si elle
  a bougé, noté au registre), 102 tests Python, `verifier.sh` au code 0.
- [x] **Étape 2 (Djoko) : la clé APNs (D1).** Sur le portail développeur : *Certificates, Identifiers & Profiles* →
  *Keys* → *+*. Nom « Jalons iPhone » ; cocher *Apple Push Notifications service (APNs)* et le configurer :
  - environnement *Sandbox* ;
  - restriction au sujet (*topic specific*), sujet `io.github.djoko-cli.jalons.iphone`.

  Enregistrer, puis télécharger le fichier `AuthKey_<identifiant>.p8` (une seule fois possible) dans
  `~/Downloads`. Si le portail ne propose pas la restriction au sujet, une clé d'équipe limitée au bac à sable fait
  l'affaire : le noter au registre. Où garder la copie du dossier Téléchargements (gestionnaire de mots de passe, puis
  corbeille), Djoko le décide ; aucune session ne l'efface.
- [x] **Étape 3 : l'installation de la clé (contrôleur, onglet du Terminal).** `outils/installer-cle-apns.sh` :
  - exactement un `~/Downloads/AuthKey_*.p8`, sinon arrêt ; ni `set -x` ni `ls` dans le script ;
  - destination `~/Library/Application Support/Jalons/APNs/`, créée en 700 ;
  - fichier créé vide, passé en 600, puis rempli par `cat` ;
  - contrôle `stat -f '%Lp %u'` (600, l'utilisateur) et taille non nulle ;
  - une seule ligne de sortie : « clé installée : AuthKey_<10 caractères>.p8, 600, N octets », jamais le contenu ni
    l'identifiant.

  `/bin/bash -n` avant le lancement, puis le script dans un onglet que Djoko voit.
- [x] **Étape 4 : l'outil d'essai.** `outils/essai-activite.swift` reprend `outils/sondes-apns.swift` :
  - clé lue dans le dossier de l'étape 3, droits contrôlés comme `CleAPNs`, jamais affichée ;
  - équipe lue dans la signature de `~/Applications/Jalons.app` ;
  - jeton de l'Activité lu dans un fichier de l'espace du plan, droits 600 relus, jamais affiché ;
  - envoi par URLSession, une ligne par push : statut, raison, présence d'`apns-id`, durée. Une erreur de transport se
    réduit à `URLError.code` ; l'outil n'écrit jamais ni la requête, ni ses en-têtes, ni l'URL.

  Sous-commandes :
  - `fauxjeton [--hote <url>]` : push à un jeton de 64 zéros ;
  - `jeton` : copie du fichier de l'iPhone par `devicectl device copy from --domain-type appGroupDataContainer
    --domain-identifier group.io.github.djoko-cli.jalons --source Library/Caches/jeton-activite.txt`, puis `stat -f '%Lp'`
    (600) ; les options exactes de `devicectl` se vérifient à la première copie (`--device`, `--destination`) ;
  - `update <état.json> [priorité]` et `end <état.json> <retrait en s>` ;
  - `perime <s>`, qui envoie un `update` dont la `stale-date` tombe dans <s> secondes.

  Témoin de l'outil : `fauxjeton --hote https://127.0.0.1:1` (port fermé) rend un code de transport, et la recherche des
  64 zéros dans sa sortie ne trouve rien ; la même recherche trouve une chaîne de 64 zéros plantée dans une copie de la
  sortie (observations 0284 et 0395).
- [x] **Étape 5 : E0, la clé, en essai de fumée.** `essai-activite fauxjeton`. Trois issues :
  - **400 `BadDeviceToken` :** l'authentification passe ; la couverture du sujet `liveactivity` reste à constater en E2 ;
  - **403 ou `TopicDisallowed` :** la clé ou sa restriction est refusée ; retour à Djoko, portail en main
    (`InvalidProviderToken`, `BadEnvironmentKeyIdInToken`, `TopicDisallowed`) ;
  - **autre réponse ou erreur de transport :** diagnostic (debogage-djoko) avant toute suite.
- [x] **Étape 6 : instruments essayés à blanc (observations 0323, 0353, 0383).**
  - `outils/syslog-iphone.sh` et `outils/filtre-syslog.py`. Liste blanche des processus `liveactivitiesd`, `apsd`,
    `chronod`, `JalonsiPhone`, `JalonsWidgets` ; jamais un nom d'appareil, une adresse ni une chaîne hexadécimale de
    plus de 16 caractères. Le filtre s'essaie sur trois lignes inventées, puis sur une ligne réelle de chacun des cinq
    processus (un témoin par alternative : observation 0392). Le flux brut ne s'écrit jamais sur le disque.
  - `outils/releve-plantages.sh` : un relevé témoin, le nombre total de rapports et ceux de Jalons.
  - Le journal de l'app, copié par `devicectl` (`Library/jalons.log`) : ses dernières lignes de la phase 5.
- [x] **Étape 7 : les squelettes.**
  - `AttributsSuivi.swift` : `struct AttributsSuivi: ActivityAttributes` avec `titreFeuille`, `feuille` et `plan`
    (String). Son `ContentState` provisoire porte exactement les clés JSON de la Tâche 2 : `etape` (String), `phase`,
    `plan` (String facultatif), `tache`, `taches`, `titreTache`, `cochees`, `cases` et `calculeLe` (Double).
  - `TemoinActivite.swift`. L'argument de lancement `-temoinActivite` :
    - démarre une Activité (`pushType: .token`, état fixe, `staleDate` à une heure) ;
    - écrit son jeton en hexadécimal dans `Library/Caches/jeton-activite.txt` du groupe d'apps, protection
      `completeUntilFirstUserAuthentication` ;
    - écrit au journal `activite-temoin jeton octets=N`, puis `suivi etat=enregistre` ou `etat=echec erreur=<code>`
      après l'écriture de l'enregistrement `suivi` aux champs de I1 (valeurs inventées sauf le jeton).

    L'argument `-temoinActiviteFin` termine l'Activité témoin, efface le fichier du jeton et l'enregistrement `suivi`,
    et écrit `activite-temoin fin fichier=<efface|absent> suivi=<efface|absent>`.
  - `ActiviteTemoin.swift` : un `ActivityConfiguration` qui dessine en texte la ligne, l'heure de `calculeLe` (lue comme
    secondes depuis 1970), « ANCIENNE » quand `isStale`, et les mêmes textes dans la Dynamic Island.
  - `verifier.sh` : `** BUILD SUCCEEDED **`, code 0. Commit des squelettes sur `activite-en-direct`.
- [x] **Étape 8 (Djoko) : E1, l'Activité et son jeton.**
  - `construire.sh --development`, puis lancement par `devicectl device process launch --terminate-existing` avec
    `-temoinActivite`.
  - Question à Djoko : « L'Activité est-elle là ? a) sur l'écran verrouillé et dans la Dynamic Island ; b) sur un seul
    des deux (lequel) ; c) nulle part. »
  - `essai-activite jeton` : le fichier est copié, droits 600 relus ; le registre note sa longueur, qui fixe le seuil des
    recherches de la Tâche 9. Le journal porte `suivi etat=enregistre` en Development : le type `Suivi` est né.
  - Relevé des plantages.
- [x] **Étape 9 (Djoko) : E2, les push.** iPhone verrouillé, app fermée (fermée d'abord par Djoko), puis app en
  arrière-plan, puis au premier plan (observation 0383). Le journal système tourne ; l'heure de chaque envoi est notée
  par `date`, la réception se lit dans les lignes de `liveactivitiesd` et `chronod`.
  - `update` en priorité 10 : la ligne change. Question : « La ligne a-t-elle changé ? a) oui, en moins d'une minute ;
    b) oui, plus tard (quand ?) ; c) non. » L'heure affichée est celle de `calculeLe` : une heure fausse de 31 ans
    dirait un décodage de date, à corriger avant la Tâche 2.
  - `update` en priorité 5, iPhone verrouillé : même question, délai noté.
  - `perime 60` : question « Une minute plus tard, la ligne dit-elle ANCIENNE ? a) oui ; b) non ; c) l'Activité a
    disparu ».
  - `end` avec un retrait de 120 s. Question en alternatives sur chacun des trois moments : la Dynamic Island se vide
    aussitôt ; l'écran verrouillé la garde ; elle s'en va vers 2 min.
  - Le relevé des plantages clôt l'étape. Le `content-state` envoyé s'enregistre dans
    `verifications/etat-suivi-e2.json` (valeurs inventées, sans jeton) : c'est le témoin du test de décodage de la
    Tâche 2.
- [x] **Étape 10 (Djoko) : E3, le schéma.** Console CloudKit, conteneur de Jalons : *Deploy Schema Changes*. Le type
  `Suivi` et ses champs passent en Production. Puis `construire.sh` (Production) et `-temoinActivite` : le journal
  porte `suivi etat=enregistre` en Production. Deux issues :
  - accepté ;
  - refus avec un code : on regarde la console avec Djoko, journal système en main (observation 0353).

  Relevé des plantages.
- [x] **Étape 11 : fin de l'essai et registre.**
  - `-temoinActiviteFin` sur l'iPhone, en Production puis en Development : le journal dit les deux effacements.
  - La copie du jeton dans l'espace du plan se supprime dans un appel à part, avec l'accord de Djoko, et l'absence se
    relit.
  - Registre : chaque E avec sa mesure et sa source, y compris les étapes menées par le contrôleur seul (observation
    0354) ; les arbitrages pris ; cases cochées ; commit.

### Tâche 2 : le contrat de l'Activité (`JalonsSnapshot`, `JalonsCore`)

**Fichiers :**
- Créer : `Sources/JalonsSnapshot/Suivi.swift`, `Sources/JalonsCore/Suivi.swift`,
  `Tests/JalonsSnapshotTests/SuiviTests.swift`, `Tests/JalonsCoreTests/SuiviTests.swift`.
- Modifier : `Sources/JalonsSnapshot/CloudSchema.swift` (enum `Suivi`), `Sources/JalonsCore/Wording.swift` (le
  nettoyage du Markdown de `stepLabel` devient `plainText(_:)`, que `stepLabel` appelle).

**Interfaces :**
- Produit, dans `JalonsSnapshot` :
  - `public enum EnvironnementAPNs: String, Codable, Sendable { case development, production }` ;
  - `public struct EtatSuivi: Codable, Hashable, Sendable`, champs `etape: Etape`, `phase: Int`, `plan: String?`,
    `tache: Int`, `taches: Int`, `titreTache: String`, `cochees: Int`, `cases: Int`, `calculeLe: Double`. Son
    `Etape: String, Codable, Sendable` a les cas `enCours`, `attend`, `fini`, `introuvable`, `arrete`. Le commentaire du
    type dit sa règle : un cas ajouté ou un champ retiré casse les apps déjà installées ;
  - `public struct DemandeSuivi: Sendable, Equatable`, champs `jeton`, `feuille`, `mac`, `plan`, `debut: Date`,
    `environnement: EnvironnementAPNs` et `activite`, avec
    `public static func valide(jeton: String?, feuille: String?, mac: String?, plan: String?, debut: Date?,
    environnement: String?, activite: String?) -> DemandeSuivi?` ;
  - `CloudSchema.Suivi` : `type = "Suivi"`, `nom = "suivi"`, et les sept noms de champs de I1.
- Produit, dans `JalonsCore` :
  - `public enum Suivi`, avec ses constantes et ses fonctions :
    - `dureeMaximale = 28_200` (7 h 50), `limiteIOS = 28_800`, `attenteMaximale = 120`, `peremption = 3_600`,
      `retrait = 900`, `battement = 1_200`, `longueurTitre = 80`, `octetsTitre = 240` ;
    - `libellePlan(_ nomFichier: String) -> String?` ;
    - `etat(_ instantane: RoadmapSnapshot?, plan: String, calculeLe: Date) -> EtatSuivi` ;
    - `attenteDepuis(_ instantane: RoadmapSnapshot?, plan: String) -> Date?` (le `since` le plus ancien des attentes du
      plan) ;
    - `ligne(_ etat: EtatSuivi) -> String` ;
    - `titre(_ texte: String) -> String` (la coupe à 80 caractères et 240 octets, sur une limite de graphème) ;
    - `feuille(_ nom: String, parmi: [RoadmapSnapshot], mac: String) -> RoadmapSnapshot?` ;
  - `Wording.plainText(_:) -> String`.

Règles :
- **`valide`** refuse :
  - un jeton qui n'est pas `^[0-9a-f]+$`, de longueur impaire, de moins de 16 ou de plus de 400 caractères ;
  - une feuille sans le préfixe `feuille-`, ou de plus de 200 caractères ;
  - un Mac vide ou de plus de 100 caractères ;
  - un plan qui ne finit pas par `.md`, qui porte `/`, ou de plus de 200 caractères ;
  - un environnement inconnu ; une activité vide ou de plus de 100 caractères ; tout champ absent.
- **`libellePlan`** lit le jeton de phase comme `PlanLocator.phaseNumber(inFileName:)` (mot isolé, zéros de tête
  ignorés). Il rend le numéro et sa lettre si une seule lettre minuscule le suit, puis une non-lettre ou la fin du nom ;
  sinon nil. `…-phase-6a-…` → « 6a » ; `…-phase-6-…`, `…-phase-6activite.md`, `…-phase-2bis-…`, `…-phase-6A-…` → nil.
- **`etat`.** Introuvable si l'instantané manque, porte un `failure` ou ne contient pas le plan. Sinon, dans cet ordre :
  - `attend` si le plan a des attentes (`PlanSnapshot.waits` seulement : D2) ;
  - `fini` si `checked == total` et `total + deferred > 0` ;
  - `enCours` sinon.

  `tache` est le rang de la première tâche ni faite ni reportée, de 1 à `taches`, ou `taches` pour un plan fini, 0 sans
  tâche. `titreTache` est son libellé sans « Tâche N : », passé par `plainText`, puis par `titre`. `cochees`/`cases`
  sont `checked`/`total`, `phase` est le numéro de la phase qui contient le plan, et `calculeLe` vaut
  `calculeLe.timeIntervalSince1970`. Une lecture incomplète des fiches (`sessions = incomplete`) ne change rien à l'état :
  la frise dit l'inconnu.
- **`titre`** coupe à 80 caractères, puis à 240 octets UTF-8, sur une limite de graphème ; une coupe finit par « … »
  dans la borne.
- **`ligne`** :
  - « Phase 6 · plan 6a · tâche 5 sur 9 » ;
  - sans lettre de plan : « Phase 6 · tâche 5 sur 9 » ;
  - sans tâche : « Phase 6 · plan 6a · 12 cases sur 40 ».

- [x] **Étape 1 : écrire les tests, rouges.** Dans `Tests/JalonsSnapshotTests/SuiviTests.swift` :
  - `anEtatSuiviRoundTripsWithTheDefaultCoders` : `JSONEncoder()` (`.sortedKeys` seul) puis `JSONDecoder()` rendent
    l'état d'origine ; les clés du JSON sont exactement `calculeLe, cases, cochees, etape, phase, plan, tache, taches,
    titreTache` ;
  - `theEssaiPayloadDecodes` : le `content-state` de `verifications/etat-suivi-e2.json`, recopié en littéral, se décode en
    l'état attendu (`calculeLe` compris) ;
  - `aDemandeIsRefusedWhenAFieldIsMalformed` : une table, un cas par règle de `valide`, plus un cas valide. Les bornes de
    longueur se testent à des longueurs paires pour le jeton (14 refusé, 16 accepté, 400 accepté, 402 refusé), et à 200
    et 201, 100 et 101 pour les autres champs.

  Dans `Tests/JalonsCoreTests/SuiviTests.swift` :
  - `thePlanLabelComesFromThePhaseTokenWithItsLetter` : « 6a », nil sans lettre, « 3b » pour `phase_03b-`, nil pour
    `emphase-2b.md`, `phase-6activite.md`, `phase-2bis-` et `phase-6A-` ;
  - `aPlanInProgressGivesItsCurrentTaskAmongItsTasks` : tâches faite, faite, en cours, à faire → `enCours`, tâche 3 sur 4,
    titre sans « Tâche 3 : » ni accents graves ;
  - `theCurrentTaskAgreesWithTheHighlightedOne` : sur un instantané fait par `SnapshotBuilder`, quand le plan contient la
    tâche `isNext`, `tache` est son rang ;
  - `deferredTasksAreSkippedForTheCurrentTask` : faite, reportée, à faire → tâche 3 ;
  - `aPlanWhoseBoxesAreAllCheckedIsFinished` ;
  - `aPlanWithAWaitWaitsEvenWhenFinished` ;
  - `aWaitOnTheSheetOrOnAnotherPlanDoesNotTouchTheFollow` : une attente de feuille (`RoadmapSnapshot.waits`) et une
    attente d'un autre plan laissent `enCours` (D2) ;
  - `theWaitAgeIsTheOldestWaitOfThePlan` (`attenteDepuis`) ;
  - `aMissingPlanOrAFailedSnapshotIsUnfound` : instantané nil, `failure` posé, plan absent ;
  - `aPlanWithoutTasksCountsItsBoxes` ;
  - `theTitleIsCutAtEightyCharacters` : 80 inchangé, 81 coupé (80 en tout, le dernier « … ») ;
  - `theTitleIsCutAtTwoHundredFortyBytesOnAGraphemeBoundary` : une suite d'émoji à liaison et des diacritiques empilés ;
    le résultat fait 240 octets au plus et ne coupe aucun graphème ;
  - `theLineSaysPhasePlanAndTask` : les trois formes ;
  - `theSheetIsFoundByItsRecordName` : la bonne, puis nil pour un autre Mac ;
  - `plainTextStripsLinksBoldAndCode`, avec les tests existants de `stepLabel` inchangés.

  Les signatures vides font compiler ; commit des tests, bilan rouge à six cibles.
- [x] **Étape 2 : implémenter**, puis la suite verte (six bilans, Python, `verifier.sh`).
- [x] **Étape 3 : mutations**, une ligne par règle écrite ci-dessus. Au moins :
  - lettre de `libellePlan` ignorée, ou plusieurs lettres acceptées ;
  - tâche reportée prise pour la courante ;
  - attentes de la feuille comptées ;
  - `total + deferred > 0` retiré ;
  - `attend` après `fini` ;
  - coupe à 81 caractères ; borne d'octets retirée ;
  - jeton majuscule accepté ; borne 16 changée en 14.

  Chaque ligne cite le remplacement posé et le test qui le tue.
- [x] **Étape 4 : commit** de l'implémentation et de la table.

### Tâche 3 : la décision, la charge et les réponses (`JalonsCore`)

**Fichiers :**
- Créer : `Sources/JalonsCore/DecideurSuivi.swift`, `Sources/JalonsCore/ChargeActivite.swift`,
  `Sources/JalonsCore/ReponseAPNs.swift`, `Tests/JalonsCoreTests/DecideurSuiviTests.swift`,
  `Tests/JalonsCoreTests/ChargeActiviteTests.swift`, `Tests/JalonsCoreTests/ReponseAPNsTests.swift`.

**Interfaces :**
- Consomme : `EtatSuivi`, `DemandeSuivi`, `EnvironnementAPNs`, `Suivi` (Tâche 2).
- Produit :
  - `public enum ReponseAPNs: Sendable, Equatable`, ses cas et son classement :
    - `acceptee`, `jetonInvalide(String)`, `authentification(String)`, `cle(String)`, `passagere(String)`,
      `definitive(String)`, `transport(Int)` ;
    - `public static func classer(statut: Int, raison: String?) -> ReponseAPNs` ;
    - `public var texteJournal: String`, qui donne `classe=jeton raison=Unregistered`, `classe=transport code=-1004`,
      etc. ;
  - `public struct MemoireSuivi: Sendable, Equatable` : `jeton`, `dernierEtat: EtatSuivi?` (enregistré avec
    `calculeLe = 0`), `envoyeLe: Date?`, `reprendreLe: Date?`, `finie: Bool`, `arretee: Bool` ;
  - `public enum EvenementSuivi: String, Sendable { case update, end }` ;
  - `public struct EnvoiSuivi: Sendable, Equatable` : `evenement`, `etat`, `priorite: Int`, `perimeLe: Date`,
    `expireLe: Date`, `retraitLe: Date?`, `raison: String` ;
  - `public enum DecideurSuivi` :
    - `decider(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?, memoire: MemoireSuivi?, maintenant: Date)
      -> EnvoiSuivi?` ;
    - `prochainInstant(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?, memoire: MemoireSuivi?,
      maintenant: Date) -> Date?` ;
    - `apres(_ envoi: EnvoiSuivi, reponse: ReponseAPNs, memoire: MemoireSuivi?, jeton: String, maintenant: Date)
      -> MemoireSuivi` ;
  - `public enum ChargeActivite` :
    - `sujet = "io.github.djoko-cli.jalons.iphone.push-type.liveactivity"`, `limite = 4_096` ;
    - `hote(_ environnement: EnvironnementAPNs) -> URL` ;
    - `corps(_ envoi: EnvoiSuivi, horodatage: Date) throws -> Data` ;
    - `enTetes(_ envoi: EnvoiSuivi, autorisation: String) -> [String: String]`.

Règles de `decider`, dans cet ordre (une mémoire d'un autre jeton compte comme absente ; un `debut` dans le futur compte
comme maintenant) :

1. Mémoire `finie` ou `arretee` : rien.
2. `reprendreLe` après maintenant (strict) : rien.
3. 8 h ou plus depuis `debut` : rien (iOS l'a finie).
4. 7 h 50 ou plus : `end`, raison `duree`, l'état passé en `arrete`.
5. État `fini` ou `introuvable` : `end`, raison `fini` ou `introuvable`.
6. État `attend` et `attenteDepuis` de 120 s ou plus : `end`, raison `attente` (D9).
7. Sinon, sans mémoire, ou avec un changement de `etape`, `phase`, `plan`, `tache`, `taches` ou `titreTache` :
   `update`, priorité 10, raison `changement` (un passage à `attend` ou un retour à `enCours` en est un).
8. Sinon, un changement de `cochees` ou `cases` seulement : `update`, priorité 5, raison `cases` (D8).
9. Sinon, 20 min ou plus depuis `envoyeLe` : `update`, priorité 5, raison `battement`.
10. Sinon : rien.

Toute fin part en priorité 10, avec `retraitLe = maintenant + 900` et `expireLe = debut + 28_800`. Tout `update` porte
`expireLe = perimeLe`. Tout envoi porte `perimeLe = maintenant + 3600`.

`prochainInstant` : le plus proche, après maintenant, entre `attenteDepuis + 120` (état `attend`), `debut + 28_200` et
`envoyeLe + 1_200` ; nil après une fin ou un arrêt.

Règles d'`apres` :
- **`acceptee`** : la mémoire prend l'état (`calculeLe` à 0) et `envoyeLe` ; elle est `finie` après un `end`.
- **`jetonInvalide`** et **`definitive`** : elle est `arretee`.
- **`passagere`** : `reprendreLe = maintenant + 900`.
- **`authentification`**, **`cle`** et **`transport`** : la mémoire ne change pas.

Classement par `classer` :
- **`acceptee`** : 200.
- **`jetonInvalide`** : 400 `BadDeviceToken`, `DeviceTokenNotForTopic` ; tout 410.
- **`authentification`** : 403 `ExpiredProviderToken`.
- **`cle`** : 403 `InvalidProviderToken`, `BadEnvironmentKeyIdInToken`, `MissingProviderToken`, `Forbidden`,
  `UnrelatedKeyIdInToken`, et tout 403 sans raison ; 400 `TopicDisallowed`, `BadTopic`.
- **`passagere`** : tout 429, tout 5xx, 400 `IdleTimeout`.
- **`definitive`** : tout autre couple (statut, raison).

La raison se réduit à `[A-Za-z]`, 40 caractères au plus.

Forme du corps : `{"aps":{"content-state":…,"dismissal-date":…,"event":…,"stale-date":…,"timestamp":…}}`.
- Clés triées.
- Dates en secondes entières depuis 1970.
- `dismissal-date` pour une fin seulement.
- `content-state` encodé par `JSONEncoder()` avec `.sortedKeys` seul.
- Au-delà de `limite` octets, `corps` lève `ChargeActivite.Erreur.tropGrosse(octets: Int)`.

En-têtes : `authorization` (`bearer <jeton>`), `apns-push-type` (`liveactivity`), `apns-topic` (`sujet`),
`apns-priority` (« 10 » ou « 5 »), `apns-expiration` (`expireLe` en secondes), `content-type` (`application/json`).

- [x] **Étape 1 : écrire les tests, rouges.** Dans `DecideurSuiviTests` :
  - `aNewDemandeSendsTheStateAtOnceInHighPriority` ;
  - `anUnchangedStateWaitsForTheHeartbeat` : rien à 1 199 s, priorité 5 à 1 200 s ;
  - `aTaskChangeIsSentInHighPriority` ;
  - `aBoxCountChangeIsSentInLowPriority` (D8) ;
  - `theComputationTimeAloneIsNotAChange` ;
  - `aWaitIsShownAtOnceInHighPriority` (passage à `attend`, priorité 10) ;
  - `aWaitEndsTheFollowAtTwoMinutes` : `update` (ou rien) à 119 s d'attente, `end` `attente` à 120 s ;
  - `aWaitResolvedBeforeTwoMinutesResumesTheFollow` ;
  - `aFinishedPlanEndsWithAFifteenMinuteDismissal` ;
  - `anUnfoundPlanEnds` ;
  - `theMacEndsTheActivityAtSevenHoursFifty` : `update` à 28 199 s (sans mémoire), `end` `duree` à 28 200 s ;
  - `nothingIsSentPastEightHours` : `end` à 28 799 s, rien à 28 800 s ;
  - `nothingFollowsAnEnd` ;
  - `aNewTokenStartsAfresh` ;
  - `aDemandeFromTheFutureCountsFromNow` ;
  - `theStaleDateIsOneHourAfterTheSending` ;
  - `anEndIsKeptByAPNsUntilEightHours` (`expireLe = debut + 28 800`) ;
  - `theNextInstantIsTheNearestDecision` (`prochainInstant` : attente, 7 h 50, battement) ;
  - `transientRefusalsHoldForFifteenMinutes` : rien à 899 s, envoi à 900 s ;
  - `aDeadTokenStopsTheFollow` ;
  - `anAcceptedEndClosesTheFollow` ;
  - `aKeyRefusalChangesNothingInTheMemory`.

  Dans `ReponseAPNsTests` :
  - `everyDocumentedRefusalHasItsClass` : une ligne par statut et raison ci-dessus, plus 200, 400 `BadPriority`,
    403 `BadCertificate`, 418 sans raison et 503 ;
  - `theJournalTextKeepsOnlySafeCharacters`.

  Dans `ChargeActiviteTests` :
  - `theBodyCarriesTimestampEventStateAndStaleDate` : le `content-state` relu par `JSONDecoder()` est l'état envoyé ;
  - `anEndCarriesItsDismissalDate` ;
  - `anUpdateHasNoDismissalDate` ;
  - `aBodyOfExactly4096BytesPassesAnd4097Fails` (charge construite à la taille voulue) ;
  - `theLongestStateAndAttributesStayUnderFourKilobytes` : titre de 240 octets, `titreFeuille` de 240 octets, feuille
    et plan aux longueurs maximales de `valide` ; attributs encodés plus `content-state` sous 4 096 octets ;
  - `theHeadersNameTheLiveActivityTopic` ;
  - `theHostFollowsTheEnvironment`.

  Commit des tests, bilan rouge à six cibles.
- [x] **Étape 2 : implémenter**, puis la suite verte.
- [x] **Étape 3 : mutations**, une ligne par règle numérotée et par classe de réponse. Au moins :
  - `>=` changé en `>` aux bornes de 1 200, 120, 28 200 et 28 800 ;
  - `>` changé en `>=` sur `reprendreLe` ;
  - priorité 5 au lieu de 10 pour une fin ou un changement de tâche ;
  - priorité 10 pour un changement de cases ;
  - `calculeLe` comparé ;
  - `expireLe` d'une fin égal à `perimeLe` ;
  - 410 classé passager ; `ExpiredProviderToken` classé `cle` ;
  - `dismissal-date` sur un `update` ; stratégie de date posée sur l'encodeur ; limite à 4 097.
- [x] **Étape 4 : commit.**

### Tâche 4 : la clé, le jeton d'authentification et l'envoi (`Sources/Jalons`)

**Fichiers :**
- Créer : `Sources/Jalons/CleAPNs.swift` (`CleAPNs`, `ProblemeCle`, `EquipeSignature`), `Sources/Jalons/JetonFournisseur.swift`,
  `Sources/Jalons/ClientAPNs.swift` (`EnvoyeurAPNs`, `ClientAPNs`), `Tests/JalonsAppTests/CleAPNsTests.swift`,
  `Tests/JalonsAppTests/JetonFournisseurTests.swift`, `Tests/JalonsAppTests/ClientAPNsTests.swift`.

**Interfaces :**
- Consomme : `ReponseAPNs`, `ChargeActivite`, `EnvironnementAPNs` (Tâches 2 et 3).
- Produit :
  - `struct CleAPNs: Sendable, CustomStringConvertible, CustomReflectable` (`idCle: String`,
    `privee: P256.Signing.PrivateKey`, `description` = « CleAPNs », miroir sans enfant), avec :
    - `static let dossierStandard: URL` (`~/Library/Application Support/Jalons/APNs`) ;
    - `static func charger(dossier: URL) -> Result<CleAPNs, ProblemeCle>` ;
    - `var empreinteFichier: Date?` (date de modification du fichier lu, pour voir une clé changée) ;
  - `enum ProblemeCle: Error, Equatable, Sendable { case absente, plusieurs(Int), droits, illisible }` ;
  - `enum EquipeSignature`, avec :
    - `static func lire() -> String?` (`SecCodeCopySelf`) ;
    - `static func equipe(infos: [String: Any]) -> String?` (la lecture pure, testée) ;
  - `@MainActor final class JetonFournisseur`, avec :
    - `init(cle: CleAPNs, equipe: String)` ;
    - `func jeton(maintenant: Date) throws -> String` ;
    - `func invalider()` ;
  - `protocol EnvoyeurAPNs: Sendable { func envoyer(jeton: String, corps: Data, enTetes: [String: String],
    environnement: EnvironnementAPNs) async -> ReponseAPNs; func renouvelerConnexion() }` ;
  - `final class ClientAPNs: EnvoyeurAPNs`, avec
    `init(configuration: URLSessionConfiguration = .ephemeral, hotes: [EnvironnementAPNs: URL]? = nil, delai: TimeInterval = 15)`.

Règles :
- **`charger`** retient les seuls fichiers `AuthKey_[A-Z0-9]{10}.p8` du dossier.
  - Aucun : `absente`. Plusieurs : `plusieurs(n)`.
  - Le dossier doit être en 700 (aucun bit pour le groupe ni les autres), le fichier en 600 ou 400, et le propriétaire
    doit être `getuid()`. Sinon : `droits`.
  - Un contenu qui n'est pas une clé P-256 PKCS#8 en PEM : `illisible`.
  - La clé n'est relue qu'à l'appel ; rien de son contenu n'entre dans une description, un miroir ni un message.
- **`jeton`** :
  - en-tête `{"alg":"ES256","kid":<idCle>}`, corps `{"iat":<secondes>,"iss":<équipe>}`, en JSON trié, encodés en
    base64url sans remplissage ;
  - signature `rawRepresentation` de 64 octets ;
  - réutilisé tant qu'il a moins de 3 000 s ; refait à 3 000 s ; après `invalider()`, refait seulement s'il a 1 200 s
    ou plus.
- **`ClientAPNs.envoyer`** :
  - refuse un jeton qui n'est pas `^[0-9a-f]+$` : `definitive("jeton")`, sans requête ;
  - sinon, `POST <hôte>/3/device/<jeton>` avec les en-têtes reçus, puis `ReponseAPNs.classer(statut:raison:)` (raison
    lue dans `{"reason": …}`, nil si le corps ne se lit pas) ;
  - une erreur de transport se réduit à `transport((error as? URLError)?.code.rawValue ?? -1)`, sans jamais employer
    `localizedDescription`, `failingURL` ni `userInfo` ;
  - `renouvelerConnexion()` remplace la session : une clé neuve ne réemploie jamais une connexion ouverte avec
    l'ancienne.

- [x] **Étape 1 : écrire les tests, rouges.** Dans `CleAPNsTests`, avec une clé créée par `P256.Signing.PrivateKey()`,
  écrite en `pemRepresentation` dans un dossier temporaire :
  - `aSingleKeyWithMode600Loads` ;
  - `aKeyWithMode400Loads` ;
  - `noKeyIsAbsent` ;
  - `twoKeysAreRefused` ;
  - `aKeyReadableByOthersIsRefused` (644 et 640) ;
  - `aFolderOpenToOthersIsRefused` (755) ;
  - `aFileNamedOtherwiseIsIgnored` (`AuthKey.p8`, `cle.p8`) ;
  - `aKeyThatIsNotPEMIsUnreadable` ;
  - `aKeyOfAnotherCurveIsUnreadable` (P-384) ;
  - `neitherDescriptionNorDumpShowsTheKey` : `String(describing:)` et `dump` ne contiennent ni l'identifiant, ni une
    ligne du PEM, ni `-----BEGIN` ; témoin : le PEM écrit, lu par le test, contient bien `-----BEGIN` ;
  - `theTeamIsReadFromTheSigningInformation` : dix caractères, absente, malformée.

  Dans `JetonFournisseurTests` :
  - `theTokenIsAnES256JWTOverTheKeyIdAndTeam` : trois parties, en-tête et corps relus, signature vérifiée par la clé
    publique ;
  - `theTokenIsReusedForFiftyMinutes` : identique à 2 999 s, neuf à 3 000 s ;
  - `anInvalidatedTokenIsRenewedOnlyAfterTwentyMinutes` : identique à 1 199 s, neuf à 1 200 s.

  Dans `ClientAPNsTests`, avec un `URLProtocol` de test posé sur la configuration :
  - `theRequestGoesToTheDevicePathWithTheHeaders` ;
  - `aResponseIsClassedByStatusAndReason` (410 `Unregistered`) ;
  - `anUnreadableBodyClassesByStatusAlone` ;
  - `aTokenThatIsNotHexIsNeverSent`, aucune requête reçue ;
  - `renewingTheConnectionUsesANewSession` ;
  - `aTransportFailureNeverQuotesTheToken` : une vraie session vers `https://127.0.0.1:1`, port fermé. Le résultat est
    `transport` d'un code `URLError` ; ni sa description ni son `texteJournal` ne contiennent le jeton ; témoin : la même
    recherche trouve le jeton dans une chaîne qui le contient (observation 0284).

  Commit des tests, bilan rouge.
- [x] **Étape 2 : implémenter**, puis la suite verte.
- [x] **Étape 3 : mutations**, une ligne par règle. Au moins :
  - droits testés par `& 0o007` seulement ;
  - fichier sans identifiant accepté ;
  - 3 000 changé en 3 600 ;
  - garde des 20 min retirée ;
  - `localizedDescription` dans le transport ;
  - contrôle hexadécimal retiré ;
  - miroir par défaut rétabli.
- [x] **Étape 4 : commit.**

### Tâche 5 : le suivi sur le Mac (`Sources/Jalons`)

**Fichiers :**
- Créer : `Sources/Jalons/SuiviEnDirect.swift`, `Tests/JalonsAppTests/SuiviEnDirectTests.swift`,
  `Tests/JalonsAppTests/FakeEnvoyeurAPNs.swift`.
- Modifier : `Sources/Jalons/PublicationStore.swift` (`LecteurSuivi`, `LectureSuivi`), `Sources/Jalons/CloudKitStore.swift`
  (`lireSuivi()`, `static func lecture(_ record: CKRecord?) -> LectureSuivi`), `Sources/Jalons/PublicationSetup.swift`,
  `Sources/Jalons/AppModel.swift`, `Sources/Jalons/JalonsApp.swift`, `Sources/Jalons/MenuContent.swift`,
  `Tests/JalonsAppTests/FakePublicationStore.swift` (le faux lit aussi la demande), `Tests/JalonsAppTests/PublicationSetupTests.swift`,
  `Tests/JalonsAppTests/CloudKitStoreTests.swift`. Les conformes de `PublicationStore` se relèvent par la recherche des
  contraintes globales (observation 0290).

**Interfaces :**
- Consomme : tout ce que produisent les Tâches 2 à 4 ; `SnapshotBuilder.roadmaps(_:home:)`, `PublicationInput`,
  `PublicationJournal`.
- Produit :
  - `enum LectureSuivi: Sendable, Equatable { case absente, illisible, lue(DemandeSuivi) }` ;
  - `protocol LecteurSuivi: Sendable { func lireSuivi() async throws -> LectureSuivi }`, auquel `CloudKitStore` se
    conforme (`CKDatabase.record(for:)`, `unknownItem` et zone absente → `absente`) ;
  - `@MainActor @Observable final class SuiviEnDirect` :
    - son initialiseur : `init(lecteur: any LecteurSuivi, envoyeur: any EnvoyeurAPNs,
      cle: @escaping () -> Result<CleAPNs, ProblemeCle>, equipe: @escaping () -> String?, mac: String, home: String,
      input: @escaping @MainActor () -> PublicationInput?, journal: PublicationJournal?,
      relecture: Duration = .seconds(60), fenetre: Duration = .seconds(10), horloge: @escaping () -> Date = Date.init)` ;
    - `start()`, `stop()`, `var menuLine: String?` ;
    - et, pour les tests, `func evaluer() async`, qui lit, décide et envoie une fois ;
  - `AppModel.suiviEnDirect: SuiviEnDirect?` et `AppModel.activiteLine: String?`, que `MenuContent` affiche sous la
    ligne de publication.

Règles :
- **`start()`** écrit `activite | depart relecture_s=60`, évalue aussitôt, puis à chaque relecture. Une entrée qui change
  (observation comme dans `ICloudPublisher.observe`) évalue après la fenêtre. Une minuterie évalue à
  `DecideurSuivi.prochainInstant`. Une évaluation à la fois : celle qui arrive pendant une autre est refaite une fois
  après elle.
- **`evaluer()`** :
  1. Lire la demande.
     - Erreur de lecture : rien ne change ; `activite | demande etat=injoignable` au changement.
     - `absente` : mémoire oubliée, ligne du menu à nil, `activite | demande etat=absente` au changement.
     - `illisible` : `etat=illisible`, une fois.
     - Une demande d'un autre Mac (`demande.mac` différent) : ignorée ; `activite | demande etat=autre-mac`, une fois.
     - Une demande nouvelle (autre jeton) : `activite | demande etat=lue debut_s=<âge> environnement=<…>`.
  2. Charger la clé et l'équipe à chaque demande nouvelle, et à chaque relecture tant qu'un problème dure ou que la date
     du fichier change. Problème : ligne du menu (V6), `activite | cle etat=<absente|plusieurs|droits|illisible>` ou
     `activite | equipe etat=absente` au changement, rien n'est envoyé. Clé chargée : `activite | cle etat=ok` au
     changement, et `envoyeur.renouvelerConnexion()` si la clé a changé.
  3. Instantanés par `SnapshotBuilder.roadmaps(input, home:)`, feuille par `Suivi.feuille`, état par
     `Suivi.etat(…, calculeLe: horloge())`, âge de l'attente par `Suivi.attenteDepuis`, envoi par
     `DecideurSuivi.decider`.
  4. Envoyer : `JetonFournisseur.jeton`, `ChargeActivite.corps` et `enTetes`, puis `envoyeur.envoyer`. Une erreur
     `tropGrosse` écrit `activite | refus classe=taille octets=<N>` et met la mémoire en `arretee`, sans envoi. Mémoire
     par `DecideurSuivi.apres`.
  5. Journal : `activite | envoi evenement=<…> raison=<…> priorite=<…> statut=200 duree_ms=<…>`, ou
     `activite | refus <texteJournal>` ; `activite | fin raison=<…>` après une fin acceptée.
  6. Selon la réponse : `authentification`, `invalider()` ; `cle`, la ligne « Apple refuse la clé » et plus aucun envoi
     tant que la date du fichier de la clé ne change pas ; `transport` répétés depuis plus de 300 s (strict),
     « envoi en échec depuis HH:MM ».
- **`PublicationSetup.make`** crée le suivi après l'éditeur, avec le même magasin, et le démarre ; aucun refus n'en crée
  un.

- [x] **Étape 1 : écrire les tests, rouges.** Avec un lecteur, un envoyeur, une clé et une horloge factices, et l'entrée
  d'une feuille inventée :
  - `withoutADemandeNothingIsSent` ;
  - `aNewDemandeIsSentAtTheFirstEvaluation` : `update`, priorité 10, en-tête `apns-topic`, `content-state` égal à
    `Suivi.etat` de l'entrée ;
  - `aCheckedTaskIsSentAfterTheWindow` : rien avant la fenêtre, priorité 10 après ;
  - `aWaitOfTwoMinutesEndsTheFollowOnTime` : la minuterie de `prochainInstant` évalue à 120 s ;
  - `aDemandeForAnotherMacIsIgnored` ;
  - `aMissingKeySaysSoInTheMenuOnlyWhenADemandeExists` ;
  - `aKeyOpenToOthersIsNamedInTheMenu` ;
  - `aKeyBackInPlaceSaysOkAndRenewsTheConnection` ;
  - `anUnsignedJalonsSaysSo` ;
  - `aDeadTokenStopsSendingUntilANewToken` ;
  - `aRejectedKeyStopsSendingAndSaysSo` ;
  - `anExpiredProviderTokenIsRenewed` : un JWT neuf à la relecture suivante, 20 min passées ;
  - `aTooLargeBodyIsJournaledAndStops` ;
  - `anUnreachableDemandeChangesNothing` ;
  - `theDemandeDisappearsAndNothingIsSent` ;
  - `anUnreadableDemandeIsJournaledOnce` ;
  - `aFinishedPlanEndsAndTheJournalSaysWhy` ;
  - `aTransportFailureIsRetriedAtTheNextRead` ;
  - `repeatedTransportFailuresSayTheTimeAfterFiveMinutes` : rien à 300 s, la ligne à 301 s ;
  - `theJournalNeverHoldsTheTokenEvenOnARealFailure` : le vrai `ClientAPNs` vers `https://127.0.0.1:1` et un vrai
    `PublicationJournal` dans un dossier temporaire. Le fichier du journal porte `activite | refus classe=transport`, et
    ne contient ni le jeton ni le JWT ; témoin : la même recherche les trouve dans une copie où on les a plantés
    (observation 0284) ;
  - `anEvaluationAskedDuringAnotherRunsOnceAfterIt` : une demande lue pendant un envoi en cours est évaluée une fois,
    juste après lui, jamais perdue (observation 0371) ;
  - `stopCancelsTheTimers`.

  Dans `CloudKitStoreTests` :
  - `aDemandeRecordReadsAsLue` ;
  - `aMalformedDemandeIsUnreadable` ;
  - `noRecordIsAbsent`.

  Dans `PublicationSetupTests` :
  - `theSuiviStartsOnlyAfterEveryGuard` : un refus de droits, d'identité ou de verrou ne crée ni magasin ni suivi.

  Commit des tests, bilan rouge.
- [x] **Étape 2 : implémenter**, puis la suite verte.
- [x] **Étape 3 : mutations**, une ligne par règle. Au moins :
  - menu dit sans demande ;
  - évaluation concurrente permise ;
  - clé non relue à la relecture ;
  - demande d'un autre Mac servie ;
  - suivi créé avant le verrou ;
  - jeton écrit au journal ;
  - borne des 300 s en `>=`.
- [x] **Étape 4 : commit.**

### Tâche 6 : l'iPhone — réglage, démarrage, jeton, fin (`JalonsLecture`, `iPhone/`)

**Fichiers :**
- Modifier :
  - dans `JalonsLecture` : `CloudKitSourceZone.swift` (conformité à `DepotZone`, avec
    `static func enregistrementSuivi(_ demande: DemandeSuivi) -> CKRecord`), `Frise.swift` (`PlanAffiche.nom`,
    `PlanSuivable`, `Frise.plansSuivables`), `ModeleZone.swift` (`etatSuivi(nom:plan:)`, `macDeFeuille(nom:)`) ;
  - dans l'app : `iPhone/PartageActivite/AttributsSuivi.swift` (`ContentState = EtatSuivi`), `ReglagesView.swift`,
    `FriseView.swift`, `Composition.swift`, `JalonsiPhoneApp.swift`, `Liens.swift` (`source(_:)`), `Fixtures.swift` ;
  - `iPhone/project.yml` (clé `JalonsEnvironnementAPNs: development` dans l'`Info.plist` de l'app, à côté
    d'`aps-environment`), `iPhone/captures.sh`.
- Créer : `Sources/JalonsLecture/DepotZone.swift`, `Sources/JalonsLecture/ReconciliationSuivi.swift`,
  `Tests/JalonsLectureTests/SuiviIPhoneTests.swift`, `iPhone/Jalons/ModeleActivite.swift`.
- Retirer : `iPhone/Jalons/TemoinActivite.swift`.
- `SourceZone` ne change pas : ses deux conformes (`SourceFactice`, `SourceFixture`) restent intacts. Vérifié par la
  recherche des conformes des contraintes globales.

**Interfaces :**
- Consomme : `EtatSuivi`, `DemandeSuivi`, `CloudSchema.Suivi`, `Suivi` (Tâche 2).
- Produit :
  - `public protocol DepotZone: Sendable { func deposerSuivi(_ demande: DemandeSuivi) async throws;
    func retirerSuivi() async throws }`, auquel `CloudKitSourceZone` se conforme ;
  - `public struct PlanSuivable: Sendable, Equatable, Identifiable` (`id` = `nom`, `libelle`, `phase`) ;
    `Frise.plansSuivables: [PlanSuivable]` ;
  - `ModeleZone.etatSuivi(nom: String, plan: String) -> EtatSuivi?` (`calculeLe` = `publieLe` de la feuille) et
    `ModeleZone.macDeFeuille(nom: String) -> String?` ;
  - pour la réconciliation :
    - `public struct ActiviteVue: Sendable, Equatable` (`id`, `feuille`, `plan`, `aUnJeton: Bool`, `debut: Date`,
      `etatPublie: EtatSuivi?`) ;
    - `public enum ActionSuivi: Sendable, Equatable { case terminer(id: String, immediate: Bool), deposer(id: String),
      retirer }` ;
    - `public enum ReconciliationSuivi` :
      - `static func reglageActif(_ valeur: Any?) -> Bool` (absente = coupé) ;
      - `static func actions(reglage: Bool, activites: [ActiviteVue], depot: String?, maintenant: Date)
        -> [ActionSuivi]` ;
      - `static func surFin(_ finie: String, enCours: [ActiviteVue]) -> ActionSuivi?` ;
  - `Liens.source(_ url: URL) -> String?` (la valeur de `source` dans la requête).

Règles :
- **`plansSuivables`** : les plans dont `checked < total`, dans l'ordre des phases. Libellé « Plan 6a — <titre> » si
  `Suivi.libellePlan` rend un libellé, sinon « Phase 6 — <titre> ». Aucun pour une feuille en échec.
- **`actions`**, dans cet ordre :
  1. Réglage coupé : `terminer` chaque Activité (immédiate), puis `retirer` s'il y a un dépôt.
  2. Plusieurs Activités : `terminer` (immédiate) toutes sauf la plus récente (`debut`).
  3. L'Activité restante, si son `etatPublie` est une fin ou si `debut + 28 200` est passé : `terminer` (retrait de
     15 min, I4), puis `retirer`.
  4. Sinon, l'Activité restante avec un jeton : `deposer` (I8, écriture idempotente, même si le dépôt dit déjà son
     identifiant).
  5. Aucune Activité et un dépôt : `retirer`.
  6. Une Activité sans jeton : rien, on l'attend.
- **`surFin`** : `retirer` seulement si aucune autre Activité ne tourne ; sinon rien (I8).
- **`ModeleActivite`** (`@MainActor @Observable`, l'app seule ; en mode `-fixture`, c'est `FixtureActivite` de la
  Tâche 7 qui démarre une Activité, sans dépôt ni CloudKit) :
  - `suivre(nom:titreFeuille:plan:)` démarre la nouvelle Activité par
    `Activity<AttributsSuivi>.request(…, content: ActivityContent(state: etat, staleDate: publieLe + 3600),
    pushType: .token)`, puis termine l'ancienne (immédiate). La fin de l'ancienne passe par `surFin`, qui voit la
    nouvelle et ne retire rien ;
  - `arreter()` termine tout (`.immediate`), puis retire la demande ;
  - `reconcilier()` applique `ReconciliationSuivi.actions` ;
  - suit `pushTokenUpdates` (chaque jeton se dépose : `DemandeSuivi` avec `feuille`, `ModeleZone.macDeFeuille`, `plan`,
    `debut`, l'environnement et l'identifiant) et `activityStateUpdates` (`ended` ou `dismissed` passent par `surFin`).
  - Journal : `activite reglage=<actif|coupe>`, `activite demarree`, `activite jeton octets=<N> depot=<ok|echec>
    erreur=<code>`, `activite fin etat=<…>`, `activite reconciliation actions=<N>`. Une ouverture par
    `jalons://feuille/<nom>?source=activite` écrit `lien source=activite` : elle date le regard de Djoko au banc
    (observation 0370) ; les widgets, sans `source`, n'écrivent rien de tel.
  - L'environnement vient de la clé `JalonsEnvironnementAPNs` de l'`Info.plist`.
- **Réglages (V1)** : clé `activiteEnDirect` du groupe d'apps, lue par `ReconciliationSuivi.reglageActif` ; lignes
  d'état (V1) ; « Ouvrir les Réglages » ouvre `UIApplication.openSettingsURLString`.
- **Frise (V2)** : un `ToolbarItem(placement: .topBarTrailing)` avec un `Menu`, seulement si le réglage est actif. Si
  `areActivitiesEnabled` est faux, le menu n'a qu'un élément, « Activités en direct refusées », qui ouvre les Réglages.
- **Réconciliation** au lancement (`DelegueApp`) et à chaque passage au premier plan (`Racine`), après la lecture.

- [x] **Étape 1 : écrire les tests, rouges** (`SuiviIPhoneTests`) :
  - `theSettingIsOffByDefault` : `reglageActif(nil)` faux, `reglageActif(true)` vrai ;
  - `aCheckedPlanIsNotFollowable` ;
  - `followablePlansKeepThePhaseOrderAndTheirLabels` ;
  - `aFailedSheetHasNoFollowablePlan` ;
  - `theInitialStateIsTheMacsStateAtItsPublicationTime` ;
  - `turningTheSettingOffEndsEveryActivityAndWithdrawsTheDemande` ;
  - `aSecondActivityEndsTheOlderOne` ;
  - `anEndedStateEndsTheActivityLocally` : un `etatPublie` `fini`, puis `debut` + 28 200 s passés ;
  - `aRunningActivityRedepositsItsDemande` ;
  - `noActivityButADepositWithdrawsIt` ;
  - `anActivityWithoutTokenWaits` ;
  - `endingTheOldActivityNeverWithdrawsTheNewDemande` (`surFin` avec une autre Activité en cours, puis seule) ;
  - `theActivityLinkCarriesItsSource` (`Liens.source`, et `Liens.feuille` inchangé sur la même URL) ;
  - `theDemandeRecordCarriesTheSchemaFieldsOnly` : type `Suivi`, nom `suivi`, sept champs exactement.

  Commit, bilan rouge.
- [x] **Étape 2 : implémenter**, `TemoinActivite.swift` retiré, puis la suite verte et `verifier.sh` (code 0).
- [x] **Étape 3 : captures.** Mode `-fixture complet -reglages`, réglage actif dans le scénario : la section « Activité en
  direct ». Mode `-fixture complet -ouvrir <feuille inventée>` : la frise avec son bouton « Suivre en direct ». En clair et
  en sombre, lues contre V1 et V2 ; captures dans l'espace du plan.
- [x] **Étape 4 : mutations**, une ligne par règle d'`actions`, de `surFin` et de `plansSuivables`, puis commit.

### Tâche 7 : les vues de l'Activité (`iPhone/PartageActivite`, extension des widgets)

**Fichiers :**
- Créer : `iPhone/PartageActivite/VuesActivite.swift`, `iPhone/Widgets/ActiviteJalons.swift`,
  `iPhone/Jalons/FixtureActivite.swift` (démarre une Activité locale, `pushType: nil`, en mode `-fixture` seulement, sans
  CloudKit ni dépôt).
- Modifier : `iPhone/Widgets/WidgetsJalons.swift` (le faisceau : `WidgetJalons()` et `ActiviteJalons()`),
  `iPhone/Jalons/GalerieView.swift` (familles `activite-ecran`, `activite-compacte`, `activite-depliee`),
  `iPhone/Jalons/Fixtures.swift` (états inventés : en cours, attend, ancien, fini, fin par attente, introuvable, arrêté,
  plan sans tâche, plan sans lettre, titre de 80 caractères), `iPhone/captures.sh`.
- Retirer : `iPhone/Widgets/ActiviteTemoin.swift`.

**Interfaces :**
- Consomme : `AttributsSuivi`, `EtatSuivi`, `Suivi.ligne`, `AnneauDAvancement`, `Signes`, `Teinte` (`JalonsSignes`).
- Produit : `struct VueSuiviEcran: View` (`attributs`, `etat`, `ancienne: Bool`, `fuseau`), `VueSuiviCompacteGauche`,
  `VueSuiviCompacteDroite`, `VueSuiviMinimale` et `VueSuiviDepliee` ; `struct ActiviteJalons: Widget`.

Règles :
- **Textes et signes** : ceux de V3 à V5, formes avec et sans lettre ; couleurs par `Teinte`, glyphes par `Signes` :
  `Signes.avertissement` pour l'heure ancienne, la main de `Signes.attente([.question])` pour « t'attend ».
- **Heure** : `calculeLe` en fr_FR, « 16:05 » le jour même, « 4 déc. à 16:05 » un autre jour ; orange et triangle quand
  `context.isStale`.
- **Lien** : `.widgetURL(URL(string: "jalons://feuille/\(attributs.feuille)?source=activite"))`.
- **Largeurs** : aucune vue n'emploie `.fixedSize()` sur un texte vivant (observation 0366) ; la largeur se borne par
  `.frame(maxWidth:)` ou `lineLimit`.

- [x] **Étape 1 : vues, widget et `FixtureActivite`**, puis `verifier.sh` (code 0).
- [x] **Étape 2 : captures de la galerie** (`captures.sh`), un scénario par état, en clair et en sombre. Contrôles :
  - OCR des textes attendus ;
  - `aStaleActivityShowsTheHourInOrangeWithTheTriangle` : un compte de pixels orange dans la zone de l'heure de la
    capture « ancienne », au-dessus d'un seuil, et nul sur la capture « en cours » (témoin) ;
  - image non vide de chaque zone (pixels qui s'écartent du fond).

  La galerie ne prouve que la mise en page dans l'app.
- [-] **Étape 3 : banc d'hôte au simulateur (observation 0366).** Simulateur iPhone 17 Pro (Dynamic Island), aucun autre
  démarré. Construction signée pour le simulateur ; l'app lancée en mode `-fixture activite-en-cours` démarre une Activité
  par `FixtureActivite`, sans push et sans iCloud.
  - Dynamic Island compacte : l'app passe en arrière-plan par `simctl launch` d'une autre app, puis capture par
    `simctl io booted screenshot`.
  - Écran verrouillé : menu *Device › Lock* du Simulateur, par l'outil de commande de l'ordinateur, avec l'accord de
    Djoko pour l'app Simulator.
  - Contrôle d'image non vide de chaque zone ; la région de l'extension se relève dans son journal (« locale: »).

  Si l'écran verrouillé ne se capture pas au simulateur, le banc de l'iPhone (Tâche 9) le couvre seul : le noter.

  Reportée au banc de la Tâche 9 (arbitrage du registre, 08/12) : une vraie Activité sur l'iPhone, à l'écran verrouillé
  et dans la Dynamic Island, couvre ce banc mieux que le simulateur, dont le verrouillage demandait l'accord de Djoko.
- [x] **Étape 4 : commit.**

### Tâche 8 : relecture finale de la branche (Opus)

- [x] **Étape 1 : préparer.** Le contrôleur pointe chaque mineur des relectures de tâche contre la tête et ne transmet que
  ceux qui restent (plans-djoko, règle 7). La fiche nomme en tête la révision figée (`git rev-parse activite-en-direct`).
  Le relecteur lit une copie détachée à ce commit (`.superpowers/wt-relecture-finale-6a`) ; la fiche nomme les gestes
  interdits : checkout, switch, stash, reset, clean. Le coût du relecteur s'annonce à Djoko au lancement.
- [x] **Étape 2 : la fiche demande** :
  - les cinq points de relecture, et les anti-buts de la spec un à un ;
  - toutes les sorties de `Suivi.etat`, `DecideurSuivi.decider`, `prochainInstant` et `apres`, `ReponseAPNs.classer`,
    `ReconciliationSuivi.actions` et `surFin`, et `CleAPNs.charger` (verification-djoko, règle 3) ;
  - la chasse au secret : `git grep -n -E "localizedDescription|failingURL|userInfo"` dans le code neuf, avec un témoin
    connu (`CloudKitSourceZone.swift`, qui en a) ; aucune écriture de journal qui reçoive un jeton, un JWT ou un chemin
    de clé ; droits de la clé contrôlés avant toute lecture ;
  - les droits des trois cibles iPhone et `NSSupportsLiveActivities` ;
  - le balayage d'anonymat de chaque commit (`git log -p main..activite-en-direct`), par les formes du garde plus
    `AuthKey_[A-Z0-9]{10}`, `eyJ[A-Za-z0-9_-]{10,}` et les chaînes hexadécimales de la longueur du jeton relevée en E1 ;
  - la lecture des captures des Tâches 6 et 7, celles du simulateur comprises.
- [x] **Étape 3 : rapport** dans `relecture-finale.md` de l'espace du plan. Les corrections partent à un agent neuf, du
  plus petit modèle qui convient (plans-djoko, règle 5), et se relisent.
- [x] **Étape 4 : suites vertes sur la tête corrigée** : six bilans, Python, `verifier.sh`, `captures.sh`.

### Tâche 9 : banc avec Djoko, sur l'iPhone

Chaque message du banc dit à Djoko ce qu'il fait, quand, et ce qu'il regarde ; une question appelle des alternatives ; la
lecture d'une mesure et le feu vert du passage suivant sont deux messages (tests-djoko, règle 18).

- [x] **Étape 1 : préparation, sans Djoko.**
  - **Dépôt de banc `~/Dev/jalons-banc`** :
    - `git init`, identité noreply du dépôt, aucun dépôt distant ;
    - une spec `docs/superpowers/specs/2026-12-08-banc-design.md` dont la feuille de route a une seule case, « Phase 1 :
      essai » ;
    - un plan `docs/superpowers/plans/2026-12-08-banc-phase-1-essai.md` : quatre tâches de deux cases, titres inventés ;
      un second plan `…-banc-phase-1b-essai.md` à deux tâches, pour le passage direct d'un plan à l'autre.
  - **Instruments essayés sur une ligne connue** : journal système, plantages, journal de l'app, `publication.log`.
  - **L'iPhone est joignable** : `devicectl list devices`, lu champ par champ. Sinon, la relance de `remotepairingd` et
    de `CoreDeviceService` se demande à Djoko (mémoire « iPhone sans fil et CoreDevice »).
  - **Aucune demande restée de l'essai** : la candidate, à son départ (étape 2), écrit `activite | demande etat=absente`.
- [x] **Étape 2 : la candidate du Mac (I9).**
  - `git grep -n -E '0\.6\.0'` dans toute la copie, chaque occurrence classée (à monter, historique, autre composant ;
    `scripts/tests/test_publication.py` en porte) ; `VERSION="0.7.0"` dans `scripts/build-app.sh` ; les tests Python
    (102) passent ; commit.
  - `garde.local.txt` copié de la copie principale par `cp -p`, `git check-ignore` du fichier, mode relu (600).
  - Répétition d'abord : `/usr/bin/env NOTARISER=0 /bin/bash scripts/publier.sh --repetition 0.7.0`. Attendu :
    « produits : build/repetition/0.7.0 », aucun refus du profil.
  - `bash scripts/publier.sh 0.7.0`, session déverrouillée, Djoko présent, dans un onglet derrière une liste blanche,
    attendu par `guetter.sh`. Attendu : « notarisation acceptée », « produits : build/publication/0.7.0 ».
  - Dossier renommé `build/publication/0.7.0-candidate-1`.
  - `installer-0.7.0-candidate-1.sh`, recopié de `installer-0.6.0.sh` (espace de la phase 3) par différence :
    version attendue 0.6.0, mise de côté dans `~/Library/Caches/jalons-build/installee-avant-0.7.0-candidate-1`,
    jamais effacée.
  - Djoko donne son « prêt » dans un message à lui. Puis `pgrep -x Jalons`, deux fois à 10 s d'écart. Le journal porte
    `depart`, `publication raison=depart`, `activite | depart`, `activite | demande etat=absente`.
  - La candidate suit la spec du banc : `open -g -a Jalons <spec du banc>`.
- [x] **Étape 3 : l'iPhone.** `iPhone/construire.sh` (Production). L'app installée se reconnaît par son numéro de
  compilation. Djoko active « Suivre un plan en direct » ; le journal porte `activite reglage=actif`.
- [x] **Étape 4 : témoin du producteur.** Le contrôleur coche une case du plan du banc à une heure notée : ligne
  `changement` dans `publication.log`, frise du Mac à jour.
- [x] **Étape 5 (Djoko) : suivre.** Frise du banc sur l'iPhone, bouton « Suivre en direct », « Phase 1 — <titre> ».
  Attendu :
  - l'Activité paraît aussitôt ;
  - le Mac écrit `activite | demande etat=lue`, `cle etat=ok`, puis `envoi … raison=changement statut=200`, moins de 70 s
    après le toucher.

  Question : « Que montre l'écran verrouillé ? a) Phase 1 · tâche k sur 4 avec l'heure ; b) autre chose (quoi) ;
  c) rien. »
- [x] **Étape 6 : cinq mesures.** Avant une mesure « fermée », Djoko ferme l'app. Le contrôleur termine une tâche (ses
  deux cases) à une heure notée par `date`, et note `changement`, puis `envoi … statut=200`. La réception se date dans
  les lignes de `liveactivitiesd`. Djoko touche l'Activité dès qu'il voit la ligne changer : la ligne
  `lien source=activite` date son regard (observation 0370). Le toucher ouvre l'app : l'état de la mesure suivante se
  rétablit avant elle.
  - Attendu (supposé, mesuré ici) : moins d'une minute de la case à l'écran, cinq fois sur cinq.
  - États de l'app, un par mesure (observation 0383) : fermée, en arrière-plan, au premier plan ; iPhone verrouillé
    pour deux mesures.

  Cases de mesure :
  - [x] Mesure 1
  - [x] Mesure 2
  - [x] Mesure 3
  - [x] Mesure 4
  - [x] Mesure 5
- [x] **Étape 7 : budget, battement et heure ancienne.**
  - Rafale (D8) : quinze cases en 30 min, réparties dans des tâches. Le journal du Mac dit la priorité de chaque envoi ;
    les lignes de `liveactivitiesd` donnent l'heure de réception. Question : « La ligne et l'anneau ont-ils suivi ? a) la
    ligne aussitôt, l'anneau à quelques minutes près ; b) un retard sur la ligne (lequel) ; c) des mises à jour
    sautées ». Un rationnement vu se note dans « Risques ».
  - 20 min sans changement : `envoi … raison=battement priorite=5 statut=200`, et l'heure de l'écran verrouillé avance.
    Question en alternatives.
  - Heure ancienne, par le chemin réel, avec l'accord de Djoko : le contrôleur quitte la candidate par son PID à une heure
    lue par `date`, Djoko lit l'écran verrouillé à 61 min (« a) l'heure en orange avec le triangle ; b) l'heure normale ;
    c) l'Activité a disparu »), puis la candidate se relance. Sans cet accord, le verdict dit l'heure ancienne prouvée
    par E2 et la galerie seulement.
- [x] **Étape 8 (Djoko) : l'attente (D9).** Djoko ouvre une session témoin dans `~/Dev/jalons-banc` et lui demande de
  lui poser une question.
  - La frise du Mac montre la main sur le plan, pas dans l'en-tête. Sinon, la mesure ne part pas : la session travaille
    alors dans une copie de travail du dépôt de banc.
  - Attente brève : Djoko répond en moins de 2 min. Attendu : « t'attend » aussitôt, puis le suivi reprend. Question en
    alternatives.
  - Attente longue : une seconde question, sans réponse. Attendu : « t'attend » aussitôt, puis `activite | fin
    raison=attente` à 2 min ; la Dynamic Island se vide, et l'écran verrouillé garde « … t'attend » environ 15 min.
    Questions en alternatives à chacun des deux moments.
- [x] **Étape 9 (Djoko) : le passage d'un plan à l'autre, puis la fin par plan fini.**
  - Suivi du plan 1, puis, sans l'arrêter, suivi du plan 1b depuis le menu. Attendu : une seule Activité, la
    nouvelle ; le Mac écrit `demande etat=lue` pour le nouveau jeton et l'envoie ; aucune ligne `demande etat=absente`
    entre les deux.
  - Le contrôleur coche toutes les cases restantes du plan 1b. Attendu : `fin raison=fini`, « Phase 1 : plan fini »
    15 min.
- [x] **Étape 10 (Djoko) : arrêter et couper.**
  - « Arrêter le suivi » : l'Activité disparaît aussitôt, et le Mac écrit `demande etat=absente` en moins de 70 s.
  - Puis un suivi et l'interrupteur coupé : même attendu. Questions en alternatives.
- [x] **Étape 11 : la clé absente.** Le contrôleur renomme l'unique `AuthKey_*.p8` du dossier en ajoutant
  `.mise-de-cote`, par motif, après avoir vérifié qu'un seul fichier y répond, sans le lire ni l'afficher. Djoko suit un
  plan : la ligne « Activité en direct : clé APNs absente » paraît dans le menu du Mac (question en alternatives). Puis
  le nom d'origine revient, et le journal écrit `cle etat=ok`. Droits relus par `stat` avant et après.
- [x] **Étape 12 : relevés.** Rapports de plantage après chaque étape, aucun de Jalons. Les journaux du Mac et de l'iPhone
  ne contiennent aucune chaîne hexadécimale de la longueur du jeton relevée en E1 ou plus, ni `eyJ` en tête d'un mot,
  cherchés par forme (`/usr/bin/grep -E`). La même recherche trouve d'abord une chaîne de chaque forme plantée dans une
  copie du journal : c'est son témoin positif (observation 0284).
- [x] **Étape 13 : registre et verdict.** Chaque critère avec sa mesure et sa source :
  - l'apparition ;
  - les cinq mesures et la rafale ;
  - le battement et l'heure ancienne ;
  - l'attente brève et la fin par attente ;
  - le passage d'un plan à l'autre, la fin par plan fini, l'arrêt et l'interrupteur ;
  - la clé absente ;
  - aucun plantage, aucun secret dans un journal.

  Un écart revient à Djoko avant la Tâche 10.

### Tâche 10 : report sur `main`, spec, backlog et clôture de 6a

- [x] **Étape 1 : spec et backlog, dans la copie.**
  - Spec : dans « Propriétés perçues » et au § 6, ce que le banc a donné ; dans « Risques », les mesures (délais, budget
    vu, heure ancienne). La case « Phase 6 » reste vide : elle se coche à la fin de 6b.
  - Backlog : une section « Phase 6a : reste du banc et mineurs », s'il y en a.
  - Commit sur `activite-en-direct`.
- [x] **Étape 2 : clôture**, liste fixe recopiée (plans-djoko, règle 20) :
  1. contrôle Jalons (`frise.png` non vide, `barre-des-menus.png` lue), statut du backlog posé ;
  2. inventaire de tout l'arbre ignoré de la copie (`git status --porcelain --ignored`) ; chaque fichier absent de la
     destination est copié sans écraser (`cp -pn`), prouvé par `diff -rq` au code 0 ;
  3. report sur `main` et copie des fichiers ignorés soumis à Djoko dans une même question ;
  4. l'espace du plan se garde jusqu'à la clôture de 6b (outils, vérifications, candidate, dépôt de banc) : la
     suppression se pose dans la liste de clôture de 6b.
- [ ] **Étape 3 : report sur `main`**, sur l'accord de Djoko. Relire d'abord la tête de `main` et la branche
  `capture-entiere` : si une autre session a fait bouger `main` sur les fichiers touchés, dire à Djoko ce qui change avant
  d'enchaîner (observation 0346). Puis :
  - `git -C ~/Dev/jalons merge --ff-only activite-en-direct`, ou un rebasage soumis à Djoko ;
  - les suites sur `main` : six bilans, Python, `verifier.sh` ;
  - le balayage d'anonymat de chaque commit à pousser, le garde `pre-push`, `git push`.
- [ ] **Étape 4 : passage à 6b.** Registre clos, coût mesuré des agents donné à côté de l'estimé ; le plan 6b part dans
  la même session (`~/.claude/CLAUDE.md`, « Une phase de plan, une seule session »).
