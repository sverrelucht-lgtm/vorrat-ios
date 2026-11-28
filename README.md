# Vorrat für iOS

Native SwiftUI-App für iOS 17 und neuer. Sie enthält einen AVFoundation-Barcode-Scanner, Produktsuche über Open Food Facts, lokale Vorratsspeicherung und optionalen HTTPS-Abgleich mit dem eigenen Vorrat-Server.

Der **Speisekammer-Displaymodus** öffnet einen großflächigen Scanner und hält das Display an, solange die App im Vordergrund geöffnet ist. Nach einem bekannten Barcode kann ein Stück hinzugefügt oder entnommen werden; beim letzten Stück wird das Produkt aus dem Vorrat entfernt. Neue oder unbekannte Produkte lassen sich dort ebenfalls eintragen. Zum Beenden oben rechts auf **×** tippen.

Manuell korrigierte Produktnamen und Kategorien werden als Barcode-Zuordnung gemerkt. Pro Produkt kannst du Packungsinhalt/Einheit, Lagerort (standardmäßig Speisekammer), Mindestbestand, automatische Aufnahme in die Home-Assistant-Einkaufsliste sowie die optionale Bestandsauffüllung beim Abhaken festlegen. Haltbarkeitsdaten werden mit dem Vorrat-Server geteilt; das iPhone kann am Vortag eine lokale Mitteilung anzeigen. Die Liste zeigt außerdem den letzten Änderungszeitpunkt. Geöffnete Apps mit derselben Server-Adresse gleichen Änderungen alle 30 Sekunden ab.

## Mit Xcode starten

1. `Vorrat.xcodeproj` öffnen.
2. Ein angeschlossenes iPhone oder einen iOS-Simulator als Run Destination wählen.
3. Für ein echtes iPhone unter **Signing & Capabilities** automatisch verwaltete Signierung aktivieren und das eigene Personal Team auswählen.
4. **Run** drücken. Für den Kameratest ein echtes iPhone verwenden und der App Kamerazugriff erlauben.

## Cloud konfigurieren

In der App das Wolkensymbol öffnen und die HTTPS-Adresse des eigenen Vorrat-Servers sowie den Bearer-Zugriffsschlüssel eintragen. Der Schlüssel wird im iOS-Schlüsselbund gespeichert. Es sind keine Zugangsdaten im Quellcode hinterlegt.

## Produktdaten

Der Barcode wird an die Open-Food-Facts-API geschickt. Ist ein Produkt dort nicht vorhanden oder die API nicht erreichbar, kann der Name manuell eingetragen werden.

## Datenschutz

Die Liste liegt zunächst lokal auf dem Gerät. Wenn der Server eingerichtet ist, wird sie per HTTPS synchronisiert. Für die Produktsuche wird der Barcode an Open Food Facts übertragen; Name und Vorratsmenge werden dabei nicht mitgesendet.
