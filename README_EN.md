<img src="native/Resources/AppIcon/PhyxCalcNeo-macOS-1024.png" alt="" width="92" align="right">

[Deutsch](README.md) · **English**

# PhyxCalc neo

PhyxCalc neo builds on [Christian Schirm’s original PhyxCalc](https://sites.google.com/site/xschirm/projekte/home) and the [C++ implementation by Alexander Poss](https://github.com/machinekoder/PhyxCalc).

On **Mac, iPhone and iPad**, PhyxCalc neo works like a notebook with a built-in scientific calculator. Write the units right next to the numbers. When you save your work, your formulas, intermediate results and notes stay together in a plain text file.

The app starts in German by default. Choose **Einstellungen → Sprache → English** to switch to English.

Try `2.4m+35cm->cm` and select **Calculate**. PhyxCalc adds metres and centimetres and gives you **275 cm**. The unit after `->` tells the app how to display the result. Change the ending to `->m` and you’ll get **2.75 m**.

## How long does it take to fill an aquarium?

The inside of the tank measures 80 cm by 35 cm. You want the water to be 40 cm deep, and the hose delivers 8 litres per minute. Paste these lines into the input field and select **Calculate**. The lowercase `l` stands for litres.

```text
area=80cm*35cm
height=40cm
volume=area*height
volume->l
flow=8l/min
volume/flow->min
```

You’ll need **112 litres** of water. Filling the tank takes **14 minutes**. The `=` sign gives a value a name so you can use it again. If you want to replace a quarter of the water, enter `volume/4->l`. That’s **28 litres**.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/en/macOS-dark.png">
  <img src="docs/en/macOS.png" alt="PhyxCalc on Mac showing 112 litres and 14 minutes, with area, flow, height and volume in the sidebar." width="888">
</picture>

In **Modern** view, the input field stays below your calculation history. To edit an earlier calculation, choose **Use expression** on Mac or **Reuse** on iPhone and iPad. Open **Overview** to see your variables and search for units, constants and functions.

## Pick up where you left off

On Mac, use **View** to switch between **Modern** and **Classic**. On iPhone and iPad, tap **…** in the top right. Both views work on the same document. Save it as a `.txt` file to open it on another device.

<p align="center">
  <a href="docs/en/Classic.png"><img src="docs/en/Classic.png" width="536" alt="Classic view on Mac showing notes and results in blue for an aquarium water change"></a>
  <a href="docs/en/iPhone.png"><img src="docs/en/iPhone.png" width="207" alt="PhyxCalc on iPhone in dark mode showing average cycling speed with and without a rest stop"></a>
</p>

**In Classic view**, you can edit any line in place. Download [WaterChange.txt](docs/en/examples/WaterChange.txt) and open it in PhyxCalc. Change `height=40cm` to `height=30cm` and choose **Recalculate All**. The tank now takes **84 litres** and fills in **10.5 minutes**. Lines beginning with `//` are your notes. PhyxCalc adds the results in blue.

**The iPhone screenshot** shows [BikeRide.txt](docs/en/examples/BikeRide.txt). Riding 36 km in 1.5 hours gives you an average speed of **24 km/h**. Include a half-hour break and your average drops to **18 km/h**. How long would the same ride take at 20 km/h without a break? Enter `distance/(20km/h)->min` in the same document to get **108 minutes**.

## More calculations to try

Each row works on its own. Write the unit immediately after the number, as in `12V`. Use `*` to multiply, `/` to divide and `sqrt(...)` to take a square root. PhyxCalc accepts both decimal points and decimal commas. To match the results below, choose **Settings → Decimal separator → Point**.

| Input | Result |
| --- | --- |
| `72km/h*2s->m` | At 72 km/h, you travel **40 m** in two seconds. |
| `6*250ml->l` | Six 250 ml glasses hold **1.5 l** in total. |
| `3m*80cm->m²` | The tabletop has an area of **2.4 m²**. |
| `sqrt((3m)^2+(4m)^2)` | A 3 m by 4 m room measures **5 m** diagonally. |
| `4m*sin(30°)->m` | A 4 m ramp at an angle of 30° rises **2 m**. |
| `12V/600Ω->mA` | Applying 12 V across a 600 Ω resistor produces a current of **20 mA**. |
| `60W*5h->kWh` | A 60 W lamp uses **0.3 kWh** in five hours. |
| `4.7kΩ*10µF->ms` | The time constant of this RC circuit is **47 ms**. |
| `20°C->°F` | 20 °C is **68 °F**. |
| `1200mm/25mm` | A telescope with a focal length of 1200 mm and a 25 mm eyepiece gives **48×** magnification. |
| `abs(3+4i)` | The magnitude of the complex number 3 + 4i is **5**. |
| `FF_h` | Hexadecimal FF is **255** in decimal. |

PhyxCalc also checks units. If you enter `1m+1s`, you’ll get an error because you can’t add a length to a time.

### Define your own unit

If you often work with 0.75-litre bottles, you can use the bottle itself as a unit.

```text
bottle=[0.75l]
6bottle->l
12bottle->l
```

Six bottles hold **4.5 litres** and twelve hold **9 litres**. This definition applies to the current document. To make the unit available across documents, open **Custom units** in a new document and enter `bottle` as the symbol and `0.75l` as its value. PhyxCalc remembers the unit when you restart the app.

### Plot a formula

What happens to your kinetic energy when you double your cycling speed? Assume the bike and rider have a combined mass of 80 kg. The first line defines a function you can use to try different speeds.

```text
energy(mass;speed)=mass*speed^2/2
energy(80kg;18km/h)->J
energy(80kg;36km/h)->J
```

At **18 km/h**, the kinetic energy is **1,000 joules**. At **36 km/h**, it’s **4,000 joules**. The formula squares the speed, so doubling it quadruples the energy.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/en/Plot-dark.png">
  <img src="docs/en/Plot.png" alt="Kinetic energy rises to 4,000 joules at 36 km/h. The orange marker shows 1,000 joules at 18 km/h." width="792">
</picture>

Open [KineticEnergy.txt](docs/en/examples/KineticEnergy.txt) and select **Calculation → Plot** on Mac or **… → Plots** on iPhone and iPad. The last line of the file calculates a point for every 1 km/h from 0 to 36 km/h. You can adjust the title, axes and marker in the plot window.

Writing a report? Choose **Export LaTeX** to copy the equations or save a complete LaTeX document.

<details>
<summary><strong>Tips for entering calculations</strong></summary>

- On Mac, **Shift + Return** inserts a new line and **Return** calculates the result. On iPhone and iPad, use **↩** and **Calculate**.
- In `max(1,2)`, PhyxCalc compares 1 and 2. If you use decimal commas, separate arguments with a **semicolon**. For example, `max(1,5;2,25)` returns **2.25** with decimal point output.
- Turn on **Display fractions** on Mac or **Fractions** on iPhone and iPad to see `1/8+1/4` as **3/8**.
- The **constant** `gn_` represents standard gravity. Enter `5kg*gn_->N` to find the weight of a 5 kg mass. You’ll get **49.03325 N**.

On Mac, open the **Help** menu for the [input guide](native/Resources/doc_en.html). The [syntax examples in German](docs/Kompatibilitaet.md) cover parentheses, powers and lists.

</details>

## Build the app

PhyxCalc neo 2.3.0 runs on Apple silicon Macs with macOS 26 or later, iPhones with iOS 26 or later and iPads with iPadOS 26 or later. The app supports German and English in both light and dark mode.

Detailed build guides in German are available for [Mac](native/README.md) and [iPhone and iPad](native/iOS/README.md).

<details>
<summary><strong>Requirements and local build commands</strong></summary>

You’ll need an Apple silicon Mac, a full installation of Xcode with the relevant SDKs for version 26 or later, Python 3 and the Boost headers. The default include path is `/opt/homebrew/opt/boost/include`. If your headers are elsewhere, set `BOOST_INCLUDEPATH` to the directory containing the `boost` folder. Run these commands from the project root.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
python3 native/Tests/check.py
python3 native/build-native.py
python3 native/iOS/build-ios.py --sdk iphonesimulator --configuration Release
```

The Mac app uses AppKit. The universal iPhone and iPad app uses SwiftUI and UIKit. Both share the same [C++17 calculation engine](native/Engine/README.md) and build without Qt or Qwt.

[Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) (both in German)

</details>

## Credits and licence

Rob0xFF develops PhyxCalc neo with **OpenAI Codex** as a programming assistant.

You may redistribute and modify the software under the [GNU General Public License, version 3 or later](LICENSE). It comes without warranty. See the [copyright and third-party notices](NOTICE.md).

[Deutsch](README.md) · **English**
