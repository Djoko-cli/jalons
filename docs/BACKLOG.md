# Backlog de Jalons

Sujets notés en cours de route, à reprendre quand le moment s'y prête. Aucune donnée réelle ici.

## Repérer les bancs sur la frise, les étapes faites avec Djoko (idée de Djoko, 04/12/2026)

**Statut :** à concevoir.

- **Le besoin** : certaines étapes d'un plan demandent toujours la présence de Djoko : un banc, un geste dans un
  portail ou sur un appareil, une décision. Il veut les voir mises en valeur sur la frise, pour savoir d'un coup d'œil
  qu'une étape se fera avec lui.
- **Aujourd'hui** : les plans marquent parfois ces étapes dans leur titre, par exemple « **Étape 2 (Djoko) : …** »
  dans le plan de la phase 1 de l'iPhone. Aucune convention n'est fixée.
- **Les canaux déjà pris** (spec de l'iPhone, § 2) : vert = fait, couleur d'accent = en cours, orange =
  avertissements, gris = à venir ou reporté. Le violet, dernier canal libre, marque depuis la phase 2 une session qui
  attend Djoko. Le marqueur des bancs passera donc plutôt par un glyphe, une forme ou un trait.
- **À trancher à la conception** :
  1. le niveau où la frise le montre : phase, plan, tâche ou étape ;
  2. la convention d'écriture qui marque, dans un plan, une étape faite avec Djoko, et sa reprise dans les règles de
     rédaction des plans ;
  3. la différence avec le violet des attentes : le violet dit « on t'attend maintenant », le marqueur dira « cette
     étape se fera avec toi » ;
  4. l'iPhone : l'instantané publié dans iCloud (phase 3) devra porter le marqueur pour que l'app iOS le montre aussi.

## Phase 3 de l'iPhone : dette reportée au-delà de la 0.6.0 (relectures et banc, 06/12/2026)

**Statut :** les deux tests instables (le test d'écran qui lit le vrai pointeur, et les bornes hautes en temps réel des
tests de reprise de l'éditeur) entrent dans la Tâche 1 du plan de la phase 4. Le reste est reporté à la prochaine
version du Mac : relu dans le code, aucun de ces mineurs ne change ce que l'iPhone lit. *(décision de Djoko,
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
