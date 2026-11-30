#!/bin/sh
# Einzige Quelle für den Swift-Code ist Vorrat/.
# Dieses Skript kopiert die Dateien in die Playgrounds-App und in den xtool-Build,
# damit Xcode, Swift Playgrounds und xtool denselben Code bauen.
# Nach jeder Änderung in Vorrat/ ausführen:  sh scripts/sync-sources.sh
set -e
cd "$(dirname "$0")/.."

for target in Playgrounds/Vorrat.swiftpm xtool/Sources/Vorrat; do
  # Alte Swift-Dateien entfernen (die Package.swift der Playgrounds-App bleibt)
  find "$target" -maxdepth 1 -name '*.swift' ! -name 'Package.swift' -delete
  cp Vorrat/*.swift "$target"/
  echo "Swift-Dateien nach $target kopiert."
done
