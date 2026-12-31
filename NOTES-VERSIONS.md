# Notes de version / Release notes

## 0.9.1

### English

- **A pill to fold the waits:** at the top of a timeline, a violet pill (« 9 sessions vous attendent ») hides or shows the cards of the sessions that wait for you. Folded, it keeps their number in sight. Each timeline remembers its choice from one launch to the next.
- **Small windows:** the waiting cards now scroll with the phases. Before, they pushed the title and the footer out of a reduced window; everything now fits down to the smallest size.
- **Each timeline stays on its desktop:** it no longer follows you from one desktop to another, and never covers a full-screen app. « Afficher la frise » takes you to the desktop where it is.
- **Each timeline reopens on its screen:** at launch, macOS moved a timeline left on another screen to the active one. It now reopens exactly where you left it, as long as that screen is connected.
- **The iPhone app** takes the same number, without any change.

### Français

- **Une pastille pour replier les attentes :** en haut d'une frise, une pastille violette (« 9 sessions vous attendent ») cache ou montre les cartes des sessions qui vous attendent. Repliée, elle garde leur nombre sous les yeux. Chaque frise retient son choix d'un lancement à l'autre.
- **Les petites fenêtres :** les cartes d'attente défilent maintenant avec les phases. Avant, elles poussaient le titre et le pied hors d'une fenêtre réduite ; tout tient désormais jusqu'à la plus petite taille.
- **Chaque frise reste sur son bureau :** elle ne vous suit plus d'un bureau à l'autre, et ne recouvre jamais une app en plein écran. « Afficher la frise » vous emmène au bureau où elle est.
- **Chaque frise se rouvre sur son écran :** au lancement, macOS ramenait sur l'écran actif une frise laissée sur un autre. Elle se rouvre maintenant exactement où vous l'avez laissée, si cet écran est branché.
- **L'app de l'iPhone** prend le même numéro, sans changement.

## 0.9.0

### English

- **Steps with you on the iPhone:** the iPhone timeline now shows what the Mac shows: the raspberry-pink silhouette at the end of a step with you, the count of steps still with you under a task and with « PHASE N », and for a step with passes its « k/n » and a chevron that shows or hides them, unfolded by themselves for the next step of the highlighted task. The iPhone reads them in fields the Mac adds to what it publishes, by the Mac's own rules, and tests check that both give the same values.
- **The count says its unit:** « encore 1 étape avec vous », « encore 3 étapes avec vous », on the Mac and the iPhone, as VoiceOver already said: next to a « k/n », it no longer reads as a count of passes. What is counted does not change. When the « PHASE N » line is too narrow for it, the count goes whole under the number.
- **Older apps keep working:** the new fields are optional and absent when empty; the iPhone app 0.8.0 still reads what a Mac 0.9.0 publishes, its steps flat as before (checked on a real iPhone). The iCloud format and schema do not change.
- **The chevron of the passes** is easier to touch on the iPhone.

### Français

- **Les étapes avec vous sur l'iPhone :** la frise de l'iPhone montre maintenant ce que montre le Mac : la silhouette rose framboise en fin de ligne d'une étape avec vous, le compte des étapes avec vous qui restent sous une tâche et avec « PHASE N », et pour une étape à passages son « k/n » et un chevron qui les montre ou les cache, dépliés d'eux-mêmes pour l'étape suivante de la tâche mise en avant. L'iPhone les lit dans des champs que le Mac ajoute à ce qu'il publie, par les règles du Mac, et des tests vérifient que les deux donnent les mêmes valeurs.
- **Le compte dit son unité :** « encore 1 étape avec vous », « encore 3 étapes avec vous », sur le Mac et l'iPhone, comme le disait déjà VoiceOver : à côté d'un « k/n », il ne se lit plus comme un compte de passages. Ce qui est compté ne change pas. Quand la ligne « PHASE N » est trop étroite pour lui, le compte passe entier sous le numéro.
- **Les anciennes apps continuent de lire :** les nouveaux champs sont facultatifs et absents quand ils sont vides ; l'app 0.8.0 de l'iPhone lit toujours ce que publie un Mac en 0.9.0, ses étapes à plat comme avant (vérifié sur un vrai iPhone). Le format et le schéma iCloud ne changent pas.
- **Le chevron des passages** se touche plus facilement sur l'iPhone.

## 0.8.0

### English

- **Steps with you:** a plan step whose box carries « (Djoko) » (followed by « ) », « , » or a space, anywhere in its text) shows a raspberry-pink silhouette at the end of its line in the timeline. Its state glyph and its text do not change. Benches, gestures and decisions count the same.
- **What is left with you:** a task shows « encore N avec vous » under its title, and a phase after its number: N counts the marked steps neither done nor deferred. Nothing shows when none is left, nor on a checked phase.
- **The passes of a bench:** boxes indented under a step are its passes. The step shows « k/n » (passes done over passes not deferred) and its own chevron, which shows or hides them; they unfold by themselves for the next step of the highlighted task. VoiceOver says « 3 passages faits sur 6 ». Passes stay steps: no counter, pie or progress changes value.
- **Raspberry pink:** a sixth colour, shared by the Mac and the iPhone, with its dark and increased-contrast variants. It never colours a state glyph, a text or a background: violet keeps the waits.
- **How to write it:** the README describes the convention (the « (Djoko) » marker after the step number, one indented box per pass, a pass added on the way written under its step with its conditions and verdict, a failed pass deferred with `- [-]`).
- **The iPhone app** is 0.8.0 too, unchanged: it will show the steps with you in a next version.

### Français

- **Les étapes avec vous :** une étape de plan dont la case porte « (Djoko) » (suivi de « ) », « , » ou d'une espace, où que ce soit dans son texte) montre une silhouette rose framboise en fin de ligne sur la frise. Son glyphe d'état et son texte ne changent pas. Bancs, gestes et décisions comptent pareil.
- **Ce qui reste avec vous :** une tâche montre « encore N avec vous » sous son titre, et une phase après son numéro : N compte les étapes marquées ni faites ni reportées. Rien ne s'affiche quand il n'en reste aucune, ni sur une phase cochée.
- **Les passages d'un banc :** les cases en retrait sous une étape sont ses passages. L'étape montre « k/n » (passages faits sur passages non reportés) et son propre chevron, qui les montre ou les cache ; ils se déplient d'eux-mêmes pour l'étape suivante de la tâche mise en avant. VoiceOver dit « 3 passages faits sur 6 ». Les passages restent des étapes : aucun compteur, camembert ni avancement ne change de valeur.
- **Le rose framboise :** une sixième teinte, commune au Mac et à l'iPhone, avec ses variantes sombre et à contraste accru. Elle ne colore jamais un glyphe d'état, un texte ni un fond : le violet garde les attentes.
- **Comment l'écrire :** le README décrit la convention (le marqueur « (Djoko) » après le numéro de l'étape, une case en retrait par passage, un passage ajouté en route écrit sous son étape avec ses conditions et son verdict, un passage raté reporté en `- [-]`).
- **L'app de l'iPhone** passe aussi en 0.8.0, sans changement : elle montrera les étapes avec vous dans une prochaine version.

## 0.7.0

### English

- **One number, two apps:** the Mac app and the iPhone app are both 0.7.0 (the iPhone app showed 1.0 until now).
- **Jalons on the iPhone:** a read-only app that shows the roadmaps the Mac publishes into your private iCloud zone: the list, then each timeline with its phases, plans and tasks, the sessions that wait for you, and the Mac's publication time at the bottom. An old wait shows the orange triangle in the compact form and the raised hand when unfolded; a plan with no task is titled as on the Mac; a reference to a timeline that cannot be opened is plain text.
- **Widgets:** on the lock screen a round widget (the main roadmap's ring, with the raised hand and the number of waits when a plan waits) and a rectangular one (« 3 plans en attente », a short form that fits with the warning triangle); on the home screen a small and a medium widget. Touching one opens the main timeline, or, in the medium one, the timeline of the wait.
- **Notifications, a quieter rule:** nothing reaches the iPhone while you are in front of the Mac (active within 5 minutes, session open), and an alert already there is withdrawn. When you are away, a wait that lasts 2 minutes is announced once; leaving the Mac announces what has waited 2 minutes. At most one loud alert every 15 minutes; in between the count changes silently, with no reminder. The iPhone keeps a single Jalons notification (« 3 plans vous attendent — <feuille> : <question> ») that goes down silently when a wait is settled and leaves when none is left. Coming back to the Mac withdraws the alert; leaving again re-announces what still waits, silently.
- **Live Activity (an option, off by default):** in the iPhone's settings, « Suivre un plan en direct »; then the « Suivre en direct » button in a timeline lists the unfinished plans. The Activity shows the plan's ring, « Phase 6 · plan 6a · tâche 5 sur 9 », the task's title and the Mac's last send time, in orange with the triangle an hour after it; one Activity at a time (a new follow removes any other tile, even a finished one). It says « vous attend » as soon as the plan has a wait, resumes if the wait is settled within 2 minutes, and ends after 2 minutes of waiting, when the plan is finished, or after 7 hours 50 minutes. It leaves the Dynamic Island at once and stays 15 minutes on the lock screen. A « Suivre » that fails opens an alert « Le suivi n'a pas pu démarrer » with the reason; iOS refusing the Activity and any other failure now have different texts. The Dynamic Island no longer clips the ring or the text.
- **APNs key to put in place (for the Live Activity only):** a new key, limited to the sandbox and to the iPhone app, to be put in `~/Library/Application Support/Jalons/APNs/AuthKey_XXXXXXXXXX.p8` by you, never shown in a chat or a log. Jalons checks the folder (mode 700) and the file (mode 600 or 400, no ACL granting access, not a symbolic link) and refuses any other form, saying so in its menu. Your team is read from Jalons's signature. Without the key the Activity does not start and the menu says why.
- **Waits and « à relire » on the Mac:** work to review stays silent once you have opened the session, and while the session waits for its own work (an agent it launched in the background, a side session). A failed turn waits for you too.
- **Phases already started:** a phase that has begun is shown in progress even before the previous one is closed, on the Mac and on the iPhone: filled ring, frame, bold title, unfolded by itself. The summary and the header still name the current phase.
- **Repositories with several specs:** a plan goes to the spec whose subject it carries, and a wait goes to the timeline of the spec its session names; a plan that fits no single spec is flagged « à rattacher » and never counted. A spec followed in several working copies keeps the wait on the copy where the session works, the others point to it.
- **Task pie:** a task in progress shows a pie filled with the share of its ticked steps (9/10 fills nine tenths), on the Mac and on the iPhone; a task with no ticked step stays « to do ».
- **Whole timeline in a capture:** with `-snapshotDir`, each timeline window grows down to the bottom of the timeline, even beyond the screen, and `frises.txt` says whether each image is whole, cut or of unknown height.
- **Fixes:** a publication date in the future is rewritten at the next beat; a single record that is too big is said in French in the menu; a lock file that cannot be opened is told apart from a lock held by another process; the date of an iCloud failure is shown; the signing profile is read once and embedded as checked, a renewed certificate is accepted and the default profile is announced; the unfolding of a phase no longer mixes two plans that bear the same label.

### Français

- **Un seul numéro, deux apps :** l'app du Mac et celle de l'iPhone sont toutes deux en 0.7.0 (celle de l'iPhone affichait 1.0 jusqu'ici).
- **Jalons sur l'iPhone :** une app en lecture seule qui montre les feuilles de route que le Mac publie dans votre zone iCloud privée : la liste, puis chaque frise avec ses phases, ses plans et ses tâches, les sessions qui vous attendent, et l'heure de publication du Mac en pied. Une attente ancienne montre le triangle orange en compacte et la main levée une fois dépliée ; un plan sans tâche est titré comme au Mac ; un renvoi vers une frise qui ne s'ouvre pas est un simple texte.
- **Widgets :** sur l'écran verrouillé, un widget rond (l'anneau de la feuille principale, avec la main levée et le nombre d'attentes quand un plan attend) et un rectangulaire (« 3 plans en attente », une forme courte qui tient avec le triangle d'avertissement) ; sur l'écran d'accueil, un petit et un moyen. Toucher l'un d'eux ouvre la frise principale, ou, dans le moyen, la frise de l'attente.
- **Notifications, une règle plus calme :** rien n'arrive sur l'iPhone tant que vous êtes devant le Mac (actif depuis moins de 5 minutes, session ouverte), et une alerte déjà là se retire. Absent, une attente qui dure 2 minutes s'annonce une seule fois ; en quittant le Mac, ce qui attend depuis 2 minutes s'annonce. Au plus une alerte sonore toutes les 15 minutes ; entre deux, le compte change en silence, sans rappel. L'iPhone garde une seule notification de Jalons (« 3 plans vous attendent — <feuille> : <question> ») qui baisse en silence quand une attente se règle et part quand il n'en reste plus. Revenir devant le Mac retire l'alerte ; en repartant, ce qui attend encore se réannonce en silence.
- **Activité en direct (une option, coupée par défaut) :** dans les réglages de l'iPhone, « Suivre un plan en direct » ; puis le bouton « Suivre en direct » d'une frise liste les plans non finis. L'Activité montre l'anneau du plan, « Phase 6 · plan 6a · tâche 5 sur 9 », le titre de la tâche et l'heure du dernier envoi du Mac, en orange avec le triangle une heure après ; une seule Activité à la fois (un nouveau suivi retire toute autre tuile, même finie). Elle dit « vous attend » dès que le plan a une attente, reprend si l'attente se règle en moins de 2 minutes, et finit après 2 minutes d'attente, quand le plan est fini, ou après 7 heures 50 minutes. Elle quitte aussitôt la Dynamic Island et reste 15 minutes sur l'écran verrouillé. Un « Suivre » qui échoue ouvre une alerte « Le suivi n'a pas pu démarrer » avec la raison ; le refus d'iOS et toute autre panne ont désormais des textes différents. La Dynamic Island ne rogne plus l'anneau ni les textes.
- **La clé APNs à poser (pour l'Activité seulement) :** une clé neuve, limitée au bac à sable et à l'app de l'iPhone, que vous placez vous-même dans `~/Library/Application Support/Jalons/APNs/AuthKey_XXXXXXXXXX.p8`, sans jamais l'afficher dans un message ni un journal. Jalons contrôle le dossier (droits 700) et le fichier (droits 600 ou 400, sans ACL qui accorde un accès, pas un lien symbolique) et refuse toute autre forme en le disant dans son menu. Votre équipe se lit dans la signature de Jalons. Sans la clé, l'Activité ne démarre pas et le menu dit pourquoi.
- **Attentes et « à relire » sur le Mac :** un travail à relire se tait une fois la session ouverte, et tant que la session attend son propre travail (un agent lancé en arrière-plan, une session annexe). Un tour en échec vous attend aussi.
- **Les phases entamées :** une phase commencée est montrée en cours même avant la fin de la précédente, sur le Mac comme sur l'iPhone : anneau rempli, cadre, titre en gras, dépliée d'office. Le résumé et l'en-tête nomment toujours la phase courante.
- **Les dépôts à plusieurs specs :** un plan va à la spec dont il porte le sujet, et une attente va à la frise de la spec que sa session nomme ; un plan qui ne va à aucune spec seule est signalé « à rattacher » et jamais compté. Une spec suivie dans plusieurs copies de travail garde l'attente sur la copie où la session travaille, les autres y renvoient.
- **Le camembert des tâches :** une tâche en cours montre un camembert rempli de la part de ses étapes cochées (9/10 le remplit aux neuf dixièmes), sur le Mac comme sur l'iPhone ; une tâche sans étape cochée reste « à faire ».
- **La frise entière en capture :** avec `-snapshotDir`, la fenêtre de chaque frise s'allonge jusqu'au bas de la frise, même au-delà de l'écran, et `frises.txt` dit si chaque image est entière, coupée ou de hauteur inconnue.
- **Correctifs :** une date de publication future est réécrite au battement suivant ; un enregistrement seul trop gros se dit en français dans le menu ; un verrou impossible à ouvrir se distingue d'un verrou tenu par un autre processus ; la date d'un échec iCloud s'affiche ; le profil de signature est lu une seule fois et embarqué tel que contrôlé, un certificat renouvelé est accepté et le profil par défaut est annoncé ; le dépliage d'une phase ne confond plus deux plans de même libellé.

## 0.6.0

### English

- **State published to iCloud:** Jalons now publishes the state it computes into a private iCloud database (CloudKit, a zone of its own), so that a future iPhone app can read it: for each followed roadmap, a snapshot (phases, plans, tasks and their steps, warnings), and one record per wait, with the question. Nothing leaves your iCloud account, and Jalons still writes nothing in your repositories or in the Claude app's folder. A change is published about ten seconds later; without any change, each roadmap is rewritten every 20 minutes, so the publication time says the state is still right.
- **Only the signed app publishes:** the app signed with a Developer ID carries its provisioning profile and its iCloud entitlements. An app built from the sources has none: the menu says « iCloud indisponible, rien n'est publié » and never touches CloudKit.
- **Never silent:** the menu has an iCloud line when publishing is off, has failed, or when a roadmap's snapshot is too large to be written (over 800 000 bytes: the menu says which roadmap and how big, nothing is cut silently). An incomplete reading of a roadmap (unreadable session files) never removes a wait already published.
- **One publisher:** a lock file keeps a second Jalons process from publishing on the same macOS account, and the menu says so.
- **No publishing while debugging:** any run that carries a debugging option leaves iCloud alone, so a debugging copy never changes what the real one published.
- **A journal:** `~/Library/Logs/Jalons/publication.log` has one line per event, with counts, durations, record names and error codes, never a title or a question. Past 1 000 000 bytes it moves to `publication.log.1`.
- **A survey:** `-releveICloud <folder>` writes what this Mac would publish now and what the iCloud zone holds, in counts and times and without titles, compares them and quits. It publishes nothing and opens no window.
- **Fix:** the intermittent « État des sessions illisible » warning is gone: the files the Claude app keeps for a few seconds in its `waiting-input` folder are no longer taken for misplaced session files.

### Français

- **L'état publié dans iCloud :** Jalons publie maintenant l'état qu'elle calcule dans une base iCloud privée (CloudKit, une zone à elle), pour qu'une future app iPhone puisse le lire : pour chaque feuille de route suivie, un instantané (phases, plans, tâches et leurs étapes, avertissements), et un enregistrement par attente, avec la question. Rien ne sort de ton compte iCloud, et Jalons n'écrit toujours rien dans tes dépôts ni dans le dossier de l'app Claude. Un changement est publié une dizaine de secondes plus tard ; sans changement, chaque feuille est réécrite toutes les 20 minutes, si bien que l'heure de publication dit que l'état est encore juste.
- **Seule l'app signée publie :** l'app signée avec un Developer ID embarque son profil de provisionnement et ses droits iCloud. Une app construite depuis les sources n'en a aucun : le menu dit « iCloud indisponible, rien n'est publié » et elle ne touche jamais à CloudKit.
- **Jamais muette :** le menu a une ligne iCloud quand la publication est coupée, en échec, ou quand l'instantané d'une feuille est trop grand pour être écrit (plus de 800 000 octets : le menu dit quelle feuille et quelle taille, rien n'est coupé en silence). Une lecture incomplète d'une feuille (fiches de session illisibles) ne retire jamais une attente déjà publiée.
- **Un seul éditeur :** un fichier de verrou empêche un second processus Jalons de publier sur le même compte macOS, et le menu le dit.
- **Pas de publication en mise au point :** tout lancement qui porte une option de mise au point laisse iCloud tranquille, si bien qu'une copie de mise au point ne change jamais ce que la vraie a publié.
- **Un journal :** `~/Library/Logs/Jalons/publication.log` a une ligne par événement, avec des comptes, des durées, des noms d'enregistrements et des codes d'erreur, jamais un titre ni une question. Au-delà de 1 000 000 octets, il passe à `publication.log.1`.
- **Un relevé :** `-releveICloud <dossier>` écrit ce que ce Mac publierait maintenant et ce que la zone iCloud contient, en comptes et en heures et sans titre, les compare, puis quitte. Il ne publie rien et n'ouvre aucune fenêtre.
- **Correctif :** l'avertissement intermittent « État des sessions illisible » disparaît : les fichiers que l'app Claude garde quelques secondes dans son dossier `waiting-input` ne sont plus pris pour des fiches de session hors de leur place.

## 0.5.0

### English

- **Sessions waiting for you:** Jalons now reads, without writing anything, the session files of the Claude desktop app, and shows on each timeline the sessions that are waiting for you: a violet raised hand with the question for a session that asks you something, violet glasses with the session's title for work ready for your review, and how long each has been waiting (« depuis 3 j »). A wait goes on the plan the session works on when the timeline reads a single plan in its working copy; otherwise it goes in the header of the first timeline of its repository, and the other timelines of that repository point to it. A phase that waits unfolds by itself.
- **Menu bar and menu:** a violet dot joins the icon while a session waits for you, and the menu opens with « En attente de toi », one line per session; a click opens the Claude app.
- **Never silent:** when the session files cannot all be read (folder missing or refused, unreadable file, unknown format, session file out of its place), Jalons says « État des sessions illisible » at the foot of every timeline, in the menu and with the orange triangle, rather than showing no wait.

### Français

- **Les sessions qui t'attendent :** Jalons lit maintenant, sans rien y écrire, les fiches de session de l'app Claude pour Mac, et montre sur chaque frise les sessions qui t'attendent : une main levée violette avec la question pour une session qui te demande quelque chose, des lunettes violettes avec le titre de la session pour un travail prêt à relire, et depuis combien de temps chacune attend (« depuis 3 j »). Une attente va sur le plan où travaille la session quand la frise lit un seul plan dans sa copie de travail ; sinon, elle va dans l'en-tête de la première frise de son dépôt, et les autres frises de ce dépôt y renvoient. Une phase qui attend se déplie d'elle-même.
- **Barre des menus et menu :** un point violet rejoint l'icône tant qu'une session t'attend, et le menu s'ouvre sur « En attente de toi », une ligne par session ; un clic ouvre l'app Claude.
- **Jamais muette :** quand les fiches de session ne se lisent pas toutes (dossier absent ou refusé, fiche illisible, format inconnu, fiche hors de sa place), Jalons dit « État des sessions illisible » en pied de chaque frise, dans le menu et par le triangle orange, plutôt que de ne montrer aucune attente.

## 0.4.0

### English

- **Hand a spec to Jalons from outside:** `open -g -a Jalons <spec>`, or **Open With › Jalons** in the Finder for a Markdown file, follows the spec and shows its timeline, as the menu does. A spec already followed simply shows its own, where it was. A file that is neither Markdown nor plain text is not followed, and the system alert sounds. Jalons is never the default app for Markdown files.
- **New timelines open where you are:** a timeline that has no saved place yet opens at the top right of the screen under the pointer, instead of the main screen, left of the timelines already shown on that screen.

### Français

- **Donner une spec à Jalons depuis l'extérieur :** `open -g -a Jalons <spec>`, ou **Ouvrir avec › Jalons** dans le Finder pour un fichier Markdown, suit la spec et affiche sa frise, comme le menu. Une spec déjà suivie montre simplement la sienne, à sa place. Un fichier qui n'est ni Markdown ni texte brut n'est pas suivi, et le son d'alerte du système retentit. Jalons ne devient jamais l'app par défaut des fichiers Markdown.
- **Les frises nouvelles s'ouvrent là où tu es :** une frise qui n'a pas encore de place s'ouvre en haut à droite de l'écran du pointeur, au lieu de l'écran principal, à gauche des frises déjà visibles sur cet écran.

## 0.3.1

### English

- **Timelines come back after quitting:** quitting Jalons no longer forgets which timelines were open; they reopen at the next launch. Only closing a timeline (its close button or ⌘W) keeps it hidden.
- **Dragging a timeline to another screen:** the timeline stays under the pointer. On macOS 27 it used to jump to the same relative place on the new screen, away from the pointer.

### Français

- **Les frises reviennent après avoir quitté :** quitter Jalons n'oublie plus les frises ouvertes ; elles se rouvrent au lancement suivant. Seule la fermeture d'une frise (son bouton de fermeture ou ⌘W) la garde masquée.
- **Glisser une frise vers un autre écran :** la frise reste sous le curseur. Sous macOS 27, elle sautait au même endroit relatif sur le nouvel écran, loin du curseur.

## 0.3.0

### English

- **First public release:** the app is signed with an Apple Developer ID and notarized, so it opens without a Gatekeeper warning. The repository builds on its own: the plan parser now lives in Jalons.
- **Working copies:** Jalons also reads the plans of the repository's other working copies (`git worktree`), so a plan executed in a copy shows its progress before it is merged back. For each plan, the version with the most steps done or deferred wins; a plan found only in another copy joins its phase. A plan read in another copy shows a branch glyph with the copy's branch. A copy added or removed is noticed at once.

### Français

- **Première version publique :** l'app est signée par un Developer ID d'Apple et notarisée : elle s'ouvre sans alerte de Gatekeeper. Le dépôt se compile seul : le lecteur de plans vit maintenant dans Jalons.
- **Copies de travail :** Jalons lit aussi les plans des autres copies de travail du dépôt (`git worktree`) : un plan exécuté dans une copie montre son avancement avant de remonter. Pour chaque plan, la version qui a le plus d'étapes faites ou reportées l'emporte ; un plan qui n'existe que dans une autre copie rejoint sa phase. Un plan lu dans une autre copie porte un glyphe de branche avec la branche de sa copie. Une copie ajoutée ou retirée se voit aussitôt.

## 0.2.0

### English

- **Steps in the timeline:** the next task of the current phase shows its steps, with the next step highlighted; the other tasks unfold with their chevron. The menu shows the next step under the next task.
- **Several timelines at once:** Jalons follows a list of roadmaps, each with its own floating timeline, placed and shown on its own. The menu bar icon shows the main one; the menu lists them all, with their commands. The single roadmap followed before is carried over.
- **Deferred steps:** a step written `- [-]` (postponed to another phase, replaced or no longer relevant) is shown as such, stays out of the progress count and is never the next step: a task with only deferred steps left is done, and a phase in that case awaits sign-off.
- **App icon:** a surveyor's stake, vermilion on cream. The build stops if the icon is missing.

### Français

- **Les étapes dans la frise :** la prochaine tâche de la phase en cours montre ses étapes, avec la suivante mise en avant ; les autres tâches se déplient par leur chevron. Le menu montre l'étape suivante sous la prochaine tâche.
- **Plusieurs frises en même temps :** Jalons suit une liste de feuilles de route, chacune avec sa frise flottante, placée et affichée séparément. L'icône de la barre des menus montre la principale ; le menu les liste toutes, avec leurs commandes. La feuille de route suivie jusque-là est reprise.
- **Étapes reportées :** une étape écrite `- [-]` (reportée à une autre phase, remplacée ou sans objet) est montrée comme telle, reste hors du compte de l'avancement et n'est jamais la prochaine étape : une tâche dont il ne reste que des étapes reportées est faite, et une phase dans ce cas est à valider.
- **Icône de l'app :** un jalon d'arpenteur, vermillon sur crème. La construction s'arrête si l'icône manque.

## 0.1.0

### English

- First version: the menu bar item and the floating timeline of one roadmap.

### Français

- Première version : l'icône de la barre des menus et la frise flottante d'une feuille de route.
