#!/bin/bash
# Construit Jalons pour l'iPhone, signé, et l'installe sur le premier iPhone physique joignable.
# Calqué sur le script de l'essai témoin. Usage : iPhone/construire.sh [--development] [--sans-installer]
#   --development    environnement iCloud Development au lieu de Production (droits générés relus)
#   --sans-installer compile seulement
# Garde-fous : pas d'app sans icône ; l'identité de signature, l'équipe et l'appareil ne sont jamais affichés.
set -euo pipefail
cd "$(dirname "$0")"

environnement=Production
installer=oui
for argument in "$@"; do
  case "$argument" in
    --development) environnement=Development ;;
    --sans-installer) installer=non ;;
    *) echo "option inconnue : $argument" >&2; exit 2 ;;
  esac
done

[ -s ../Ressources/AppIcon.icon/Assets/jalon.png ] && [ -s ../Ressources/AppIcon.icon/icon.json ] \
  || { echo "icône absente : ../Ressources/AppIcon.icon" >&2; exit 1; }
/usr/bin/grep -qE '^DEVELOPMENT_TEAM *= *[A-Z0-9]{10}' Config/Local.xcconfig 2>/dev/null \
  || { echo "Config/Local.xcconfig : DEVELOPMENT_TEAM manquant (voir Config/Signing.xcconfig)" >&2; exit 1; }
equipe=$(sed -nE 's/^DEVELOPMENT_TEAM *= *([A-Z0-9]{10}).*/\1/p' Config/Local.xcconfig)
masquer() { sed -E "s/$equipe/<equipe>/g; s/(Apple Development|iPhone Developer|Developer ID Application): [^\"(]*/\1: <titulaire> /g" | "$HOME/.claude/outils/masquer"; }

appareil=""
if [ "$installer" = oui ]; then
  json=$(mktemp); trap 'rm -f "$json"' EXIT
  xcrun devicectl list devices --json-output "$json" >/dev/null 2>&1
  appareil=$(/usr/bin/python3 -I - "$json" <<'PY'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    p = d.get("hardwareProperties", {})
    if p.get("reality") == "physical" and p.get("deviceType") == "iPhone" \
            and d.get("connectionProperties", {}).get("tunnelState") != "unavailable":
        print(p["udid"]); break
PY
)
  [ -n "$appareil" ] || { echo "aucun iPhone physique joignable" >&2; exit 1; }
fi

echo "== xcodegen (iCloud : $environnement)"
JALONS_ENVIRONNEMENT_CLOUDKIT="$environnement" xcodegen --quiet
for droits in Jalons/Jalons.entitlements Widgets/JalonsWidgets.entitlements Notifications/JalonsNotifications.entitlements; do
  lu=$(/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.icloud-container-environment' "$droits" 2>/dev/null || true)
  [ "$lu" = "$environnement" ] \
    || { echo "droits générés ($droits) : environnement iCloud « $lu » au lieu de « $environnement »" >&2; exit 1; }
done

version=$(date +%Y%m%d%H%M%S)
echo "== compilation $version (journal complet : iPhone/build/xcodebuild.log)"
mkdir -p build
set +e
xcodebuild -project JalonsiPhone.xcodeproj -scheme JalonsiPhone -configuration Debug -destination "generic/platform=iOS" \
  -derivedDataPath build -allowProvisioningUpdates CURRENT_PROJECT_VERSION="$version" build \
  > build/xcodebuild.log 2>&1
code=$?
set -e
/usr/bin/grep -E 'error:|warning:|\*\* BUILD|Provisioning|provisioning' build/xcodebuild.log \
  | /usr/bin/grep -v 'appintentsmetadataprocessor' | masquer || true
[ "$code" -eq 0 ] || { echo "compilation échouée (code $code)" >&2; exit "$code"; }
[ -n "$appareil" ] || exit 0

app="build/Build/Products/Debug-iphoneos/JalonsiPhone.app"
echo "== installation sur l'iPhone"
set +e
xcrun devicectl device install app --device "$appareil" "$app" > build/installation.log 2>&1
code=$?
set -e
/usr/bin/grep -E 'App installed|error|Error' build/installation.log | masquer || true
[ "$code" -eq 0 ] || { echo "installation échouée (code $code)" >&2; exit "$code"; }

apps=$(mktemp)
xcrun devicectl device info apps --device "$appareil" --json-output "$apps" >/dev/null 2>&1 || true
installee=$(/usr/bin/python3 -I - "$apps" <<'PY'
import json, sys
try:
    for a in json.load(open(sys.argv[1]))["result"]["apps"]:
        if a.get("bundleIdentifier") == "io.github.djoko-cli.jalons.iphone":
            print(a.get("bundleVersion", "inconnue")); break
except Exception:
    pass
PY
)
rm -f "$apps"
echo "numéro de compilation installé : ${installee:-introuvable} (attendu : $version)"
[ "${installee:-}" = "$version" ] || { echo "le numéro installé n'est pas celui qui vient d'être compilé" >&2; exit 1; }
echo "FIN : ouvrir « Jalons » depuis son icône sur l'iPhone"
