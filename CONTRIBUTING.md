# Mitwirken

Bei einem Rechenfehler helfen ein möglichst kleines Textdokument, das erwartete Ergebnis, die tatsächliche Ausgabe, die App-Version und die Plattform. Bitte ersetze private Werte und Dateinamen durch Beispieldaten. Bei mehrzeiligen Rechnungen sind Reihenfolge, Leerzeichen und Leerzeilen wichtig.

## Änderungen testen

1. Bearbeite den C++-Kern im Projektstamm oder die Regeln in `settings/`. `native/Engine/Core/` wird erzeugt.
2. Erzeuge geänderte Dateien mit `python3 native/Engine/generate_core.py`. Bei Änderungen am mobilen Projekt folgt `python3 native/iOS/generate-project.py`.
3. Ergänze für jeden Rechenfehler einen Test mit unabhängig bestimmtem Erwartungswert. Nutze für die historische Eingabesprache die [Vergleiche mit PhyxCalc 2.5.3](docs/Kompatibilitaet.md). Ein Vergleich der beiden C++-Builds allein kann einen gemeinsamen Fehler übersehen.
4. Führe `python3 native/Tests/check.py` aus und prüfe die betroffene Oberfläche auf [macOS](native/README.md) oder im [Simulator](native/iOS/README.md). Bei geänderter Boost-Version oder anderem SDK einen neuen Build-Ordner verwenden.
5. Prüfe, dass die Änderungen unter GPL-3.0-or-later weitergegeben werden dürfen und die bisherigen Urheberhinweise erhalten bleiben.

## Quellpaket erstellen

Beide Plattformversionen stehen in `native/version.txt` und `native/iOS/version.txt`. Bei einer Änderung beide angleichen, das mobile Projekt neu erzeugen und das [Änderungsprotokoll](CHANGELOG.md) ergänzen.

Nach dem Hinzufügen oder Entfernen von Dateien zunächst die gewünschten Pfade gezielt mit Git vormerken. Prüfe die Liste vor dem Aktualisieren von `native/source-files.txt`. Die Liste enthält nur die Dateinamen. Das Paket liest die aktuellen Dateiinhalte aus dem Arbeitsverzeichnis. Für einen Release den geprüften Commit mit sauberem Arbeitsverzeichnis verwenden.

```sh
git diff --cached --name-status
python3 native/package-source.py --refresh
git add native/source-files.txt
python3 native/package-source.py --check
python3 native/package-source.py
```

Außerhalb eines Git-Repositorys funktioniert der Paketbau mit der ausgelieferten Liste. Die Ausgabe liegt in `native/dist/`. Vor jeder Freigabe den Testlauf aus dem frisch entpackten ZIP wiederholen. Keine Signierdaten, privaten Dokumente, Buildprodukte oder historischen Quellarchive mitliefern.
