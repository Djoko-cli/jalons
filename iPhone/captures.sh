#!/bin/bash
# Lance l'app dans le simulateur iPhone 17 (iOS 27.0) avec des scénarios inventés (`-fixture <nom>`), capture l'écran
# de chacun, puis contrôle trois choses : l'app tourne encore, son journal porte un `rendu` (avec la bonne raison du
# vide) et aucun texte venu de la source, la capture porte ses textes attendus (lus par Vision) et pas ceux d'un autre état.
# Usage : iPhone/captures.sh [--sombre] <dossier neuf> [scénario[@enregistrement[@étiquette[@pied]]]…]
#   @enregistrement : argument -ouvrir (la frise de cette feuille) ; @étiquette : le nom de la capture ; @pied : -pied
#   (la frise défile jusqu'à son pied) ; @option : `reglages` (-reglages : la feuille des Réglages) ou `lien=<url>`
#   (-lien : la frise ouverte par un lien jalons://feuille/<nom>, comme une notification touchée) ou `famille=<rond|rectangle|petit|moyen>`
#   (-famille : la galerie ne rend que cette famille). --sombre : le simulateur passe en apparence sombre pour les captures, et revient
#   en clair en sortant, même en erreur.
#   galerie:<scénario> : l'app en mode `-galerie`, qui montre les quatre familles de widgets sur l'état du scénario.
# Sans scénario : tous les scénarios, la frise de chaque feuille ouvrable de `complet`, puis la galerie de chaque scénario. Refuse si un simulateur est déjà démarré ; arrête le simulateur en sortant, même en erreur.
set -u

tous="complet deux-mac ancienne injoignable vide-premiere-lecture vide-compte vide-injoignable vide-rien titre-long renvoi-orphelin"
identifiant=io.github.djoko-cli.jalons.iphone
# Les noms d'enregistrement des feuilles inventées de `complet` (RecordNaming.feuille(mac: "Studio-T1", key: …)).
atelier=feuille-da6244ca7c59d863
verger=feuille-c9b8317482cf7f70
phare=feuille-d355fc341ea40239
frises="complet@$atelier@atelier complet@$atelier@atelier@pied complet@$verger@verger complet@$phare@phare renvoi-orphelin@$atelier@orphelin"
liens="complet@@lien-atelier@@lien=jalons://feuille/$atelier complet@@reglages@@reglages"
galeries=""
for scenario in $tous; do galeries="$galeries galerie:$scenario"; done
# Le rectangulaire seul (`-famille rectangle`) sur la feuille au titre long : le petit, qui porte le résumé sur sa propre ligne,
# ne doit pas être à l'écran, sinon il satisferait l'attendu à la place du rectangulaire.
galeries="$galeries galerie:titre-long@@rectangle@@famille=rectangle"

# L'Activité en direct : un scénario par état, l'écran verrouillé, la Dynamic Island compacte et la dépliée
# (`-galerie -famille activite-*`). Les fixtures `activite-*` démarrent aussi une vraie Activité hors galerie (banc d'hôte).
activites=""
for etat in en-cours attend ancien attente-ancienne fini fin-attente introuvable arrete sans-tache sans-lettre titre-80; do
  for f in ecran compacte depliee; do activites="$activites galerie:activite-$etat@@$f@@famille=activite-$f"; done
done

# Seuils des pixels orange du triangle (mesurés sur la capture d'un état ancien : voir le rapport de la correction B).
seuil_compacte=150
seuil_minimale=400
# Seuil des pixels framboise du compte « encore 2 étapes avec vous » de la feuille de l'atelier (phase 2 des bancs) : la moitié de
# la mesure de la première capture, 2368 pixels en apparence claire sur l'ancien texte, plus court (15/12/2026, simulateur
# iPhone 17, iOS 27.0) ; le texte avec unité, sous le numéro, en donne 3198 en clair et 3025 en sombre (même jour).
seuil_framboise=1184

sombre=0
if [ "${1:-}" = "--sombre" ]; then sombre=1; shift; fi
[ $# -ge 1 ] || { echo "usage : captures.sh [--sombre] <dossier neuf> [scénario…]  (scénarios : $tous)" >&2; exit 2; }
case "$1" in /*) dossier=$1 ;; *) dossier=$PWD/$1 ;; esac
shift
if [ $# -gt 0 ]; then scenarios=("$@"); else scenarios=($tous $frises $liens $galeries $activites); fi
cd "$(dirname "$0")" || exit 1

[ ! -e "$dossier" ] || { echo "le dossier existe déjà : il doit être neuf" >&2; exit 2; }

# Les textes attendus (mots distinctifs, séparés par |) et refusés dans la capture, par scénario.
attendus() {
  case "$1" in
    complet) echo "Atelier|Verger|phare|Serre|Réfection|Format plus récent|Instantané illisible|Attentes sans frise|sessions illisible|Mis à jour" ;;
    deux-mac) echo "Deux Mac publient|Studio-T1|Portable-T2|Atelier|Verger|Mis à jour" ;;
    ancienne) echo "Atelier|publié depuis 2 h|dernière publication" ;;
    injoignable) echo "Atelier|Verger|phare|Mis à jour|iCloud injoignable" ;;
    vide-premiere-lecture) echo "Lecture d'iCloud" ;;
    vide-compte) echo "Connectez-vous|Réglages" ;;
    vide-injoignable) echo "iCloud injoignable|rien à montrer" ;;
    vide-rien) echo "Le Mac n'a encore rien publié|Jalons doit" ;;
    titre-long) echo "Chantier de la grande|Phase 2|Mis à jour" ;;
    renvoi-orphelin) echo "Atelier fictif|Mis à jour" ;;
    galerie:titre-long) echo "Galerie des widgets|Avertissement : oui|plans vous attendent|Chantier de la|Phase 2|Mis à jour" ;;
    galerie:titre-long/rectangle) echo "Galerie des widgets|Rectangulaire|Phase 2|50%|plans en attente|Chantier de" ;;
    complet/atelier) echo "Atelier fictif|Avancement|Mis à jour par le Mac|État des sessions illisible|1 phase terminée sur 4|PHASE 1|Fondations|PHASE 2|Charpente|contreventement|Vous attend depuis 15 min|Quelle teinte pour la porte|attentes du dépôt|Second plan|copie-essai|À relire depuis 50 min|Relire la charpente|Poser les poutres|chevrons|encore 2 étapes avec vous|encore 1 étape avec vous" ;;
    galerie:complet) echo "Galerie des widgets|Avertissement : oui|plans vous attendent|Atelier fictif|Phase 2|Quelle teinte pour la porte|Réfection|Mis à jour" ;;
    galerie:deux-mac) echo "Galerie des widgets|Avertissement : oui|Atelier fictif|Phase 2|Verger d'essai|Rien ne vous attend|Mis à jour" ;;
    galerie:ancienne) echo "Galerie des widgets|Avertissement : oui|publié|Atelier fictif|Phase 2|Rien ne vous attend" ;;
    galerie:injoignable) echo "Galerie des widgets|Avertissement : oui|Atelier fictif|Phase 2|Verger d'essai|Rien ne vous attend|Mis à jour" ;;
    galerie:vide-premiere-lecture) echo "Galerie des widgets|Ouvrez Jalons" ;;
    galerie:vide-compte) echo "Galerie des widgets|Compte iCloud absent" ;;
    galerie:vide-injoignable) echo "Galerie des widgets|iCloud injoignable" ;;
    galerie:vide-rien) echo "Galerie des widgets|Rien de publié par le Mac" ;;
    complet/atelier/pied) echo "1/2|ferme centrale|Couper les pièces|0/2|Poser le faîtage|encore 1 étape avec vous|PHASE 3|Couverture|PHASE 4|Finitions|Plan illisible|Vous attend depuis 1 j|Quelle couleur pour les tuiles|Lecture incomplète|Plan sans case à cocher|État des sessions illisible|Mis à jour par le Mac" ;;
    complet/lien-atelier) echo "Atelier fictif|Avancement|Mis à jour par le Mac|1 phase terminée sur 4|PHASE 1|Fondations|PHASE 2|Charpente|Vous attend depuis 15 min|Quelle teinte pour la porte" ;;
    complet/reglages) echo "Réglages|Suivre un plan|Le plan choisi|Dynamic Island|Me prévenir quand un|plan m'attend" ;;
    renvoi-orphelin/orphelin) echo "Atelier fictif|1 phase terminée sur 3|2 attentes du dépôt|Disparue d'essai|Mis à jour par le Mac" ;;
    complet/verger) echo "Verger d'essai|Toutes les phases sont terminées|PHASE 1|Plantation|Mis à jour par le Mac" ;;
    complet/phare) echo "Chantier du phare|Spec introuvable|Mis à jour par le Mac" ;;
    galerie:activite-en-cours/ecran) echo "Galerie de l'Activité|Ancienne : non|Atelier fictif|Phase 6|plan 6a|tâche 5 sur 9|chevrons|Mac à" ;;
    galerie:activite-attend/ecran|galerie:activite-fin-attente/ecran) echo "Ancienne : non|Atelier fictif|Plan 6a vous attend|chevrons|Mac à" ;;
    galerie:activite-ancien/ecran) echo "Ancienne : oui|Atelier fictif|Phase 6|tâche 5 sur 9|Mac à" ;;
    galerie:activite-attente-ancienne/ecran) echo "Ancienne : oui|Atelier fictif|Plan 6a vous attend|chevrons|Mac à" ;;
    galerie:activite-fini/ecran) echo "Ancienne : non|Atelier fictif|Plan 6a fini|Mac à" ;;
    galerie:activite-introuvable/ecran) echo "Ancienne : non|Atelier fictif|Plan introuvable sur le Mac|Mac à" ;;
    galerie:activite-arrete/ecran) echo "Ancienne : non|Atelier fictif|Suivi arrêté après 7 h 50|chevrons|Mac à" ;;
    galerie:activite-sans-tache/ecran) echo "Atelier fictif|Phase 6|plan 6a|12 cases sur 40|Mac à" ;;
    galerie:activite-sans-lettre/ecran) echo "Atelier fictif|Phase 1|tâche 2 sur 5|chevrons|Mac à" ;;
    galerie:activite-titre-80/ecran) echo "Atelier fictif|tâche 5 sur 9|Poser les chevrons|Mac à" ;;
    galerie:activite-en-cours/compacte|galerie:activite-ancien/compacte|galerie:activite-titre-80/compacte) echo "Compacte|Minimale|5/9" ;;
    galerie:activite-sans-lettre/compacte) echo "Compacte|Minimale|2/5" ;;
    galerie:activite-sans-tache/compacte) echo "Compacte|Minimale|12/40" ;;
    galerie:activite-attend/compacte|galerie:activite-attente-ancienne/compacte|galerie:activite-fin-attente/compacte|galerie:activite-fini/compacte|galerie:activite-introuvable/compacte|galerie:activite-arrete/compacte) echo "Compacte|Minimale" ;;
    galerie:activite-en-cours/depliee|galerie:activite-ancien/depliee|galerie:activite-titre-80/depliee) echo "Galerie de l'Activité|6a|Phase 6|plan 6a|5/9|chevrons|Mac à" ;;
    galerie:activite-attend/depliee|galerie:activite-attente-ancienne/depliee|galerie:activite-fin-attente/depliee) echo "6a|Plan 6a vous attend|chevrons|Mac à" ;;
    galerie:activite-fini/depliee) echo "6a|Plan 6a fini|Mac à" ;;
    galerie:activite-introuvable/depliee) echo "Plan introuvable sur le Mac|Mac à" ;;
    galerie:activite-arrete/depliee) echo "6a|Suivi arrêté après 7 h 50|chevrons|Mac à" ;;
    galerie:activite-sans-tache/depliee) echo "6a|Phase 6|plan 6a|12/40|Mac à" ;;
    galerie:activite-sans-lettre/depliee) echo "Phase 1|5|chevrons|Mac à" ;;
    *) echo "" ;;
  esac
}
refuses() {
  case "$1" in
    # Passages repliés (phase 2 des bancs) : ceux de « Couper les pièces », étape sans marque de la tâche suivante, dans
    # la capture où ses témoins positifs (« Couper les pièces », « 0/2 ») se lisent. Les passages de « Poser le faîtage »
    # ne se refusent pas : sa tâche est repliée, le refus ne pourrait pas échouer (règle prouvée par les tests unitaires).
    complet/atelier/pied) echo "montants" ;;
    complet) echo "iCloud injoignable|Deux Mac publient|Connectez-vous|Lecture d'iCloud" ;;
    deux-mac) echo "iCloud injoignable|Connectez-vous" ;;
    ancienne) echo "iCloud injoignable|Deux Mac publient" ;;
    injoignable) echo "n'a rien publié|Deux Mac publient|Connectez-vous" ;;
    vide-premiere-lecture) echo "Connectez-vous|iCloud injoignable|encore rien publié" ;;
    vide-compte) echo "Lecture d'iCloud|iCloud injoignable|encore rien publié" ;;
    vide-injoignable) echo "Connectez-vous|Lecture d'iCloud|encore rien publié" ;;
    vide-rien) echo "iCloud injoignable|Connectez-vous|Lecture d'iCloud" ;;
    titre-long) echo "iCloud injoignable|Deux Mac publient|Connectez-vous|Lecture d'iCloud|Rien ne vous attend" ;;
    galerie:titre-long) echo "Rien ne vous attend|Sessions : état inconnu|publié|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|Rien de publié" ;;
    galerie:titre-long/rectangle) echo "Petit|Moyen|Rond|Rien ne vous attend|Sessions : état inconnu|Ouvrez Jalons|iCloud injoignable" ;;
    galerie:complet) echo "Rien ne vous attend|Sessions : état inconnu|publié|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|Rien de publié" ;;
    galerie:deux-mac) echo "Sessions : état inconnu|plans vous attendent|publié|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|Rien de publié|Phase 3" ;;
    galerie:ancienne) echo "Sessions : état inconnu|plans vous attendent|Mis à jour|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|Rien de publié" ;;
    galerie:injoignable) echo "Sessions : état inconnu|plans vous attendent|publié|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|Rien de publié" ;;
    galerie:vide-premiere-lecture) echo "Rien ne vous attend|Atelier fictif|Compte iCloud absent|iCloud injoignable|Rien de publié|plans vous attendent|Mis à jour|Avertissement : oui" ;;
    galerie:vide-compte) echo "Rien ne vous attend|Atelier fictif|Ouvrez Jalons|iCloud injoignable|Rien de publié|plans vous attendent|Mis à jour|Avertissement : non" ;;
    galerie:vide-injoignable) echo "Rien ne vous attend|Atelier fictif|Ouvrez Jalons|Compte iCloud absent|Rien de publié|plans vous attendent|Mis à jour|Avertissement : non" ;;
    galerie:vide-rien) echo "Rien ne vous attend|Atelier fictif|Ouvrez Jalons|Compte iCloud absent|iCloud injoignable|plans vous attendent|Mis à jour|Avertissement : oui" ;;
    galerie:activite-en-cours/ecran|galerie:activite-ancien/ecran|galerie:activite-titre-80/ecran) echo "vous attend|introuvable|Suivi arrêté|plan 6a fini|iCloud injoignable|Rien de publié" ;;
    galerie:activite-attend/ecran|galerie:activite-fin-attente/ecran) echo "tâche 5 sur 9|introuvable|Suivi arrêté|plan 6a fini|Ancienne : oui" ;;
    galerie:activite-attente-ancienne/ecran) echo "tâche 5 sur 9|introuvable|Suivi arrêté|plan 6a fini|Ancienne : non" ;;
    galerie:activite-fini/ecran) echo "vous attend|tâche 5 sur 9|introuvable|chevrons|Suivi arrêté|Ancienne : oui" ;;
    galerie:activite-introuvable/ecran) echo "vous attend|tâche 5 sur 9|plan 6a|chevrons|Suivi arrêté|Ancienne : oui" ;;
    galerie:activite-arrete/ecran) echo "vous attend|tâche 5 sur 9|introuvable|plan 6a fini|Ancienne : oui" ;;
    galerie:activite-sans-tache/ecran) echo "tâche|chevrons|vous attend|introuvable|Ancienne : oui" ;;
    galerie:activite-sans-lettre/ecran) echo "plan 1|plan 6a|vous attend|introuvable|Ancienne : oui" ;;
    galerie:activite-*/compacte) echo "Atelier fictif|Mac à|chevrons" ;;
    galerie:activite-*/depliee) echo "Rien de publié|iCloud injoignable" ;;
    complet/verger) echo "Vous attend|À relire|Lecture incomplète|Spec introuvable" ;;
    complet/phare) echo "PHASE|Avancement global" ;;
    renvoi-orphelin/orphelin) echo "n'est plus publiée|Deux Mac publient|Connectez-vous|Lecture d'iCloud|iCloud injoignable" ;;
    complet/lien-atelier) echo "Deux Mac publient|Connectez-vous|Lecture d'iCloud" ;;
    complet/reglages) echo "Notifications refusées|Abonnement en attente|Deux Mac publient" ;;
    *) echo "" ;;
  esac
}
# La raison du vide que le dernier `rendu` doit porter (« - » : pas de vide).
vide_attendu() {
  case "$1" in
    vide-premiere-lecture) echo premiereLecture ;;
    vide-compte) echo compteAbsent ;;
    vide-injoignable) echo injoignable ;;
    vide-rien|activite-*) echo rienPublie ;;
    *) echo "-" ;;
  esac
}
# Ce que le journal ne doit jamais porter : titres, questions, noms de Mac et textes inventés des scénarios.
interdits="Atelier|Verger|phare|Serre|Réfection de la toiture|teinte|ancien plan|charpente|Studio-T1|Portable-T2|Session A|Session B|Spec introuvable"

demarres() {
  xcrun simctl list devices booted -j | /usr/bin/python3 -I -c 'import json,sys; print(sum(len(v) for v in json.load(sys.stdin)["devices"].values()))'
}

n=$(demarres) || { echo "liste des simulateurs illisible" >&2; exit 1; }
[ "$n" = 0 ] || { echo "un simulateur est déjà démarré ($n) : captures.sh refuse de partir" >&2; exit 1; }

echo "== verifier.sh"
./verifier.sh; c=$?
[ "$c" -eq 0 ] || { echo "verifier.sh : code $c" >&2; exit "$c"; }

mkdir -p "$dossier" build || exit 1
echo "== lecteur de captures (Vision)"
swiftc -O lire-capture.swift -o build/lire-capture > build/lire-capture.log 2>&1; c=$?
[ "$c" -eq 0 ] || { echo "lire-capture.swift : code $c (build/lire-capture.log)" >&2; exit "$c"; }

echo "== mesureur de zones"
swiftc -O zone-capture.swift -o build/zone-capture > build/zone-capture.log 2>&1; c=$?
[ "$c" -eq 0 ] || { echo "zone-capture.swift : code $c (build/zone-capture.log)" >&2; exit "$c"; }

app=build/Build/Products/Debug-iphonesimulator/JalonsiPhone.app
[ -d "$app" ] || { echo "app introuvable : $app" >&2; exit 1; }
udid=$(xcrun simctl list devices available -j | /usr/bin/python3 -I -c '
import json, sys
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if runtime.endswith("iOS-27-0"):
        for d in devices:
            if d["name"] == "iPhone 17":
                print(d["udid"]); raise SystemExit
')
[ -n "$udid" ] || { echo "simulateur iPhone 17 (iOS 27.0) introuvable" >&2; exit 1; }

arreter() {
  if [ "$sombre" -eq 1 ]; then xcrun simctl ui "$udid" appearance light > /dev/null 2>&1; echo "== apparence remise en clair (code $?)"; fi
  xcrun simctl shutdown "$udid" > /dev/null 2>&1; echo "== simulateur arrêté (code $?)"; }
trap arreter EXIT
trap 'exit 130' INT TERM

echo "== démarrage du simulateur"
xcrun simctl boot "$udid" > /dev/null 2>&1
xcrun simctl bootstatus "$udid" -b > /dev/null 2>&1; c=$?
[ "$c" -eq 0 ] || { echo "démarrage : code $c" >&2; exit 1; }
if [ "$sombre" -eq 1 ]; then
  xcrun simctl ui "$udid" appearance dark; c=$?
  [ "$c" -eq 0 ] || { echo "apparence sombre : code $c" >&2; exit "$c"; }
fi
xcrun simctl install "$udid" "$app"; c=$?
[ "$c" -eq 0 ] || { echo "installation : code $c" >&2; exit "$c"; }

echecs=0
ok() { echo "  ok  $1 : $2"; }
ko() { echo "  KO  $1 : $2"; echecs=$((echecs + 1)); }

# Cherche chaque mot de $2 (séparés par |) dans le texte $1, sans casse, ni accents, ni espaces d'une ligne (Vision les
# lit mal ; l'espacement des textes est gardé par les tests unitaires) ; $3 = « present » ou « absent ».
chercher() {
  /usr/bin/python3 -I - "$1" "$2" "$3" <<'PY'
import sys, unicodedata
def norm(s):
    # Vision lit parfois un a, c, m latin comme sa lettre cyrillique jumelle (« Мас » pour « Mac », 08/12/2026) : on les replie.
    s = s.translate(str.maketrans("масеор", "maceop")).replace("ı", "i").replace("М", "M").replace("А", "A").replace("С", "C")
    s = unicodedata.normalize("NFD", s.replace("’", "'").replace("•", "·").replace("¡", "i"))
    # Les espaces d'une ligne ne comptent pas (Vision lit « 1 j » en « 1j » sur le fond teinté d'une phase en cours,
    # 08/12/2026) ; les fins de ligne restent, pour qu'un texte attendu ne se forme pas à cheval sur deux lignes.
    return "".join(c for c in s if not unicodedata.combining(c) and (c == "\n" or not c.isspace())).lower()
texte = norm(open(sys.argv[1], encoding="utf-8").read())
attendu_present = sys.argv[3] == "present"
for mot in [m for m in sys.argv[2].split("|") if m]:
    trouve = norm(mot) in texte
    print(("ok " if trouve == attendu_present else "ko ") + mot)
PY
}

for spec in "${scenarios[@]}"; do
  IFS=@ read -r nom ouvrir etiquette pied option <<< "$spec"
  # La clé des textes attendus : « scénario », « scénario/étiquette[/pied] » pour une frise, « galerie:scénario » pour la galerie.
  cle=$nom${etiquette:+/$etiquette}${pied:+/$pied}
  sortie="$dossier/${nom//:/-}${etiquette:+-$etiquette}${pied:+-$pied}"
  echo "== $cle"
  data=$(xcrun simctl get_app_container "$udid" "$identifiant" data 2>/dev/null) || { ko "$cle" "conteneur de l'app introuvable"; continue; }
  journal="$data/Library/jalons.log"
  # Le journal se garde d'un scénario à l'autre : on ne lit que ce que ce lancement a écrit.
  avant=$(stat -f %z "$journal" 2>/dev/null || echo 0)
  base=${nom#galerie:}
  args=(-fixture "$base")
  [ "$base" = "$nom" ] || args+=(-galerie)
  [ -z "$ouvrir" ] || args+=(-ouvrir "$ouvrir")
  [ -z "$pied" ] || args+=(-pied)
  case "$option" in
    reglages) args+=(-reglages) ;;
    lien=*) args+=(-lien "${option#lien=}") ;;
    famille=*) args+=(-famille "${option#famille=}") ;;
  esac
  xcrun simctl launch "$udid" "$identifiant" "${args[@]}" > /dev/null 2>&1; c=$?
  [ "$c" -eq 0 ] || { ko "$cle" "lancement : code $c"; continue; }
  sleep 4
  xcrun simctl io "$udid" screenshot "$sortie.png" > /dev/null 2>&1; c=$?
  xcrun simctl terminate "$udid" "$identifiant" > /dev/null 2>&1; t=$?
  [ "$c" -eq 0 ] && [ -s "$sortie.png" ] && ok "$cle" "capture $(wc -c < "$sortie.png" | tr -d ' ') octets" || ko "$cle" "capture : code $c"
  [ "$t" -eq 0 ] && ok "$cle" "l'app tournait encore (terminate : code 0)" || ko "$cle" "l'app ne tournait plus (terminate : code $t)"

  tail -c +$((avant + 1)) "$journal" > "$sortie.journal" 2>/dev/null
  rendus=$(/usr/bin/grep -c ' | rendu | ' "$sortie.journal")
  if [ "$rendus" -ge 1 ]; then
    ok "$cle" "journal : $rendus rendu"
    dernier=$(/usr/bin/grep ' | rendu | ' "$sortie.journal" | tail -n 1)
    vide=$(vide_attendu "$base")
    case "$dernier" in
      *"vide=$vide change="*) ok "$cle" "dernier rendu : vide=$vide" ;;
      *) ko "$cle" "dernier rendu sans vide=$vide : $dernier" ;;
    esac
  else
    ko "$cle" "journal sans rendu"
  fi
  case "$option" in
    lien=*)
      if /usr/bin/grep -q ' | lien | ouvert=oui' "$sortie.journal"; then ok "$cle" "journal : lien ouvert=oui"; else ko "$cle" "journal sans lien ouvert=oui"; fi ;;
  esac
  IFS='|' read -r -a mots <<< "$interdits"
  for mot in "${mots[@]}"; do
    trouves=$(/usr/bin/grep -c -i -F -- "$mot" "$sortie.journal")
    [ "$trouves" -eq 0 ] || ko "$cle" "le journal porte « $mot » ($trouves ligne)"
  done

  "$PWD/build/lire-capture" "$sortie.png" > "$sortie.txt" 2>/dev/null; c=$?
  if [ "$c" -ne 0 ] || [ ! -s "$sortie.txt" ]; then
    ko "$cle" "lecture de la capture : code $c, $(wc -l < "$sortie.txt" | tr -d ' ') lignes"
    continue
  fi
  while IFS= read -r ligne; do
    case "$ligne" in "ok "*) ok "$cle" "texte lu : ${ligne#ok }" ;; "ko "*) ko "$cle" "texte absent : ${ligne#ko }" ;; esac
  done < <(chercher "$sortie.txt" "$(attendus "$cle")" present)
  while IFS= read -r ligne; do
    case "$ligne" in "ok "*) ok "$cle" "témoin négatif, absent : ${ligne#ok }" ;; "ko "*) ko "$cle" "texte d'un autre état présent : ${ligne#ko }" ;; esac
  done < <(chercher "$sortie.txt" "$(refuses "$cle")" absent)

  # L'heure du Mac (écran verrouillé) : image non vide, et orange seulement quand l'Activité est ancienne (témoin : « en cours »).
  case "$cle" in
    galerie:activite-*/ecran)
      mesure=$("$PWD/build/zone-capture" "$sortie.png" maca 2>/dev/null); c=$?
      echo "$mesure" > "$sortie.zone"
      if [ "$c" -ne 0 ] || [ "$mesure" = introuvable ]; then ko "$cle" "zone de l'heure : $mesure (code $c)"; continue; fi
      orange=${mesure#orange=}; orange=${orange%% *}; ecart=${mesure##*ecart=}
      if [ "$ecart" -ge 100 ]; then ok "$cle" "zone de l'heure non vide ($ecart pixels)"; else ko "$cle" "zone de l'heure vide ($ecart pixels)"; fi
      if [ "$base" = activite-ancien ] || [ "$base" = activite-attente-ancienne ]; then
        if [ "$orange" -ge 150 ]; then ok "$cle" "heure en orange ($orange pixels)"; else ko "$cle" "heure ancienne sans orange ($orange pixels)"; fi
      else
        if [ "$orange" -eq 0 ]; then ok "$cle" "aucun orange dans l'heure (témoin)"; else ko "$cle" "orange dans l'heure d'un état non ancien ($orange pixels)"; fi
      fi ;;
    galerie:activite-ancien/compacte|galerie:activite-en-cours/compacte|galerie:activite-attente-ancienne/compacte)
      # Le triangle de l'état ancien (V5), jamais la seule couleur du « 5/9 » : on mesure là où seul le triangle peut se trouver,
      # à gauche du « 5/9 » seul (compacte) et sous l'étiquette « Minimale » (minimale). Témoin : « en cours », zéro orange.
      zones=("compacte:5/9:gauche:$seuil_compacte" "minimale:minimale:sous:$seuil_minimale")
      # Une attente ancienne n'a pas de « 5/9 » : le triangle de sa compacte se lit sur la capture, seule la minimale se mesure.
      [ "$base" != activite-attente-ancienne ] || zones=("minimale:minimale:sous:$seuil_minimale")
      for zone in "${zones[@]}"; do
        IFS=: read -r partie fragment mode seuil <<< "$zone"
        mesure=$("$PWD/build/zone-capture" "$sortie.png" "$fragment" "$mode" 2>/dev/null); c=$?
        echo "$partie $mesure" >> "$sortie.zone"
        if [ "$c" -ne 0 ] || [ "$mesure" = introuvable ]; then ko "$cle" "zone du triangle ($partie) : $mesure (code $c)"; continue; fi
        orange=${mesure#orange=}; orange=${orange%% *}
        if [ "$base" = activite-ancien ] || [ "$base" = activite-attente-ancienne ]; then
          if [ "$orange" -ge "$seuil" ]; then ok "$cle" "triangle orange dans la $partie ($orange pixels, seuil $seuil)"; else ko "$cle" "état ancien sans triangle dans la $partie ($orange pixels, seuil $seuil)"; fi
        else
          if [ "$orange" -eq 0 ]; then ok "$cle" "aucun orange dans la zone du triangle, $partie (témoin)"; else ko "$cle" "orange dans la zone du triangle, $partie, d'un état non ancien ($orange pixels)"; fi
        fi
      done ;;
    complet/atelier)
      # Le rose des étapes avec vous (phase 2 des bancs) : sur le compte de la phase, au-delà du seuil ; jamais sur le
      # glyphe d'état d'une étape avec vous (la zone à gauche de son libellé) ; jamais sur le violet d'une attente (témoin).
      for zone in "compte:encore2etapesavecvous::seuil" "glyphe:assembler:gauche:dessin" "violet:relirelacharpente::zero"; do
        IFS=: read -r partie fragment mode attendu <<< "$zone"
        arguments=("$sortie.png" "$fragment")
        [ -z "$mode" ] || arguments+=("$mode")
        mesure=$("$PWD/build/zone-capture" "${arguments[@]}" 2>/dev/null); c=$?
        echo "$partie $mesure" >> "$sortie.zone"
        if [ "$c" -ne 0 ] || [ "$mesure" = introuvable ]; then ko "$cle" "zone du rose ($partie) : $mesure (code $c)"; continue; fi
        framboise=${mesure#*framboise=}; framboise=${framboise%% *}
        ecart=${mesure##*ecart=}
        if [ "$attendu" = seuil ]; then
          if [ "$framboise" -ge "$seuil_framboise" ]; then ok "$cle" "rose du compte de la phase ($framboise pixels, seuil $seuil_framboise)"; else ko "$cle" "compte de la phase sans rose ($framboise pixels, seuil $seuil_framboise)"; fi
        elif [ "$attendu" = dessin ]; then
          # La zone du glyphe doit porter le glyphe (témoin : une zone vide n'a pas de rose non plus).
          if [ "$ecart" -ge 50 ] && [ "$framboise" -eq 0 ]; then ok "$cle" "glyphe d'état sans rose ($ecart pixels dessinés)"; else ko "$cle" "zone du glyphe : $ecart pixels dessinés (50 au moins), $framboise pixels roses (0 attendu)"; fi
        else
          if [ "$framboise" -eq 0 ]; then ok "$cle" "aucun rose dans la zone ($partie)"; else ko "$cle" "rose dans la zone ($partie) : $framboise pixels"; fi
        fi
      done ;;
  esac
done

echo "== bilan : $echecs échec(s) ; captures dans $dossier"
[ "$echecs" -eq 0 ]
