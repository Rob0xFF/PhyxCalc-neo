<img src="native/Resources/AppIcon/PhyxCalcNeo-macOS-1024.png" alt="" width="96" align="right">

# PhyxCalc neo

**Rechnen mit Einheiten im Texteditor** für Mac, iPhone und iPad. Du kannst einen Wert ändern, das Dokument neu berechnen und den ganzen Rechenweg als Text speichern.

```text
strecke=120km
dauer=1,5h
strecke/dauer->km/h
=80km/h
```

Die ersten drei Zeilen sind Eingaben. Die letzte Zeile fügt der Rechner ein.

![PhyxCalc neo auf dem Mac mit einer Geschwindigkeitsrechnung und der Einheitenübersicht](docs/macOS.png)

## Was die App kann

- **Modern und Klassisch** verwenden dasselbe Dokument. In der klassischen Ansicht rechnest du direkt in den Textzeilen. In der modernen Ansicht bleibt das Eingabefeld unter dem Verlauf.
- Du kannst physikalische Größen umrechnen, eigene Einheiten speichern und mit Variablen, komplexen Zahlen und verschiedenen Zahlensystemen rechnen.
- Diagramme und LaTeX-Export helfen bei der Weiterverarbeitung. Die Oberfläche unterstützt Deutsch, Englisch und den Dunkelmodus.

Die [Eingabehilfe](native/Resources/doc_de.html) enthält Beispiele. Die [Hinweise zur Kompatibilität](docs/Kompatibilitaet.md) erklären unter anderem, wann ein Komma Dezimalzeichen oder Argumenttrenner ist.

## Selbst bauen

Version **2.3.0** verwendet einen gemeinsamen C++17-Rechenkern. Die Mac-App nutzt AppKit, die Universal-App SwiftUI und UIKit. Beide lassen sich ohne Qt und Qwt bauen.

Du benötigst einen Mac mit Apple Silicon, macOS 26 oder neuer, vollständiges Xcode mit den passenden SDKs ab Version 26, Python 3 und die Boost-Header. Der voreingestellte Pfad ist `/opt/homebrew/opt/boost/include`. Bei einem anderen Installationsort setze `BOOST_INCLUDEPATH`. Führe die Befehle im Projektverzeichnis aus.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
python3 native/Tests/check.py
python3 native/build-native.py
python3 native/iOS/build-ios.py --sdk iphonesimulator --configuration Release
```

- [Mac-App bauen und prüfen](native/README.md)
- [iPhone und iPad in Xcode öffnen und testen](native/iOS/README.md)
- [Rechenkern und Programmierschnittstelle](native/Engine/README.md)
- [Änderungen in 2.3.0](CHANGELOG.md) · [Mitwirken](CONTRIBUTING.md)

## Herkunft und Lizenz

PhyxCalc neo führt [Christian Schirms PhyxCalc](https://sites.google.com/site/xschirm/projekte/home) auf Basis der [C++-Umsetzung von Alexander Rössler](https://github.com/machinekoder/PhyxCalc) weiter. Rob0xFF hat das Projekt für macOS, iOS und iPadOS angepasst. Die [Änderungen vom 22. Dezember 2026](CHANGELOG.md) umfassen die nativen Anwendungen, den Rechenkern, die Bruchausgabe und die Tests.

Dieses Projekt steht unter der **GNU General Public License, Version 3 oder einer späteren Version deiner Wahl** (`GPL-3.0-or-later`). Du darfst es unter diesen Bedingungen weitergeben und ändern. Es wird ohne Gewährleistung bereitgestellt. Siehe [Lizenztext](LICENSE) und [Urheber- und Komponentenhinweise](NOTICE.md).
