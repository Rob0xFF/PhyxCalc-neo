#!/usr/bin/env python3
"""Independent dimensional/scale regressions against calculator_cli JSON output.

Run after building tests/calculator_cli.pro:
    python3 tests/unit_properties.py build/tests/calculator_cli
Expected factors below are explicit fixtures, never read from the engine.
"""
import json
import math
from pathlib import Path
import random
import subprocess
import sys

binary = Path(sys.argv[1] if len(sys.argv) > 1 else "build/tests/calculator_cli").resolve()
rng = random.Random(20261028)
cases = []


def case(expression, value=None, dimensions=None, *, setup=False):
    cases.append((expression, value, dimensions, setup))


# Values follow the bundled historical definitions (e.g. lb=0.453592 kg).
groups = [
    ({"m": 1}, [("m", 1), ("cm", .01), ("km", 1000), ("in", .0254), ("ft", .3048)]),
    ({"s": 1}, [("s", 1), ("min", 60), ("h", 3600), ("d", 86400)]),
    ({"kg": 1}, [("kg", 1), ("g", .001), ("mg", 1e-6), ("lb", .453592), ("t", 1000)]),
    ({"m": 3}, [("l", .001), ("ml", 1e-6), ("gal", .003785411784)]),
    ({"kg": 1, "m": 2, "s": -2}, [("J", 1), ("kJ", 1000), ("Wh", 3600), ("kWh", 3600000)]),
    ({"kg": 1, "m": -1, "s": -2}, [("Pa", 1), ("kPa", 1000), ("bar", 100000)]),
]
for dimensions, units in groups:
    for unit, scale in units:
        coefficient = rng.choice([.25, 2, 7.5, 31])
        case(f"{coefficient}{unit}", coefficient * scale, dimensions)
        for target, target_scale in units:
            case(f"{coefficient}{unit}->{target}", coefficient * scale / target_scale, {})
            case(f"({coefficient}{unit})/(1{target})", coefficient * scale / target_scale, {})
        # Positive, negative and zero outer powers; scale must be raised too.
        for exponent in [-2, -1, 0, 2, 3]:
            case(f"({coefficient}{unit})^{exponent}", (coefficient * scale) ** exponent,
                 {key: value * exponent for key, value in dimensions.items() if exponent})
    # Associativity and order invariance across mixed compatible units.
    for _ in range(5):
        (u, a), (v, b), (w, c) = rng.choices(units, k=3)
        case(f"(2{u}+3{v})+4{w}", 2*a + 3*b + 4*c, dimensions)
        case(f"2{u}+(3{v}+4{w})", 2*a + 3*b + 4*c, dimensions)

case("1min*1Hz", 60, {})
case("1Hz*1min", 60, {})
case("1bar*1m^2", 100000, {"kg": 1, "m": 1, "s": -2})
case("1m^2*1bar", 100000, {"kg": 1, "m": 1, "s": -2})
case("1J+1W*1h", 3601, {"kg": 1, "m": 2, "s": -2})
case("1W*1h+1J", 3601, {"kg": 1, "m": 2, "s": -2})
case("(1l)^2/(1m)^6", 1e-6, {})
# Non-integer exponents apply to quantities, not Delphi unit suffixes.
case("(1m)^0.1*(1m)^0.2+(1m)^0.3", 2, {"m": .3})
case("(1m)^0.1*(1m)^0.2/(1m)^0.3", 1, {})
case("(1m)^0+1", 2, {})
case("duration=1min", setup=True)
case("duration+1s", 61, {"s": 1})
case("duration/1s", 60, {})
case("fraction=50%", setup=True)
case("fraction+1", 1.5, {})
case("tiltangle=90°", setup=True)
case("sin(tiltangle)", 1, {})
case("stride=[2m]", setup=True)
case("savedLength=3stride", setup=True)
case("stride=[4m]", setup=True)
case("savedLength->m", 6, {})
case("1stride->m", 4, {})
case("stride=[]", setup=True)
case("savedLength->m", 6, {})
case("pref@si@k=[2m]", setup=True)
case("1pref->m", .002, {})
case("1kpref->m", 2, {})
case("sqarea=[1cm^2]", setup=True)
case("3sqarea->m^2", .0003, {})

for celsius in [-40, 0, 20, 100]:
    case(f"({celsius}°C)->K", celsius + 273.15, {})
    case(f"({celsius}°C)->°F", celsius * 1.8 + 32, {})
for fahrenheit in [-40, 32, 68, 212]:
    case(f"({fahrenheit}°F)->°C", (fahrenheit - 32) / 1.8, {})
case("(1°C)^2", 274.15**2, {"K": 2})
case("2m*10°C", 2*283.15, {"K": 1, "m": 1})
case("10°C*2m", 2*283.15, {"K": 1, "m": 1})
case("(10°C)/(2m)", 283.15/2, {"K": 1, "m": -1})
case("sqrt((1°C)^2)", 274.15, {"K": 1})

result = subprocess.run([str(binary), *[item[0] for item in cases]], text=True,
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
if result.returncode:
    sys.exit(f"Calculator exited {result.returncode}: {result.stderr}\n{result.stdout[-3000:]}")
records = [json.loads(line) for line in result.stdout.splitlines()]
assert len(records) == len(cases), (len(records), len(cases), result.stderr)
failures = []
for (expression, value, dimensions, setup), record in zip(cases, records):
    if not record.get("ok"):
        failures.append(f"{expression}: {record.get('error')}")
        continue
    if setup:
        continue
    actual = float(record.get("si_real", "nan"))
    imaginary = float(record.get("si_imag", "nan"))
    got_dimensions = {key: float(v) for key, v in record.get("dimensions", {}).items()}
    if not math.isclose(actual, value, rel_tol=2e-11, abs_tol=2e-10) or abs(imaginary) > 1e-9:
        failures.append(f"{expression}: expected SI {value}, got {actual} + {imaginary}i")
    if dimensions.keys() != got_dimensions.keys() or any(
            not math.isclose(power, got_dimensions[key], rel_tol=1e-12, abs_tol=1e-12)
            for key, power in dimensions.items() if key in got_dimensions):
        failures.append(f"{expression}: expected dimensions {dimensions}, got {got_dimensions}")
if failures:
    print("\n".join(failures))
    sys.exit(f"{len(failures)} failures across {len(cases)} unit property cases")
print(f"PASS: {len(cases)} independent unit property cases")
