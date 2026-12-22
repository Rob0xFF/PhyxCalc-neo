# Die Eingabesprache von PhyxCalc

Maßstab für die historische Syntax sind `CalcUnit.pas` und `EarleyParser.pas` aus [Christian Schirms PhyxCalc 2.5.3](https://sites.google.com/site/xschirm/projekte/home). Die Grammatik steht in `CalcUnit.pas` in der Tabelle `Rule`. `TInterpreter.get` zerlegt die Zeilen in Anweisungen. `TEarleyParser.getTree` wertet konkurrierende Lesarten aus.

## Beispiele zum Ausprobieren

| Eingabe | Verhalten |
| --- | --- |
| `1,5+2` | Ergibt `3,5`. Ein Punkt ist ebenfalls als Dezimalzeichen möglich. |
| `max(1,2)` | Vergleicht 1 und 2. |
| `max(1,5,2,25)` | Vergleicht 1,5 und 2,25. |
| `max(1,2,3)` | Zwei gleichwertige Lesarten, daher ein Fehler. |
| `max(1,3 ,2)` | Vergleicht 1,3 und 2. Diese Lesart kommt ohne implizite Multiplikation aus. |
| `12 34+5` | Ergibt 413. Ein Leerzeichen zwischen Zahlen steht für Multiplikation. |
| `2pi^2` | Ergibt zweimal das Quadrat von π. |
| `2^3^2` | Ergibt 64. Aufeinanderfolgende Potenzen werden von links nach rechts ausgewertet. |
| `2^3!` | Ergibt 40.320, also die Fakultät von 8. |
| `x=2;x;x=3` | Ergibt 3. Zuweisungen laufen vor der Berechnung des einen zulässigen Ergebnisses. |
| `1;2` | Für zwei Ergebnisse werden zwei Zeilen benötigt. |
| `a=2;b=3;ab=5;ab` | Ergibt 5. Für das Produkt der beiden Variablen schreibe `a b` oder `a*b`. |
| `2cm^2` und `(2cm)^2` | Ergeben 2 bzw. 4 Quadratzentimeter. |
| `sqrt4m²` | Mehrdeutig. `sqrt(4m²)` ergibt 2 Meter. |
| `2m^0.5` | Die Einheit verlangt einen ganzzahligen Exponenten. `(2m)^0.5` potenziert die gesamte Größe. |
| `-5°C->K` | Ergibt 268,15 Kelvin. Das Vorzeichen gilt für den Celsiuswert. |
| `10°C-5°C->K` | Ergibt 5 Kelvin. Beide Temperaturen werden vor der Subtraktion umgerechnet. |
| `zz@k=[2m]` | Definiert eine Einheit mit bevorzugtem Präfix. `1kzz->m` ergibt 2.000 Meter. `zz=` entfernt die Definition. |

Eine Rechenliste beginnt mit einem offenen Operator am Zeilenende. Gib die folgenden Zeilen ein und schließe die Liste mit einer Leerzeile ab. Die Summe ist 24.

```text
12+
4
3
5

```

Neo behält eigene Erweiterungen wie komplexe Zahlen, benutzerdefinierte Funktionen, Diagramme und Semikolons als eindeutige Argumenttrenner in Funktionsaufrufen. Die automatische Ausgabe folgt dem zuletzt gelesenen Dezimalzeichen einer Zahl. Eine explizite Ausgabevorgabe lässt die Eingabegrammatik unverändert. Ein Ausdruck, der eine Einheit mit gebrochenem Exponenten ausgibt, kann beim erneuten Eingeben Klammern um die Ausgangsgröße erfordern.

## Reproduzierbare Tests

Die [Standardprüfung](../native/Tests/check.py) benötigt weder Qt noch Pascal. Sie baut den Kern, kontrolliert die generierten Dateien und prüft Syntax, Dokumente, Einheiten, Zahlenformate, Umkehrfunktionen und die Bruchausgabe.

```sh
python3 native/Tests/check.py
```

Für die Bruchdarstellung erzeugt [fraction_vectors.cpp](../native/Tests/fraction_vectors.cpp) mit festem Startwert 108.465 Fälle für alle 21 Ausgabegenauigkeiten. Der Test vergleicht die vollständige Ausgabe mit dem vor der Neuimplementierung ermittelten SHA-256-Wert. Mit `--previous /Pfad/libPhyxNativeEngine.a` kann die Standardprüfung zusätzlich die einzelnen Zähler und Nenner direkt mit einer früheren Bibliothek vergleichen. Die Bruchdarstellung ist vom intern weiterverwendeten Wert getrennt.

### Vergleich mit den Pascal-Quellen

Das separat erhältliche Archiv `Source_Phyxcalc2.5.3.zip` hat in der geprüften Fassung den SHA-256-Wert `8bf058872db826f7e0671d959099330aac89d0e5e2e7a06b9f50d39bb90dceb1`. Die Dateien `CalcUnit.pas` und `EarleyParser.pas` unverändert in ihrer ursprünglichen Windows-1252-Kodierung in einem eigenen Ordner ablegen. Mit Free Pascal im Delphi-Modus lässt sich dort der [Adapter](../native/Tests/delphi_probe.pas) kompilieren.

```sh
PASCAL=/Pfad/zum/entpackten/Ordner
cp native/Tests/delphi_probe.pas "$PASCAL/"
(cd "$PASCAL" && fpc -Mdelphi -FcCP1252 -B delphi_probe.pas)
python3 native/Tests/check.py --pascal-probe "$PASCAL/delphi_probe"
```

Das Archiv enthält keine historische `phyxcalc.def`. Der [Vergleich](../native/Tests/compare_pascal.py) richtet im Pascal-Programm eine dokumentierte Auswahl der in Neo verwendeten Einheiten ein. Er vergleicht die Annahme bzw. Ablehnung eines Ausdrucks und bei gültigen Rechnungen den reellen Zahlenwert. Für unkonvertierte Größen wird auch der Wert in Basiseinheiten berücksichtigt. Die Toleranz beträgt das Maximum aus `1e-14` absolut und `1e-12` relativ, weil das Pascal-Programm eine formatierte Zahl zurückgibt. Die [festen Testfälle](../native/Tests/delphi_syntax.py) prüfen zusätzlich ausgewählte Einheiten und Dokumentausgaben. Die Vergleiche decken weder alle möglichen Ausdrücke noch alle Fehlertexte ab.

### Befund für 2.3.0

Free Pascal 3.2.4 auf Apple Silicon verwendet hier acht Byte für `Extended`. Neo verwendet 64 **Mantissenbits** und einen erweiterten Exponentenbereich. Das Verhalten bei schrittweisem x87-Unterlauf wird nicht emuliert. Die Windows-Originalanwendung ist in diesem Test nicht ausgeführt worden.

- Von 4.862 Vergleichen stimmen 4.851 nach den obigen Kriterien überein.
- In acht Ausdrücken mit `log2(8)!` liegt das Ergebnis von `log2(8)` in Free Pascal knapp unter 3. Der Pascal-Interpreter lehnt die Fakultät ab. Neo berechnet `3! = 6`. Die acht vollständigen Ausdrücke werden gegen feste mathematische Sollwerte geprüft.
- Für `arcsin(2m)`, `arccos(2m)` und `arctanh(2m)` tritt im Pascal-Lauf ein Speicherzugriffsfehler auf. Der Test prüft stattdessen ausdrücklich, dass Neo die dimensionsbehafteten Argumente ablehnt.
- Die übrigen Vergleiche zwischen der Qt-Testumgebung und der nativen Anwendung prüfen die technische Portierung desselben C++-Codes. Für die historische Syntax sind sie keine unabhängige Referenz.

### Optionaler Vergleich der C++-Builds

Die Projekte [calculator_cli.pro](../tests/calculator_cli.pro) und [document_oracle.pro](../native/Tests/document_oracle.pro) lassen sich mit Qt 5 und qmake in getrennten Build-Verzeichnissen erstellen. Für den Dokumentvergleich wird zusätzlich Qwt für Qt 5 benötigt. Bei einem abweichenden Installationsort kann qmake den Parameter `QWT_PREFIX=/Pfad/zu/qwt` erhalten. Die App-Builds bleiben davon unabhängig.

```sh
python3 native/Tests/parity.py --native native/build/check/native_engine_cli \
  --oracle /Pfad/zu/calculator_cli --document-oracle /Pfad/zu/document_oracle
```
