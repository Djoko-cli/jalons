#!/bin/bash
# Génère le projet (environnement iCloud : Production), contrôle les droits générés, puis compile l'app pour le
# simulateur, sans signature. Journal complet : iPhone/build/verifier.log. Code de sortie : celui de la compilation,
# ou 1 si les droits générés ne portent pas Production.
set -u
cd "$(dirname "$0")" || exit 1

JALONS_ENVIRONNEMENT_CLOUDKIT=Production xcodegen --quiet; c=$?
[ "$c" -eq 0 ] || { echo "xcodegen : code $c" >&2; exit "$c"; }

for droits in Jalons/Jalons.entitlements Widgets/JalonsWidgets.entitlements Notifications/JalonsNotifications.entitlements; do
  environnement=$(/usr/libexec/PlistBuddy -c 'Print :com.apple.developer.icloud-container-environment' "$droits" 2>/dev/null)
  [ "$environnement" = "Production" ] \
    || { echo "droits générés ($droits) : environnement iCloud « $environnement » au lieu de « Production »" >&2; exit 1; }
done

mkdir -p build
xcodebuild -project JalonsiPhone.xcodeproj -scheme JalonsiPhone -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build > build/verifier.log 2>&1
c=$?
/usr/bin/grep -E 'error:|\*\* BUILD' build/verifier.log | "$HOME/.claude/outils/masquer"
echo "compilation : code $c (journal : iPhone/build/verifier.log)"
exit "$c"
