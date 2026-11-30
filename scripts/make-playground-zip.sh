#!/bin/sh
# Packt die Swift-Playgrounds-App als ZIP, z. B. zum Übertragen aufs iPad.
# Ergebnis: build/Vorrat.swiftpm.zip
set -e
cd "$(dirname "$0")/.."
sh scripts/sync-sources.sh
mkdir -p build
rm -f build/Vorrat.swiftpm.zip
(cd Playgrounds && zip -qr ../build/Vorrat.swiftpm.zip Vorrat.swiftpm -x '*.DS_Store')
echo "Fertig: build/Vorrat.swiftpm.zip"
