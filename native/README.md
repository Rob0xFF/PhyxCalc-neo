# PhyxCalc neo für macOS

Die App läuft auf Apple Silicon ab macOS 26. Sie verwendet Swift, AppKit, WebKit und den [gemeinsamen C++-Kern](Engine/README.md). Die iPhone- und iPad-App hat eine [eigene Bauanleitung](iOS/README.md).

## Lokaler Build

Im Projektstamm mit vollständigem Xcode ab Version 26 und Python 3 ausführen. Die Boost-Header müssen unter `$BOOST_INCLUDEPATH/boost` liegen. Die folgenden Werte passen zu den üblichen Installationspfaden auf Apple Silicon.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export BOOST_INCLUDEPATH=/opt/homebrew/opt/boost/include
python3 native/build-native.py
```

Die Ausgabe liegt unter `native/dist/`. Das Skript kontrolliert die erzeugten Quellen, baut den C++-Kern und die Swift-Oberfläche, legt die Hilfe und die Lizenztexte bei und führt einen Starttest mit eigenen Testeinstellungen aus. Die Signatur ist für lokale Tests gedacht. Es erfolgt keine Übertragung an Apple.

Die folgenden Befehle prüfen das App-Paket und starten die Oberflächentests. Die Tests öffnen Fenster. Ihre Einstellungen und Bildschirmaufnahmen werden getrennt von deinen Dokumenten gespeichert.

```sh
VERSION=$(cat native/version.txt)
APP="native/dist/PhyxCalc neo $VERSION.app"
python3 native/Tests/final_audit.py "$APP" --zip "native/dist/PhyxCalc-neo-macOS-$VERSION.zip"
PHYX_NATIVE_DATA_DIR="$PWD/native/build/qa-data" \
PHYX_NATIVE_QA_DIR="$PWD/native/build/qa-screens" \
"$APP/Contents/MacOS/PhyxCalcNeo" --ui-check
```

Für einen frischen Build können `--build-dir` und `--output-dir` auf zwei neue, leere Verzeichnisse zeigen. Die Quellpakete enthalten nur die in [source-files.txt](source-files.txt) aufgeführten Dateien. Wie man diese Liste nach einer Änderung aktualisiert, steht in [CONTRIBUTING.md](../CONTRIBUTING.md).

## Nur den Rechenkern testen

```sh
python3 native/Tests/check.py
native/build/check/native_engine_cli 'strecke=120km' 'dauer=1,5h' 'strecke/dauer->km/h'
```

Die Kommandozeile liefert je Eingabe einen JSON-Datensatz. Dezimalwerte werden als Zeichenketten übertragen. Damit bleiben auch Zahlen oberhalb der Genauigkeit von `Double` erhalten.
