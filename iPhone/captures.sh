#!/bin/bash
# Lance l'app dans le simulateur iPhone 17 (iOS 27.0) avec des scénarios inventés (`-fixture <nom>`), capture l'écran
# de chacun, puis contrôle trois choses : l'app tourne encore, son journal porte un `rendu` (avec la bonne raison du
# vide) et aucun texte venu de la source, la capture porte ses textes attendus (lus par Vision) et pas ceux d'un autre état.
# Usage : iPhone/captures.sh <dossier neuf> [scénario[@enregistrement]…]   (@ : argument -ouvrir pour une frise)
# Sans scénario : tous. Refuse si un simulateur est déjà démarré ; arrête le simulateur en sortant, même en erreur.
set -u

tous="complet deux-mac ancienne injoignable vide-premiere-lecture vide-compte vide-injoignable vide-rien"
identifiant=io.github.djoko-cli.jalons.iphone

[ $# -ge 1 ] || { echo "usage : captures.sh <dossier neuf> [scénario…]  (scénarios : $tous)" >&2; exit 2; }
case "$1" in /*) dossier=$1 ;; *) dossier=$PWD/$1 ;; esac
shift
if [ $# -gt 0 ]; then scenarios=("$@"); else scenarios=($tous); fi
cd "$(dirname "$0")" || exit 1

[ ! -e "$dossier" ] || { echo "le dossier existe déjà : il doit être neuf" >&2; exit 2; }

# Les textes attendus (mots distinctifs, séparés par |) et refusés dans la capture, par scénario.
attendus() {
  case "$1" in
    complet) echo "Verger|Atelier|phare|Serre|Cuisine|sessions illisible|Mis à jour" ;;
    deux-mac) echo "Deux Mac publient|Studio-T1|Portable-T2|Atelier|Verger" ;;
    ancienne) echo "Atelier|rien publié|dernière publication" ;;
    injoignable) echo "Atelier|Verger|phare|iCloud injoignable" ;;
    vide-premiere-lecture) echo "Première lecture" ;;
    vide-compte) echo "Aucun compte iCloud" ;;
    vide-injoignable) echo "joindre iCloud" ;;
    vide-rien) echo "encore rien publié" ;;
    *) echo "" ;;
  esac
}
refuses() {
  case "$1" in
    complet) echo "iCloud injoignable|Deux Mac publient" ;;
    vide-rien) echo "iCloud injoignable|joindre iCloud|Aucun compte|Première lecture" ;;
    *) echo "" ;;
  esac
}
# La raison du vide que le dernier `rendu` doit porter (« - » : pas de vide).
vide_attendu() {
  case "$1" in
    vide-premiere-lecture) echo premiereLecture ;;
    vide-compte) echo compteAbsent ;;
    vide-injoignable) echo injoignable ;;
    vide-rien) echo rienPublie ;;
    *) echo "-" ;;
  esac
}
# Ce que le journal ne doit jamais porter : titres, questions, noms de Mac et textes inventés des scénarios.
interdits="Atelier|Verger|phare|Serre|Cuisine|teinte|ancien plan|charpente|Studio-T1|Portable-T2|Session A|Session B|Spec introuvable"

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

arreter() { xcrun simctl shutdown "$udid" > /dev/null 2>&1; echo "== simulateur arrêté (code $?)"; }
trap arreter EXIT
trap 'exit 130' INT TERM

echo "== démarrage du simulateur"
xcrun simctl boot "$udid" > /dev/null 2>&1
xcrun simctl bootstatus "$udid" -b > /dev/null 2>&1; c=$?
[ "$c" -eq 0 ] || { echo "démarrage : code $c" >&2; exit 1; }
xcrun simctl install "$udid" "$app"; c=$?
[ "$c" -eq 0 ] || { echo "installation : code $c" >&2; exit "$c"; }

echecs=0
ok() { echo "  ok  $1 : $2"; }
ko() { echo "  KO  $1 : $2"; echecs=$((echecs + 1)); }

# Cherche chaque mot de $2 (séparés par |) dans le texte $1, sans casse ni accents ; $3 = « present » ou « absent ».
chercher() {
  /usr/bin/python3 -I - "$1" "$2" "$3" <<'PY'
import sys, unicodedata
def norm(s):
    s = unicodedata.normalize("NFD", s.replace("’", "'").replace("•", "·"))
    return "".join(c for c in s if not unicodedata.combining(c)).lower()
texte = norm(open(sys.argv[1], encoding="utf-8").read())
attendu_present = sys.argv[3] == "present"
for mot in [m for m in sys.argv[2].split("|") if m]:
    trouve = norm(mot) in texte
    print(("ok " if trouve == attendu_present else "ko ") + mot)
PY
}

for spec in "${scenarios[@]}"; do
  nom=${spec%%@*}
  ouvrir=""; [ "$nom" != "$spec" ] && ouvrir=${spec#*@}
  sortie="$dossier/$nom"
  echo "== $nom"
  data=$(xcrun simctl get_app_container "$udid" "$identifiant" data 2>/dev/null) || { ko "$nom" "conteneur de l'app introuvable"; continue; }
  journal="$data/Library/jalons.log"
  # Le journal se garde d'un scénario à l'autre : on ne lit que ce que ce lancement a écrit.
  avant=$(stat -f %z "$journal" 2>/dev/null || echo 0)
  args=(-fixture "$nom")
  [ -z "$ouvrir" ] || args+=(-ouvrir "$ouvrir")
  xcrun simctl launch "$udid" "$identifiant" "${args[@]}" > /dev/null 2>&1; c=$?
  [ "$c" -eq 0 ] || { ko "$nom" "lancement : code $c"; continue; }
  sleep 4
  xcrun simctl io "$udid" screenshot "$sortie.png" > /dev/null 2>&1; c=$?
  xcrun simctl terminate "$udid" "$identifiant" > /dev/null 2>&1; t=$?
  [ "$c" -eq 0 ] && [ -s "$sortie.png" ] && ok "$nom" "capture $(wc -c < "$sortie.png" | tr -d ' ') octets" || ko "$nom" "capture : code $c"
  [ "$t" -eq 0 ] && ok "$nom" "l'app tournait encore (terminate : code 0)" || ko "$nom" "l'app ne tournait plus (terminate : code $t)"

  tail -c +$((avant + 1)) "$journal" > "$sortie.journal" 2>/dev/null
  rendus=$(/usr/bin/grep -c ' | rendu | ' "$sortie.journal")
  if [ "$rendus" -ge 1 ]; then
    ok "$nom" "journal : $rendus rendu"
    dernier=$(/usr/bin/grep ' | rendu | ' "$sortie.journal" | tail -n 1)
    vide=$(vide_attendu "$nom")
    case "$dernier" in
      *"vide=$vide change="*) ok "$nom" "dernier rendu : vide=$vide" ;;
      *) ko "$nom" "dernier rendu sans vide=$vide : $dernier" ;;
    esac
  else
    ko "$nom" "journal sans rendu"
  fi
  IFS='|' read -r -a mots <<< "$interdits"
  for mot in "${mots[@]}"; do
    trouves=$(/usr/bin/grep -c -i -F -- "$mot" "$sortie.journal")
    [ "$trouves" -eq 0 ] || ko "$nom" "le journal porte « $mot » ($trouves ligne)"
  done

  "$PWD/build/lire-capture" "$sortie.png" > "$sortie.txt" 2>/dev/null; c=$?
  if [ "$c" -ne 0 ] || [ ! -s "$sortie.txt" ]; then
    ko "$nom" "lecture de la capture : code $c, $(wc -l < "$sortie.txt" | tr -d ' ') lignes"
    continue
  fi
  while IFS= read -r ligne; do
    case "$ligne" in "ok "*) ok "$nom" "texte lu : ${ligne#ok }" ;; "ko "*) ko "$nom" "texte absent : ${ligne#ko }" ;; esac
  done < <(chercher "$sortie.txt" "$(attendus "$nom")" present)
  while IFS= read -r ligne; do
    case "$ligne" in "ok "*) ok "$nom" "témoin négatif, absent : ${ligne#ok }" ;; "ko "*) ko "$nom" "texte d'un autre état présent : ${ligne#ko }" ;; esac
  done < <(chercher "$sortie.txt" "$(refuses "$nom")" absent)
done

echo "== bilan : $echecs échec(s) ; captures dans $dossier"
[ "$echecs" -eq 0 ]
