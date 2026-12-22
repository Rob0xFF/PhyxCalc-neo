# Urheber und Komponenten

PhyxCalc neo 2.3.0 · Änderungen vom 22. Dezember 2026 · GPL-3.0-or-later

## PhyxCalc

- © 2010 Christian Schirm. Das [Originalprojekt](https://sites.google.com/site/xschirm/projekte/home) prägt die Bedienung, die Eingabesprache und die Einheitenrechnung.
- © 2011 Christian Schirm und Alexander Rössler. Alexander Rössler, heute Alexander Poss, entwickelte die [C++-Umsetzung](https://github.com/machinekoder/PhyxCalc). Die vorhandenen GPL-Hinweise in den übernommenen Dateien bleiben erhalten.
- © 2026 Rob0xFF. PhyxCalc neo enthält die nativen Oberflächen, die Anpassungen am Rechenkern, die neue Bruchumrechnung, Tests, Dokumentation und App-Symbole. Die Entwicklung erfolgte mit Unterstützung von Codex. Die Angaben zu den App-Symbolen liegen bei den [Grafikquellen](native/Resources/AppIcon/).

Ausgangspunkt der C++-Überarbeitung war [PhyxCalc, Stand 4e8641a](https://github.com/Rob0xFF/PhyxCalc/tree/4e8641afdf717db5cdde1dda030f157e2df2237b). Dies ist eine bearbeitete Fassung. Die Änderungen an Programm, Parser, Definitionen und Testumgebung sind im [Änderungsprotokoll](CHANGELOG.md) beschrieben.

Die Software darf gemäß der [GNU GPL Version 3](LICENSE) oder jeder späteren Version weitergegeben und geändert werden. Sie wird ohne Gewährleistung angeboten, auch ohne Zusicherung der Marktgängigkeit oder Eignung für einen bestimmten Zweck.

## Abhängigkeiten

| Bestandteil | Verwendung | Hinweise |
| --- | --- | --- |
| [Boost.Multiprecision](https://www.boost.org/libs/multiprecision/) und Boost.Math | Reelle und komplexe Zahlen, mathematische Funktionen | [Boost Software License 1.0](licenses/BSL-1.0.txt). Die Header werden lokal beim Bauen eingebunden. |
| Apple SDK, System-ICU und libc++ | Systembibliotheken für macOS, iOS und iPadOS | Über Xcode und das Betriebssystem bereitgestellt. |
| Qt 5 und Qwt | Optionaler Vergleich der C++-Quellen mit dem nativen Build | Die Vergleichsprogramme sind vom App-Build getrennt. Das Archiv enthält die projektspezifischen Testquellen. |
| PhyxCalc 2.5.3 und Free Pascal | Optionaler Vergleich mit der ursprünglichen Grammatik | Enthalten ist der Testadapter. Compiler und historische Pascal-Quellen müssen separat vorliegen. |

Die Lizenztexte für die Apps liegen unter [licenses](licenses/). Für die direkte Arbeit am Rechenkern sind die Quelldateien im Projektstamm und unter [settings](settings/) maßgeblich. Den erzeugten nativen Stand kann man mit dem mitgelieferten [Generator](native/Engine/generate_core.py) reproduzieren.
