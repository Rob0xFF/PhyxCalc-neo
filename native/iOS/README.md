# PhyxCalc neo für iPhone und iPad

Ein gemeinsames Xcode-Target baut die App für beide Geräteklassen ab iOS bzw. iPadOS 26. Die mobilen Ansichten verwenden SwiftUI und UIKit. Rechenkern und LaTeX-Formatierung werden mit der [Mac-App](../README.md) geteilt.

## Voraussetzungen

Für die folgenden Befehle werden Apple Silicon, vollständiges Xcode mit dem iOS-SDK ab Version 26, Python 3 und die Boost-Header benötigt. Für die Oberflächentests installiere in Xcode eine passende Simulatorlaufzeit. Führe alle Befehle im Projektstamm aus.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export BOOST_INCLUDEPATH=/opt/homebrew/opt/boost/include
python3 native/iOS/generate-project.py --check
python3 native/iOS/build-ios.py --preflight
open "native/iOS/Project/PhyxCalc neo.xcodeproj"
```

Wähle das Scheme **PhyxCalc neo** sowie einen iPhone- oder iPad-Simulator. Mit **Product → Run** startest du die App, mit **Product → Test** die Tests.

## Bauen und testen im Terminal

```sh
python3 native/iOS/build-ios.py --sdk iphonesimulator --configuration Release
python3 native/iOS/build-ios.py --sdk iphonesimulator --configuration Release --action test
python3 native/iOS/build-ios.py --sdk iphoneos --configuration Release --unsigned
```

Zum gezielten Test auf dem iPad oder einem bestimmten iPhone listet `xcrun simctl list devices available` die eingerichteten Simulatoren auf. Ergänze beim Testbefehl `--destination 'platform=iOS Simulator,id=UDID'` mit der passenden Kennung. Das Skript aktiviert die Testunterstützung auch im Release-Modus.

Die Buildprodukte liegen standardmäßig in `native/iOS/build/`. Ein unsignierter Gerätebuild dient der Prüfung der Kompilierung und des Linkens. Er lässt sich so auf keinem Gerät starten.

## Eigene Einstellungen

In [BuildSettings/Local.xcconfig.example](BuildSettings/Local.xcconfig.example) sind die Optionen für Team, Bundle-ID und abweichende Headerpfade beschrieben. Für einen Gerätetest kopiere die Vorlage nach `native/iOS/BuildSettings/Local.xcconfig` und trage dort dein eigenes Team und deine eigene Bundle-ID ein. Die lokale Datei bleibt aus Git und dem Quellpaket ausgeschlossen. Das Projekt und die Versionsdatei für Xcode werden von `generate-project.py` erzeugt.

Die Compilerprobe prüft auch die ICU-C-API im jeweiligen SDK. Bei Bedarf verweist `--icu-include` auf einen zusätzlichen Ordner mit den passenden `unicode/`-Headern. Qt, Qwt und Boost-Laufzeitbibliotheken werden für die App nicht benötigt.

## Gemeinsames Modell unter macOS testen

```sh
python3 native/Tests/check.py
python3 native/iOS/Tests/run-host-tests.py \
  --engine-library native/build/check/libPhyxNativeEngine.a \
  --build-dir native/iOS/build/host --plot-checks
```

Die Modelltests unter macOS ergänzen die Tests im Simulator und auf echten Geräten.
