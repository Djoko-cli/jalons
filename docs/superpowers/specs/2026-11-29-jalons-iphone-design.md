# Jalons sur l'iPhone : conception

29/11/2026. Statut : validée par Djoko le 29/11/2026. Projet (plan complet) : spec, puis un plan par phase.

## Intention

Djoko suit ses feuilles de route dans Jalons, sur le Mac. Il veut les voir depuis son canapé, sur l'iPhone, pour deux
usages : suivre un plan en train de s'exécuter, et faire le point sur tous ses chantiers. Il veut aussi savoir quand un
plan attend son action : aujourd'hui, seule l'app Claude du Mac le lui dit (une alerte, ou une consultation à la main),
et un plan peut attendre des jours, voire des semaines.

## Buts, non-buts, anti-buts

**Buts**

1. Une app iOS dédiée, en lecture seule : la liste des feuilles de route suivies par Jalons sur le Mac, et la frise de
   chacune (phases, plans, tâches, avertissements), avec les mêmes calculs que le Mac.
2. « Vous attend » : sur le Mac (frise, barre des menus) et sur l'iPhone, les plans qu'une session de l'app Claude laisse en
   attente de Djoko, avec la question posée.
3. Une notification sur l'iPhone quand un plan se met à attendre Djoko ; désactivable dans l'app.
4. Des widgets (écran verrouillé, écran d'accueil) : l'anneau de la feuille principale, et le nombre de plans qui
   attendent.
5. En option, coupée par défaut : une Activité en direct pour un plan que Djoko choisit de suivre.

**Non-buts**

- Modifier un plan, cocher une tâche ou répondre à une session depuis l'iPhone.
- Lancer, reprendre ou piloter une session depuis Jalons.
- App Store, TestFlight, Apple Watch, partage avec un autre compte.

**Anti-buts** (ce qui ferait échouer le projet, même s'il marche)

- Un fichier d'un dépôt quitte le Mac : seul l'état calculé part, dans l'iCloud privé de Djoko.
- « Rien ne vous attend » affiché alors que les fiches de session sont illisibles : c'est « état des sessions inconnu ».
- Une erreur affichée comme un état vide ou vert (règle déjà tenue par le Mac, voir le README).
- Un état ancien affiché sans sa date : l'iPhone dit toujours quand le Mac a publié pour la dernière fois.
- Une Activité en direct qui traîne : l'option est coupée par défaut, et l'Activité finit d'elle-même.
- Un identifiant d'équipe, un nom réel ou un chemin absolu vers le dossier personnel dans le dépôt, qui est public.

## Propriétés perçues

Ce que Djoko perçoit, en exigences mesurables. Les chiffres sont **supposés** jusqu'à leur mesure, faite dans la phase
indiquée.

| Propriété | Exigence | Mesure |
|---|---|---|
| Fraîcheur à l'ouverture | L'app montre le dernier état publié en moins de 3 s, avec sa date | Phase 4, au banc |
| Tâche cochée sur le Mac | Visible sur l'iPhone, app au premier plan, en moins de 30 s | Phase 4, au banc |
| Plan qui se met à attendre | Notification sur l'iPhone en moins de 1 min, Mac réveillé | Phase 1 (iCloud seul : constaté, moins de 1 s), phase 5 (de bout en bout) |
| Une notification par attente | Jamais deux pour la même attente, même si le Mac republie ou redémarre | Phase 5, au banc |
| Volume des notifications (remplace les deux lignes précédentes à la version 0.7.0) | Rien sur l'iPhone quand Djoko est devant le Mac (activité il y a moins de 5 min, session ouverte), et l'alerte en place s'y retire ; absent, une attente qui dure 2 min se notifie, une seule fois ; au plus une alerte sonore toutes les 15 min, entre deux une mise à jour silencieuse, jamais de rappel ; une seule notification de Jalons dans le centre, qui compte les attentes de 2 min ou plus, baisse en silence quand l'une se règle, et part quand il n'en reste plus | Phase 6b, au banc (11/12/2026 : mesures en § 4 ; le retrait au retour et à zéro n'est pas mesuré sur l'appareil) |
| Attente résolue | Disparaît de l'app en moins de 30 s au premier plan, et dès son ouverture sinon ; des widgets à leur prochain rafraîchissement accordé par iOS (15 à 60 min), aussitôt à l'ouverture de l'app ou à l'arrivée d'une autre attente ; sa notification s'efface du centre de notifications à la lecture suivante de l'app ou de l'extension de notification | Phase 5, au banc |
| Heure des widgets | Chaque widget montre l'heure de ses données, en orange avec le triangle au-delà de 1 h | Phase 5, au banc |
| Âge de l'état | Toujours affiché ; mis en avant quand le Mac n'a rien publié depuis plus de 1 h | Phase 4 |
| Mêmes signes qu'au Mac | Mêmes glyphes et mêmes couleurs pour un même état | Phase 4, captures côte à côte |
| Activité en direct | N'apparaît que si Djoko la demande ; dit « vous attend » dès qu'une attente du plan naît, reprend si elle se règle en moins de 2 min, finit sinon ; finit aussi d'elle-même au plan fini et à 7 h 50 ; reste 15 min sur l'écran verrouillé après sa fin ; son heure passe à l'orange 1 h après le dernier envoi du Mac | Phase 6a, au banc (09/12/2026, vérifications du 10/12/2026 : « Risques ») |

La disparition de la notification d'une attente résolue est un choix perçu, confirmé par Djoko à la validation (29/11).
Le délai des widgets pour une attente résolue est le choix de Djoko du 07/12/2026 (N1 du plan de la phase 5). La spec
disait « en moins de 1 min ». Le banc de la phase 4 et la documentation d'Apple ont montré qu'aucun réveil n'est
garanti en arrière-plan (« Risques »).

Le volume des notifications est le choix de Djoko du 08/12/2026 (D5 du plan 6b). Il avait coupé les notifications le
07/12, après 85 en quatre heures, pour quatre raisons à la fois : des « à relire » inutiles, des attentes brèves, sa
présence devant le Mac, trop de sessions en même temps. Les durées et la disparition de l'Activité sont ses choix du même
jour (D1 à D3 du plan 6a).

Ce que le banc de la phase 6b a montré à Djoko (11/12/2026, candidate `0.7.0-candidate-3` notarisée sur son Mac, iPhone en
Production ; sources : `publication.log` du Mac, journaux de l'app et de l'extension de l'iPhone, journaux des sessions
témoins ; mesures en § 4) : devant le Mac, rien sur l'iPhone ; au départ, une alerte sonore, livrée 12,4 s après ; une
attente brève ne se compte jamais ; un seul son pour un quart d'heure, des mises à jour silencieuses entre deux, une seule
notification dans le centre. Le banc a aussi montré deux écarts, corrigés ensuite sur la décision de Djoko : l'iPhone
gardait la dernière alerte à son retour devant le Mac (elle se retire désormais), et Jalons tutoyait dans 18 textes
(417 textes relus et mis au « vous »). Ce que le banc n'a pas touché reste **supposé** : le retrait de l'alerte au retour
devant le Mac et à zéro, sur l'appareil (« à constater dans l'usage », choix de Djoko), et le rendu d'une Activité qui
passe minuit.

Ce que le banc de la phase 6a a montré à Djoko (09/12/2026 sur son iPhone, corrections vérifiées le 10/12/2026 ; mesures
et sources en « Risques ») : l'Activité apparaît aussitôt et suit une case cochée en moins d'une minute, cinq fois sur
cinq, dans les cinq états de l'iPhone essayés ; une rafale de 15 bascules arrive sans refus ; « vous attend » puis la fin à
2 min, l'attente brève qui n'ouvre rien, la fin au plan fini, l'arrêt du suivi et l'interrupteur coupé se lisent comme
la spec le dit. Le banc a aussi montré deux écarts, corrigés : la Dynamic Island rognait l'anneau et les textes (des marges
intérieures les rendent), et une tuile finie du suivi précédent restait au-dessus de la nouvelle (une seule tuile
désormais). La relecture finale avait relevé un troisième défaut, corrigé et vérifié sur l'iPhone le 10/12/2026 : suivre
un plan dont l'attente durait déjà finissait aussitôt (D9). Ce que le banc n'a pas touché
reste **supposé** : la disparition d'une tuile finie 15 min après sa fin (D3), l'orange d'une heure ancienne par le
chemin réel, et l'alerte d'un « Suivre » qui échoue.

## Contraintes

- Le Mac reste la seule autorité : Jalons y calcule tout ; iCloud ne fait que transporter, et l'iPhone ne décide rien.
- Un seul Mac publie : Djoko n'en a qu'un « pour l'instant » (29/11). Chaque enregistrement porte l'identité du Mac qui
  l'a publié ; si l'iPhone en voit deux, il le signale (« deux Mac publient ») au lieu de mélanger leurs états. Un
  réglage « Publier vers l'iPhone » viendra le jour où un second Mac suivra les mêmes dépôts.
- La Jalons du Mac est distribuée en Developer ID, notarisée, par `scripts/publier.sh`.
- L'app iOS s'installe depuis Xcode, comme Platine : projet décrit par XcodeGen (`project.yml`), équipe dans un
  `Config/Local.xcconfig` non versionné, iOS 27.
- Les dépôts restent sous `~/Dev`, hors iCloud. Le Mac doit tourner, Jalons lancée, pour publier.
- Le format des fiches de session de l'app Claude est interne et non documenté.

## Approches

Choisies avec Djoko le 29/11/2026.

1. **Retenue : le Mac publie dans iCloud, l'iPhone affiche.** Jalons publie l'état calculé de chaque feuille de route
   dans la base privée CloudKit de Djoko ; l'app iOS le lit ; les notifications passent par les abonnements CloudKit,
   sans serveur ni clé APNs. Partout, sur le canapé comme dehors. Coût : un profil d'approvisionnement Developer ID
   avec iCloud dans la publication.
2. **Écartée : le stockage clé-valeur d'iCloud.** Plus simple, mais rien ne réveille l'iPhone : ni notification, ni
   widget à jour.
3. **Écartée : le réseau local.** Le Mac sert l'état, l'iPhone le lit : à la maison seulement, Mac réveillé.

Pour la source des attentes : les fiches de session de l'app Claude (retenue, c'est l'état qui alerte Djoko) plutôt que
l'heuristique d'Orchestre sur les journaux de `~/.claude/projects`, qui devine l'attente d'après le dernier message.

Pour le suivi d'un plan en cours : une app dédiée plutôt qu'une Activité en direct permanente, parce qu'un plan peut
attendre des semaines (Djoko) ; l'Activité reste une option.

## Ce qui est décidé

### 1. L'instantané publié par le Mac

- Un instantané par feuille de route suivie : titre, rang de principale, phases (libellé, état, avancement), plans de
  chaque phase (nom, faites, total, reportées, copie de travail), tâches (titre, état) et leurs étapes, avertissements,
  attentes, date du calcul. *(les étapes : choix de Djoko, 03/12/2026, pour que la frise de l'iPhone se déplie comme
  celle du Mac)*
- Un type `Codable` commun au Mac et à l'iPhone, avec un numéro de format. Un iPhone qui reçoit un format plus récent
  que le sien le dit (« mettez à jour l'app ») au lieu d'afficher faux.
- Ce type vit dans un module SwiftPM neuf, Foundation seulement, déclaré pour macOS et iOS, que le projet XcodeGen
  référence par chemin local. C'est possible : `JalonsCore` et `PlanParsing` n'importent que Foundation, CoreGraphics
  et UniformTypeIdentifiers (constaté le 29/11). *(choix du constructeur)*
- Schéma : une zone privée à jeton de changements, un enregistrement par feuille (l'instantané en JSON) et un par
  attente. Le jeton de changements fait voir à l'iPhone, même revenu d'une longue absence, les feuilles disparues.
  Volume : Djoko suit 5 feuilles (constaté le 03/12, réglages de Jalons ; 3 le 29/11). Avec les étapes, la plus grosse
  pèse environ 125 Ko (estimé d'après ses 702 cases, 95 Ko de texte), et les cinq environ 260 Ko : loin de la limite de
  1 Mo d'un enregistrement. *(choix du constructeur)*
- Les chemins y sont relatifs au dossier personnel (`~/Dev/…`), jamais absolus.
- Jalons republie à chaque changement d'état, regroupé par un délai de 10 s, mesuré en phase 3 (2 h d'usage réel :
  67 publications contre 80 à 3 s ; délai plus écriture, 11,5 s au p95) ; une feuille qui n'est plus suivie disparaît
  d'iCloud.
- Sans changement, Jalons réécrit chaque feuille toutes les 20 min : l'heure de publication, que l'iPhone affiche, dit
  alors que l'état est encore juste, et ne dépasse 1 h que si le Mac dort, est éteint ou ne joint plus iCloud. *(choix
  de Djoko, 03/12/2026 ; coût estimé : environ 20 Mo par jour envoyés vers iCloud, une seule version gardée)*
- Si Djoko efface les données iCloud de Jalons depuis les réglages, la Jalons du Mac cesse de publier et le dit, jusqu'à
  son prochain lancement ou un changement de compte : elle ne recrée pas ce qu'il vient d'effacer. *(choix de Djoko,
  04/12/2026)*

### 2. Les attentes, lues sur le Mac

- Source : `~/Library/Application Support/Claude/claude-code-sessions/*/*/local_*.json`, sessions non archivées, lues
  comme l'app Claude les montre (règle relevée dans son code le 08/12/2026) :
  - `postTurnSummary.status_category` = `blocked` ou `need_input` : **vous attend**, avec la question `needs_action` ;
  - `review_ready` : **à relire** ;
  - `completed`, `waiting`, ou absent : rien ;
  - `failed`, un tour en échec que l'app juge digne d'une notification : **vous attend** avec sa question s'il en pose une
    (celle de la boîte de fin de tour d'abord, comme dans l'app, sinon `needs_action`), sinon **à relire** *(choix de
    Djoko, 08/12/2026, après la relecture finale)* ;
  - quand la session a posé sa boîte de fin de tour (`turnWrapUp`), sa question (`needsUser`) l'emporte : **vous attend**
    avec cette question ; une boîte sans question change `blocked` ou `need_input` en **à relire**. *(constaté le 08/12/2026 : 8 sessions non archivées sur 110 changent ainsi de catégorie)*
- « À relire » veut dire qu'une session a rendu à Djoko un compte rendu qu'il n'a pas encore vu. Il se tait *(choix de
  Djoko, 08/12/2026, après des « à relire » nombreux pour des sessions qui attendaient la relecture de leur propre
  agent)* :
  - dès que Djoko a ouvert la session après la fin de son tour : `lastFocusedAt`, que l'app met à l'heure dès que la
    vue d'une session devient visible (lu dans son code), postérieur à `lastTurnEdgeAt`, le passage de la session à
    l'arrêt, ou à `lastActivityAt` quand la fiche ne le donne pas. Une session regardée pendant que son tour finit
    reste « à relire » jusqu'à ce qu'il la rouvre : la règle de Djoko à la lettre, sans déduire qu'une session affichée
    a été lue *(choix de Djoko, 08/12/2026)* ;
  - tant que la session attend son propre travail : son propre tour ouvert (si l'app gardait le résumé du tour
    précédent), une session annexe qu'elle a lancée (`spawnedFrom`, sauf une copie faite par Djoko, `userFork`) dont le
    tour est ouvert (`turnOpenAt`), ou un agent lancé en tâche de fond qui n'est pas revenu. Un tour ouvert ne compte
    que si la session a agi depuis moins de 4 h (`lastActivityAt`) : l'app quittée en plein tour garde `turnOpenAt`
    jusqu'à son prochain lancement (relevé dans son code). L'agent se lit dans les 16 derniers Mo de la transcription
    de sa conversation en cours, ligne à ligne et dans l'ordre : son lancement est un résultat d'outil dont
    `toolUseResult` dit `isAsync`, `async_launched` et `agentId` ; son retour, la notification `<task-notification>` de
    même `<task-id>`, rangée par la file (`queue-operation`), jointe à un tour (`attachment`) ou remise (`user`) ; son
    arrêt, `toolUseResult.task_id` ; un agent relancé après son retour est de nouveau dehors. Au-delà de 4 h après son
    lancement, un agent sans nouvelle est tenu pour perdu. *(constaté le 08/12/2026 sur 30 jours : 2 386 agents, médiane 7 min, le plus long
    3 h 09, tous revenus, toujours moins de 5 Mo après leur lancement)* Une annexe qui attend Djoko ne tait pas sa
    mère : abandonnée, elle la tairait pour toujours. Les commandes de fond ne comptent pas : un serveur ou un guetteur
    peut tourner des jours.
  - « Vous attend » ne change pas : une question attend sa réponse, vue ou non, travail ou non *(choix de Djoko,
    08/12/2026)*.
  - Limites connues *(relecture finale, 08/12/2026)* : une vraie question que l'app classe `review_ready` (posée en
    texte, hors de la boîte de fin de tour ; constaté au banc de la phase 2) suit la règle des relectures et disparaît
    une fois la session ouverte, aucun champ de la fiche ne la distinguant ; une session annexe qui attend Djoko en plein
    tour (une autorisation, une question posée en cours de tour) garde `turnOpenAt` et compte comme au travail, si bien
    que sa mère se tait jusqu'à 4 h après sa dernière activité ; un agent arrêté parce que l'app a quitté tait sa
    session jusqu'à 4 h après son lancement (piste au backlog : la date de lancement de l'app).
- Rattachement par les dossiers de la session : ceux où elle a déplacé son shell (`shellFolders`, le dernier ajouté en
  tête : constaté le 03/12), puis son `cwd`, où elle a commencé, car le `cwd` d'une fiche ne suit pas un `cd`
  (constaté le 02/12 : une session lancée depuis `~/Dev` garde ce dossier). Pour chaque feuille, le plus récent de ces
  dossiers qui tombe dans son dépôt décide : à la copie de travail où Jalons lit un seul plan de la feuille, alors ce
  plan ; sinon la feuille entière. Une session hors des dépôts suivis est ignorée.
- Dans un dépôt qui porte plusieurs specs à feuille de route, suivies ou non (y compris une spec née dans une autre
  copie de travail), une attente sans plan précis va à la feuille de la spec pour laquelle travaille sa session : la
  spec que cite seule son premier message (son brief, lu dans la transcription locale de Claude Code, dont Jalons ne
  garde que les noms de fichiers `.md`), sinon celle que nomme sa session mère (`spawnedFrom.sessionId` de la fiche),
  en remontant. Une spec que Jalons ne suit pas ne montre ses attentes nulle part ; une spec suivie dans plusieurs
  copies les montre sur la feuille lue dans la copie où travaille la session, et ses autres feuilles y renvoient ; sans
  spec nommée, la règle qui suit. Une feuille ne renvoie qu'à une seule autre : celle qui montre le plus de ses
  attentes, puis la première du menu. Un plan va à sa spec par le sujet de son nom (ce qui suit sa date, avant
  `phase-N`) : les plans des autres specs du dossier ne sont ni comptés ni signalés. *(choix de Djoko, 07/12/2026,
  après une alerte permanente et des attentes d'une autre spec sur la frise d'un dépôt à plusieurs specs ; la spec
  suivie dans plusieurs copies, constatée au banc du 08/12/2026)*
- Une attente ne se montre qu'une fois par dépôt : sur son plan précis s'il y en a un ; sinon dans l'en-tête de la
  première feuille lue de son dépôt dans l'ordre du menu (la principale, puis les autres dans l'ordre où elles ont été
  ajoutées ; une feuille illisible seulement si aucune feuille du dépôt n'est lue, et sa frise d'échec les montre), et
  les autres feuilles du dépôt portent une ligne violette qui y renvoie et fait venir sa frise. *(choix validés par
  Djoko le 03/12 ; le renvoi après le banc, où une attente recopiée dans l'en-tête de chaque feuille du dépôt s'est
  montrée une erreur)* Quand la cible du renvoi ne s'ouvre pas (feuille absente, illisible, d'un format plus récent, ou
  trop grande pour iCloud, donc jamais publiée), la ligne reste, en texte seul, sans lien ni chevron : elle dit que des
  attentes existent ailleurs, sans ouvrir un écran « n'est plus publiée ». *(choix de Djoko, au banc, 11/12/2026,
  « Texte seul » ; plan 6b, m21)* Tant que la liste n'a pas lu sa cible, la ligne manque, puis revient au
  rafraîchissement (limite connue, backlog).
- Le dossier est surveillé comme les plans (`Sources/Jalons/FileWatcher.swift`). Une fiche illisible, ou un format
  inconnu, donne un avertissement « état des sessions illisible », jamais une absence d'attente ; une fiche rangée un
  dossier plus haut ou plus bas que sa place connue, ou un dossier qui a du contenu sans aucune fiche reconnue, est un
  format inconnu (plus loin, ou sous un autre préfixe, une fiche n'est pas vue). Seul le dossier `waiting-input` d'un
  espace est connu pour ne pas contenir de fiches, malgré les noms de ses fichiers : l'app Claude y garde, un fichier
  `local_….json` par session, les messages qui attendent d'être remis à la session (un message tapé pendant qu'elle
  travaille, une notification), et efface ce fichier dès que ses messages sont remis ; Jalons ignore ces fichiers,
  même illisibles (effacés entre la liste et la lecture). *(constaté le 04/12/2026, dans le code de l'app et sur le
  disque : il donnait l'avertissement intermittent « fiche hors de la disposition connue »)* Un fichier qui s'y lirait
  comme une fiche reste signalé comme hors de sa place, si l'app changeait un jour sa disposition. *(choix de Djoko,
  04/12/2026)*
- Jalons n'est pas dans le bac à sable : ses droits n'ont pas la clé `app-sandbox` (constaté le 29/11 sur la 0.4.0
  installée, Notes pour témoin). Le dossier de l'app Claude n'est pas un emplacement protégé par les autorisations
  du système : constaté le 03/12, une Jalons d'essai signée Developer ID avec le runtime renforcé, lancée par `open`,
  a lu ses 159 fiches sans demande d'autorisation ; témoin négatif, la même app sur `~/Library/Safari` (accès complet
  au disque) a été refusée (EPERM).
- L'âge s'affiche (« depuis 3 j ») : une attente reste tant que la fiche dit qu'elle attend. Il se lit dans `lastActivityAt`,
  la fin du tour qui attend (égal à `lastTurnEdgeAt` quand la fiche a les deux : constaté le 02/12 sur 31 attentes).
- Affichage sur le Mac :
  - la frise marque le plan (ou son en-tête, pour la feuille entière) du glyphe `hand.raised.fill` en **violet**, le
    titre de la session puis la question en sous-titre *(retour de Djoko, 07/12/2026 : la question seule ne disait
    pas de quelle session elle venait ; l'iPhone fait de même sur ses frises, sa liste « Attentes sans frise » garde
    la question seule)* ;
  - la barre des menus ajoute un point violet ;
  - le violet est le seul canal libre : vert = fait, couleur d'accent = en cours, orange = avertissements seulement,
    gris = à venir ou reporté (relevé dans `TimelineView.swift`) ;
  - « à relire » prend le glyphe `eyeglasses`, en violet aussi ; le point violet s'allume pour l'un comme pour l'autre ;
  - la phase qui porte une attente se déplie d'office ;
  - le menu ouvre sur une section « En attente de vous », une ligne par attente ; un clic ouvre l'app Claude ;
  - l'avertissement « état des sessions illisible » va en pied de chaque frise et dans le menu, et allume le triangle
    orange de la barre des menus.
  *(validé par Djoko le 03/12, sur maquette)*

### 3. L'app iOS

- SwiftUI, iOS 27, en lecture seule.
- **Liste** : les feuilles de route, la principale en tête puis l'ordre du menu du Mac. Chacune porte son anneau (vert
  quand elle est finie, accent sinon), « Phase N · x % », et une pastille violette quand elle ou un de ses plans attend.
  - Une feuille en échec montre le triangle orange et le texte d'échec du Mac, jamais un anneau à 0 %. Elle s'ouvre sur
    sa frise d'échec : le texte, les attentes, le renvoi et les avis.
  - Une feuille au format plus récent dit « Format plus récent : mettez à jour l'app depuis Xcode », un instantané
    illisible « Instantané illisible ». Leurs attentes vont dans « Attentes sans frise », avec celles dont la feuille
    manque. *(choix de Djoko, 06/12/2026, plan de la phase 4)*
- **Frise** : les mêmes sections que sur le Mac, avec les mêmes glyphes et les mêmes couleurs, tirés d'un module que la
  frise du Mac emploie aussi. Les phases en cours et celles qui portent une attente se déplient d'office ; le renvoi
  violet ouvre la frise visée, ou reste en texte seul quand elle ne s'ouvre pas (§ 2) ; une attente se lit, elle ne s'ouvre pas.
  - Les phases en cours sont la courante (la première non finie) et toute phase entamée après elle, même quand une phase
    précédente n'est pas finie : le Mac les publie toutes `current`, et chacune a l'anneau rempli à sa part, le cadre et
    le titre en gras. Le format de l'instantané ne change pas : une app qui précède la règle les dessine déjà ainsi.
    *(choix de Djoko, 08/12/2026 : phases en cours à égalité, résumé et en-tête inchangés)*
- En pied de chaque écran : « Mis à jour par le Mac à 16:05 », la forme de `Wording.updated`, ou « … le 4 déc. à 16:05 »
  un autre jour. Après plus de 1 h sans publication : « Le Mac n'a rien publié depuis 2 h, dernière publication à
  14:05 », en orange. Au premier plan, l'écran se recalcule chaque minute, sans lire iCloud. *(choix de Djoko,
  06/12/2026)*
- Mise à jour au lancement (le cache d'abord), à chaque retour au premier plan, et à chaque notification silencieuse de
  CloudKit ; pas de relecture périodique d'iCloud.
- Hors ligne : l'app montre le dernier instantané gardé dans le groupe d'apps, avec sa date et « iCloud injoignable »,
  en orange. iCloud déconnecté, sans compte : « compte iCloud absent ». Jamais un écran vide : sans rien en mémoire,
  quatre états disent chacun leur raison (première lecture, compte absent, iCloud injoignable, rien de publié).
- Deux Mac : la liste se range par Mac, sous l'avertissement « Deux Mac publient ». *(écarts acceptés par Djoko le
  06/12/2026)* Un ancien Mac qui ne publie plus garde ce bandeau tant que ses enregistrements restent dans la zone ;
  leur nettoyage viendra si le cas se présente. Après un changement de compte iCloud sur l'iPhone, le cache de l'ancien
  compte se montre jusqu'à la première lecture.
- **Ce que le banc a donné** (phase 4, 06-07/12/2026, vrai iPhone et vrai Mac, app construite en Production) :
  - P1, la liste : première lecture de 5 pages, 5 feuilles et 7 attentes en 3,8 s, comptes égaux à ceux du relevé
    `-releveICloud` du Mac.
  - P2, la frise : celle de l'iPhone et celle du Mac sont identiques à l'œil, côte à côte (glyphes, teintes, nœuds,
    dépliage). Deux écarts, relevés par Djoko et corrigés avant le report, validés ensuite sur l'iPhone : le contraste
    des tuiles des phases en mode sombre, et les titres de plusieurs lignes, alignés à gauche comme sur le Mac.
  - P3, le pied : la forme « Mis à jour par le Mac à HH:MM » (celle de `Wording.updated`) est vue au banc. Hors ligne
    (mode Avion), l'écran garde son contenu et le pied ajoute « · iCloud injoignable » en orange ; le retour du réseau
    rétablit le pied normal.
  - P4 et P5, les états du vide et les cas rares : pas de mesure propre au banc ; ils restent couverts par les tests et
    les captures aux valeurs inventées (voir les écarts ci-dessous).
  - P6, la mise à jour : à l'ouverture (5 lancements à froid), la liste du cache s'affiche en 0,06 s et celle lue dans
    iCloud en 0,51 s environ, 5 fois sur 5 sous les 3 s ; chaque lecture compte 1 page et 0 modifié, donc le jeton de
    changements survit au cache. Case cochée sur le Mac, app au premier plan : de l'écriture à l'écran 1,4 / 12,0 /
    13,1 / 13,2 / 4,3 s, 5 sur 5 sous les 30 s ; la notification silencieuse arrive 0,1 à 0,2 s après la publication du
    Mac, et la variance vient de la cadence de publication du Mac. L'option « relecture toutes les 15 s » n'a pas servi.
    App suspendue en arrière-plan : aucune notification délivrée en 40 s ; elle arrive à la réouverture, et l'écran est à
    jour 0,6 s après.
- **Les quatre écarts reportés au commit du plan, relus contre le banc** :
  - la forme de l'heure, « Mis à jour par le Mac à HH:MM » : **vue** au banc ;
  - « compte iCloud absent » pour un iCloud déconnecté : **non provoqué** (couvert par les tests et les scénarios
    inventés) ;
  - l'ancien Mac qui garde le bandeau « Deux Mac publient » : **non provoqué** (même couverture) ;
  - le cache d'un autre compte montré jusqu'à la première lecture : **non provoqué** (même couverture).
- **Arbitrages d'exécution qui changent ce que cette section décrit** (phase 4) :
  - les textes d'erreur et le compte rendu du journal de l'app s'écrivent en `clé=valeur`, tirés de la source de l'erreur
    et non d'un message traduit ; le refus de Production se lit par le mot fixe `refus=production`, jamais par le
    message anglais du serveur ;
  - le pied de la frise est épinglé en bas de l'écran : il ne défile plus avec la frise ;
  - le symbole d'une tâche reportée est `arrow.down.right.circle` : le symbole d'origine (`arrow.turn.down.right.circle`)
    n'existe pas, et la tâche s'affichait sans icône. Le changement est dans le module partagé : la frise du Mac le
    prend à sa prochaine version ;
  - les tuiles des phases prennent les fonds groupés d'iOS (choix de Djoko, au banc).

### 4. Les notifications

- Le Mac écrit un enregistrement « attente » quand une attente apparaît, et l'efface quand elle se résout. Son
  identifiant est stable : la session et le tour qui la bloque (`postTurnSummary.summarizes_uuid`). Une republication
  ou un redémarrage du Mac ne recrée donc rien ; un nouveau blocage de la même session est une nouvelle attente.
- Une session « à relire » donne aussi un enregistrement « attente », comme une question : l'app Claude classe parfois
  une vraie question « à relire » (banc de la phase 2). *(choix de Djoko, 03/12/2026)*
- Un abonnement CloudKit sur la création de ces enregistrements produit une notification visible : « Un plan vous attend
  — <feuille> : <question> ». Le texte vient des champs de l'enregistrement.
- Un réglage de l'app coupe ou rétablit l'abonnement. Il vit dans un écran Réglages (bouton ⚙ de la liste), actif par
  défaut. Il dit quand l'autorisation des notifications est refusée, et quand l'abonnement attend iCloud.
  *(validé avec le plan de la phase 5, 07/12/2026)*
- La notification sonne (son des notifications) et se montre aussi app au premier plan. La toucher ouvre la frise de la
  feuille de son attente. *(idem)* Le toucher rend sa réponse à iOS depuis le fil principal : rendue d'ailleurs, elle a
  arrêté l'app touchée au premier plan (banc de la phase 5, plantage du 07/12/2026, corrigé le 08/12).
- Une extension de notification passe à chaque attente notifiée : elle relit la zone, retire les notifications
  résolues et recharge les widgets. *(choix du constructeur, phase 5)*
- L'effacement d'une notification d'attente résolue (propriétés perçues) suppose que l'app voie les notifications
  livrées par CloudKit parmi les siennes : constaté (phase 1, 02/12/2026), l'app les liste et les retire. Une
  notification se retire après une lecture réussie qui ne porte plus son attente, et seulement si elle a plus de 60 s :
  l'attente qu'elle annonce peut ne pas être encore lue. *(phase 5)*
- **Pour un abonnement de requête**, l'abonnement naît en Development avant toute publication : CloudKit refuse de le
  créer directement en Production (« attempting to create a subscription in a production container » ; page `CKSubscription` d'Apple). Constaté en
  phase 1 (02/12/2026) : accepté en Production après sa création en Development, sans que le déploiement suivant ait
  porté de changement (cause non départagée : création préalable, ou délai après le premier déploiement). La phase 5
  crée l'abonnement en Development, puis vérifie sa création en Production. Constaté en phase 5 (07/12/2026) : refusé en
  Production (« Syntax error in request », code 12) encore 20 min après sa création en Development, accepté une minute
  après un déploiement à vide (« Deploy Schema Changes ») ; la cause est donc la création en Development **suivie** d'un
  déploiement. **Pour l'abonnement de zone de l'app iOS**
  (phase 4), le banc l'a créé en Production du premier coup (voir « Risques »).

- **Volume** *(choix de Djoko, 08/12/2026 ; plan 6b, D5, D10 et D11)*. Le Mac décide des alertes, l'iPhone les montre :
  - devant le Mac (session ouverte, entrée il y a moins de 5 min, lus comme macstatusd : inactivité du système et verrou
    de session), rien sur l'iPhone, et l'alerte qui s'y trouvait se retire ;
  - absent, une attente qui dure 2 min et n'a pas été annoncée se notifie ; en quittant le Mac, ce qui attend depuis
    2 min part en une alerte ; une attente annoncée ne sonne plus, et rien ne sonne sans attente nouvelle (pas de
    rappel) ;
  - au plus une alerte sonore toutes les 15 min ; entre deux, une mise à jour silencieuse (niveau passif posé par
    l'extension) ; le texte compte les attentes de 2 min ou plus : « 3 plans vous attendent — <feuille> : <question> »,
    celles de la plus récente ; une attente plus jeune n'est ni comptée ni nommée ;
  - absent, quand une attente annoncée se règle et que d'autres attendent encore, une mise à jour silencieuse donne le
    bon compte ; devant le Mac, rien ne s'écrit, et la mise à jour attend son départ ;
  - **au retour devant le Mac, l'alerte en place se retire** (le Mac efface son enregistrement `Alerte` ; l'iPhone retire
    la notification à la lecture suivante de la zone, déclenchée par la poussée silencieuse de `jalons-zone` : il lit les
    enregistrements `Alerte` de la zone, et retire toute alerte livrée dont l'enregistrement n'y est plus, une fois créée
    depuis plus de 60 s, l'instant que porte son nom ; une alerte neuve peut arriver avant la lecture qui la voit ; une alerte effacée moins d'une minute après sa
    création reste donc jusqu'à la lecture suivante, qu'aucune poussée ne garantit) ; la mémoire garde le dernier son et les attentes annoncées. En repartant, ce qui attend encore se
    réannonce en silence, même le quart d'heure passé ; un son ne vient qu'avec une attente nouvelle, le quart d'heure
    passé *(choix de Djoko, au banc, 11/12/2026 ; plan 6b, Tâche 10, étapes 12 et 13)* ;
  - un redémarrage de Jalons pendant que Djoko est devant le Mac, suivi de son départ, réannonce en silence ce qui attend
    (voulu) ; le point « un redémarrage ne fait ni sonner ni réannoncer » vaut pour un redémarrage pendant une absence ;
  - la notification quitte aussi le centre quand plus aucune attente n'a 2 min, à la lecture suivante et passé 60 s ;
    l'iPhone n'en garde qu'une, la plus récente ; la mémoire des alertes survit à un redémarrage de Jalons ;
  - le Mac écrit un enregistrement `Alerte` par alerte (création = notification) et efface la précédente ; l'abonnement
    `jalons-alertes` remplace `jalons-attentes`, que la nouvelle app retire ; le cache de la zone, partagé par l'app, les
    widgets et l'extension, passe en version 2 (il porte les alertes en place) et l'ancien s'écarte, la zone se relisant depuis zéro ; une alerte reste sur une lecture
    incomplète des fiches, comme une attente.
- **Ce que le banc a donné** (phase 6b, 11/12/2026, vrai iPhone et vrai Mac, candidate `0.7.0-candidate-3` ; Djoko avait
  gardé ses autres attentes, donc les comptes se lisent par différence au journal du Mac) :
  - devant le Mac : aucune décision d'alerte, aucune livraison, présence confirmée par la sonde ; Djoko : « Rien »
    (`publication.log`, journal de l'extension) ;
  - départ : une alerte sonore (niveau `actif`, compte de 10 attentes de 2 min ou plus) livrée 12,4 s après le départ, avec
    bandeau et son vus par Djoko (`publication.log`, journal de l'extension) ;
  - attente brève : une attente posée puis réglée en 14 s n'est jamais comptée ; le son suivant vient d'une attente
    nouvelle, le quart d'heure passé (D10) (journal du témoin, `publication.log`) ;
  - regroupement et baisse : un seul son, des montées et des baisses du compte en silence (niveau passif, par exemple de 10
    à 9 quand une attente se règle), une seule notification dans le centre, constat de Djoko (`publication.log`,
    extension) ;
  - **non mesuré sur l'appareil, à constater dans l'usage** (choix de Djoko, 11/12/2026, « Non, dans l'usage ») : le retrait
    de l'alerte au retour devant le Mac et le retrait à zéro. Djoko garde volontairement des sessions non lues, donc le
    compte ne tombe pas à zéro ; le remplacement d'une alerte par la suivante est constaté (une seule notification) ; les
    deux retraits sont tenus par les tests (« Risques »).

### 5. Les widgets

- Écran verrouillé : un widget rond, l'anneau de la principale comme dans la barre des menus ; un widget rectangulaire,
  « 2 plans en attente » (forme courte, qui tient avec le triangle : choix de Djoko au banc de la 6b).
  - Au centre du rond, la main et le nombre d'attentes quand un plan attend, sinon le numéro de la phase courante. Un
    avertissement y met le triangle, et une feuille finie la coche. *(choix de Djoko, 07/12/2026)*
  - Le rectangulaire dit les attentes, puis la principale (« Atelier · Phase 3 · 42 % »), puis l'heure. *(idem)*
- Écran d'accueil : petit et moyen formats.
  - Le petit montre l'anneau, le titre, le résumé du Mac, les attentes et l'heure.
  - Le moyen montre à gauche l'anneau de la principale. À droite viennent deux attentes au plus (feuille, âge, question,
    main ou lunettes), ou, sans attente, les autres feuilles. *(choix de Djoko, 07/12/2026)* L'âge s'écrit « 15 minutes »,
    « 1 heure », « 1 jour », sans « il y a », en texte vivant qu'iOS fait avancer seul ; sa place est réservée par la forme
    la plus large, et l'extension déclare la région `fr`. *(choix de Djoko au banc, 07/12/2026)*
- Mêmes règles que l'app :
  - « Rien ne vous attend » seulement quand chaque feuille dit ses sessions lues, sinon « Sessions : état inconnu » ;
  - une publication de plus de 1 h passe en orange, avec le triangle ;
  - une lecture d'iCloud en échec, ou un compte absent, met aussi le triangle, l'état et son heure gardés *(arbitrage
    d'exécution du 07/12/2026, d'après la contrainte « iCloud injoignable est un avertissement » ; gardé par Djoko au
    banc du 07/12/2026)* ;
  - rien à montrer : quatre textes, chacun sa raison.

  Sur l'écran verrouillé, monochrome, l'attente passe par la main et l'avertissement par le triangle.
- Toucher un widget ouvre la frise de la principale ; dans le moyen, une attente ouvre celle de sa feuille.
- Données : le cache du groupe d'apps, que l'app, l'extension de notification et les widgets écrivent tous trois, sans
  verrou. À chaque rafraîchissement accordé par iOS, le widget relit iCloud si le cache a plus de 2 min, en 10 s au
  plus. *(écart validé avec le plan de la phase 5 : la spec disait « données lues dans le groupe d'apps, où l'app range
  le dernier instantané reçu » ; sans réveil de l'app en arrière-plan, un widget qui ne lirait que ce cache resterait
  figé jusqu'à l'ouverture de l'app)*

### 6. L'Activité en direct (option)

- Coupée par défaut. Djoko choisit un plan dans l'app ; l'Activité montre « Phase 3 · plan 3b · tâche 5 sur 9 ».
- Mises à jour par des push APNs envoyées par le Mac, avec une clé APNs comme celle du relais de Platine, gardée hors du
  dépôt, droits 600.
- Fin d'elle-même : plan fini, plan qui attend Djoko (la notification prend le relais), ou limite d'iOS (8 h).
- Le jeton de push de l'Activité va de l'iPhone au Mac par iCloud : l'iPhone dépose ce jeton, rien d'autre, et le Mac
  reste seul à décider de l'état. Clé APNs de l'équipe : celle du relais de Platine ou une neuve, à trancher en phase 6.
- **Tranché le 08/12/2026** *(choix de Djoko, plan 6a)* :
  - la clé est neuve, limitée au bac à sable et au sujet de l'app de l'iPhone, rangée en
    `~/Library/Application Support/Jalons/APNs/AuthKey_<identifiant>.p8` (dossier 700, fichier 600 ou 400, contrôlés
    par Jalons, qui refuse toute autre forme et le dit dans son menu) ; l'équipe se lit dans la signature de Jalons ;
  - seules les attentes du plan suivi comptent : l'Activité dit « vous attend » dès qu'une naît, reprend si elle se règle
    en moins de 2 min, et finit à 2 min sinon (comptées depuis le plus tardif de la naissance de l'attente et du début
    du suivi), quand la notification peut prendre le relais *(D9, décision de Djoko, 10/12/2026)* ; à sa fin, elle
    quitte la Dynamic Island aussitôt et reste 15 min sur l'écran verrouillé ; le Mac la termine lui-même à 7 h 50, au
    lieu des 4 h qu'iOS laisse après 8 h ;
  - un réglage « Suivre un plan en direct », coupé par défaut ; un bouton « Suivre en direct » dans la frise, qui liste
    les plans non finis ; une seule Activité à la fois : un nouveau suivi retire aussitôt toute autre tuile, vivante ou
    finie ; un « Suivre » qui échoue ouvre une alerte « Le suivi n'a pas pu démarrer » avec la raison *(décisions de
    Djoko, 10/12/2026)* ;
  - contenu : l'anneau du plan, « Phase 6 · plan 6a · tâche 5 sur 9 », le titre de la tâche, « Mac à 16:05 », en
    orange avec le triangle une heure après le dernier envoi ; pendant une attente, « Plan 6a vous attend » et la main
    violette ; fins « Plan 6a fini », « Plan 6a vous attend », « Plan introuvable sur le Mac », « Suivi arrêté après
    7 h 50 », et sans lettre de plan « Phase 1 : plan fini », « Phase 1 : le plan vous attend » ;
  - un enregistrement `Suivi` (nom `suivi`, zone `Jalons`) porte jeton, feuille, Mac de la feuille, plan, début,
    environnement et identifiant de l'Activité ; le Mac le lit toutes les 60 s, et ignore une demande qui vise un autre
    Mac ; il envoie en priorité 10 au changement de tâche, de phase ou d'étape et à chaque fin, en priorité 5 quand seules
    les cases changent et toutes les 20 min sans changement *(D8)* ; l'état initial vient de l'instantané publié, par la
    même fonction que celle du Mac.
- **Constaté au banc** (phase 6a, 09/12/2026, sur l'iPhone de Djoko, puis vérifications du 10/12/2026) :
  - la Dynamic Island rognait l'anneau de la compacte (côté capteur) et « Mac à » et « n/n » de la dépliée (coins
    arrondis) : des marges intérieures à la compacte et à la dépliée les dégagent, et Djoko les a vues tenues sur les
    quatre vues (compacte, minimale, dépliée, écran verrouillé) ;
  - l'alerte d'un « Suivre » qui échoue a pour titre « Le suivi n'a pas pu démarrer », et pour raison « L'Activité en
    direct a été refusée. Autorisez-la dans les Réglages de l'iPhone. » ou « Le plan est introuvable dans l'état publié
    par le Mac. » ; le texte de refus couvrait toute erreur de la demande d'Activité, pas seulement le refus de Djoko ; le plan 6b
    les distingue (G2) : le refus de Djoko garde ce texte, et toute autre erreur dit « iOS n'a pas pu lancer l'Activité
    en direct (trop d'Activités en cours ou demande invalide). Réessayez dans un moment. » (Djoko a validé le texte sur le
    fond au banc du 11/12/2026) ;
  - quand les Activités sont refusées dans les Réglages, le menu n'offre plus les plans mais l'entrée « Activités en
    direct refusées » : l'alerte ne sort que sur une erreur rare d'iOS au démarrage ou un état introuvable, qu'aucun
    geste ne provoque. Elle est couverte par les tests, **supposée** sur l'appareil.
- **Non-régression** (banc de la phase 6b, 11/12/2026, même iPhone, candidate 3 ; `publication.log` du Mac, journaux de
  l'app) : l'Activité apparaît, suit la case cochée jusqu'à la tâche 4 sur 4 (envoi de priorité 10, accepté, statut 200),
  dit « vous attend » (« t'attend » au banc, avant le passage au vouvoiement ; envoi accepté), puis finit par
  l'attente (envoi de fin, raison « attente », accepté) ; Djoko a
  répondu à chaque question du banc (registre du plan 6b, Tâche 10, étape 9). Aucun plantage de Jalons, sur l'iPhone comme
  sur le Mac.

### 7. Signature et publication

- La Jalons du Mac reçoit les droits iCloud (CloudKit, conteneur `iCloud.io.github.djoko-cli.jalons`) et embarque un
  profil d'approvisionnement Developer ID ; `publier.sh` l'embarque et le vérifie, avec un cliquet comme pour la
  notarisation. Le contrôle porte sur la nature du profil, jamais sur son nom : `ProvisionsAllDevices`, certificat
  Developer ID Application identique à celui qui signe (empreinte), environnement Production. Une app signée
  Developer ID qui embarque un profil de développement macOS est tuée au lancement (AMFI, « No matching profile
  found ») : constaté en phase 1.
  Échéances : le fichier du profil court environ dix-huit ans, son certificat environ cinq ; `publier.sh` avertit
  avant celle du certificat (supposée déterminante).
- **Environnement CloudKit** : les deux apps visent Production. L'app iOS de développement le déclare dans ses droits
  (`com.apple.developer.icloud-container-environment`) ; le schéma naît en Development, puis Djoko le déploie en
  Production depuis la console CloudKit. Constaté (phase 1, 02/12/2026) : le profil Developer ID n'autorise que
  Production ; le profil de développement iOS, géré par Xcode, autorise Production et Development, et l'app iOS de
  développement lit, écrit et reçoit les notifications en Production.
- **Gestes de Djoko** : la phase 1 décrit pas à pas ce qu'il fait lui-même dans le portail développeur (identifiant
  d'app, conteneur, profil Developer ID) et dans la console CloudKit (déploiement du schéma). Aucune session ne s'y
  connecte.
- Une app construite sans profil (`build-app.sh`, bancs) ne publie pas, et le dit : « iCloud indisponible, rien n'est
  publié ».
- **L'identifiant d'équipe n'est jamais versionné.** Côté iOS : `Config/Local.xcconfig`, comme Platine. Côté Mac : les
  droits qui le portent (`application-identifier`, `team-identifier`) se tirent du profil au moment de signer, et le
  profil vit hors du dépôt, désigné par une variable de `publier.sh`, qui refuse sans lui. *(choix du constructeur)*
- **Le garde de l'archive retire le profil embarqué avec les signatures**, avant de chercher les valeurs de
  `garde.local.txt` : c'est une pièce de signature, qui porte le nom légal et l'équipe, comme la signature elle-même
  (règle « Signature » de Djoko : ces valeurs vivent dans la signature et nulle part ailleurs). *(choix du
  constructeur)*

### 8. Données réelles

- L'instantané contient des noms réels (dépôts, plans, questions) : ils ne vont que dans l'iCloud privé de Djoko.
- Les tests, la documentation et les captures n'emploient que des valeurs inventées.

## Risques

- **Constaté** (Apple, page des capacités macOS, lue le 29/11) : une app Developer ID a droit à CloudKit, au stockage
  clé-valeur, aux notifications push et aux groupes d'apps.
- **Constaté** (phase 1, 02/12/2026 ; phase 3, 05/12/2026) : une Jalons signée Developer ID, hors bac à sable, avec son
  profil Developer ID, écrit et lit dans la base privée de Production. La phase 3 l'a constaté avec une Jalons notarisée
  (0.6.0) : première publication de 11 enregistrements, relevé sans écart, publication continue sur plus d'un jour.
- **Constaté** (fiches de session, 29/11) : 154 fiches ; `status_category` vaut `completed`, `blocked`, `review_ready`
  ou manque ; `needs_action` est renseigné pour les 41 fiches `blocked` et pour elles seules, en 240 caractères au plus ;
  `cwd` est partout.
- **Constaté** (fiches de session, 02/12) : 158 fiches, 16 Mo en tout ; le `cwd` ne suit pas un `cd`, et `shellFolders`
  garde le dossier où la session s'est placée ; `summarizes_uuid` égale `postTurnSummaryFor` et `lastAssistantUuid`
  dans les 133 résumés (l'identité d'une attente, § 4).
- **Constaté** (banc de la phase 2, 03/12) : l'app Claude efface le résumé d'une session dès que Djoko lui écrit, et en
  écrit un neuf à la fin du tour ; Jalons retire l'attente en une ou deux secondes (surveillance FSEvents du vrai
  dossier, depuis une app signée Developer ID). Le classement est celui de l'app : une session qui finit sur une
  question peut être classée « à relire ».
- **Constaté** (fiches de session et code de l'app Claude, 08/12) : l'app met `lastFocusedAt` à l'heure quand la vue
  d'une session devient visible (et quand elle la désarchive ou la copie), jamais à la fin d'un tour ; sur 110 sessions
  non archivées (12 h 59), 9 des 12 « à relire » et 30 des 33 « vous attend » avaient été ouvertes après la fin de leur
  tour ; à 13 h 04, les 7 attentes non vues l'avaient toutes été peu avant leur fin (jusqu'à 6 sans autre session
  ouverte entre-temps : Djoko les regardait sans doute finir). Le
  statut que montre l'app tient compte de la boîte de fin de tour (§ 2) ; le résumé porte un champ `asks_user` (3
  fiches sur 98), que Jalons ne lit pas.
- **Supposé** : l'ordre de `shellFolders`, le dernier dossier ajouté en tête et un dossier revu sans remonter (constaté
  sur deux fiches, le 03/12).
- **Supposé** : ce format tiendra aux mises à jour de l'app Claude. Lecture défensive et « illisible » sinon (§ 2).
- **Constaté** (phase 1, 02/12/2026) : une notification visible d'abonnement CloudKit arrive sur iOS 27 sans serveur ni
  clé APNs, pour une app iOS de développement abonnée en Production : 10 sur 10 au premier plan en moins d'une
  seconde, 3 sur 3 app fermée et téléphone verrouillé, texte localisé rempli par les champs de l'enregistrement.
- **Constaté** (Apple, forum DTS et guide de conception) : une Activité en direct reste active 8 h au plus, puis 4 h au
  plus sur l'écran verrouillé après sa fin ; elle quitte la Dynamic Island dès sa fin.
- **Constaté** (banc de la phase 5, 24 h du 07 au 08/12/2026, journaux de l'iPhone) : le rythme de rafraîchissement des
  widgets accordé par iOS sur l'iPhone de Djoko. 179 frises (quatre familles) en 70 salves, espacées de 15 min en
  médiane ; quatre par heure le matin sans aucun réveil de l'app, le widget relisant alors iCloud lui-même ; 5 h 30 sans
  frise la nuit. Sur 218 rechargements demandés par l'app et l'extension, 44 sont suivis d'une frise sous 2 min et 126
  sous 15 min. C'est une mesure d'un premier jour : iOS en accorde davantage pendant ses jours d'apprentissage, elle est
  donc optimiste. Publié par Apple (« Keeping a widget up to date », lu le 07/12/2026) : 40 à 70 rafraîchissements par
  jour pour un widget souvent vu.
- **Constaté** (même banc) : 127 réveils de l'app en arrière-plan en 24 h, de 9 à 18 par heure l'après-midi, puis aucun
  pendant 14 h la nuit et le matin, alors que le Mac publiait au moins 8 fois par heure : iOS rationne les réveils quand
  le téléphone dort. Notification d'attente : sous 1 min cinq fois sur cinq (au pire 0,107 s après la publication), une
  seule par attente (91 livraisons pour 91 attentes). Attente résolue : retirée du centre de notifications 1,2 s après la
  publication, de l'app au premier plan en 13,3 s, des widgets au rafraîchissement suivant (57 min au plus en journée).
- **Constaté** (banc de la phase 5, 07/12/2026) : le moteur de rendu des widgets n'est pas la galerie de l'app. Un texte
  vivant posé avec `.fixedSize()` y rend tout le widget blanc, sans erreur ; sans borne, il prend la ligne entière. Une
  extension sans région déclarée y écrit en anglais. Un widget se met donc au banc posé sur l'écran d'accueil.
- **Constaté** (Apple, « Pushing background updates to your App », lu le 07/12/2026) : une notification silencieuse est
  de basse priorité, sans garantie de livraison, rationnée au-delà de deux ou trois par heure ; iOS garde la plus
  récente et la livre au lancement de l'app. Cela rejoint la mesure du banc de la phase 4, puisque Jalons republie bien
  plus souvent.
- **Constaté** (Apple, « Updating widgets with WidgetKit push notifications », lu le 07/12/2026) : les push de widgets
  envoyés par un serveur sont rationnés et livrés quand le système le veut, comme les rafraîchissements. Écartés (choix
  de Djoko, 07/12/2026).
- **Constaté** (Apple, « Modifying content in newly delivered notifications », lu le 07/12/2026) : une extension de
  service de notification a environ 30 s ; sans réponse, iOS montre le contenu d'origine. Le droit de filtrage
  (`com.apple.developer.usernotifications.filtering`), qui laisserait recevoir une notification sans l'afficher, se
  demande à Apple : écarté (même choix).
- **Constaté** (page SIGKILL de la documentation d'Apple, fil 655225 du forum des développeurs, lus le 07/12/2026) : iOS
  termine une app suspendue qui garde un verrou de fichier dans un conteneur partagé (`0xdead10cc`). Le cache partagé
  de la phase 5 s'écrit donc sans verrou, de façon atomique.
- **Constaté** (phase 1) : le profil de développement iOS de l'app expire un an après sa création ; son renouvellement
  par Xcode à la reconstruction reste **supposé**, comme pour Platine.
- **Constaté** (phase 1) : une requête CloudKit ne voit pas un enregistrement 0,6 s après son écriture, mais le voit
  15 s après (index différés, supposé). La lecture de zone par jeton de changements (§ 1), mesurée en phase 3 (05/12),
  voit la modification dès le premier relevé, parti 0,5 s après l'accusé de l'écriture (relevés à 0,5, 2 et 5 s).
- **Constaté** (phase 3, 05/12/2026) : tailles réelles des instantanés, pour les 5 feuilles suivies : 125 Ko pour la plus
  grosse (702 étapes), puis 70, 57 et 20 Ko, et moins d'1 Ko pour une feuille illisible. La première publication a
  écrit 271 Ko en 3,6 s et un seul lot : loin de la limite d'un enregistrement (1 Mo) et du seuil d'alerte de Jalons
  (800 000 octets).
- **Démenti** (03/12/2026) : « Djoko suit 3 feuilles » (29/11) ; il en suit 5. Les décisions qui le supposaient
  tiennent (registre de la phase 3) : volume (271 Ko mesurés pour 260 Ko estimés) et coût du battement.
- **Constaté** (03/12/2026, binaire sans droits iCloud) : créer un `CKContainer` sans les droits iCloud fait planter le
  processus. La Jalons construite sans profil (`build-app.sh`, tests, bancs) doit donc lire ses droits avant tout appel
  à CloudKit.
- **Supposé** : un lien profond ouvrirait une session de l'app Claude ; le schéma `claude://` existe, le chemin d'une
  session est inconnu. Hors du cœur : à explorer après la phase 5.
- **Constaté** (banc de la phase 4, 06/12/2026) : un abonnement de zone (`CKRecordZoneSubscription`, `jalons-zone`) se
  crée **directement en Production, du premier coup** (journal : `abonnement=jalons-zone etat=enregistre total=1`).
  La recette « créer d'abord en Development » (`construire.sh --development`) n'a pas servi. Le refus de la phase 1
  visait un abonnement de requête sur `Attente`, pas un abonnement de zone.
- **Constaté** (banc de la phase 4, 06-07/12/2026) : fraîcheur à l'ouverture, 5 lancements à froid sur 5 sous les 3 s
  (cache à 0,06 s, iCloud à 0,51 s environ) ; case cochée sur le Mac, app au premier plan, 5 sur 5 sous les 30 s
  (1,4 à 13,2 s, la variance vient de la cadence de publication du Mac) ; notification silencieuse reçue au premier
  plan 0,1 à 0,2 s après la publication.
- **Constaté** (banc de la phase 4) : **pas de réveil en arrière-plan** : aucune notification n'est délivrée à l'app
  suspendue en 40 s ; elle arrive à la réouverture, et l'écran est à jour 0,6 s après. Mesure d'entrée de la phase 5
  (widgets, notification d'attente résolue).
- **Constaté** (06/12/2026, témoins du plan de la phase 4) : `JalonsCore` et `JalonsSnapshot` compilent pour iOS,
  dans un projet XcodeGen qui référence le paquet par chemin local ; une app iOS non signée s'installe, se lance et se
  capture dans le simulateur iOS 27.0.
- **Constaté** (Apple, pages d'ActivityKit et d'APNs, lues le 08/12/2026) :
  - en-têtes et clés d'une push d'Activité : `liveactivity`, sujet `<identifiant>.push-type.liveactivity`, `timestamp`,
    `event`, `content-state`, `stale-date`, `dismissal-date` ;
  - le système décode `content-state` sans stratégie particulière, d'où un état sans date (`calculeLe` en secondes) ;
  - la priorité 10 compte dans un budget horaire, la priorité 5 non ;
  - 4 Ko de données au plus ;
  - JWT ES256 renouvelé entre 20 et 60 min ;
  - clés APNs limitables à un environnement ou à un sujet.
- **Constaté** (sondes du 08/12/2026, plan 6a) :
  - l'équipe se lit dans la signature de la Jalons installée ;
  - CryptoKit lit une clé P-256 au format `.p8` et signe en ES256 ;
  - APNs répond en HTTP/2 à URLSession (statut 403 et `{"reason":"InvalidProviderToken"}` pour une clé inventée) ;
  - l'inactivité du Mac et le verrou de session se lisent sans autorisation.
- **Constaté** (plan 6b, Tâche 1, 10/12/2026, sur l'iPhone de Djoko) : une extension de service qui pose
  `interruptionLevel = .passive` rend la notification silencieuse (envoi accepté par APNs, écran resté éteint, aucun son),
  alors qu'une alerte `actif` fait bandeau et son.
- **Constaté** (banc de la phase 6a, 09/12/2026) : la case cochée sur le Mac paraît sur l'écran verrouillé en moins
  d'une minute, par une push de priorité 10 (c'était supposé avant le banc) ; mesures au paragraphe suivant.
- **Constaté** (Apple, « Displaying live data with Live Activities », lu le 08/12/2026) : une Activité vit 8 h au plus,
  puis reste jusqu'à 4 h de plus sur l'écran verrouillé. Si le Mac dort à 7 h 50 et que l'app ne tourne pas, la fin
  vient donc d'iOS à 8 h, et l'Activité peut rester jusqu'à 4 h à son dernier état, son heure en orange ; l'app la
  termine à son prochain lancement ou retour au premier plan (plan 6a, I4).
- **Constaté** (banc de la phase 6a, 09/12/2026, iPhone de Djoko, candidate 0.7.0-candidate-1 ; sources : `publication.log`
  du Mac, journal de l'app, journal système filtré, lectures de Djoko ; verdict du banc et registre du plan 6a, Tâche 9) :
  - apparition : demande lue 5 s après le démarrage, premier envoi accepté 6,4 s après ;
  - case cochée sur le Mac, envoi accepté 5,4 / 5,2 / 6,4 / 6,9 / 7,0 s plus tard ; réception dans la seconde de
    l'envoi ; lecture de Djoko conforme cinq fois sur cinq (fermée verrouillé, arrière-plan verrouillé, arrière-plan
    déverrouillé, premier plan, fermée déverrouillé) ;
  - rafale de 15 bascules en 28 min : 15 envois acceptés, priorité 5 pour les 8 changements de cases seules, priorité 10
    pour les 7 changements de tâche, aucun refus ni rationnement, état final relu à l'écran ; Djoko n'a pas regardé
    l'iPhone pendant la rafale, la livraison des mises à jour intermédiaires est prouvée par les journaux seulement ;
  - battement : envoyé 20 min 5 s après le dernier envoi, priorité 5, accepté ; l'heure « Mac à » de l'écran verrouillé
    avance ;
  - attente (D9) : fin envoyée 1 min 57 s après « vous attend », l'île vidée, l'écran verrouillé gardant « vous attend » ;
    une attente brève revient à la ligne habituelle 26 s après la réponse, sans fin ; le maintien de 15 min sur l'écran
    verrouillé n'a pas été relevé (fins par attente et par plan fini) ;
  - passage d'un plan à l'autre : une seule tuile, l'ancienne Activité retirée 30 ms après le démarrage de la nouvelle,
    sans « demande absente » entre les deux ; plan fini : fin envoyée 12,9 s après les cases ;
  - arrêt du suivi : « demande absente » lue 1,6 s et 16,9 s après (attendu : moins de 70 s) ; interrupteur coupé :
    12,2 s après ;
  - clé APNs absente : menu du Mac « Activité en direct : clé APNs absente » ; clé rendue, envoi accepté 47 s après ;
    droits 600 et dossier 700 avant et après ;
  - aucun plantage de Jalons, sur l'iPhone comme sur le Mac ; 0 jeton et 0 JWT dans les trois journaux, un témoin planté
    retrouvé dans chacun.
- **Constaté** (vérifications du 10/12/2026, candidate 2 du Mac, tête `3f64427`, registre du plan 6a, après le banc) :
  - attente déjà née (D9) : fin envoyée 121,6 s après le début du suivi, l'attente ayant alors près de 6 min ; l'ancienne
    règle aurait fini à la première évaluation ; Djoko a vu l'île se vider à l'heure attendue ;
  - une seule tuile : au nouveau suivi, la tuile « vous attend » finie a disparu aussitôt, environ 2 min après sa fin,
    bien avant les 15 min de D3 (l'app l'a relevée à l'état fini avant le retrait) ;
  - marges : Djoko voit l'anneau entier et « 2/2 » avec sa marge à la compacte, rien de rogné sur les quatre vues.
- **Constaté** (banc de la phase 6a) : le test `DebugCaptureTests.theCaptureOfALongRoadmapShowsItWhole` échoue aussi sur
  la base du plan (2033bc7), avec les mêmes constats (largeur 352 au lieu de 360) : fragilité préexistante liée à
  l'environnement d'affichage ; un rouge de ce seul test se juge contre la base.
- **Supposé** (non touché par le banc de la phase 6a) :
  - la disparition d'une tuile finie 15 min après sa fin (D3) ;
  - le chemin réel de l'heure ancienne (orange et triangle une heure après le dernier envoi) : décision de Djoko, « E2
    suffit » ; prouvée par l'essai E2, le test du Mac (`theStaleDateIsOneHourAfterTheSending`) et la galerie ;
  - l'alerte d'un « Suivre » qui échoue (aucun geste ne la provoque) ;
  - la compacte d'une attente ancienne (ni triangle ni orange) : cas rare, quand le Mac s'endort pendant une attente
    et ne peut envoyer la fin à 2 min ; l'écran verrouillé, lui, le dit. *(Corrigé au plan 6b, G6 : la compacte et la minimale montrent le triangle orange, la
    dépliée garde la main violette et sa ligne orange, un seul triangle ; captures de la galerie conformes aux yeux de
    Djoko au banc du 11/12/2026 ; le cas réel, un Mac muet pendant une heure en pleine attente, n'a pas été provoqué.)*
- **Supposé** (banc de la phase 6b, 11/12/2026) : le retrait de l'alerte au retour devant le Mac et à zéro, sur
  l'appareil. Les tests le tiennent (appliquer la lecture, puis retirer), mais aucun essai n'a vu la chaîne entière :
  poussée silencieuse de `jalons-zone`, app réveillée en arrière-plan, lecture de la zone, notification retirée. Djoko garde
  des sessions non lues, donc le compte n'est pas tombé à zéro au banc ; il a choisi de le constater dans l'usage.
- **Limite connue** (plan 6b) : le retrait dépend de la poussée silencieuse de `jalons-zone`, qu'iOS peut retarder ou
  rationner (deux ou trois par heure, sans garantie : voir plus haut). Sans elle, l'alerte reste jusqu'à la lecture
  suivante (ouverture de l'app, poussée suivante). Une alerte effacée moins d'une minute après sa création reste de même
  jusqu'à cette lecture, à cause de la garde de 60 s (§ 4).
- **Limite connue** (relecture finale du plan 6b, M7) : une zone effacée ou perdue (effacement des données iCloud par
  Djoko, ou iCloud) laisse le miroir vide, et l'alerte en cours se réécrit : l'abonnement notifie cette création au
  niveau rangé, donc une alerte `actif` sonne une seconde fois, contre la règle « une attente annoncée ne sonne plus ».
  Cas rare ; pas de code (arbitrage du plan, 11/12/2026) ; passer en passif une alerte recréée est au backlog.
- **Limite connue** (plan 6b) : après la mise à jour, le cache partagé passe en version 2 et l'ancien s'écarte (son jeton
  incrémental ne rapporterait jamais les alertes déjà publiées : toute alerte livrée se lirait effacée). Les widgets
  disent « jamais lu » le temps d'une première lecture, jusqu'au premier rafraîchissement du widget ou de l'app, et la
  zone se relit une fois depuis zéro.
- **Limite connue** (§ 4) : la présence se lit par l'inactivité du système (5 min) et le verrou de session, rien d'autre.
  Lire l'écran sans toucher au Mac plus de 5 min compte comme absent, et une alerte peut partir. Un va-et-vient entre
  devant le Mac et absent, avec des attentes en cours, crée une alerte neuve à chaque départ, en silence pour ce qui est
  déjà annoncé (voulu). La présence de départ n'est pas journalisée (backlog).

## Laissé au constructeur

- La structure exacte des modules et du projet XcodeGen.
- Les champs et les index du schéma CloudKit (le § 1 fixe la zone et les enregistrements).
- Le délai de regroupement des publications : 10 s, fixé par la mesure de la phase 3 (Tâche 9, étape 10 de son plan).
- Les glyphes finaux, dans les canaux décidés au § 2.

## Feuille de route

- [x] Phase 1 : essai témoin iCloud
- [x] Phase 2 : attentes des sessions sur le Mac
- [x] Phase 3 : publication de l'état dans iCloud
- [x] Phase 4 : app iOS, liste et frises
- [x] Phase 5 : notifications et widgets
- [x] Phase 6 : Activité en direct en option, volume des notifications et version

La phase 1 est un essai témoin, avec des critères de sortie chiffrés :

1. une app Mac signée Developer ID écrit un enregistrement dans l'environnement Production ;
2. une app iOS de développement le lit, dans le même environnement ;
3. une notification d'abonnement arrive sur l'iPhone en moins de 1 min, 9 fois sur 10 ;
4. l'app retire du centre de notifications une notification livrée par CloudKit.

Si le 1 ou le 2 échoue, on revient aux approches avec Djoko, mesures en main. Si le 3 échoue, les notifications passent
par des push APNs envoyées par le Mac, avec la clé de la phase 6. Si le 4 échoue, le critère d'effacement revient à Djoko.

L'ordre tient contre les dépendances. La phase 1 décide de la suite : si CloudKit ne marche pas en Developer ID, on
revient aux approches. La phase 2 sert déjà sur le Mac seul. La phase 3 publie aussi les attentes de la phase 2. La 4 lit
la 3. La 5 a besoin de la 3 et de la 4. La 6 a besoin de la 4 et d'une clé APNs.
