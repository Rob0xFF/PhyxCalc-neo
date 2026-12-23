<img src="native/Resources/AppIcon/PhyxCalcNeo-macOS-1024.png" alt="" width="92" align="right">

**Deutsch** · [English](README_EN.md)

# PhyxCalc neo

PhyxCalc neo basiert auf [Christian Schirms Originalprojekt PhyxCalc](https://sites.google.com/site/xschirm/projekte/home) und der [C++-Umsetzung von Alexander Rössler](https://github.com/machinekoder/PhyxCalc).

Mit diesem wissenschaftlichen Taschenrechner für **Mac, iPhone und iPad** schreibst du deine Rechnung wie eine Notiz. Die Einheiten stehen direkt hinter den Zahlen. Beim Speichern bleiben Formeln, Zwischenergebnisse und Kommentare zusammen in einer Textdatei.

Gib `2,4m+35cm->cm` ein und wähle **Berechnen**. PhyxCalc addiert Meter und Zentimeter und zeigt **275 cm** an. Mit `->` bestimmst du die Einheit des Ergebnisses. Schreibst du am Ende `->m`, bekommst du **2,75 m**.

## Wie lange dauert es, ein Aquarium zu füllen?

Das Becken ist innen 80 cm lang und 35 cm breit. Das Wasser soll 40 cm hoch stehen. Aus dem Schlauch kommen 8 Liter pro Minute. Kopiere die folgenden Zeilen in das Eingabefeld und wähle **Berechnen**. Das kleine `l` steht für Liter.

```text
flaeche=80cm*35cm
hoehe=40cm
volumen=flaeche*hoehe
volumen->l
zufluss=8l/min
volumen/zufluss->min
```

Ins Becken passen **112 Liter**. Das Füllen dauert **14 Minuten**. Mit `=` gibst du einem Wert einen Namen. Willst du ein Viertel des Wassers wechseln, rechne einfach mit `volumen/4->l` weiter. Das ergibt **28 Liter**.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/macOS-dunkel.png">
  <img src="docs/macOS.png" alt="Moderne Mac-Ansicht mit den Ergebnissen 112 Liter und 14 Minuten. Rechts stehen Fläche, Höhe, Volumen und Zufluss." width="888">
</picture>

In der **modernen Ansicht** bleibt das Eingabefeld unter dem Verlauf. Mit **Übernehmen** holst du eine frühere Eingabe zurück. In der **Übersicht** findest du deine Variablen und kannst nach Einheiten, Konstanten und Funktionen suchen.

## Am Mac und unterwegs weiterrechnen

Am Mac wechselst du unter **Ansicht** zwischen **Modern** und **Klassisch**, auf iPhone und iPad über **…** oben rechts. Beide Ansichten zeigen dasselbe Dokument. Du kannst es als `.txt` sichern und auf einem anderen Gerät öffnen.

<p align="center">
  <a href="docs/Classic.png"><img src="docs/Classic.png" width="536" alt="Classic-Modus am Mac mit Kommentaren und blauen Ergebnissen für den Wasserwechsel"></a>
  <a href="docs/iPhone.png"><img src="docs/iPhone.png" width="207" alt="iPhone im Dunkelmodus mit dem Durchschnittstempo einer Radtour ohne und mit Pause"></a>
</p>

**Im Classic-Modus** bearbeitest du die Rechnung direkt im Text. Lade [Wasserwechsel.txt](docs/beispiele/Wasserwechsel.txt) herunter und öffne die Datei in PhyxCalc. Ändere `hoehe=40cm` in `hoehe=30cm` und wähle **Alles neu berechnen**. Jetzt sind es **84 Liter** und **10,5 Minuten**. Zeilen mit `//` sind deine Notizen. Die blauen Ergebniszeilen fügt die App ein.

**Auf dem iPhone** siehst du die Rechnung aus [Radtour.txt](docs/beispiele/Radtour.txt). Für 36 km brauchst du 1,5 Stunden. Das sind im Schnitt **24 km/h**. Zählst du eine halbe Stunde Pause mit, sind es **18 km/h**. Wie lange wärst du bei 20 km/h ohne Pause unterwegs? Gib im selben Dokument `strecke/(20km/h)->min` ein. Das ergibt **108 Minuten**.

## Weitere Beispiele zum Ausprobieren

Jede Zeile funktioniert für sich. Schreibe die Einheit direkt an die Zahl, etwa `12V`. Mit `*` multiplizierst du, mit `/` dividierst du und mit `sqrt(...)` ziehst du die Quadratwurzel. Bei der Eingabe kannst du Komma oder Punkt verwenden. Die Tabelle zeigt die Ergebnisse mit **Einstellungen → Dezimalzeichen → Komma**.

| Eingabe | Ergebnis |
| --- | --- |
| `72km/h*2s->m` | Bei 72 km/h legst du in zwei Sekunden **40 m** zurück. |
| `6*250ml->l` | In sechs Gläser à 250 ml passen **1,5 l**. |
| `3m*80cm->m²` | Die Tischplatte hat eine Fläche von **2,4 m²**. |
| `sqrt((3m)^2+(4m)^2)` | In einem 3 m × 4 m großen Zimmer misst die Diagonale **5 m**. |
| `4m*sin(30°)->m` | Eine 4 m lange Rampe überwindet bei 30° Neigung **2 m** Höhe. |
| `12V/600Ω->mA` | Bei 12 V fließen durch einen Widerstand von 600 Ω **20 mA**. |
| `60W*5h->kWh` | Eine 60-W-Lampe verbraucht in fünf Stunden **0,3 kWh**. |
| `4,7kΩ*10µF->ms` | Das RC-Glied hat eine Zeitkonstante von **47 ms**. |
| `20°C->°F` | 20 °C entsprechen **68 °F**. |
| `1200mm/25mm` | Ein Teleskop mit 1200 mm Brennweite vergrößert mit einem 25-mm-Okular **48-fach**. |
| `abs(3+4i)` | Die komplexe Zahl 3 + 4i hat den Betrag **5**. |
| `FF_h` | Die Hexadezimalzahl FF entspricht der Dezimalzahl **255**. |

PhyxCalc prüft auch die Einheiten. Bei `1m+1s` meldet die App einen Fehler, weil sich eine Länge und eine Zeit nicht addieren lassen.

### Eine eigene Einheit verwenden

Wenn du häufig mit 0,75-Liter-Flaschen rechnest, kannst du die Flasche selbst als Einheit definieren.

```text
flasche=[0,75l]
6flasche->l
12flasche->l
```

Sechs Flaschen enthalten **4,5 Liter**, zwölf enthalten **9 Liter**. Diese Definition gilt im aktuellen Dokument. Für eine dauerhafte Einheit öffnest du in einem neuen Dokument **Eigene Einheiten** und trägst als Symbol `flasche` und als Wert `0,75l` ein. Die Einheit bleibt auch nach einem Neustart verfügbar.

### Eine Formel als Kurve zeichnen

Wie verändert sich die Bewegungsenergie, wenn du doppelt so schnell Rad fährst? Fahrrad und Fahrer wiegen zusammen 80 kg. Die erste Zeile definiert eine Funktion, die du mit verschiedenen Geschwindigkeiten aufrufen kannst.

```text
energie(masse;tempo)=masse*tempo^2/2
energie(80kg;18km/h)->J
energie(80kg;36km/h)->J
```

Bei **18 km/h** sind es **1.000 Joule**, bei **36 km/h** schon **4.000 Joule**. Die Geschwindigkeit geht zum Quadrat in die Formel ein. Verdoppelst du sie, vervierfacht sich die Energie.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/Diagramm-dunkel.png">
  <img src="docs/Diagramm.png" alt="Die Kurve steigt von 0 bis 36 km/h auf 4.000 Joule. Der orange Punkt markiert 1.000 Joule bei 18 km/h." width="792">
</picture>

Öffne [Bewegungsenergie.txt](docs/beispiele/Bewegungsenergie.txt) und wähle am Mac **Berechnung → Diagramm** oder auf iPhone und iPad **… → Diagramme**. Die letzte Zeile der Datei berechnet die Kurve in Schritten von 1 km/h. Titel, Achsen und Markierungen kannst du im Diagramm anpassen.

Für einen Bericht kannst du den Rechenweg über **LaTeX exportieren** als Formeln kopieren oder als vollständiges Dokument speichern.

<details>
<summary><strong>Tipps für die Eingabe</strong></summary>

- Am Mac fügt **Umschalt + Enter** eine neue Zeile ein. **Enter** berechnet die Eingabe. Auf iPhone und iPad gibt es dafür die Taste **↩** und die Schaltfläche **Berechnen**.
- Bei `max(1,2)` vergleicht PhyxCalc die Zahlen 1 und 2. Trenne die Werte mit einem **Semikolon**, wenn du Dezimalkommas verwendest. So ergibt `max(1,5;2,25)` eindeutig **2,25**.
- Mit eingeschalteter **Bruchausgabe** liefert `1/8+1/4` das Ergebnis **3/8**.
- Mit der **Konstanten** `gn_` für die Normfallbeschleunigung berechnest du eine Gewichtskraft. `5kg*gn_->N` ergibt **49,03325 N**.

Am Mac findest du die [Eingabehilfe](native/Resources/doc_de.html) im Menü **Hilfe**. Weitere [Beispiele zur Schreibweise](docs/Kompatibilitaet.md) zeigen, wie PhyxCalc Klammern, Potenzen und Listen auswertet.

</details>

## Die App selbst bauen

PhyxCalc neo 2.3.0 läuft auf Macs mit Apple Silicon ab macOS 26 sowie auf iPhone und iPad ab iOS bzw. iPadOS 26. Die Oberfläche gibt es auf Deutsch und Englisch, jeweils mit hellem und dunklem Erscheinungsbild.

[Anleitung für den Mac](native/README.md) · [Anleitung für iPhone und iPad](native/iOS/README.md)

<details>
<summary><strong>Voraussetzungen und Befehle für den lokalen Build</strong></summary>

Du brauchst einen Mac mit Apple Silicon, vollständiges Xcode mit den passenden SDKs ab Version 26, Python 3 und die Boost-Header. Der voreingestellte Pfad ist `/opt/homebrew/opt/boost/include`. Bei einem anderen Installationsort setze `BOOST_INCLUDEPATH`. Führe die Befehle im Projektverzeichnis aus.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
python3 native/Tests/check.py
python3 native/build-native.py
python3 native/iOS/build-ios.py --sdk iphonesimulator --configuration Release
```

Die Mac-App verwendet AppKit, die Universal-App für iPhone und iPad SwiftUI und UIKit. Beide nutzen denselben [C++17-Rechenkern](native/Engine/README.md) und kommen ohne Qt und Qwt aus.

[Änderungsprotokoll](CHANGELOG.md) · [Mitwirken](CONTRIBUTING.md)

</details>

## Mitwirkende und Lizenz

Rob0xFF entwickelt PhyxCalc neo und nutzt dabei **OpenAI Codex** als Programmierassistenten.

Du darfst die Software unter der [GNU GPL Version 3 oder einer späteren Version](LICENSE) weitergeben und ändern. Sie wird ohne Gewährleistung bereitgestellt. [Urheber- und Komponentenhinweise](NOTICE.md)

**Deutsch** · [English](README_EN.md)
