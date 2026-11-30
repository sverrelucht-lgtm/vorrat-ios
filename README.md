# Vorrat für iOS

Native SwiftUI-App für iOS 17 und neuer. Sie enthält einen AVFoundation-Barcode-Scanner, Produktsuche über Open Food Facts, lokale Vorratsspeicherung und optionalen HTTPS-Abgleich mit dem eigenen Vorrat-Server.

Der **Speisekammer-Displaymodus** öffnet einen großflächigen Scanner und hält das Display an, solange die App im Vordergrund geöffnet ist. Nach einem bekannten Barcode kann ein Stück hinzugefügt oder entnommen werden; beim letzten Stück wird das Produkt aus dem Vorrat entfernt. Neue oder unbekannte Produkte lassen sich dort ebenfalls eintragen. Zum Beenden oben rechts auf **×** tippen.

Manuell korrigierte Produktnamen und Kategorien werden als Barcode-Zuordnung gemerkt. Pro Produkt kannst du Packungsinhalt/Einheit, Lagerort (standardmäßig Speisekammer), Mindestbestand, automatische Aufnahme in die Home-Assistant-Einkaufsliste sowie die optionale Bestandsauffüllung beim Abhaken festlegen. Haltbarkeitsdaten werden mit dem Vorrat-Server geteilt; das iPhone kann am Vortag eine lokale Mitteilung anzeigen. Die Liste zeigt außerdem den letzten Änderungszeitpunkt. Geöffnete Apps mit derselben Server-Adresse gleichen Änderungen alle 30 Sekunden ab.

Die App läuft auf iPhone und iPad (Hoch- und Querformat, Bildschirm- und externe Tastatur mit Tastenkürzeln). Der Vorrat wird als Datei im Documents-Ordner der App gespeichert und kann zusätzlich als JSON-Datei gesichert und wiederhergestellt werden.

## Ordnerstruktur

```
vorrat-ios/
├── Vorrat/                    Swift-Quellcode (einzige Quelle) und Info.plist
├── Vorrat.xcodeproj/          Xcode-Projekt
├── Playgrounds/
│   └── Vorrat.swiftpm/        Swift-Playgrounds-App für das iPad
├── xtool/                     Build ohne Xcode (xtool, z. B. unter Linux)
└── scripts/
    ├── sync-sources.sh        kopiert Vorrat/*.swift nach Playgrounds/ und xtool/
    └── make-playground-zip.sh packt die Playgrounds-App als ZIP für das iPad
```

Den Swift-Code änderst du nur in `Vorrat/`. Danach `sh scripts/sync-sources.sh` ausführen, damit Playgrounds und xtool denselben Stand bekommen. Wird eine neue Swift-Datei angelegt, muss sie außerdem im Xcode-Projekt hinzugefügt werden.

## Mit Xcode starten

1. `Vorrat.xcodeproj` öffnen.
2. Ein angeschlossenes iPhone oder iPad oder einen Simulator als Run Destination wählen.
3. Für ein echtes Gerät unter **Signing & Capabilities** automatisch verwaltete Signierung aktivieren und das eigene Personal Team auswählen.
4. **Run** drücken. Für den Kameratest ein echtes Gerät verwenden und der App Kamerazugriff erlauben.

## Mit Swift Playgrounds auf dem iPad

1. `sh scripts/make-playground-zip.sh` ausführen (oder `Playgrounds/Vorrat.swiftpm` direkt verwenden) und den Ordner `Vorrat.swiftpm` aufs iPad bringen, zum Beispiel per Dateien-App.
2. Den Ordner in Swift Playgrounds öffnen und die App starten.
3. In den App-Einstellungen von Playgrounds die **Kamera** als Fähigkeit hinzufügen und einen Text für die Berechtigung eintragen. Ohne diesen Eintrag stürzt der Barcode-Scanner ab. Die Kamera-Berechtigung lässt sich nicht in der `Package.swift` setzen, deshalb ist sie dort nicht eingetragen.
4. Immer dasselbe Projekt weiterverwenden. Jede neu importierte Kopie hat einen eigenen, leeren Datenspeicher.

## Mit xtool bauen

Das Verzeichnis `xtool/` enthält die Konfiguration für den Build ohne Xcode. Vor jedem Build `sh scripts/sync-sources.sh` ausführen.

## Sicherung

Unter der Vorratsliste sichert **Als Datei sichern** den Vorrat und die Barcode-Zuordnungen als JSON. **Aus Datei laden** ersetzt den aktuellen Vorrat durch eine solche Sicherung.

## Cloud konfigurieren

In der App das Wolkensymbol öffnen und die HTTPS-Adresse des eigenen Vorrat-Servers sowie den Bearer-Zugriffsschlüssel eintragen. Der Schlüssel wird im iOS-Schlüsselbund gespeichert. Es sind keine Zugangsdaten im Quellcode hinterlegt.

## Produktdaten

Der Barcode wird an die Open-Food-Facts-API geschickt. Ist ein Produkt dort nicht vorhanden oder die API nicht erreichbar, kann der Name manuell eingetragen werden.

## Datenschutz

Die Liste liegt zunächst lokal auf dem Gerät. Wenn der Server eingerichtet ist, wird sie per HTTPS synchronisiert. Für die Produktsuche wird der Barcode an Open Food Facts übertragen; Name und Vorratsmenge werden dabei nicht mitgesendet.
