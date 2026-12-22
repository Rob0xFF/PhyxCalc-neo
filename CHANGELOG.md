# Änderungen

## 2.3.0 · 22. Dezember 2026

Rob0xFF hat die C++-Fassung von PhyxCalc für Mac, iPhone und iPad weiterentwickelt. Dieser Quellstand vereint die bisher getrennt versionierten Builds für macOS 2.1.3 und iOS/iPadOS 2.2.3.

### Native Anwendungen

- AppKit auf dem Mac und eine gemeinsame SwiftUI- und UIKit-App für iPhone und iPad. Der C++-Kern benötigt zur Laufzeit nur Systembibliotheken.
- Moderne Ansicht mit Liquid Glass und klassische Texteingabe. Beide unterstützen Dunkelmodus, Deutsch und Englisch.
- Eigene Einheiten bleiben nach einem Neustart verfügbar. Diagramme, Dokumente, LaTeX-Export und App-Symbole sind auf die jeweiligen Plattformen abgestimmt.

### Änderungen am Rechenkern gegenüber den vorigen nativen Builds

- Die Bruchausgabe verwendet eine neue Kettenbruchberechnung. Das Zahlenformat im Rechenkern bleibt unverändert.
- Der Parser berücksichtigt Leerzeichen, die Bindung von Potenzen und Fakultäten sowie mehrdeutige Produkte und Kommas gemäß den überprüften Regeln aus PhyxCalc 2.5.3.
- Eine Zeile mit mehreren Anweisungen darf nur einen Ergebnisausdruck enthalten. Zuweisungen werden vor diesem Ausdruck ausgeführt.
- Temperaturen mit Offset werden beim Einlesen umgerechnet. Das verbessert insbesondere Differenzen und negative Temperaturen. Direkt an eine Einheit angehängte Exponenten müssen ganzzahlig sein.
- Eigene Funktionen werten Leerzeichen und Änderungen an den verfügbaren Namen erneut aus. Eine ungültige Referenz führt zu einer Fehlermeldung.
- Die Umkehrfunktionen von Sinus und Kosinus liefern im reellen Definitionsbereich reelle Werte. Sehr kleine Argumente und Imaginärteile bleiben in den überprüften Grenzfällen erhalten.

### Quellpaket

Gemeinsame Bauanleitungen, vollständige Lizenztexte, ein geprüftes Dateiverzeichnis und reproduzierbare [Vergleichstests](docs/Kompatibilitaet.md). Die neue Bruchroutine lässt sich anhand festgehaltener Ergebnisse prüfen. Für den Vergleich mit PhyxCalc 2.5.3 gibt es einen separaten Pascal-Adapter.
