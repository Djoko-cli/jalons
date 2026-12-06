# Notes de version / Release notes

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
