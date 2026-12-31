# Jalons

[English](#english) · [Français](#français)

---

## English

**Jalons shows where a project's roadmap stands, all the time:** a menu bar item with the current phase and its progress, and a floating timeline that checks itself off as the work gets done.

It can **follow several roadmaps at once**, each with its own floating timeline that you place and show or hide on its own. A timeline stays on the desktop where you put it (Mission Control) and never covers a full-screen app. The menu bar icon shows the main one; the menu lists them all, each with its commands (show the timeline, make it the main one, open the spec, stop following it).

It **reads and never writes.** The roadmap comes from a design spec and its plans, in Markdown, and Jalons updates within half a second of any change on disk. If file watching cannot start, Jalons says so and re-reads every minute. The interface is in French.

### What it reads

- **Phases:** the checkboxes of the spec whose label starts with `Phase N`, for example `- [ ] Phase 1: foundation` or `- [x] Phase 2 — inventory`. A checked box means the phase is done.
- **Tasks:** the plans in the `plans/` folder next to the spec's folder (`docs/superpowers/specs/x.md` → `docs/superpowers/plans/`).
  - A plan belongs to phase N when its file name contains `phase-N`, for example `2026-10-16-phase-1-foundation.md`.
  - In a `plans/` folder shared by several specs, a plan goes to the spec whose subject it carries. A plan's subject is what follows its date, before `phase-N` (`2026-12-07-greenhouse-phase-1-probe.md` → `greenhouse`, `2026-10-05-barn-ios.md` → `barn-ios`); a spec's subject is its name without date or `-design` (`2026-12-01-greenhouse-design.md` → `greenhouse`). A plan carries a spec's subject when its own is the same or begins with it followed by a hyphen or an underscore; the longest wins. A plan whose name gives no subject (`2026-10-16-phase-1-foundation.md`), or a subject that no spec has, goes to the only spec of the folder that has a roadmap. The plans of the other specs are neither counted nor reported. In a folder where several specs have a roadmap, name each plan with its spec's subject: a plan without one is reported « à rattacher » there, and counted nowhere.
  - Its tasks are its `### Task N` (or `### Tâche N`) headings, and the checkboxes under them are its steps. Checkboxes outside any task count as steps too. Plans are read by the `PlanParsing` module (`Sources/PlanParsing`), the plan parser of Orchestre, another tool by the same author, copied here so that Jalons builds on its own.
  - A step marked `- [-]` is **deferred**: postponed to another phase, replaced, or no longer relevant (say why in the text after the box). It is shown as such, neither done nor left: it stays out of the progress count, a task with only deferred steps left is done, and the next step is never a deferred one.
  - A step done **with the author** carries `(Djoko)` in the text of its box, right after its number: `- [ ] **Step 9 (Djoko): E2, the pushes.**`. The marker is `(Djoko` followed at once by `)`, a comma or a space, anywhere in the box (`(Djoko, on the phone)`, `(Djoko present)`); `(Djoko-cli …)`, `(Djokovic)`, `(djoko)` and the bare name are not markers. Only boxes count, never a task heading.
  - **Passes** of a step (the successive tries of a bench) are boxes indented under it, one per pass. A pass added along the way goes under the step when it is done; a failed pass becomes a deferred box (`- [-]`) that says why. They stay in the flat list of steps: every count and percentage is the same as without indentation.
    ```markdown
    - [ ] **Step 9 (Djoko): E2, the pushes.**
      - [x] Pass 1: app closed, held.
      - [-] Pass 3: background, failed (token missing), redone in pass 7.
      - [ ] Pass 4: foreground.
    ```
  - In the timeline, a step with the marker shows a raspberry-pink silhouette at the end of its line, a task shows « N steps still with you » under its title (« encore N étapes avec vous », in French), and a phase after its number: N counts the marked steps neither done nor deferred (a step counts once, whatever its passes), and nothing shows when none is left or the phase is checked. The tasks of a checked phase keep their raspberry-pink count. A step with passes shows « k/n » (passes done over passes not deferred) and a chevron that shows or hides them; they are shown by themselves for the next step of the highlighted task. Raspberry pink never colors the state glyph, the text or a background.
  - In the timeline, on the Mac as on the iPhone, each task shows its state with a glyph: an empty circle until its first step is done; then a pie in the accent color, filled with the share of its steps done, the same as its count (9/10 fills nine tenths, clockwise from twelve o'clock; deferred steps stay out of it); a green check once done (a task whose steps were all deferred is shown apart).
- **Other working copies:** when the spec lives in a git repository, Jalons also reads the same `plans/` folder in every other working copy of the repository (`git worktree`), where a plan often moves forward before it is merged back. For each plan file, it keeps the version with the most steps done or deferred (on a tie, the followed spec's own); a plan found only in another copy joins its phase. A plan read in another copy finds its spec among the specs of that copy, where a spec may have been born. Every plan read in another copy, whether its version won or it exists only there, shows a branch glyph with the copy's branch (or the copy's folder name, for a detached copy), and the menu adds « (copie de travail) » to its tasks. Copies are read from git's own files, without running git, and a copy added or removed is noticed at once.

### How progress is computed

- A phase checked in the roadmap counts for 100 %. Otherwise it counts for the share of checked steps in its plans, or 0 % without a plan.
- Overall progress is the average of the phases: every phase weighs the same.
- The current phase is the first unchecked one, in file order: the menu bar, the menu and the iPhone summary follow it. On the timeline, a phase already started (a step checked in its plans, or every step checked or deferred: awaiting sign-off) is shown in progress too, with its ring, its frame and a bold title, even while an earlier phase is not finished.

### Incomplete reads are never hidden

Jalons reports these cases in plain words:

- an unreadable plan or plans folder;
- a plan without any checkbox;
- a plan that no phase claims: no `phase-N` in its name, or a number that is not in the roadmap;
- a plan without subject that several roadmaps of its folder could claim (« Plan à rattacher »);
- a `Phase` checkbox that was not kept: `Phase 1.1`, or a duplicate number;
- an HTML comment never closed in the spec, which hides the rest of it.

They show up in the menu, in the timeline, on the menu bar icon (orange triangle) and in its VoiceOver label. A phase whose progress cannot be measured (unreadable plan or plans folder, plan without checkboxes) shows `?` instead of a percentage, never 0 %. A plan that no phase claims is listed in the warnings, but the phase it was meant for still shows "plan to write": Jalons cannot know which one it was.

### Sessions waiting for you

Jalons also reads, without writing anything, the session files of the Claude desktop app (`~/Library/Application Support/Claude/claude-code-sessions`), and shows on each timeline the sessions that are waiting for you:

- A session **waits for you** when its last turn says so, read as the Claude app shows it: a question to answer (a violet raised hand, with the session's title, then the question) or work to review (violet glasses, with the session's title). When the session set its end-of-turn box, the box's question wins over the summary, and a box without a question turns a question of the summary into work to review. A failed turn, which the Claude app deems worth a notification, waits for you too: its question if it asks one (the box's first), otherwise work to review. Archived sessions are ignored.
- The waits of the whole roadmap are at the top of its timeline. The pill next to the phase count (« 9 sessions vous attendent ») folds them down to that line, or unfolds them; each timeline remembers its choice.
- Work to review is a report you have not seen yet: it goes away once you have opened the session after the end of its turn (the Claude app records when a session's view becomes visible). It also stays silent while the session waits for its own work: an open turn of its own or of a side session it started (a turn left open with no activity for four hours no longer counts), or an agent it launched in the background and that has not come back, read at the end of its current transcript (four hours at most: the longest of the 2,386 agents measured over 30 days lasted 3 h 09). A question waits for your answer, seen or not, work or no work.
- A session belongs to a roadmap through its folders: the folders its shell moved into, the newest first, then its working folder, where it started (a session started in a parent folder, such as `~/Dev`, keeps that folder as its working folder). For each roadmap, the newest of them within its repository decides. In a working copy where the timeline reads a single plan, the wait goes on that plan, and its phase unfolds; anywhere else in the spec's repository, it goes at the top of the first timeline of that repository in the menu order (the main one, then the others in the order they were added), skipping a timeline that cannot be read unless no timeline of the repository can, and the other timelines of the repository show a violet line that points to it and brings it forward. A wait is shown once per repository: a wait on a plan is not repeated on the other roadmaps of the same repository. Sessions outside the followed repositories are ignored.
- In a repository with several specs that have a roadmap, followed or not (a spec born in another working copy included), a wait without a precise plan goes to the timeline of the spec its session works for: the spec with a roadmap that its first message (its brief) cites alone, by the spec's file name or one of its plans', otherwise the one the brief of the session that started it cites, then that session's own mother (ten at most); a mother working in the copy of a plan names that plan's spec too. The other timelines of the repository do not mention it; when the same spec is followed in several working copies, the timeline read in the copy where the session works carries the wait (otherwise the first one), and the others point to it. A spec that Jalons does not follow shows its waits nowhere: follow it to see them. Without a spec named alone, the wait goes to the first timeline of the repository, as above. A timeline points to one other timeline only: the one that shows the most of its waits, then the first in the menu.
- To know it, Jalons reads, without writing anything, the first message of the sessions waiting for you and of their mothers, in Claude Code's local transcripts (`~/.claude/projects/<folder>/<conversation>.jsonl`), once per session and at most 4 MB of each. It keeps only the `.md` file names cited, never the text, and publishes nothing of it. For a session with work to review, it also reads the last 16 MB of its current transcript, to pair each background agent's launch with its return by the agent's identifier, and keeps nothing else. Their format is internal to Claude Code: a transcript not found, or of a form Jalons does not know, gives no brief and holds no review back, and the session is attached by its folders, as before; `attentes.txt` (option `-snapshotDir`) counts the briefs read and not found, and the reviews kept silent (seen, work in progress).
- Each wait shows its age (« depuis 3 j »), counted from the end of the session's last turn. The menu bar icon adds a violet dot, and the menu opens with « En attente de vous », one line per session; a click opens the Claude app.
- The format of these files is internal to the Claude app and undocumented. A file Jalons cannot read, one in a format it does not know, a session file one folder above or below its known place, or a folder with content but no session file where expected, shows the warning « État des sessions illisible » at the foot of every timeline, in the menu and as the orange triangle, rather than no wait at all. The `waiting-input` folder next to the session files holds none, despite its file names: the Claude app keeps in it, one file per session, the messages waiting to be handed to a session, and Jalons ignores them, even unreadable ones (removed between listing and reading); a file there that reads as a session file is still reported. A file the Claude app is still writing is read again a second later before the warning.

### Publishing to iCloud

Jalons publishes the state it computes into a private iCloud database (CloudKit, a zone of its own) so that a future iPhone app can read it: for each followed roadmap, a snapshot (phases, plans, tasks and their steps, warnings), and one record per wait, with the question. Nothing leaves your iCloud account. Jalons still never writes in your repositories or in the Claude app's folder: it writes only in that iCloud zone, its journal and its lock file.

- It publishes only when the app is signed with its iCloud entitlements (the published, notarized build). An app built with `scripts/build-app.sh` has none: it says « iCloud indisponible, rien n'est publié » in the menu and never touches CloudKit.
- A change is published about ten seconds later, in one batch. Without any change, each roadmap is rewritten every 20 minutes, so the publication time the iPhone shows says the state is still right.
- A roadmap reading that is incomplete (session files unreadable) never removes a published wait.
- A snapshot over 800 000 bytes is not written: the menu says which roadmap and how big, never a silent cut.
- One Jalons publishes per macOS account: a lock file (`~/Library/Application Support/Jalons/publication.verrou`) keeps a second process from publishing, and the menu says so.
- Publishing is off in any run that carries a debugging option (see below), so a debugging copy never changes what the real one published.
- The journal, `~/Library/Logs/Jalons/publication.log`, has one line per event: `<local time, ISO 8601, ms> | <event> | <details>`. It holds counts, durations, record names and error codes, never a title, a question or a path. Past 1 000 000 bytes it moves to `publication.log.1`.
- `-releveICloud <folder>` writes `instantanes.txt` (what this Mac would publish now) and `icloud.txt` (what the zone holds), in counts and times and without titles, compares them and quits. It publishes nothing and opens no window.

### Jalons on the iPhone

A read-only iPhone app (`iPhone/`, target `JalonsiPhone`, shown as « Jalons ») reads what the Mac published into your private iCloud zone. It never writes in the zone: only its subscription, its cache and its journal.

- Install from Xcode's toolchain: put `DEVELOPMENT_TEAM = <your team id>` in `iPhone/Config/Local.xcconfig` (not versioned, see `iPhone/Config/Signing.xcconfig`), plug the iPhone in, then run `iPhone/construire.sh` (`--development` for the CloudKit Development environment, `--sans-installer` to compile only). It prints the build number it installed.
- `iPhone/verifier.sh` generates the project and compiles it for the simulator without signing; `iPhone/captures.sh <new folder> [scenario...]` launches invented scenarios (`-fixture <name>`) in the simulator, captures them and checks the screen and the journal.
- The app subscribes to the zone, so a change on the Mac wakes it with a silent notification and it reads again. It also reads each time it comes to the foreground, and ages its list every minute without reading.
- The timeline shows the same marks, counts and passages as the Mac's: the raspberry-pink silhouette at the end of a step with you, « N steps still with you » (« encore N étapes avec vous ») under a task and after « PHASE N », and for a step with passages its « k/n » and a chevron that shows or hides them, unfolded by default in the next task. It reads them in fields the Mac adds to the snapshot, by the Mac's own rules; a snapshot from an older Mac keeps its steps flat, as before.
- What each state shows: the list of roadmaps with the Mac's publication time at the bottom; an orange line when the publication is over an hour old or iCloud is unreachable (the last known state stays on screen); « État des sessions illisible » when the Mac could not read every session file; and four different texts when there is nothing to show (first read under way, no iCloud account, iCloud unreachable with nothing cached, « Le Mac n'a encore rien publié »).
- Its journal, `Library/jalons.log` of the app group, has one line per event: `<local time, ISO 8601, ms> | <event> | <details>`, with counts and error codes only, never a title or a question. Past 1 000 000 bytes it moves to `jalons.log.1`.
- Notifications follow a quiet rule, decided by the Mac and only shown by the iPhone: nothing while you are in front of the Mac (active within 5 minutes, session open), and an alert already there is withdrawn; when you are away, a wait that lasts 2 minutes is announced once, and leaving the Mac announces what has waited 2 minutes; at most one loud alert every 15 minutes, with a silent update in between and never a reminder; a single Jalons notification stays in the notification center, counts the waits of 2 minutes or more, goes down silently when one is settled and leaves when none is left.
- The Live Activity is an option, off by default: turn on « Suivre un plan en direct » in the app's settings, then use « Suivre en direct » in a timeline to pick an unfinished plan. The Mac sends the updates through APNs and ends the Activity itself (plan finished, a wait of 2 minutes, or 7 hours 50 minutes). It needs an APNs key: create a new one, limited to the sandbox and to the iPhone app's topic, and put the downloaded file as `~/Library/Application Support/Jalons/APNs/AuthKey_XXXXXXXXXX.p8` without ever printing it (`chmod 700` on the folder, `chmod 600` on the file, by commands that do not show its content). Jalons refuses any other form (wrong mode, a symbolic link, an ACL that grants access) and says so in its menu; without the key the Activity does not start.

### Install

Download `Jalons-X.Y.Z.zip` from the [Releases](https://github.com/Djoko-cli/jalons/releases) page, unzip it and move `Jalons.app` to the Applications folder. It is signed with an Apple Developer ID and notarized, so it opens without a Gatekeeper warning.

### Requirements

- The app runs on a Mac with Apple silicon, on macOS 15 or later, with Liquid Glass on macOS 26 and later.
- Building it takes Swift 6 and the macOS 26 SDK (Xcode 26 or later), for the Liquid Glass APIs.

### Build and run

```bash
scripts/build-app.sh
```

```bash
open build/Jalons.app
```

Then add one or more specs in the menu: « Ajouter une feuille de route… ». The first one added is the main one.

A spec can also be handed to Jalons from outside, for instance by a script or a coding assistant session that has just finished it: `open -g -a Jalons <spec>` in a terminal (`-g` leaves the keyboard to the app you are in), or **Open With › Jalons** in the Finder for a Markdown file. Jalons follows it and shows its timeline, as the menu does; a spec already followed simply shows its own, where it was. A file that is neither Markdown nor plain text is not followed, and the system alert sounds. Jalons is never the default app for Markdown files. A new timeline opens at the top right of the screen under the pointer, left of the timelines already shown on that screen.

The script compiles the app icon (`Ressources/AppIcon.icon`, an Icon Composer file) with `actool`, and stops if the icon is missing. Its only layer is drawn by a script: `swift scripts/dessiner-icone.swift Ressources/AppIcon.icon/Assets/jalon.png`.

### Tests

```bash
swift test
```

The publishing tool has its own tests:

```bash
python3 -m unittest discover -s scripts/tests
```

### Publishing a version

```bash
bash scripts/publier.sh X.Y.Z
```

It builds `Jalons-X.Y.Z.zip` and its `SHA256SUMS` in `build/publication/X.Y.Z/`. Run it from a full clone, with a clean tree and `VERSION` set to X.Y.Z in `scripts/build-app.sh`. In order, it:

- runs the tool's tests;
- reads the Developer ID provisioning profile (`~/Library/Developer/Jalons/developer-id.provisionprofile`, kept outside the repository; `PROFIL_APPROVISIONNEMENT` names another file) and checks its nature before building anything: a Developer ID profile for Mac, the Production iCloud environment, the app's container and CloudKit, the app identifier, the certificate of the signing identity, and expiry dates (it warns within 90 days);
- embeds the profile in the app and signs only the five iCloud entitlements drawn from it (`--entitlements`, a plist written with mode 600 in the work folder), then checks that the signed entitlements and the embedded profile are exactly those;
- signs the app with the only « Developer ID Application » identity of the keychain (hardened runtime, timestamp);
- has it notarized with the `notarytool` keychain profile named by `PROFIL_NOTARISATION`, staples the ticket and checks it with Gatekeeper;
- refuses to deliver an archive that holds a personal path or a value of `garde.local.txt`. The check reads a copy stripped of its signatures and of its embedded profile (which names the holder, like the signature).

`--repetition` rehearses the same chain under the identifier `io.github.djoko-cli.jalons.repetition`; only a rehearsal may sign ad hoc (`IDENTITE_SIGNATURE=-`, with no profile and no entitlements) or skip notarization (`NOTARISER=0`). A rehearsal signed with the Developer ID still reads, checks and embeds the profile, but its app is never launched: its identifier differs from the profile's. The tool comes from macstatusd, by the same author.

### Leak guard

This repository may become public, so `.githooks/` holds a guard that refuses a commit or a push that would leak a real identifier: private, Tailscale or link-local IPv4 addresses, IPv6 ULA or global addresses, MAC addresses, Tailscale host names, `/Users/<name>` paths, and the values of a local list. It examines file names, added lines (binary files included), commit messages, author, committer and tagger names, annotated tags, the names of pushed branches and tags, and the pushed head (file names, and contents against the local list). When it cannot read what it must examine, it refuses.

- Install it once per clone, and again after each update of `.githooks/`: `.githooks/essai-garde.sh --installe`. It copies the guard into `.git/hooks`, so it still runs on an older branch, in a `git worktree` and after the repository is moved.
- Create `garde.local.txt` at the root of the repository (ignored by git, never shared): one real value per line (names, rooms, devices, network names…), written with its accents. Empty lines and lines starting with `#` are ignored, and a value is found whatever its case and accents. A `git worktree` uses the list of the main repository. Without the list, every commit is refused.
- The push check is the one that counts: `rebase`, `cherry-pick`, `am` and `merge` skip the commit check, and `git commit -m` keeps the lines that start with `#`. Push with the `git` command line: an app that does not call `git` skips the hooks. To tell new commits from published ones, the push check asks the remote for its branches (`git ls-remote`); without an answer, it examines the whole pushed history.
- It needs `perl` with the `Encode` and `Unicode::Normalize` modules (shipped with macOS).
- `.githooks/essai-garde.sh` replays the guard's scenarios on throwaway repositories, and `.githooks/essai-garde.sh --historique` runs the push check over the whole history of the repository.
- In tests and examples, use only made-up values: `192.0.2.x`, `2001:db8::1`, `fd00::1`, `02:00:00:00:00:01`. Never bypass the guard with `--no-verify`.

### Debugging options

- `-specPath <path>`: follows only this spec, and shows its timeline, without changing the followed list.
- `-snapshotDir <folder>`: writes `frise.png` (the main timeline, then `frise-2.png`, `frise-3.png`… for the others) and `barre-des-menus.png` (the menu bar icon), without screen recording permission, and `attentes.txt` (what the reading of the session files found: counts and reasons, never a question, a title or a folder). Each timeline is captured whole: its window keeps its width and its top, and grows down to the end of the timeline (phases unfolded as on opening), even beyond the height of the screen, never below its usual 660 points. `frises.txt` gives each window's size in points and says whether its timeline is whole, cut, or of unknown height; an image that is missing, or shorter than its window, is never said whole. Once the image is written, the window gets its height back, and a capture never changes the remembered size and place of a timeline.
- `-quitAfterSnapshot`: quits once the images are written.
- `-appearance light|dark`: forces the appearance of the snapshots (with `-snapshotDir`).
- `-settingsSuite <name>`: reads and writes the settings in this `UserDefaults` suite.
- `-noWatch`: no file watching.
- `-sessionsDir <folder>`: reads the session files in this folder instead of the Claude app's.
- `-transcriptsDir <folder>`: reads the sessions' briefs and background agents in this folder instead of Claude Code's (`~/.claude/projects`); with `-sessionsDir` alone, no transcript is read.
- `-releveICloud <folder>`: writes the iCloud publication survey into this folder, then quits (see « Publishing to iCloud »).

Any of these options, with or without its value, turns iCloud publishing off for that run.

### Limits

- A plan goes to its spec by the subjects of the names. A plan named without its spec's subject, in a folder shared by several roadmaps, stays « à rattacher » until it is renamed; a plan whose subject is another spec's is left to that spec, even if it was meant for the followed one.
- The spec of a session comes from its first message or its mothers': the sessions you open yourself rarely cite one, and their waits go to the first timeline of the repository; a brief that cites a spec only in passing sends the wait to that spec's timeline.
- A session keeps the brief of its first conversation: after a `/clear` or a resume, its work may target another spec.
- A review you watched while its turn ended stays « à relire » until you open the session again: the Claude app only records the moment a session's view becomes visible.
- Background commands (a server, a watcher) do not hold a review back: they can run for days. An agent without news four hours after its launch counts as lost, and its review shows; an agent killed because the Claude app quit therefore keeps its session's review silent for up to four hours after its launch.
- A real question that the Claude app classifies as work to review (asked in plain text, outside the end-of-turn box) goes away like a review once you open the session; a question asked in the end-of-turn box stays « vous attend » until you answer.
- A side session waiting for you in the middle of its turn (a permission, a question asked mid-turn) counts as working: Jalons does not see such waits, and its mother stays silent for up to four hours after the side session's last activity.
- For a spec stored outside a `…/specs/` folder, Jalons watches the folder above the spec's folder, which can be broad.
- Other working copies count until they are removed (`git worktree remove`): an abandoned copy that kept a more advanced plan still shows it, with its branch glyph.
- Versions of a plan are matched by file name: a plan renamed in another copy counts as a second plan. When versions have as many steps done, the followed spec's wins, even if another copy's has more steps.
- A plan from another copy whose checkboxes all sit outside any task counts in the progress but shows no glyph, since the timeline lists tasks.
- For a submodule, or a repository made with `--separate-git-dir`, a spec followed in an added copy does not see the main checkout.
- A session that never moved its shell into a followed repository (started in `~/Dev`, working through paths only) is not attached to any roadmap.
- A click on a wait opens the Claude app where it was: the link to one session is not known.
- A session working in an added copy whose plan the timeline reads in the followed spec's copy (as advanced or more there) waits in the timeline's header, not on that plan.
- A session file two folders or more away from its place, or renamed with another prefix, is not seen; a folder with content and no recognized session file at all is still reported, so a Claude app with no session yet shows « aucune fiche reconnue ».

### License

[MIT](LICENSE): anyone may use, modify and sell this project, provided the copyright and license notice is kept. The project's name and logo are not covered.

---

## Français

**Jalons montre en permanence où en est la feuille de route d'un projet :** une icône dans la barre des menus avec la phase courante et son avancement, et une frise flottante qui se coche au fil du travail.

Elle peut **suivre plusieurs feuilles de route à la fois**, chacune avec sa propre frise flottante, que vous placez, affichez ou masquez séparément. Une frise reste sur le bureau où vous la posez (Mission Control), sans jamais recouvrir une app en plein écran. L'icône de la barre des menus montre la principale ; le menu les liste toutes, chacune avec ses commandes (afficher la frise, en faire la principale, ouvrir la spec, ne plus la suivre).

Elle **lit et n'écrit jamais.** La feuille de route vient d'une spec de conception et de ses plans, en Markdown, et Jalons se met à jour dans la demi-seconde qui suit un changement sur le disque. Si la surveillance des fichiers ne peut pas démarrer, Jalons le dit et relit les fichiers chaque minute. L'interface est en français.

### Ce qu'elle lit

- **Les phases :** les cases de la spec dont le libellé commence par `Phase N`, par exemple `- [ ] Phase 1 : socle` ou `- [x] Phase 2 — inventaire`. Une case cochée veut dire que la phase est finie.
- **Les tâches :** les plans du dossier `plans/` voisin du dossier de la spec (`docs/superpowers/specs/x.md` → `docs/superpowers/plans/`).
  - Un plan appartient à la phase N quand son nom de fichier contient `phase-N`, par exemple `2026-10-16-phase-1-socle.md`.
  - Dans un dossier `plans/` partagé par plusieurs specs, un plan va à la spec dont il porte le sujet. Le sujet d'un plan est ce qui suit sa date, avant `phase-N` (`2026-12-07-serre-phase-1-sonde.md` → `serre`, `2026-10-05-grange-ios.md` → `grange-ios`) ; celui d'une spec est son nom sans date ni `-design` (`2026-12-01-serre-design.md` → `serre`). Un plan porte le sujet d'une spec quand le sien est le même ou commence par lui suivi d'un tiret ou d'un trait bas ; le plus long l'emporte. Un plan dont le nom ne donne pas de sujet (`2026-10-16-phase-1-socle.md`), ou un sujet qu'aucune spec n'a, va à la seule spec du dossier qui a une feuille de route. Les plans des autres specs ne sont ni comptés ni signalés. Dans un dossier où plusieurs specs ont une feuille de route, nommez chaque plan avec le sujet de sa spec : un plan sans sujet y est signalé « à rattacher », et compté nulle part.
  - Ses tâches sont ses titres `### Task N` (ou `### Tâche N`), et les cases placées sous eux sont ses étapes. Les cases hors de toute tâche comptent aussi comme étapes. Les plans sont lus par le module `PlanParsing` (`Sources/PlanParsing`) : le lecteur de plans d'Orchestre, un autre outil du même auteur, copié ici pour que Jalons se compile seul.
  - Une étape marquée `- [-]` est **reportée** : renvoyée à une autre phase, remplacée ou devenue sans objet (la raison s'écrit dans le texte après la case). Elle est affichée comme telle, ni faite ni à faire : elle reste hors du compte de l'avancement, une tâche dont il ne reste que des étapes reportées est faite, et la prochaine étape n'est jamais une étape reportée.
  - Une étape faite **avec l'auteur** porte `(Djoko)` dans le texte de sa case, juste après son numéro : `- [ ] **Étape 9 (Djoko) : E2, les push.**`. Le marqueur est `(Djoko` suivi aussitôt de `)`, d'une virgule ou d'une espace, où que ce soit dans la case (`(Djoko, sur l'iPhone)`, `(Djoko présent)`) ; `(Djoko-cli …)`, `(Djokovic)`, `(djoko)` et le nom seul n'en sont pas. Seules les cases comptent, jamais un titre de tâche.
  - Les **passages** d'une étape (les essais successifs d'un banc) sont des cases en retrait sous elle, une par passage. Un passage ajouté en route s'ajoute sous l'étape au moment où il se fait ; un passage raté devient une case reportée (`- [-]`) qui dit pourquoi. Ils restent dans la liste à plat des étapes : tous les comptes et pourcentages sont les mêmes que sans retrait.
    ```markdown
    - [ ] **Étape 9 (Djoko) : E2, les push.**
      - [x] Passage 1 : app fermée, tenu.
      - [-] Passage 3 : arrière-plan, échec (jeton absent), repris au passage 7.
      - [ ] Passage 4 : premier plan.
    ```
  - Dans la frise, une étape marquée montre une silhouette rose framboise en fin de ligne, une tâche montre « encore N étapes avec vous » sous son titre, et une phase après son numéro : N compte les étapes marquées ni faites ni reportées (une étape compte une fois, quels que soient ses passages), et rien ne s'affiche quand il n'en reste aucune ou que la phase est cochée. Les tâches d'une phase cochée gardent leur compte rose framboise. Une étape à passages montre « k/n » (passages faits sur passages non reportés) et un chevron qui les montre ou les cache ; ils se montrent d'eux-mêmes pour l'étape suivante de la tâche mise en avant. Le rose framboise ne colore jamais le glyphe d'état, le texte ni un fond.
  - Dans la frise, sur le Mac comme sur l'iPhone, chaque tâche montre son état par un glyphe : un cercle vide jusqu'à sa première étape faite ; puis un camembert en couleur d'accent, rempli de la part de ses étapes faites, la même que son compteur (9/10 le remplit aux neuf dixièmes, de midi dans le sens des aiguilles d'une montre ; les étapes reportées n'y entrent pas) ; une coche verte une fois faite (une tâche dont toutes les étapes ont été reportées se montre à part).
- **Les autres copies de travail :** quand la spec est dans un dépôt git, Jalons lit aussi le même dossier `plans/` dans chacune des autres copies de travail du dépôt (`git worktree`), où un plan avance souvent avant de remonter. Pour chaque fichier de plan, il retient la version qui a le plus d'étapes faites ou reportées (à égalité, celle de la spec suivie) ; un plan qui n'existe que dans une autre copie rejoint sa phase. Un plan lu dans une autre copie trouve sa spec parmi les specs de cette copie, où une spec a pu naître. Tout plan lu dans une autre copie, que sa version l'ait emporté ou qu'il n'existe que là, porte un glyphe de branche avec la branche de sa copie (ou le nom de son dossier, pour une copie en tête détachée), et le menu ajoute « (copie de travail) » à ses tâches. Les copies se lisent dans les fichiers de git, sans le lancer, et une copie ajoutée ou retirée se voit aussitôt.

### Le calcul de l'avancement

- Une phase cochée dans la feuille de route compte pour 100 %. Sinon, elle compte pour la part des étapes cochées dans ses plans, ou 0 % sans plan.
- L'avancement global est la moyenne des phases : chaque phase pèse pareil.
- La phase courante est la première non cochée, dans l'ordre du fichier : la barre des menus, le menu et le résumé de l'iPhone la suivent. Sur la frise, une phase déjà entamée (une étape cochée dans ses plans, ou toutes cochées ou reportées : à valider) se montre aussi en cours, avec son anneau, son cadre et un titre en gras, même quand une phase précédente n'est pas finie.

### Une lecture incomplète n'est jamais cachée

Jalons signale ces cas en clair :

- un plan ou un dossier des plans illisible ;
- un plan sans aucune case ;
- un plan qu'aucune phase ne réclame : pas de `phase-N` dans son nom, ou un numéro absent de la feuille de route ;
- un plan sans sujet que plusieurs feuilles de route de son dossier peuvent réclamer (« Plan à rattacher ») ;
- une case `Phase` qui n'a pas été retenue : `Phase 1.1`, ou un numéro en double ;
- un commentaire HTML jamais refermé dans la spec, qui en cache la suite.

Ils apparaissent dans le menu, dans la frise, sur l'icône de la barre des menus (triangle orange) et dans son libellé VoiceOver. Une phase dont l'avancement ne se mesure pas (plan ou dossier des plans illisible, plan sans case) affiche `?` au lieu d'un pourcentage, jamais 0 %. Un plan qu'aucune phase ne réclame figure dans les avertissements, mais la phase à laquelle il était destiné affiche toujours « plan à écrire » : Jalons ne peut pas savoir laquelle c'était.

### Les sessions qui vous attendent

Jalons lit aussi, sans rien y écrire, les fiches de session de l'app Claude pour Mac (`~/Library/Application Support/Claude/claude-code-sessions`), et montre sur chaque frise les sessions qui vous attendent :

- Une session **vous attend** quand son dernier tour le dit, lu comme l'app Claude le montre : une question à laquelle répondre (une main levée violette, avec le titre de la session, puis la question) ou un travail à relire (des lunettes violettes, avec le titre de la session). Quand la session a posé sa boîte de fin de tour, la question de la boîte l'emporte sur le résumé, et une boîte sans question change en relecture une question du résumé. Un tour en échec, que l'app Claude juge digne d'une notification, vous attend aussi : sa question s'il en pose une (celle de la boîte d'abord), sinon un travail à relire. Les sessions archivées sont ignorées.
- Les attentes de la feuille entière sont en haut de sa frise. La pastille à côté du compte des phases (« 9 sessions vous attendent ») les replie à cette seule ligne, ou les déplie ; chaque frise retient son choix.
- Un travail à relire est un compte rendu que vous n'avez pas encore vu : il disparaît dès que vous avez ouvert la session après la fin de son tour (l'app Claude note quand la vue d'une session devient visible). Il se tait aussi tant que la session attend son propre travail : un tour ouvert, le sien ou celui d'une session annexe qu'elle a lancée (un tour resté ouvert sans activité depuis 4 h ne compte plus), ou un agent qu'elle a lancé en tâche de fond et qui n'est pas revenu, lu dans la fin de sa transcription en cours (4 h au plus : le plus long des 2 386 agents relevés sur 30 jours a duré 3 h 09). Une question attend votre réponse, vue ou non, travail ou non.
- Une session se rattache à une feuille de route par ses dossiers : ceux où elle a déplacé son shell, le plus récent d'abord, puis son dossier de travail, où elle a commencé (une session lancée dans un dossier parent, comme `~/Dev`, garde ce dossier comme dossier de travail). Pour chaque feuille de route, le plus récent qui tombe dans son dépôt décide. Dans une copie de travail où la frise lit un seul plan, l'attente va sur ce plan, et sa phase se déplie ; ailleurs dans le dépôt de la spec, elle va en haut de la première frise de ce dépôt dans l'ordre du menu (la principale, puis les autres dans l'ordre où elles ont été ajoutées), en passant une frise illisible sauf si aucune frise du dépôt n'est lue, et les autres frises du dépôt portent une ligne violette qui y renvoie et la fait venir. Une attente ne se montre qu'une fois par dépôt : une attente sur un plan n'est pas répétée sur les autres feuilles de route du même dépôt. Les sessions hors des dépôts suivis sont ignorées.
- Dans un dépôt qui porte plusieurs specs à feuille de route, suivies ou non (y compris une spec née dans une autre copie de travail), une attente sans plan précis va sur la frise de la spec pour laquelle travaille sa session : la spec à feuille de route que cite seule son premier message (son brief), par le nom de son fichier ou celui de l'un de ses plans, sinon celle que cite le brief de la session qui l'a lancée, puis de la mère de celle-ci (dix au plus) ; une mère qui travaille dans la copie d'un plan nomme aussi la spec de ce plan. Les autres frises du dépôt n'en disent rien ; quand la même spec est suivie dans plusieurs copies de travail, la frise lue dans la copie où travaille la session porte l'attente (sinon la première), et les autres y renvoient. Une spec que Jalons ne suit pas ne montre ses attentes nulle part : suivez-la pour les voir. Sans spec nommée seule, l'attente va sur la première frise du dépôt, comme ci-dessus. Une frise ne renvoie qu'à une seule autre : celle qui montre le plus de ses attentes, puis la première du menu.
- Pour le savoir, Jalons lit, sans rien y écrire, le premier message des sessions qui vous attendent et de leurs mères, dans les transcriptions locales de Claude Code (`~/.claude/projects/<dossier>/<conversation>.jsonl`), une fois par session et 4 Mo au plus de chacune. Il n'en garde que les noms de fichiers `.md` cités, jamais le texte, et n'en publie rien. Pour une session qui a un travail à relire, il lit aussi les 16 derniers Mo de sa transcription en cours, pour apparier le lancement de chaque agent de fond à son retour par l'identifiant de l'agent, et n'en garde rien d'autre. Leur format est interne à Claude Code : une transcription introuvable, ou d'une forme que Jalons ne connaît pas, ne donne pas de brief et ne retient aucune relecture, et la session se rattache par ses dossiers, comme avant ; `attentes.txt` (option `-snapshotDir`) compte les briefs lus et introuvables, et les relectures tues (vues, travail en cours).
- Chaque attente montre son âge (« depuis 3 j »), compté depuis la fin du dernier tour de la session. L'icône de la barre des menus ajoute un point violet, et le menu s'ouvre sur « En attente de vous », une ligne par session ; un clic ouvre l'app Claude.
- Le format de ces fiches est interne à l'app Claude et non documenté. Une fiche que Jalons ne sait pas lire, d'un format qu'il ne connaît pas ou rangée un dossier plus haut ou plus bas que sa place connue, ou un dossier qui a du contenu sans fiche là où elle est attendue, donne l'avertissement « État des sessions illisible » en pied de chaque frise, dans le menu et par le triangle orange, plutôt qu'aucune attente. Le dossier `waiting-input`, à côté des fiches, n'en contient pas malgré les noms de ses fichiers : l'app Claude y garde, un fichier par session, les messages qui attendent d'être remis à une session, et Jalons les ignore, même illisibles (effacés entre la liste et la lecture) ; un fichier qui s'y lirait comme une fiche reste signalé. Une fiche que l'app Claude est en train d'écrire est relue une seconde plus tard avant l'avertissement.

### Publier dans iCloud

Jalons publie l'état qu'elle calcule dans une base iCloud privée (CloudKit, une zone à elle) pour qu'une future app iPhone puisse le lire : pour chaque feuille de route suivie, un instantané (phases, plans, tâches et leurs étapes, avertissements), et un enregistrement par attente, avec la question. Rien ne sort de votre compte iCloud. Jalons n'écrit toujours rien dans vos dépôts ni dans le dossier de l'app Claude : elle n'écrit que dans cette zone iCloud, son journal et son fichier de verrou.

- Elle ne publie que si l'app est signée avec ses droits iCloud (la version publiée et notarisée). Une app construite par `scripts/build-app.sh` n'en a aucun : le menu dit « iCloud indisponible, rien n'est publié » et elle ne touche jamais à CloudKit.
- Un changement est publié une dizaine de secondes plus tard, en un seul lot. Sans changement, chaque feuille est réécrite toutes les 20 minutes : l'heure de publication que l'iPhone affiche dit ainsi que l'état est encore juste.
- Une lecture incomplète d'une feuille (fiches de session illisibles) ne retire jamais une attente déjà publiée.
- Un instantané de plus de 800 000 octets n'est pas écrit : le menu dit quelle feuille et quelle taille, jamais une coupe en silence.
- Une seule Jalons publie par compte macOS : un fichier de verrou (`~/Library/Application Support/Jalons/publication.verrou`) empêche un second processus de publier, et le menu le dit.
- La publication est coupée dans tout lancement qui porte une option de mise au point (voir plus bas) : une copie de mise au point ne change jamais ce que la vraie a publié.
- Le journal, `~/Library/Logs/Jalons/publication.log`, a une ligne par événement : `<heure locale ISO 8601, ms> | <événement> | <détails>`. Il porte des comptes, des durées, des noms d'enregistrements et des codes d'erreur, jamais un titre, une question ou un chemin. Au-delà de 1 000 000 octets, il passe à `publication.log.1`.
- `-releveICloud <dossier>` écrit `instantanes.txt` (ce que ce Mac publierait maintenant) et `icloud.txt` (ce que la zone contient), en comptes et en heures et sans titre, les compare, puis quitte. Il ne publie rien et n'ouvre aucune fenêtre.

### Jalons sur l'iPhone

Une app iPhone en lecture seule (`iPhone/`, cible `JalonsiPhone`, nommée « Jalons ») lit ce que le Mac a publié dans votre zone iCloud privée. Elle n'écrit jamais dans la zone : seulement son abonnement, son cache et son journal.

- Installer depuis la chaîne d'Xcode : mettez `DEVELOPMENT_TEAM = <votre identifiant d'équipe>` dans `iPhone/Config/Local.xcconfig` (non versionné, voir `iPhone/Config/Signing.xcconfig`), branchez l'iPhone, puis lancez `iPhone/construire.sh` (`--development` pour l'environnement CloudKit Development, `--sans-installer` pour compiler seulement). Le script affiche le numéro de compilation installé.
- `iPhone/verifier.sh` génère le projet et le compile pour le simulateur, sans signature ; `iPhone/captures.sh <dossier neuf> [scénario...]` lance des scénarios inventés (`-fixture <nom>`) dans le simulateur, les capture et contrôle l'écran et le journal.
- L'app s'abonne à la zone : un changement sur le Mac la réveille par une notification silencieuse et elle relit. Elle relit aussi à chaque retour au premier plan, et fait vieillir sa liste chaque minute sans lire.
- La frise montre les mêmes marques, comptes et passages que celle du Mac : la silhouette rose framboise en fin de ligne d'une étape avec vous, « encore N étapes avec vous » sous une tâche et après « PHASE N », et pour une étape à passages son « k/n » et un chevron qui les montre ou les cache, dépliés d'office dans la tâche suivante. Elle les lit dans des champs que le Mac ajoute à l'instantané, par les règles du Mac ; l'instantané d'un Mac plus ancien garde ses étapes à plat, comme avant.
- Ce que montre chaque état : la liste des feuilles de route, avec l'heure de publication du Mac en pied ; une ligne orange quand la publication a plus d'une heure ou qu'iCloud est injoignable (le dernier état connu reste à l'écran) ; « État des sessions illisible » quand le Mac n'a pas pu lire toutes les fiches ; et quatre textes distincts quand il n'y a rien à montrer (première lecture en cours, aucun compte iCloud, iCloud injoignable sans cache, « Le Mac n'a encore rien publié »).
- Son journal, `Library/jalons.log` du groupe d'apps, a une ligne par événement : `<heure locale ISO 8601, ms> | <événement> | <détails>`, avec des comptes et des codes d'erreur seulement, jamais un titre ni une question. Au-delà de 1 000 000 octets, il passe à `jalons.log.1`.
- Les notifications suivent une règle calme, décidée par le Mac et seulement montrée par l'iPhone : rien tant que vous êtes devant le Mac (actif depuis moins de 5 minutes, session ouverte), et une alerte déjà là se retire ; absent, une attente qui dure 2 minutes s'annonce une seule fois, et en quittant le Mac ce qui attend depuis 2 minutes s'annonce ; au plus une alerte sonore toutes les 15 minutes, avec une mise à jour silencieuse entre deux et jamais de rappel ; une seule notification de Jalons reste dans le centre, compte les attentes de 2 minutes ou plus, baisse en silence quand l'une se règle et part quand il n'en reste plus.
- L'Activité en direct est une option, coupée par défaut : activez « Suivre un plan en direct » dans les réglages de l'app, puis « Suivre en direct » dans une frise pour choisir un plan non fini. Le Mac envoie les mises à jour par APNs et termine l'Activité lui-même (plan fini, attente de 2 minutes, ou 7 heures 50 minutes). Elle demande une clé APNs : créez-en une neuve, limitée au bac à sable et au sujet de l'app de l'iPhone, et rangez le fichier téléchargé en `~/Library/Application Support/Jalons/APNs/AuthKey_XXXXXXXXXX.p8` sans jamais l'afficher (`chmod 700` sur le dossier, `chmod 600` sur le fichier, par des commandes qui n'en montrent pas le contenu). Jalons refuse toute autre forme (droits autres, lien symbolique, ACL qui accorde un accès) et le dit dans son menu ; sans la clé, l'Activité ne démarre pas.

### Installer

Téléchargez `Jalons-X.Y.Z.zip` depuis la page [Releases](https://github.com/Djoko-cli/jalons/releases), décompressez-le et placez `Jalons.app` dans le dossier Applications. Elle est signée par un Developer ID d'Apple et notarisée : elle s'ouvre sans alerte de Gatekeeper.

### Prérequis

- L'app tourne sur un Mac à puce Apple, sous macOS 15 ou plus récent, avec Liquid Glass à partir de macOS 26.
- Pour la compiler, il faut Swift 6 et le SDK de macOS 26 (Xcode 26 ou plus récent), pour les API de Liquid Glass.

### Compiler et lancer

```bash
scripts/build-app.sh
```

```bash
open build/Jalons.app
```

Ajoutez ensuite une ou plusieurs specs dans le menu : « Ajouter une feuille de route… ». La première ajoutée est la principale.

Une spec peut aussi être donnée à Jalons depuis l'extérieur, par exemple par un script ou par la session d'un assistant de code qui vient de la finir : `open -g -a Jalons <spec>` dans un terminal (`-g` laisse le clavier à l'app où vous êtes), ou **Ouvrir avec › Jalons** dans le Finder pour un fichier Markdown. Jalons la suit et affiche sa frise, comme le menu ; une spec déjà suivie montre simplement la sienne, à sa place. Un fichier qui n'est ni Markdown ni texte brut n'est pas suivi, et le son d'alerte du système retentit. Jalons ne devient jamais l'app par défaut des fichiers Markdown. Une frise nouvelle s'ouvre en haut à droite de l'écran du pointeur, à gauche des frises déjà visibles sur cet écran.

Le script compile l'icône de l'app (`Ressources/AppIcon.icon`, un fichier Icon Composer) avec `actool`, et s'arrête si elle manque. Son unique calque est dessiné par un script : `swift scripts/dessiner-icone.swift Ressources/AppIcon.icon/Assets/jalon.png`.

### Tests

```bash
swift test
```

L'outil de publication a ses propres tests :

```bash
python3 -m unittest discover -s scripts/tests
```

### Publier une version

```bash
bash scripts/publier.sh X.Y.Z
```

Il produit `Jalons-X.Y.Z.zip` et son `SHA256SUMS` dans `build/publication/X.Y.Z/`. Lance-le depuis un clone complet, avec un arbre propre et `VERSION` à X.Y.Z dans `scripts/build-app.sh`. Dans l'ordre, il :

- lance les tests de l'outil ;
- lit le profil d'approvisionnement Developer ID (`~/Library/Developer/Jalons/developer-id.provisionprofile`, gardé hors du dépôt ; `PROFIL_APPROVISIONNEMENT` désigne un autre fichier) et contrôle sa nature avant toute construction : un profil Developer ID de Mac, l'environnement iCloud Production, le conteneur de l'app et CloudKit, l'identifiant de l'app, le certificat de l'identité qui signe, et les échéances (il avertit à moins de 90 jours) ;
- embarque le profil dans l'app et ne signe que les cinq droits iCloud qu'il en tire (`--entitlements`, un plist écrit en mode 600 dans le dossier de travail), puis vérifie que les droits signés et le profil embarqué sont exactement ceux-là ;
- signe l'app avec la seule identité « Developer ID Application » du trousseau (runtime renforcé, horodatage) ;
- la fait notariser avec le profil de trousseau de `notarytool` nommé par `PROFIL_NOTARISATION`, agrafe le ticket et la fait vérifier par Gatekeeper ;
- refuse de livrer une archive qui contient un chemin personnel ou une valeur de `garde.local.txt`. Le contrôle lit une copie dépouillée de ses signatures et de son profil embarqué (qui nomme le titulaire, comme la signature).

`--repetition` répète la même chaîne sous l'identifiant `io.github.djoko-cli.jalons.repetition` ; seule une répétition peut signer en ad hoc (`IDENTITE_SIGNATURE=-`, sans profil ni droits) ou se passer de la notarisation (`NOTARISER=0`). Une répétition signée Developer ID lit, contrôle et embarque quand même le profil, mais son app ne se lance jamais : son identifiant diffère de celui du profil. L'outil vient de macstatusd, du même auteur.

### Garde anti-fuite

Ce dépôt peut devenir public. Son dossier `.githooks/` contient un garde qui refuse tout commit ou push qui laisserait fuir un identifiant réel : adresses IPv4 privées, Tailscale ou de lien local, adresses IPv6 ULA ou globales, adresses MAC, noms d'hôte Tailscale, chemins `/Users/<nom>` et valeurs d'une liste locale. Il examine les noms de fichiers, les lignes ajoutées (binaires compris), les messages de commit, les noms d'auteur, de committer et de tagger, les tags annotés, les noms des branches et des tags poussés, et la tête poussée (noms de fichiers, et contenu comparé à la liste locale). Quand il ne peut pas lire ce qu'il doit examiner, il refuse.

- L'installer une fois par clone, puis après chaque mise à jour de `.githooks/` : `.githooks/essai-garde.sh --installe`. Il copie le garde dans `.git/hooks` : il agit encore sur une ancienne branche, dans une copie `git worktree` et après un déplacement du dépôt.
- Créer `garde.local.txt` à la racine du dépôt (ignoré par git, jamais partagé) : une valeur réelle par ligne (noms, pièces, appareils, noms de réseau…), écrite avec ses accents. Les lignes vides et celles qui commencent par `#` sont ignorées, et une valeur est trouvée quelles que soient sa casse et ses accents. Une copie `git worktree` se sert de la liste du dépôt principal. Sans liste, tout commit est refusé.
- C'est le contrôle du push qui compte : `rebase`, `cherry-pick`, `am` et `merge` sautent celui du commit, et `git commit -m` garde les lignes qui commencent par `#`. Pousser avec `git` en ligne de commande : une app qui n'appelle pas `git` saute les crochets. Pour distinguer les commits neufs des commits publiés, le contrôle du push demande ses branches au dépôt distant (`git ls-remote`) ; sans réponse, il examine tout l'historique poussé.
- Il faut `perl`, avec les modules `Encode` et `Unicode::Normalize` (fournis avec macOS).
- `.githooks/essai-garde.sh` rejoue les scénarios du garde sur des dépôts jetables, et `.githooks/essai-garde.sh --historique` passe le contrôle du push sur tout l'historique du dépôt.
- Dans les tests et les exemples, seulement des valeurs inventées : `192.0.2.x`, `2001:db8::1`, `fd00::1`, `02:00:00:00:00:01`. Ne jamais contourner le garde par `--no-verify`.

### Options de mise au point

- `-specPath <chemin>` : suit cette seule spec, et affiche sa frise, sans changer la liste suivie.
- `-snapshotDir <dossier>` : écrit `frise.png` (la frise principale, puis `frise-2.png`, `frise-3.png`… pour les autres) et `barre-des-menus.png` (l'icône de la barre des menus), sans autorisation d'enregistrement d'écran, et `attentes.txt` (ce que la lecture des fiches de session a trouvé : des comptes et des raisons, jamais une question, un titre ou un dossier). Chaque frise est capturée entière : sa fenêtre garde sa largeur et son haut, et s'allonge jusqu'au bas de la frise (phases dépliées comme à l'ouverture), même au-delà de la hauteur de l'écran, jamais sous ses 660 points habituels. `frises.txt` donne la taille de chaque fenêtre en points et dit si sa frise y est entière, coupée ou de hauteur inconnue ; une image absente, ou moins haute que sa fenêtre, n'est jamais dite entière. L'image écrite, la fenêtre reprend sa hauteur, et une capture ne change jamais la taille ni la place retenues d'une frise.
- `-quitAfterSnapshot` : quitte une fois les images écrites.
- `-appearance light|dark` : force l'apparence des images (avec `-snapshotDir`).
- `-settingsSuite <nom>` : lit et écrit les réglages dans cette suite de `UserDefaults`.
- `-noWatch` : aucune surveillance des fichiers.
- `-sessionsDir <dossier>` : lit les fiches de session dans ce dossier plutôt que dans celui de l'app Claude.
- `-transcriptsDir <dossier>` : lit le brief des sessions et leurs agents de fond dans ce dossier plutôt que dans celui de Claude Code (`~/.claude/projects`) ; avec `-sessionsDir` seul, aucune transcription n'est lue.
- `-releveICloud <dossier>` : écrit le relevé de la publication iCloud dans ce dossier, puis quitte (voir « Publier dans iCloud »).

Chacune de ces options, avec ou sans sa valeur, coupe la publication iCloud pour ce lancement.

### Limites

- Un plan va à sa spec par les sujets des noms. Un plan nommé sans le sujet de sa spec, dans un dossier partagé par plusieurs feuilles de route, reste « à rattacher » jusqu'à ce qu'il soit renommé ; un plan qui porte le sujet d'une autre spec lui est laissé, même s'il était destiné à la spec suivie.
- La spec d'une session vient de son premier message ou de celui de ses mères : les sessions que vous ouvrez vous-même en citent rarement, et leurs attentes vont sur la première frise du dépôt ; un brief qui ne cite une spec qu'en passant envoie l'attente sur la frise de cette spec.
- Une session garde le brief de sa première conversation : après un `/clear` ou une reprise, son travail peut viser une autre spec.
- Une relecture que vous regardiez pendant que son tour finissait reste « à relire » jusqu'à ce que vous rouvriez la session : l'app Claude ne note que le moment où la vue d'une session devient visible.
- Les commandes de fond (un serveur, un guetteur) ne retiennent pas une relecture : elles peuvent tourner des jours. Un agent sans nouvelle 4 h après son lancement est tenu pour perdu, et sa relecture se montre ; un agent arrêté parce que l'app Claude a quitté tait donc la relecture de sa session jusqu'à 4 h après son lancement.
- Une vraie question que l'app Claude classe en travail à relire (posée en texte, hors de la boîte de fin de tour) disparaît comme une relecture dès que vous ouvrez la session ; une question posée dans la boîte de fin de tour reste « vous attend » jusqu'à votre réponse.
- Une session annexe qui vous attend en plein tour (une autorisation, une question posée en cours de tour) compte comme au travail : Jalons ne voit pas ces attentes, et sa mère se tait jusqu'à 4 h après la dernière activité de l'annexe.
- Pour une spec rangée hors d'un dossier `…/specs/`, Jalons surveille le dossier situé au-dessus de celui de la spec, ce qui peut être large.
- Les autres copies de travail comptent jusqu'à leur suppression (`git worktree remove`) : une copie abandonnée qui garde un plan plus avancé le montre toujours, avec son glyphe de branche.
- Les versions d'un plan se rapprochent par leur nom de fichier : un plan renommé dans une autre copie compte comme un second plan. À nombre égal d'étapes faites, la version de la spec suivie l'emporte, même si celle d'une autre copie a plus d'étapes.
- Un plan d'une autre copie dont toutes les cases sont hors de toute tâche compte dans l'avancement mais ne porte pas de glyphe, puisque la frise liste les tâches.
- Pour un sous-module, ou un dépôt créé avec `--separate-git-dir`, une spec suivie dans une copie ajoutée ne voit pas la copie principale.
- Une session qui n'a jamais déplacé son shell dans un dépôt suivi (lancée dans `~/Dev`, travaillant par chemins seulement) ne se rattache à aucune feuille de route.
- Un clic sur une attente ouvre l'app Claude là où elle en était : le lien vers une session précise n'est pas connu.
- Une session qui travaille dans une copie ajoutée, dont la frise lit le plan dans la copie de la spec suivie (aussi avancé ou plus), attend dans l'en-tête de la frise, pas sur ce plan.
- Une fiche rangée deux dossiers ou plus loin de sa place, ou renommée avec un autre préfixe, n'est pas vue ; un dossier qui a du contenu sans aucune fiche reconnue reste signalé, si bien qu'une app Claude encore sans session donne « aucune fiche reconnue ».

### Licence

[MIT](LICENSE) : chacun peut utiliser, modifier et vendre ce projet, à condition de garder la mention d'auteur et de licence. Le nom et le logo du projet n'en font pas partie.
