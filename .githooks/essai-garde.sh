#!/bin/bash
# Essais du garde anti-fuite (voir garde-commun.sh).
#   .githooks/essai-garde.sh               rejoue les scénarios sur des dépôts jetables, avec une
#                                          liste inventée ; sort en erreur au moindre écart.
#   .githooks/essai-garde.sh --historique  passe le pre-push à blanc sur tout l'historique de ce
#                                          dépôt (clone temporaire sans remote) : branches, tags,
#                                          branches suivies et notes. La vraie liste n'est lue que
#                                          par le garde, qui n'affiche jamais une valeur.
#   .githooks/essai-garde.sh --installe    copie le garde dans .git/hooks (dossier commun à toutes
#                                          les copies de travail) et retire core.hooksPath : il ne
#                                          dépend plus de la branche extraite ni de l'emplacement
#                                          du dépôt. À relancer après chaque mise à jour de .githooks.
# Les valeurs de test sont assemblées à l'exécution : ce fichier passe lui-même le garde.
set -u
unset GARDE_SEUIL_PLAGE   # chaque cas qui en a besoin le pose
ici=$(cd "$(dirname "$0")" > /dev/null && pwd)
z=0000000000000000000000000000000000000000
noreply="12185352+Djoko-cli@users.noreply.github.com"
crochets=(garde-commun.sh pre-commit commit-msg pre-push)
dossier_actif() { # dossier où git cherche les crochets de ce dépôt (core.hooksPath, sinon .git/hooks)
  local v; v=$(git -C "$ici" config core.hooksPath) || { echo "$(git -C "$ici" rev-parse --path-format=absolute --git-common-dir)/hooks"; return; }
  case $v in /*) echo "$v" ;; *) echo "$(git -C "$ici" rev-parse --show-toplevel)/$v" ;; esac
}

if [ "${1:-}" = --installe ]; then
  dest="$(git -C "$ici" rev-parse --path-format=absolute --git-common-dir)/hooks" || exit 1
  mkdir -p "$dest" || exit 1
  for f in "${crochets[@]}"; do   # ne pas écraser un crochet étranger au garde
    if [ -e "$dest/$f" ] && ! grep -q -e garde-commun -e "Garde anti-fuite" "$dest/$f"; then echo "$dest/$f existe déjà et n'est pas le garde : installation refusée" >&2; exit 1; fi
  done
  for f in "${crochets[@]}"; do cp "$ici/$f" "$dest/$f" && chmod +x "$dest/$f" || exit 1; done
  git -C "$ici" config --unset-all core.hooksPath 2>/dev/null
  echo "Garde installé dans .git/hooks (core.hooksPath retiré). Le réinstaller après chaque mise à jour de .githooks."
  [ "$(dossier_actif)" = "$dest" ] || echo "ATTENTION : un autre core.hooksPath (global ou propre à cette copie de travail) l'emporte encore : $(dossier_actif)"
  exit 0
fi

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

if [ "${1:-}" = --historique ]; then
  racine=$(git -C "$ici" rev-parse --show-toplevel) || exit 1
  liste="$racine/garde.local.txt"
  [ -s "$liste" ] || liste="$(dirname "$(git -C "$ici" rev-parse --path-format=absolute --git-common-dir)")/garde.local.txt"
  [ -s "$liste" ] || { echo "liste locale du garde absente : passage à blanc impossible" >&2; exit 1; }
  principal=$(dirname "$(git -C "$ici" rev-parse --path-format=absolute --git-common-dir)") || exit 1
  nom=$(basename "$principal")   # le clone porte le nom du dépôt, que la liste construite à la source exclut
  git clone -q --no-local "$racine" "$tmp/$nom" || exit 1
  cd "$tmp/$nom" || exit 1
  # les branches du dépôt deviennent des branches locales du clone, sans remote : tout l'historique est neuf
  git for-each-ref --format='%(refname:strip=3)' refs/remotes/origin | grep -vx HEAD |
    while read -r b; do git branch -q -f "$b" "origin/$b" 2>/dev/null; done
  # ses branches suivies (ce qui est déjà publié) et ses notes aussi
  git fetch -q --no-tags "$racine" '+refs/remotes/*:refs/heads/suivie/*' '+refs/notes/*:refs/notes/*' || exit 1
  git remote remove origin
  for f in "${crochets[@]}"; do cp "$ici/$f" ".githooks/$f" || exit 1; done   # le garde à essayer, pas celui du clone
  ln -s "$liste" garde.local.txt
  sources="$racine/garde.sources.txt"; [ -e "$sources" ] || sources="$principal/garde.sources.txt"
  if [ -e "$sources" ]; then ln -s "$sources" garde.sources.txt; echo "Liste construite à la source : garde.sources.txt du dépôt (task-observer 0581)."; fi
  printf 'garde.local.txt\ngarde.sources.txt\n' >> .git/info/exclude
  echo "Passage à blanc du pre-push : $(git for-each-ref refs/heads refs/tags refs/notes | wc -l | tr -d ' ') branches, tags et notes, $(git rev-list --all | wc -l | tr -d ' ') commits…"
  if git for-each-ref --format="%(refname) %(objectname) %(refname) $z" refs/heads refs/tags refs/notes | .githooks/pre-push; then
    echo "Historique accepté par ce garde."
  else
    echo "Historique REFUSÉ par ce garde (raisons ci-dessus)."; exit 1
  fi
  exit 0
fi

# Valeurs inventées, assemblées pour que ce fichier ne contienne aucun motif tel quel.
ip="10.11""2.13.14"             # IPv4 privée
ts4="100.10""1.102.103"         # Tailscale (100.64/10)
ll4="169.25""4.10.20"           # lien local
mac="0a:1b:2c"":3d:4e:5f"       # MAC qui n'est pas factice (administrée localement : d'aucun constructeur)
ula="fd12"":3456:789a::1"       # IPv6 ULA
g6="3fff"":1234:5678::1"        # IPv6 globale (préfixe que l'IANA n'attribue à personne)
tsn="exemple.ts"".net"          # nom Tailscale
chemin="/Use""rs/exemple/x"     # chemin d'un compte macOS
valeur="Test""prenom"           # valeur de la liste
accent="Test""èrié"             # valeur accentuée de la liste
sans="Test""erie"               # la même, sans accents
nonaccent="Sans""accentville"   # valeur inscrite sans accents dans la liste
tardive="Valeur""tardivé"       # ajoutée à la liste après coup (P7)
num="864""20"                   # entrée numérique (0457) : au-delà de $RANDOM, qu'aucun cas E ne produit
nesp="02468"" 13"               # entrée de sept chiffres et une espace (0457 : les espaces ne comptent pas)
sept="7531""024"                # sept chiffres : encore bornée
huit="8629""7513"               # huit chiffres : reste une chaîne fixe
utf8() { perl -MEncode -MUnicode::Normalize -ne "print Encode::encode('UTF-8', $1(Encode::decode('UTF-8', \$_)))"; }
maj=$(printf '%s' "$accent" | utf8 uc)
nfd=$(printf '%s' "$accent" | utf8 NFD)
liste_inventee() { printf '# liste inventée\n  %s \n\n%s\n%s\n%s\n %s\n%s\n%s\n%s' "$valeur" "$accent" "$nonaccent" "$num" "$nesp" "$sept" "$huit" "${1:-}" > garde.local.txt; }

ecarts=0
raison=   # si non vide : texte que la sortie du garde doit contenir (prouve le chemin qui a refusé)
sans_texte=   # si non vide : texte que la sortie du garde ne doit pas contenir
note() { # $1 libellé, $2 obtenu, $3 attendu, $4 sortie du garde (montrée en cas d'écart)
  local ok=1
  [ "$2" = "$3" ] || ok=0
  if [ -n "$raison" ] && ! printf '%s\n' "${4:-}" | grep -qF -- "$raison"; then ok=0; fi
  if [ -n "$sans_texte" ] && printf '%s\n' "${4:-}" | grep -qF -- "$sans_texte"; then ok=0; fi
  if [ "$ok" = 1 ]; then
    printf '%-60s %-8s\n' "$1" "$2"
  else
    ecarts=$((ecarts + 1))
    printf '%-60s %-8s <-- ÉCART (attendu : %s%s)\n' "$1" "$2" "$3" "${raison:+, raison « $raison »}"
    [ -n "${4:-}" ] && printf '%s\n' "$4" | sed 's/^/      | /'
  fi
  raison=; sans_texte=
}
remet() { git reset -q --hard "$base"; git clean -qfdx -e garde.local.txt -e garde.sources.txt; }
cas() { # $1 libellé, $2 attendu, puis la commande (par défaut : git commit) ; l'index est prêt
  local libelle=$1 attendu=$2 r sortie; shift 2
  [ $# -gt 0 ] || set -- git commit -q -m essai
  if sortie=$("$@" 2>&1); then r=accepté; else r=refusé; fi
  note "$libelle" "$r" "$attendu" "$sortie"; remet
}
fige() { git add -A && git write-tree; remet; }   # arbre des fichiers écrits, sans crochet
pousse() { # $1 libellé, $2 attendu, $3 ligne de l'entrée standard du pre-push, puis remote et URL
  local lib=$1 att=$2 entree=$3 r sortie; shift 3
  if sortie=$(printf '%s\n' "$entree" | .githooks/pre-push "$@" 2>&1); then r=accepté; else r=refusé; fi
  note "$lib" "$r" "$att" "$sortie"
}

R="$tmp/depot"
git init -q -b main "$R" && cd "$R" || exit 1
git config user.name Djoko-cli; git config user.email "$noreply"; git config core.hooksPath .githooks
git config core.precomposeUnicode false   # garder les noms NFD tels quels (macOS les recompose sinon)
mkdir .githooks && cp "$ici"/essai-garde.sh .githooks/ && for f in "${crochets[@]}"; do cp "$ici/$f" .githooks/ || exit 1; done
liste_inventee; printf 'garde.local.txt\ngarde.sources.txt\n' > .gitignore
mkdir -p docs/superpowers/specs && echo spec > "docs/superpowers/specs/2026-01-03-propre""-zz7f-design.md"   # spec du dépôt (0581)
echo "Scénarios du garde (dépôt jetable, liste inventée) :"
git add -A
if sortie=$(git commit -q -m "base du dépôt d'essai" 2>&1); then r=accepté; else r=refusé; fi
note "0. le garde se commite lui-même" "$r" accepté "$sortie"
[ "$r" = accepté ] || { echo "Arrêt : la base n'a pas pu être commitée."; exit 1; }
base=$(git rev-parse HEAD)

echo "-- commit (pre-commit, commit-msg)"
echo neutre > "releve-$ip.txt"; git add -A;               cas "1a. nom de fichier avec une IP privée" refusé
echo neutre > "capture-$nfd.txt"; git add -A;             cas "1b. nom de fichier avec une valeur accentuée (NFD)" refusé
printf '++ %s\n' "$ip" > notes.txt; git add -A;           cas "2. ligne ajoutée qui commence par ++" refusé
printf 'PNG\0\0%s\0' "$valeur" > capture.bin; git add -A; cas "3. binaire avec une valeur de la liste" refusé
printf 'auteur %s.\n' "$valeur" > t.txt; git add -A;      cas "4. valeur entourée d'espaces dans la liste" refusé
printf 'factice 02:00:00:00:00:01 réelle %s\n' "$mac" > t.txt; git add -A; cas "5. MAC réelle sur une ligne de MAC factice" refusé
printf 'tailnet %s\n' "$ts4" > t.txt; git add -A;         cas "6a. adresse Tailscale" refusé
printf 'auto %s\n' "$ll4" > t.txt; git add -A;            cas "6b. adresse de lien local" refusé
printf 'prefixe %s\n' "$ula" > t.txt; git add -A;         cas "6c. préfixe IPv6 ULA" refusé
printf 'fibre %s\n' "$g6" > t.txt; git add -A;            cas "6d. adresse IPv6 globale" refusé
printf 'nom %s\n' "$tsn" > t.txt; git add -A;             cas "6e. nom Tailscale" refusé
printf 'chemin %s\n' "$chemin" > t.txt; git add -A;       cas "6f. chemin d'un compte macOS" refusé
printf 'exemples fd00::1 2001:db8::1 2001:db8:0:1::5 192.0.2.10 127.0.0.1 1.10.0.0.1\n02:00:00:00:00:01 aa:bb:cc:00:00:02 00:00:00:00:00:00 ff:ff:ff:ff:ff:ff 00:00:5e:00:53:01\nmac.local hote.example garde.local.txt *.ts.net <tailnet>.ts.net /Users/Shared/x\n' > t.txt
git add -A;                                               cas "7. valeurs factices autorisées" accepté
printf 'chez %s\n' "$maj" > t.txt; git add -A;            cas "8a. valeur accentuée en capitales" refusé
printf 'chez %s\n' "$nfd" > t.txt; git add -A;            cas "8b. valeur accentuée décomposée (NFD)" refusé
printf 'chez %s\n' "$sans" > t.txt; git add -A;           cas "8c. valeur accentuée écrite sans accents" refusé
printf 'chez %s\n' "Sans""àccéntvillé" > t.txt; git add -A; cas "8d. valeur inscrite sans accents, écrite avec" refusé
echo x > m.txt; git add -A;                               cas "9a. message de commit avec une IP privée" refusé git commit -q -m "relevé de $ip"
echo x > m.txt; git add -A;                               cas "9b. message avec une valeur de la liste" refusé git commit -q -m "chez $maj"
printf 'hote %s\n' "$ip" > m.txt; fuite=$(echo "fuite, faite sans crochet" | git commit-tree "$(fige)" -p "$base")
git reset -q --hard "$fuite"; echo propre > m.txt; git add -A
cas "10. retrait d'une fuite avec git commit -v" accepté env GIT_EDITOR=true git commit -q -v -e -m retrait
mv garde.local.txt "$tmp/liste"; echo x > a.txt; git add -A
raison="liste locale du garde absente"; cas "11. liste locale absente" refusé; mv "$tmp/liste" garde.local.txt
mkdir "$tmp/sans-perl"; printf '#!/bin/sh\nexit 127\n' > "$tmp/sans-perl/perl"; chmod +x "$tmp/sans-perl/perl"
echo x > a.txt; git add -A; raison="perl";                cas "12. perl absent" refusé env PATH="$tmp/sans-perl:$PATH" .githooks/pre-commit
git worktree add -q "$tmp/copie" -b copie
if sortie=$(cd "$tmp/copie" && echo w > w.txt && git add w.txt && git commit -q -m copie 2>&1); then r=accepté; else r=refusé; fi
note "13a. commit dans une copie de travail (git worktree)" "$r" accepté "$sortie"
if sortie=$(cd "$tmp/copie" && printf 'chez %s\n' "$valeur" > w2.txt && git add w2.txt && git commit -q -m copie 2>&1); then r=accepté; else r=refusé; fi
raison="liste locale"; note "13b. fuite dans une copie de travail : liste principale lue" "$r" refusé "$sortie"
git worktree remove --force "$tmp/copie"; git branch -q -D copie
ln -s base.txt lien; git add lien; lien=$(echo lien | git commit-tree "$(fige)" -p "$base"); git reset -q --hard "$lien"
rm lien; printf 'hote %s\n' "$ip" > lien; git add lien; cas "14. lien remplacé par un fichier fautif (statut T)" refusé
git reset -q --hard "$base"

echo "-- entrées numériques de la liste (task-observer 0457 : bornées par des non-chiffres)"
raison="identifiant réel"; printf 'code %s\n' "$num" > t.txt; git add -A;   cas "N1. entrée numérique isolée (code …)" refusé
raison="identifiant réel"; printf 'tel %s\n' "$nesp" > t.txt; git add -A;  cas "N2. entrée chiffres et espaces isolée (tel …)" refusé
raison="identifiant réel"; printf '%s\n' "$num" > t.txt; git add -A;        cas "N3a. entrée numérique seule sur sa ligne" refusé
raison="identifiant réel"; printf 'ref%sx\n' "$num" > t.txt; git add -A;    cas "N3b. entrée numérique bornée par des lettres" refusé
raison="identifiant réel"; echo x > m.txt; git add -A;                       cas "N3c. message avec l'entrée numérique isolée" refusé git commit -q -m "code $num"
printf 'size = 1%s1\n' "$num" > t.txt; git add -A;                          cas "N4. entrée numérique entourée de chiffres (size = 1…1)" accepté
printf 'empreinte 3f 1%sa2 9%s\n' "$num" "$nesp" > t.txt; git add -A;       cas "N5. entrées numériques collées à d'autres chiffres" accepté
printf 'ref 9%s9\n' "$sept" > t.txt; git add -A;                              cas "N8. sept chiffres collés à d'autres : bornée, acceptée" accepté
raison="identifiant réel"; printf 'ref 9%s9\n' "$huit" > t.txt; git add -A;    cas "N9. huit chiffres collés à d'autres : chaîne fixe, refusée" refusé
printf 'size = 1%s1\n' "$num" > ancien.txt; c7=$(echo ancien | git commit-tree "$(fige)" -p "$base")
git read-tree "$c7"; echo neutre > n.txt; git add n.txt; c8=$(echo neutre | git commit-tree "$(git write-tree)" -p "$c7"); remet
pousse "N6. arbre poussé : entrée numérique entourée de chiffres" accepté "refs/heads/main $c8 refs/heads/main $c7"
printf 'code %s\n' "$num" > ancien.txt; c7=$(echo ancien | git commit-tree "$(fige)" -p "$base")
git read-tree "$c7"; echo neutre > n.txt; git add n.txt; c8=$(echo neutre | git commit-tree "$(git write-tree)" -p "$c7"); remet
raison="un fichier suivi"; pousse "N7. arbre poussé : entrée numérique isolée (seul l'arbre la voit)" refusé "refs/heads/main $c8 refs/heads/main $c7"

echo "-- contrôles du dépôt (.githooks/controles-depot.sh, task-observer 0254)"
marque="MARQ""UE-DEPOT"   # assemblée : le contrôle d'essai lui-même ne la contient pas telle quelle
ecrit_controles() { # contrôle d'essai : refuse une ligne ajoutée qui porte la marque ; garde ce qu'il a reçu
  printf '#!/bin/bash\nm="MARQ""UE-DEPOT"\ncp "$GARDE_AJOUTS" "%s/recu-ajouts" && cp "$GARDE_NOMS" "%s/recu-noms" || exit 9\nif grep -qF "$m" "$GARDE_AJOUTS"; then echo "controle d essai : marque trouvee" >&2; exit 1; fi\n' "$tmp" "$tmp" > .githooks/controles-depot.sh
  chmod +x .githooks/controles-depot.sh
}
ecrit_controles; printf 'ligne %s\n' "$marque" > c.txt; git add c.txt
raison="marque trouvee"; cas "15a. contrôle du dépôt : ligne ajoutée refusée" refusé
ecrit_controles; echo propre > c.txt; git add c.txt; cas "15b. contrôle du dépôt : commit propre accepté" accepté
if grep -qx c.txt "$tmp/recu-noms" && grep -qx propre "$tmp/recu-ajouts"; then r=reçus; else r=absents; fi
note "15c. GARDE_NOMS et GARDE_AJOUTS reçus par le contrôle" "$r" reçus
ecrit_controles; chmod -x .githooks/controles-depot.sh; echo propre > c.txt; git add c.txt
raison="pas exécutable"; cas "15d. contrôle présent mais non exécutable" refusé
printf '#!/bin/bash\nexit 3\n' > .githooks/controles-depot.sh; chmod +x .githooks/controles-depot.sh; echo propre > c.txt; git add c.txt
raison="contrôles du dépôt"; cas "15e. contrôle en échec sans message" refusé
printf 'venue %s\n' "$marque" > autre.txt; f_autre=$(echo autre | git commit-tree "$(fige)" -p "$base")
echo principal > p.txt; f_princ=$(echo principal | git commit-tree "$(fige)" -p "$base")
prepare_fusion() { git reset -q --hard "$f_princ" && git merge -q --no-ff --no-commit "$1" > /dev/null 2>&1; ecrit_controles; }
prepare_fusion "$f_autre"; cas "15f. fusion : ligne venue de l'autre branche non contrôlée" accepté git commit -q -m fusion
if grep -qF "$marque" "$tmp/recu-ajouts" || grep -qx principal "$tmp/recu-ajouts"; then r=présentes; else r=absentes; fi
note "15g. fusion : lignes des deux parents absentes de GARDE_AJOUTS" "$r" absentes
prepare_fusion "$f_autre"; printf 'resolution %s\n' "$marque" > resolution.txt; git add resolution.txt
raison="marque trouvee"; cas "15h. fusion : ligne de la résolution contrôlée" refusé git commit -q -m fusion
printf 'hote %s\n' "$ip" > fuite.txt; f_fuite=$(echo fuite | git commit-tree "$(fige)" -p "$base")
prepare_fusion "$f_fuite"; raison="adresse IP privée"; cas "15i. fusion : le garde anti-fuite lit toute la fusion" refusé git commit -q -m fusion
git reset -q --hard "$base"

echo "-- push (pre-push)"
pousse "P0. historique propre, branche neuve sans remote" accepté "refs/heads/main $base refs/heads/main $z"
pousse "P1. commit poussé contenant une IP privée" refusé "refs/heads/x $fuite refs/heads/x $base"
echo a > n.txt; c=$(echo nom | GIT_AUTHOR_NAME="$valeur Nom" git commit-tree "$(fige)" -p "$base")
pousse "P2a. auteur au nom réel, e-mail noreply" refusé "refs/heads/x $c refs/heads/x $base"
echo a > n.txt; c=$(echo courriel | GIT_AUTHOR_EMAIL="quelquun@exemple.org" git commit-tree "$(fige)" -p "$base")
pousse "P2b. auteur hors noreply" refusé "refs/heads/x $c refs/heads/x $base"
echo cote > m2.txt; cote=$(echo cote | git commit-tree "$(fige)" -p "$base")
echo princ > m2.txt; princ=$(echo princ | git commit-tree "$(fige)" -p "$base")
printf 'resolu %s\n' "$ip" > m2.txt; fusion=$(echo fusion | git commit-tree "$(fige)" -p "$princ" -p "$cote")
pousse "P3. résolution de fusion qui ajoute une IP" refusé "refs/heads/x $fusion refs/heads/x $base"
git tag -a v-essai1 -m "publié depuis $ip" "$base"
pousse "P4a. tag annoté dont le message a une IP" refusé "refs/tags/v-essai1 $(git rev-parse v-essai1) refs/tags/v-essai1 $z"
GIT_COMMITTER_EMAIL="quelquun@exemple.org" git tag -a v-essai2 -m "version" "$base"
pousse "P4b. tag annoté au tagger hors noreply" refusé "refs/tags/v-essai2 $(git rev-parse v-essai2) refs/tags/v-essai2 $z"
git tag -a v-essai3 -m "version propre" "$base"
pousse "P4c. tag annoté propre" accepté "refs/tags/v-essai3 $(git rev-parse v-essai3) refs/tags/v-essai3 $z"
git tag -a v-essai4 -m "version propre" "$(git rev-parse v-essai1)" 2>/dev/null
pousse "P4d. tag annoté qui enveloppe un tag fautif" refusé "refs/tags/v-essai4 $(git rev-parse v-essai4) refs/tags/v-essai4 $z"
printf 'hote %s\n' "$ip" > m.txt; arbre=$(fige)
raison="non un commit"; pousse "P4e. tag vers un arbre (sans commit)" refusé "refs/tags/v-arbre $arbre refs/tags/v-arbre $z"
git tag -d v-essai1 v-essai2 v-essai3 v-essai4 >/dev/null
printf 'X\0%s\0' "$ip" > bin.dat; c=$(echo bin | git commit-tree "$(fige)" -p "$base")   # une IP : seul le diff peut la voir
pousse "P5. binaire poussé avec une IP" refusé "refs/heads/x $c refs/heads/x $base"
echo neutre > "photo-$nfd.jpg"; c1=$(echo nom | git commit-tree "$(fige)" -p "$base")
git read-tree "$c1"; git rm -q --cached "photo-$nfd.jpg"; c2=$(echo retrait | git commit-tree "$(git write-tree)" -p "$c1"); remet
pousse "P6. nom accentué ajouté puis retiré avant le push" refusé "refs/heads/x $c2 refs/heads/x $base"
printf 'chez %s\n' "$(printf '%s' "$tardive" | utf8 uc)" > ancien.txt; c7=$(echo ancien | git commit-tree "$(fige)" -p "$base")
git update-ref refs/remotes/origin/main "$c7"; liste_inventee "$tardive"
git read-tree "$c7"; echo neutre > n.txt; git add n.txt; c8=$(echo neutre | git commit-tree "$(git write-tree)" -p "$c7"); remet
pousse "P7. valeur ajoutée à la liste après coup (capitales)" refusé "refs/heads/main $c8 refs/heads/main $c7"
git update-ref -d refs/remotes/origin/main; liste_inventee
pousse "P8. suppression d'une branche" accepté "refs/heads/x $z refs/heads/x $base"
raison=": nom :"; pousse "P9. branche publiée sous un nom de la liste" refusé "refs/heads/main $base refs/heads/salon-$valeur $z"
git update-ref refs/remotes/prive/vieille "$fuite"; git init -q --bare "$tmp/public.git"
pousse "P10. branche neuve déjà suivie d'un autre remote" refusé "refs/heads/vieille $fuite refs/heads/vieille $z" public "$tmp/public.git"
git update-ref -d refs/remotes/prive/vieille
git update-ref refs/heads/publiee "$fuite"; git init -q --bare "$tmp/publie.git"
git -C "$tmp/publie.git" fetch -q "$R" refs/heads/publiee:refs/heads/main; git update-ref -d refs/heads/publiee
git read-tree "$fuite"; echo suite > s.txt; git add s.txt; suite=$(echo suite | git commit-tree "$(git write-tree)" -p "$fuite"); remet
pousse "P11. branche neuve sur un historique vraiment publié" accepté "refs/heads/suite $suite refs/heads/suite $z" origin "$tmp/publie.git"
git update-ref refs/remotes/origin/main "$fuite"   # suivi périmé : le remote a été purgé depuis
pousse "P12. branche neuve sur un suivi périmé" refusé "refs/heads/suite $suite refs/heads/suite $z" origin "$tmp/public.git"
git update-ref -d refs/remotes/origin/main
echo propre > m.txt; propre=$(echo propre | git commit-tree "$(fige)" -p "$base"); git replace "$fuite" "$propre"
pousse "P13. commit sale remplacé localement (git replace)" refusé "refs/heads/x $fuite refs/heads/x $base"
git replace -d "$fuite" > /dev/null
echo neutre > "releve-$ip.txt"; c7=$(echo ancien | git commit-tree "$(fige)" -p "$base"); git update-ref refs/remotes/origin/main "$c7"
git read-tree "$c7"; git rm -q --cached "releve-$ip.txt"; c8=$(echo nettoyage | git commit-tree "$(git write-tree)" -p "$c7"); remet
pousse "P14. nettoyage d'un nom fautif déjà publié" accepté "refs/heads/main $c8 refs/heads/main $c7"
git update-ref -d refs/remotes/origin/main
git update-ref refs/remotes/origin/main "$fuite"   # suivi local, mais le dépôt distant ne répond pas
raison="sans réponse"; pousse "P15. dépôt distant sans réponse : tout l'historique" refusé "refs/heads/suite $suite refs/heads/suite $z" origin "$tmp/absent.git"
git update-ref -d refs/remotes/origin/main

echo "-- fusions poussées (task-observer 0421 : d'une fusion, ce que sa résolution ajoute)"
ip2="10.11""2.13.15"   # IP privée absente des deux parents d'une fusion
publie_amont() { # $1 : commit de l'amont, $2 : dépôt nu qui le publie comme main
  git init -q --bare "$2"; git update-ref refs/heads/zz-amont "$1"
  git -C "$2" fetch -q "$R" refs/heads/zz-amont:refs/heads/main; git update-ref -d refs/heads/zz-amont
}
printf 'amont %s %s\n' "$ip" "$mac" > amont.txt; amont=$(echo amont | git commit-tree "$(fige)" -p "$base"); publie_amont "$amont" "$tmp/amont.git"
echo mien > mien.txt; mien=$(echo mien | git commit-tree "$(fige)" -p "$base")
printf 'amont %s %s\n' "$ip" "$mac" > amont.txt; echo mien > mien.txt; fusion=$(echo fusion | git commit-tree "$(fige)" -p "$mien" -p "$amont")
pousse "M1. fusion propre d'un amont publié (IP et MAC de l'amont)" accepté "refs/heads/mien $fusion refs/heads/mien $z" origin "$tmp/amont.git"
printf 'amont %s %s\n' "$ip" "$mac" > amont.txt; echo mien > mien.txt; printf 'resolu %s\n' "$ip2" > resolution.txt
fusion=$(echo fusion | git commit-tree "$(fige)" -p "$mien" -p "$amont")
raison="adresse IP privée"; pousse "M2. fusion piégée : la résolution ajoute une IP neuve" refusé "refs/heads/mien $fusion refs/heads/mien $z" origin "$tmp/amont.git"
printf 'amont %s\n' "$valeur" > amont.txt; amontv=$(echo amont | git commit-tree "$(fige)" -p "$base"); publie_amont "$amontv" "$tmp/amontv.git"
printf 'amont %s\n' "$valeur" > amont.txt; echo mien > mien.txt; fusion=$(echo fusion | git commit-tree "$(fige)" -p "$mien" -p "$amontv")
pousse "M3. fusion propre, valeur de la liste dans l'amont publié : tolérée (0415)" accepté "refs/heads/mien $fusion refs/heads/mien $z" origin "$tmp/amontv.git"
echo o1 > o1.txt; o1=$(echo o1 | git commit-tree "$(fige)" -p "$base")
echo o2 > o2.txt; o2=$(echo o2 | git commit-tree "$(fige)" -p "$base")
echo o1 > o1.txt; echo o2 > o2.txt; echo mien > mien.txt; printf 'octo %s\n' "$ip2" > octo.txt
octo=$(echo octo | git commit-tree "$(fige)" -p "$mien" -p "$o1" -p "$o2")
raison="adresse IP privée"; pousse "M4. fusion à trois parents piégée (--remerge-diff la saute)" refusé "refs/heads/mien $octo refs/heads/mien $z" origin "$tmp/amont.git"
# M5 : le parent sale n'a jamais été publié et la fusion retire son fichier : seuls ses propres commits le montrent
publie_amont "$base" "$tmp/base.git"
printf 'hote %s\n' "$ip2" > fuite-m5.txt; s1=$(echo sale | git commit-tree "$(fige)" -p "$base")
printf 'hote %s\n' "$ip2" > fuite-m5.txt; echo suite > suite.txt; s2=$(echo suite | git commit-tree "$(fige)" -p "$s1")
echo mien > mien.txt; echo suite > suite.txt; fusion=$(echo fusion | git commit-tree "$(fige)" -p "$mien" -p "$s2")
raison="adresse IP privée"; pousse "M5. parent jamais publié, fichier retiré par la fusion" refusé "refs/heads/mien $fusion refs/heads/mien $z" origin "$tmp/base.git"

echo "-- arbre poussé et têtes distantes (task-observer 0415 : paire fichier et entrée déjà publiée tolérée)"
printf 'amont %s\n' "$valeur" > co.txt; fk=$(echo fork | git commit-tree "$(fige)" -p "$base"); publie_amont "$fk" "$tmp/fork.git"
suite_de() { # $1 : parent ; $2 : fichier, $3 : contenu (printf) ; écrit le commit dans $suite
  git read-tree "$1"; printf "$3" > "$2"; git add "$2"; suite=$(echo suite | git commit-tree "$(git write-tree)" -p "$1"); remet
}
suite_de "$fk" mien.txt 'mien\n'
pousse "F1. coïncidence déjà dans le même fichier de la tête distante" accepté "refs/heads/mien $suite refs/heads/mien $z" origin "$tmp/fork.git"
f1=$suite
raison="absent du même fichier"; pousse "F1b. même push, sans fichier de la liste sur la tête : refusé" refusé "refs/heads/mien $f1 refs/heads/mien $z" origin "$tmp/amont.git"
suite_de "$fk" neuf.txt "neuf $valeur\n"
raison="absent du même fichier"; pousse "F2. fichier neuf portant la valeur, absent de la tête distante" refusé "refs/heads/mien $suite refs/heads/mien $z" origin "$tmp/fork.git"
suite_de "$fk" co.txt "amont $valeur\nnouveau $accent\n"
raison="absent du même fichier"; pousse "F3. valeur nouvelle dans un fichier déjà publié" refusé "refs/heads/mien $suite refs/heads/mien $z" origin "$tmp/fork.git"
raison="un fichier suivi"; pousse "F4. destination sans réponse : contrôle complet de l'arbre" refusé "refs/heads/mien $f1 refs/heads/mien $z" origin "$tmp/absent.git"
printf 'vieux %s\n' "$valeur" > vieux.txt; v1=$(echo vieux | git commit-tree "$(fige)" -p "$base")
git read-tree "$v1"; git rm -q --cached vieux.txt; v2=$(echo purge | git commit-tree "$(git write-tree)" -p "$v1"); remet; publie_amont "$v2" "$tmp/purge.git"
suite_de "$v1" s.txt 'suite\n'   # historique publié (v1) : seul le contrôle de l'arbre voit vieux.txt
raison="absent du même fichier"; pousse "F5. valeur publiée dans l'historique, absente de la tête distante" refusé "refs/heads/v $suite refs/heads/v $z" origin "$tmp/purge.git"

# F6, F7 : la seconde recherche (par nom de fichier) ne doit pas rendre à vide ce que la première a trouvé
nfdn="relev""é-zz7f"; nfdn=$(printf '%s' "$nfdn" | utf8 NFD)
printf 'vieux %s\n' "$valeur" > "$nfdn.txt"; n1=$(echo vieux | git commit-tree "$(fige)" -p "$base")
git read-tree "$n1"; git rm -q --cached "$nfdn.txt"; n2=$(echo purge | git commit-tree "$(git write-tree)" -p "$n1"); remet; publie_amont "$n2" "$tmp/nfd.git"
suite_de "$n1" s.txt 'suite\n'; sn=$suite
git config core.precomposeUnicode true
raison="absent du même fichier"; pousse "F6. nom de fichier NFD, core.precomposeUnicode=true" refusé "refs/heads/v $sn refs/heads/v $z" origin "$tmp/nfd.git"
git config core.precomposeUnicode false
suite_de "$v1" s.txt 'suite\n'; git config color.ui always
raison="absent du même fichier"; pousse "F7. color.ui=always" refusé "refs/heads/v $suite refs/heads/v $z" origin "$tmp/purge.git"
git config --unset color.ui
# F8 : faux git dont la recherche par entrée ne rend rien (la panne qu'ont montrée F6 et F7, quelle qu'en soit la cause)
mkdir "$tmp/git-muet"; vrai_git=$(command -v git)
printf '#!/bin/bash\ng=; e=\nfor a in "$@"; do [ "$a" = grep ] && g=1; [ "$a" = -e ] && e=1; done\n[ -n "$g" ] && [ -n "$e" ] && { echo muet >> "%s"; exit 1; }\nexec "%s" "$@"\n' "$tmp/git-muet/appels" "$vrai_git" > "$tmp/git-muet/git"; chmod +x "$tmp/git-muet/git"
suite_de "$v1" s.txt 'suite\n'
raison="examen du contenu impossible"; PATH="$tmp/git-muet:$PATH" pousse "F8. recherche par entrée muette : rien n'a été comparé" refusé "refs/heads/v $suite refs/heads/v $z" origin "$tmp/purge.git"
if [ -s "$tmp/git-muet/appels" ]; then r=appelé; else r=ignoré; fi
note "F8b. le faux git a bien été appelé" "$r" appelé

echo "-- grande plage de commits (task-observer 0415 : conseiller de récupérer les têtes distantes)"
conseil="git fetch <url> '+refs/heads/*:refs/remotes/<nom>/*'"
printf 'hote %s\n' "$ip" > g.txt; g1=$(echo g1 | git commit-tree "$(fige)" -p "$base")
printf 'hote %s\n' "$ip" > g.txt; echo g2 > g2.txt; g2=$(echo g2 | git commit-tree "$(fige)" -p "$g1")
ref_g="refs/heads/g $g2 refs/heads/g $base"
raison=$conseil;    GARDE_SEUIL_PLAGE=1 pousse "G1. refus, plage de 2 au-dessus du seuil 1 : conseil" refusé "$ref_g"
sans_texte=$conseil; GARDE_SEUIL_PLAGE=2 pousse "G2. refus, plage égale au seuil : pas de conseil" refusé "$ref_g"
sans_texte=$conseil; GARDE_SEUIL_PLAGE=abc pousse "G3. seuil illisible : 300, pas de conseil" refusé "$ref_g"
sans_texte=$conseil; pousse "G4. sans réglage (300) : pas de conseil" refusé "$ref_g"
echo p1 > p1.txt; p1=$(echo p1 | git commit-tree "$(fige)" -p "$base")
echo p1 > p1.txt; echo p2 > p2.txt; p2=$(echo p2 | git commit-tree "$(fige)" -p "$p1")
sans_texte=$conseil; GARDE_SEUIL_PLAGE=1 pousse "G5. grande plage propre : acceptée, sans conseil" accepté "refs/heads/p $p2 refs/heads/p $base"
t=$base; git read-tree "$base"; for i in $(seq 1 301); do t=$(echo "n$i" | git commit-tree "$(git write-tree)" -p "$t"); done; printf 'hote %s\n' "$ip" > g.txt; git add g.txt; t=$(echo fin | git commit-tree "$(git write-tree)" -p "$t"); remet
raison=$conseil; GARDE_SEUIL_PLAGE=abc pousse "G6. seuil illisible, plage de 302 : conseil" refusé "refs/heads/t $t refs/heads/t $base"

echo "-- liste construite à la source (garde.sources.txt, task-observer 0581)"
maison="$tmp/maison"; vz="voisin""-zz7f"; sz="sujet""-zz7f"; az="autre""-zz7f"; pz="propre""-zz7f"   # HOME d'essai, noms inventés
mkdir -p "$maison/Dev/$vz/docs/superpowers/specs" "$maison/Dev/depot/docs/superpowers/specs" "$maison/Dev/$az" "$maison/Dev/.cache" "$tmp/vide"
echo s > "$maison/Dev/$vz/docs/superpowers/specs/2026-01-02-$sz-design.md"
echo s > "$maison/Dev/depot/docs/superpowers/specs/2026-01-03-$pz-design.md"   # le dépôt d'essai s'appelle depot
sources() { printf '# sources d essai\n' > garde.sources.txt; printf '%s\n' "$@" >> garde.sources.txt; }
avec() { env HOME="$maison" "$@"; }
printf 'voisin %s\n' "$vz" > s.txt; git add s.txt;  cas "S1. sans garde.sources.txt : nom voisin accepté (comme avant)" accepté avec git commit -q -m essai
sources 'dossiers ~/Dev' 'specs ~/Dev/*/docs/superpowers/specs' "sauf $az"
printf 'voisin %s\n' "$(printf '%s' "$vz" | tr a-z A-Z)" > s.txt; git add s.txt
raison="lu à la source"; cas "S2. nom d'un dossier voisin de ~/Dev (capitales)" refusé avec git commit -q -m essai
echo neutre > s.txt; git add s.txt;                 cas "S3. même liste, fichier sans nom voisin" accepté avec git commit -q -m essai
printf 'cas %s\n' "$sz" > s.txt; git add s.txt
raison="lu à la source"; cas "S4. sujet d'une spec d'un autre dépôt" refusé avec git commit -q -m essai
printf 'ici depot\n' > s.txt; git add s.txt;        cas "S5a. nom du dépôt courant (exclu d'office)" accepté avec git commit -q -m essai
printf 'cas %s\n' "$pz" > s.txt; git add s.txt;     cas "S5b. sujet d'une spec du dépôt courant (exclu d'office)" accepté avec git commit -q -m essai
printf 'cas %s\n' "$az" > s.txt; git add s.txt;     cas "S6. exception nommée par sauf" accepté avec git commit -q -m essai
printf 'cas %sbis\n' "$vz" > s.txt; git add s.txt;  cas "S7. nom voisin dans un mot plus long" accepté avec git commit -q -m essai
sources 'dossiers ~/Dev' 'dossiers ~/Absent-zz7f'; echo x > s.txt; git add s.txt
raison="liste à la source illisible"; cas "S8. source illisible (dossier absent)" refusé avec git commit -q -m essai
sources 'dossiers ~/Dev' 'reglages ~/Dev'; echo x > s.txt; git add s.txt
raison="directive inconnue"; cas "S9. directive inconnue" refusé avec git commit -q -m essai
sources "dossiers $tmp/vide"; echo x > s.txt; git add s.txt
raison="liste à la source vide"; cas "S10. liste à la source vide" refusé avec git commit -q -m essai
sources 'dossiers ~/Dev'; printf 'garde.local.txt\n' > .gitignore; echo x > s.txt; git add s.txt
raison="pas ignoré"; cas "S11. garde.sources.txt non ignoré par git" refusé avec git commit -q -m essai
sources 'dossiers ~/Dev'; printf 'voisin %s\n' "$vz" > ancien.txt; pub=$(echo ancien | git commit-tree "$(fige)" -p "$base")
git read-tree "$pub"; echo neutre > n.txt; git add n.txt; suite=$(echo suite | git commit-tree "$(git write-tree)" -p "$pub"); remet
raison="contient un nom lu à la source"; HOME="$maison" pousse "S12. arbre poussé : nom voisin déjà publié" refusé "refs/heads/main $suite refs/heads/main $pub"
printf 'voisin %s\n' "$vz" > co.txt; fs=$(echo fork | git commit-tree "$(fige)" -p "$base"); publie_amont "$fs" "$tmp/forks.git"
suite_de "$fs" mien.txt 'mien\n'
HOME="$maison" pousse "S13. nom lu à la source déjà dans le même fichier distant (0415)" accepté "refs/heads/mien $suite refs/heads/mien $z" origin "$tmp/forks.git"
suite_de "$fs" neuf.txt "neuf $vz\n"
raison="absent du même fichier"; HOME="$maison" pousse "S14. nom lu à la source dans un fichier neuf (0415)" refusé "refs/heads/mien $suite refs/heads/mien $z" origin "$tmp/forks.git"
rm -f garde.sources.txt; git reset -q --hard "$base"

echo "-- erreurs de git (le garde doit refuser, pas laisser passer)"
printf 'contenu perdu %s\n' "$RANDOM" > e.txt; git add e.txt; blob=$(git rev-parse :e.txt)
rm -f ".git/objects/${blob:0:2}/${blob:2}" e.txt   # sans le fichier, git doit lire l'objet perdu
raison="lecture de l'index impossible"; cas "E1. objet illisible pendant l'examen de l'index" refusé .githooks/pre-commit
# objet perdu dans un commit poussé, absent de la tête : seul l'examen des commits le lit
printf 'contenu perdu %s\n' "$RANDOM" > e.txt; git add e.txt; blob=$(git rev-parse :e.txt); c1=$(echo e | git commit-tree "$(fige)" -p "$base")
git read-tree "$c1"; git rm -q --cached e.txt; c2=$(echo sans-e | git commit-tree "$(git write-tree)" -p "$c1"); remet
rm -f ".git/objects/${blob:0:2}/${blob:2}"
raison="lecture impossible"; pousse "E2. objet illisible dans un commit poussé" refusé "refs/heads/x $c2 refs/heads/x $base"
# objet perdu dans la tête, mais déjà publié : seul l'examen du contenu de l'arbre le lit
printf 'contenu perdu %s\n' "$RANDOM" > e.txt; git add e.txt; blob=$(git rev-parse :e.txt); c1=$(echo e | git commit-tree "$(fige)" -p "$base")
git read-tree "$c1"; echo n > n.txt; git add n.txt; c2=$(echo n | git commit-tree "$(git write-tree)" -p "$c1"); remet
rm -f ".git/objects/${blob:0:2}/${blob:2}"
raison="examen du contenu impossible"; pousse "E3. objet illisible dans l'arbre de la tête" refusé "refs/heads/x $c2 refs/heads/x $c1"

echo "-- installation hors de la copie extraite (--installe)"
git checkout -q --orphan sans-garde; git rm -q -r --cached . > /dev/null; rm -rf .githooks
echo x > x.txt; printf 'hote %s\n' "$ip" >> x.txt; git add x.txt
if sortie=$(git commit -q -m "sans garde" 2>&1); then r=accepté; else r=refusé; fi
note "I1. branche sans .githooks, core.hooksPath = .githooks (garde absent)" "$r" accepté "$sortie"
git checkout -q -f main; git branch -q -D sans-garde; git clean -qfdx -e garde.local.txt
.githooks/essai-garde.sh --installe > /dev/null || echo "installation impossible"
git checkout -q --orphan sans-garde; git rm -q -r --cached . > /dev/null; rm -rf .githooks
echo x > x.txt; printf 'hote %s\n' "$ip" >> x.txt; git add x.txt
if sortie=$(git commit -q -m "sans garde" 2>&1); then r=accepté; else r=refusé; fi
note "I2. même branche, garde installé dans .git/hooks (--installe)" "$r" refusé "$sortie"
git checkout -q -f main
if sortie=$(.githooks/essai-garde.sh --installe 2>&1); then r=accepté; else r=refusé; fi
note "I3. réinstallation par-dessus le garde déjà installé" "$r" accepté "$sortie"

echo
if [ "$ecarts" -eq 0 ]; then echo "Aucun écart : le garde se comporte comme attendu."; else echo "$ecarts écart(s)."; fi
if ! git -C "$ici" rev-parse > /dev/null 2>&1; then :   # script lancé hors d'un dépôt
elif actif=$(dossier_actif); [ "$actif" = "$(git -C "$ici" rev-parse --show-toplevel)/.githooks" ]; then
  echo "Garde actif (core.hooksPath = .githooks), mais il suit la branche extraite : préférer .githooks/essai-garde.sh --installe"
else
  ecart_install=0
  for f in "${crochets[@]}"; do cmp -s "$ici/$f" "$actif/$f" || ecart_install=1; done
  if [ "$ecart_install" = 0 ]; then echo "Garde actif, installé dans .git/hooks, identique à .githooks."
  else echo "ATTENTION : le garde actif ($actif) diffère de .githooks ou manque : .githooks/essai-garde.sh --installe"; fi
fi
[ "$ecarts" -eq 0 ]
