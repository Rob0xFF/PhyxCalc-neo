#!/usr/bin/env python3
"""Regression tests for the grammar in PhyxCalc 2.5.3, independent of Qt."""
import argparse
from decimal import Decimal
from math import asin, acos
import json
from pathlib import Path
import subprocess

# Each group starts with a new calculator. Values are decimal strings.
# Decisions from CalcUnit.pas (160–358, 535–729) and EarleyParser.getTree.
GROUPS = [
    [
        ("1 2", "2"), ("12 34+5", "413"), ("1 2 3", "6"), ("1 2^2", "4"),
        ("2 3m", "6", "m"), ("1 .2", "0.2"), ("1. 2", False), ("1, 2", False),
        (",5", "0.5"), (".25", "0.25"), ("2.", False), ("2k.", "2000"),
        ("1,5e-2", "0.015"), ("sin1e-2", "0.00999983333416666468"),
        ("cos1e+2", "0.8623188722876839341"), ("sin pi", False), ("sin (0)", False),
        ("sin( 0 )", "0"), ("sinpi", "0"), ("cos(pi/2)", "0"), ("tanpi", "0"),
        ("sin(1e-12)", "1e-12"), ("sin+ 2", "0.9092974268256816954"),
        ("PI", "3.1415926535897932385"), ("Pi", "3.1415926535897932385"),
        ("2pi^2", "19.73920880217871724"), ("2pi²", "19.73920880217871724"),
        ("2sin(1)^2", "1.416146836547142387"), ("2|-3|²", "18"), ("2|-2|", "4"),
        ("2sqrt(4)!", "4"), ("2(3+4)^2", "98"), ("-2^2", "-4"), ("2^3^2", "64"),
        ("2^3!", "40320"), ("2^-2^2", "0.0625"), ("3!²", "36"), ("2²^3", "64"),
        ("2^2²", "16"), ("3^- 2^2", "0.01234567901234567901"),
        ("logn(3,81)", "4"), ("log2(8)!", "6"), ("sqr(9m²)", "3", "m"),
        ("max(1,2)", "2"), ("max(1, 2,3)", "2.3"), ("max(1,2,3)", False),
        ("max(1,5,2,25)", "2.25"), ("max (1,2)", False), ("min(1.5,2.1)", "1.5"),
        ("1+2*", False), ("2+3/", False), ("1+2//comment", "3"),
        ("1;2", False), ("1;", "1"), (";1", False), ("3;;", False),
        ("x=2;x;x=3", "3"), ("a=2;b=a+1;b", "3"), ("a=2; a=4; a", "4"),
        ("a;b", False), ("a=4;1/0;a=9", False), ("a", "9"),
        ("a=", True), ("a", False), ("a=", False), ("2+2", "4")
    ],
    [
        ("a=2;b=3;c=4;ab=5", True), ("ab", "5"), ("2ab", "10"), ("ab c", "20"),
        ("a b", "6"), ("abc", "20"), ("3+ab c+4", "27"), ("bc=6", True),
        ("abc", False), ("a bc", "12"), ("abc=5", True), ("abc", "5"),
        ("3a^2", "12"), ("3a!", "6"), ("3a²", "12"), ("2a b^2", "36"),
        ("aa=8;aa^2", "64"), ("ab=", True), ("ab", "6")
    ],
    [
        ("2 m", False), ("m=5", True), ("3m", "3", "m"), ("3 m", "15"),
        ("3s*m", False), ("3s/m", False), ("3s/m^2", False), ("1/m", False),
        ("3s* m", "15", "s"), ("3s/ m", "0.6", "s"), ("3s*mm", "0.003"),
        ("3m->m", "3", "m"), ("m=", True), ("m", False), ("1m", "1", "m"),
        ("2m^1.5", False), ("(4m)^0.5", "2"), ("(2+3)m", "5", "m"),
        ("{2cm}m", "0.02", "m"), ("1cm^-2", "10000"), ("1m->s", "1", "s*1m/s"),
        ("zz@k=[]", True), ("1zz", "0.001", "kzz"), ("1kzz", "1", "kzz"),
        ("{1zz}", "0.001"), ("1kzz->zz", "1000", "zz"),
        ("zz=", True), ("1zz", False), ("zz=", False),
        ("xx@k=[2m]", True), ("1xx->m", "2", "m"), ("1kxx->m", "2000", "m"),
        ("1m->xx", "0.5", "xx"), ("xx=", True), ("1xx", False),
        ("zz@da=[]", True), ("1zz", "0.1", "dazz"), ("zz=", True),
        ("zz@=[]", False), ("1Wh->J", "3600", "J"), ("1kWh->J", "3600000", "J"),
        ("1°C", "274.15", "K"), ("-5°C->K", "268.15", "K"), ("-40°F->°C", "-40", "°C"),
        ("10°C-5°C", "5", "K"), ("10°C-5°C->K", "5", "K"), ("-5°C+3°C->K", "544.3", "K"),
        ("1°F-2°F->K", "-0.55555555555555555556", "K"), ("abs(-1°C)", "272.15", "K"),
        ("2°C/s", False), ("2°C^2", False), ("(2+3)°C", False), ("(2°C)^2", "75707.5225"),
        ("trunc(2°)", "0"), ("int1°", "0"), ("floor(2°)", "0"), ("round1°", "0"),
        ("ceil(2°)", "1"), ("round(2.5)", "2"), ("round(-3.5)", "-4"),
        ("1m+1s", False), ("1/0", False), ("2+2", "4"),
        ("max(1,3 ,2)", "2"), ("max(1 ,3,2)", "3.2"), ("max(1 ,3 ,2)", False),
        ("max(1e+1,2,2)", "10"), ("max(1e-1,1, 2)", False), ("1e-1.2", False),
        ("1e+1,2", False), ("sin-90°", False), ("sin(-90°)", "-1"),
        ("abs(2)m", False), ("abs-2m", False), ("abs-(2m)", "2", "m"),
        ("sqrt4m²", False), ("sqrt(4m²)", "2", "m"), ("abs2m ^2", "4", "m²"),
        ("2abs2m^2", False), ("sqrt4m²/s²", False)
    ],
    # Neo functions must follow the same tokenization on every call.
    [
        ("f(x)=1 2+x", True), ("f(1)", "3"), ("f(3)", "5"),
        ("g(x)=12+x", True), ("g(3)", "15"), ("f(3)", "5"),
        ("a=3", True), ("b=4", True), ("fn(x)=ab+x", True), ("fn(1)", "13"),
        ("ab=8", True), ("fn(1)", "9"), ("ab=", True), ("fn(1)", "13"),
        ("a=", True), ("fn(1)", False), ("a=2", True), ("fn(1)", "9"),
        ("h(t)=sin (t)", False), ("2+2", "4")
    ]
]


def records(cli, cases):
    data = subprocess.check_output([str(cli), "--record", *cases], text=True, timeout=180)
    rows = [json.loads(line) for line in data.splitlines()]
    if [row["expression"] for row in rows] != cases:
        raise AssertionError("Unexpected CLI output order or count")
    return rows


def fixtures(cli):
    failures = []
    for group in GROUPS:
        rows = records(cli, [case[0] for case in group])
        for case, row in zip(group, rows):
            value = case[1]
            ok = row["ok"] == (value is not False)
            if isinstance(value, str):
                target = Decimal(value)
                tol = abs(target) * Decimal("2e-17") if target else Decimal(0)
                ok = ok and "real" in row and abs(Decimal(row["real"]) - target) <= tol
                ok = ok and Decimal(row["imag"]) == 0
            if len(case) == 3:
                ok = ok and (row["converted"] or row["unit"]) == case[2]
            if not ok:
                failures.append((case, row))
    docs = [("12+\n4\n3\n5\n", "=24"), ("(1+2)*\n4\n", "=12"),
            ("1;2\n3+4", "=7"), ("1,5\n2.5", "=2.5"), ("12/\n2\n3\n", "=2")]
    payload = "".join(json.dumps({"op": "evaluate", "reset": True, "text": text}) + "\n"
                      for text, _ in docs)
    data = subprocess.check_output([str(cli)], input=payload, text=True, timeout=120)
    output = [json.loads(line) for line in data.splitlines()]
    assert len(output) == len(docs)
    for (text, expected), row in zip(docs, output):
        results = [e["text"] for e in row["events"] if e["kind"] == "result"]
        if not results or results[-1] != expected or (";" in text and len(results) != 1):
            failures.append((text, row["transcript"]))
    # Detect rounding residues, loss of a tiny genuine imaginary component
    # and premature conversion to binary64 in the real overloads.
    inverse = {}
    for i in range(-100, 101):
        for name, function in (("arcsin", asin), ("arccos", acos)):
            inverse[f"{name}({i}/100)"] = (str(function(i / 100)), "0")
    inverse.update({
        "arcsin(1e-35i)": ("0", "1e-35"), "arctan(1e-35i)": ("0", "1e-35"),
        "arcsin(0.5+1e-25i)": ("0.523598775598298873", "1.154700538379251529e-25"),
        "arccos(0.5-1e-25i)": ("1.047197551196597746", "1.154700538379251529e-25"),
        "arctan(2+1e-25i)": ("1.107148717794090503", "2e-26"),
        "arccos(1+1e-35i)": ("3.162277660168379332e-18", "-3.162277660168379332e-18"),
        "arcsin(3+4i)": ("0.633983865639176717", "2.30550903124347694"),
        "arcsin(1e-35)": ("1e-35", "0"), "arcsinh(1e-35)": ("1e-35", "0"),
        "arctanh(-1e-35)": ("-1e-35", "0"), "arcsinh(1e-4000)": ("1e-4000", "0"),
        "arccos(0.9999999999999999999)": ("4.656612873077392578e-10", "0")
    })
    for row in records(cli, list(inverse)):
        expected = inverse[row["expression"]]
        for key, component in zip(("real", "imag"), expected):
            target = Decimal(component)
            if not row["ok"] or abs(Decimal(row[key]) - target) > abs(target) * Decimal("3e-15"):
                failures.append((row["expression"], key, component, row.get(key)))
    print(f"Inverse functions: {len(inverse)} real and complex cases")
    for failure in failures:
        print(failure)
    print(f"Delphi syntax: {sum(map(len, GROUPS))} expressions, {len(docs)} documents, {len(failures)} failures")
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cli", type=Path)
    args = parser.parse_args()
    fixtures(args.cli.resolve())
