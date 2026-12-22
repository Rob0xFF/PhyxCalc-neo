#!/usr/bin/env python3
"""Compare acceptance and numeric values with a locally compiled 2.5.3 probe."""
import argparse
from collections import Counter
from decimal import Decimal
from itertools import product
from pathlib import Path
import subprocess

from delphi_syntax import records

# Explicit environment shared with the tested subset of definitions.txt.
# The historical zip contains the interpreter but no phyxcalc.def.
UNITS = """m@si=[]
s@si=[]
K@si=[]
g@k=[]
A@si=[]
mol@si=[]
°=[pi/180]
°C=[1K]-273.15
°F=[5/9*1K]-459.67*5/9
J@si=[kg*m^2/s^2]
W@si=[J/s]
h=[3600s]
Wh@k=[1W*h]
sm=[1852m]""".splitlines()


def expressions():
    factors = ["pi", "(2)", "|-2|", "{2cm}", "sqrt(4)", "sqr9", "sin(1)", "cos0",
               "log2(8)", "3", "1.2", "2,5", "1e-2", "2m", "3cm", "3m^2", "3s", "3°C", "2k."]
    for left, factor, op in product(["", "2", "1/2", "1+2", "-2", "2^", "2*", "2/", "2 "],
                                    factors, ["", "^2", "²", "³", "^+2", "^-2", "!"]):
        if op == "!" and ((left and left[-1].isdigit() and factor[0].isdigit()) or left == "2^"):
            continue
        yield left + factor + op
    functions = ["sin", "cos", "exp", "ln", "sqrt", "sqr", "trunc", "int", "sign", "abs",
                 "ceil", "floor", "round", "heaviside", "log2", "log10"]
    args = ["(1)", "1", "1e-2", "-2", "+2", "2.3", "2,3", "(2m)", "(8cm)", "(2°C)",
            "1m", "1s", "1°", "(2°)", "(pi)", "pi", "(1+2)", "(-2)", "(1/7)", "(2,5)",
            " 2", "( 2 )", "(1e-1)", "2^2"]
    for fn, arg in product(functions, args):
        if fn in ("ln", "sqr", "sqrt", "log2", "log10") and arg in ("-2", "(-2)"):
            continue
        yield fn + arg
    lhs = ["1", "(1+4)", "2cm", "1m", "1°C", "1K", "2°", "2s", "2m/s", "1m^2", "1/3"]
    rhs = ["2", "(1+2)", "2cm", "3m", "2°C", "2K", "2°", "3s", "2m/s", "2m^2", "1/2",
           "m", "s", "cm", "K", "°C"]
    for left, op, right in product(lhs, ["+", "-", "*", "/", " ", "->"], rhs):
        yield left + op + right
    # Commas surrounded by spaces may be argument boundaries, decimal
    # separators, or both when one side is a new implicit factor.
    parts = ["1", "2", "1.5", "2,2", "1, 2", "2m", "3cm", "2cm", "(1+2)", "pi",
             "3°", "-2", "1e+1", " 2", " 1,5", "1,3 ", "{3cm}"]
    for fn, a, b in product(["min", "max"], parts, parts):
        yield f"{fn}({a},{b})"
    for a, op, b in product(["2m", "2m/s", "2/s", "3m²", "(2+3)", "2", "3,3", "pi",
                             "abs2", "2(3)", "2cm"], [" ", "*", "/", "^", "->", ""],
                            ["2", "m", "s", "2m", "2s", "cm", "°C", "m*s", "m/s", "m^+2",
                             "m^-1", "m^2.5", "k.", "°", "(2)"]):
        yield a + op + b
    for a, op, b in product(["2", "pi", "sin1", "(2)", "3m", "3s"],
                            ["  ", " - ", " + ", " * ", " / ", " /", "/ ", " ^ ", "^ ",
                             " ^", "-> ", " ->", " -> "],
                            ["2", "pi", "m", "2m", "sin1", "(3)", "2°", "3.4"]):
        yield a + op + b
    for fn, x in product(["arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "arcsinh",
                          "arccosh", "arctanh"],
                         ["0", "0,5", "1", "1.2", "2m", "0.1°", "2°", "2cm", "2,3e-1", "1/2", "-0,5"]):
        if fn in ("arcsin", "arccos", "arctanh") and x in ("1.2", "1"):
            continue
        if fn != "arccosh" or x in ("1", "1.2"):
            yield fn + "(" + x + ")"
    yield from ("2abs2m^2", "sqrt4m²", "sqrt(4m²)", "abs2m ^2", "abs2m^ 2", "abs2m^pi",
                "abs1m^2,5", "abs-2m", "abs-(2m)", "abs(2)m", "abs{2}m", "sqrt4m²/s",
                "sqrt4m*s²", "sqrt4m²/s²", "sin-90°", "sin(-90°)", "1e-1,2", "1e-1.2")


def reference(binary, cases):
    data = ("\n".join(UNITS + cases) + "\n").encode("cp1252")
    out = subprocess.check_output([str(binary)], input=data, timeout=60).decode("cp1252").splitlines()
    if out[:len(UNITS)] != ["OK"] * len(UNITS) or len(out) != len(UNITS) + len(cases):
        raise SystemExit("Pascal setup failed or response count differs")
    return [line.split("\t") for line in out[len(UNITS):]]


def matches(expr, ref, row):
    if ref[0] == "ERROR":
        return not row["ok"] and not any(s in ref[1].lower() for s in ("access violation", "overflow"))
    if not row["ok"] or "real" not in row or ref[0] != "VALUE" or ref[3] != "0":
        return False
    expected = Decimal(ref[1].replace(",", "."))
    # Pascal formats a display number. Neo can also retain an unsimplified
    # quantity, so compare its base value too. Dimension tests live separately.
    keys = ["real"] if "->" in expr else ["real", "si_real"]
    tolerance = max(Decimal("1e-14"), abs(expected) * Decimal("1e-12"))
    return Decimal(row["imag"]) == 0 and any(
        abs(Decimal(row[key]) - expected) <= tolerance for key in keys)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cli", type=Path)
    parser.add_argument("probe", type=Path)
    args = parser.parse_args()
    cases = list(expressions())
    failures, known, invalid_reference = [], [], []
    counts = Counter()
    for pos in range(0, len(cases), 450):
        batch = cases[pos:pos+450]
        pascal = reference(args.probe.resolve(), batch)
        rows = records(args.cli.resolve(), batch)
        for expr, ref, row in zip(batch, pascal, rows):
            counts[ref[0]] += 1
            if matches(expr, ref, row):
                continue
            # The substituted factorial is a separate factor, even in
            # "2log2(8)!". Concatenating the digits would turn 2 * 6 into 26.
            correct = {"log2(8)!": 6, "2log2(8)!": 12, "1/2log2(8)!": 3,
                       "1+2log2(8)!": 13, "-2log2(8)!": -12, "2*log2(8)!": 12,
                       "2/log2(8)!": Decimal(1) / 3, "2 log2(8)!": 12}
            if (expr in correct and ref == ["ERROR", "Fakultät benötigt ganzzahligen Wert"]
                    and row["ok"] and Decimal(row["imag"]) == 0 and not row["dimensions"]
                    and abs(Decimal(row["real"]) - correct[expr]) <= Decimal("1e-18")):
                known.append(expr)
                continue
            # On FPC 3.2.4 arm64 these inputs fault in the original runtime
            # before its dimension check. Assert Neo's error independently.
            if (expr in ("arcsin(2m)", "arccos(2m)", "arctanh(2m)")
                    and ref == ["ERROR", "Access violation"] and not row["ok"]
                    and row["error"].endswith("Unit is not dimensionless")):
                invalid_reference.append(expr)
                continue
            failures.append((expr, ref, row))
    print(f"{len(cases)} comparisons, {dict(counts)}, {len(known)} FPC rounding differences: {known}")
    print(f"{len(invalid_reference)} unusable Pascal results (unit error checked separately): {invalid_reference}")
    if failures:
        for failure in failures[:20]:
            print(failure)
        raise SystemExit(f"{len(failures)} unexpected differences")
    print("0 unexpected differences")


if __name__ == "__main__":
    main()
