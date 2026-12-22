#!/usr/bin/env python3
"""Compare two builds of the current C++ core, including the native bridge.

This detects porting errors. Use the independent syntax tests and the Pascal
probe to check the language itself. The Qt executables are test tools only.
Existing independent numerical fixtures additionally run against native output.
No float conversion or numerical tolerance is used for differential comparisons.
"""
import argparse
import json
import os
from pathlib import Path
import random
import runpy
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REAL_RUN = subprocess.run


def records(command, **kwargs):
    result = REAL_RUN(command, capture_output=True, text=True, timeout=90, **kwargs)
    if result.returncode:
        raise RuntimeError(f"{command[0]} exited {result.returncode}: {result.stderr[-2000:]}")
    return result, [json.loads(line) for line in result.stdout.split("\n") if line]


def exact(expected, actual, label):
    if expected != actual:
        raise AssertionError(f"{label}\nREFERENCE: {json.dumps(expected, ensure_ascii=False)}\n"
                             f"NATIVE:    {json.dumps(actual, ensure_ascii=False)}")


def core_parity(oracle, native):
    checked = 0
    batches = 0

    def compare(command, **kwargs):
        nonlocal checked, batches
        if str(Path(command[0]).resolve()) != oracle:
            return REAL_RUN(command, **kwargs)
        expected_process = REAL_RUN(command, **kwargs)
        actual_process = REAL_RUN([native, "--record", *command[1:]], **kwargs)
        exact(expected_process.returncode, actual_process.returncode, "CLI exit status")
        expected = [json.loads(line) for line in expected_process.stdout.split("\n") if line]
        actual = [json.loads(line) for line in actual_process.stdout.split("\n") if line]
        exact(len(expected), len(actual), "CLI record count")
        for left, right in zip(expected, actual):
            exact(left, right, f"CLI {left.get('expression')!r}")
        checked += len(expected)
        batches += 1
        return actual_process

    suites = ["regression.py", "numeric_regression.py", "decimal_regression.py",
              "numeric_edge_regression.py", "radix_regression.py", "unit_properties.py"]
    saved_argv = sys.argv[:]
    try:
        subprocess.run = compare
        for suite in suites:
            sys.argv = [str(ROOT / "tests" / suite), oracle]
            try:
                runpy.run_path(sys.argv[0], run_name="__main__")
            except SystemExit as error:
                if error.code not in (0, None, False):
                    raise AssertionError(f"{suite} failed: {error.code}") from error
        # Exercise the full mantissa at several display settings; core values
        # remain strings so values beyond Swift/Python binary64 are not rounded.
        boundary = ["9007199254740993-9007199254740992",
                    "18446744073709551615-18446744073709551614",
                    "(18446744073709551616+1)-18446744073709551616",
                    "(18446744073709551616+2)-18446744073709551616",
                    "1e400/1e399", "1e-400/1e-399", "sqrt(3+4i)", "1/7"]
        for precision in (1, 12, 15, 21):
            for separator in ("auto", "comma", "point"):
                compare([oracle, f"--precision={precision}",
                         f"--decimal-separator={separator}", *boundary],
                        capture_output=True, text=True, timeout=60)
        # Deterministic generated expressions supplement the independent
        # historical fixtures without relying on each port's parser internals.
        rng = random.Random(20261029)
        generated = [f"(({rng.randrange(-99,100)})+({rng.randrange(-99,100)}))"
                     f"*({rng.randrange(-9,10)})/{rng.randrange(1,20)}"
                     for _ in range(120)]
        compare([oracle, *generated], capture_output=True, text=True, timeout=60)
    finally:
        subprocess.run = REAL_RUN
        sys.argv = saved_argv
    print(f"Exact core parity: {checked} records in {batches} batches; 0 differences")
    return checked


DOCUMENTS = [
    "", "1+2", "1+2\n", "1+2\n3+4", "1+2\n=99\n3+4",
    "1+2\n=> previous error\n3+4", " 1+2  \n   =99\n3+4",
    "/* multi\ninvalid text\n*/ 2+3", "/* a */ /* b\n*/ 6+1",
    "1+1 /* comment\ninvalid\n*/ 3+4", "// /* not a block\n2+3",
    "1+\n// annotation\n2\n", "1+\n/* annotation */\n2\n",
    "1+\n/* annotation\n\n*/\n2\n", "1+\n/* annotation\n*/ 2\n",
    "1+\n2", "1+\n2\n", "1+\n2\n\n", "12+\n4\n3\n5\n",
    "2*\n2+3\n", "20-\n4\n3\n", "24/\n2\n3\n",
    "12+\n4\n3\n5\n=24\n", "=/* generated result\n2+3",
    "/* comment */ 2+3 // comment", "// only comment", "/* unfinished comment",
    "1,5+2", "1.5+2", "1,5+2.25", "1.5+2,25", "1,5l->m^3",
    "max(1,5;2,25)", "max(1,2)", "max(1,5,2,5)", "max(1,2,3)\n2+2",
    "a=1,5;b=2.25;a+b", "log10(1000)\nlog2(8)\n|-3|\n2|-3m|",
    "9007199254740993-9007199254740992\n1e400/1e399",
    "sqrt(3+4i)\n(1+2i)m->cm", "22->-2\n1->,5\n1m->s",
    "1J/mol*K\n2^3^2\n-2^2\n2^3!", "10,5->_h\nff_h\n1,1_b",
    "guard=7\nguard=exp(12000)\nguard\n2+2",
    "f(x)=x^2\nf(2m)\nf(3)\nf(0)=\nf(2)",
    '"name,with.dot"=1,5\nname,with.dot',
    "alpha=2\nalpha+3\n1microA->A", "1m+1s\n1/0\n2+2",
    "0,125\n1/7\n1e-30\n1kWh->J\n0°C->°F",
]


def document_parity(oracle, native):
    requests = []
    for separator in ("auto", "comma", "point"):
        for text in DOCUMENTS:
            requests.append({"op": "evaluate", "reset": True, "text": text,
                             "settings": {"decimalSeparator": separator, "precision": 15,
                                          "unitMode": 1, "prefixMode": 1, "format": "g",
                                          "imaginaryUnit": "i", "fractions": False}})
    for unit_mode in (1, 2, 3):
        for prefix_mode in (1, 2):
            for fractions in (True, False):
                requests.append({"op": "evaluate", "reset": True,
                                 "text": "0,125\n1l\n1m->cm\n(1+2i)m->s\n1J/mol*K\n1/7",
                                 "settings": {"unitMode": unit_mode, "prefixMode": prefix_mode,
                                              "fractions": fractions, "precision": 21,
                                              "decimalSeparator": "auto", "format": "g",
                                              "imaginaryUnit": "i"}})
    payload = "".join(json.dumps(request, ensure_ascii=False) + "\n" for request in requests)
    _, expected = records([oracle], input=payload,
                          env={**os.environ, "QT_QPA_PLATFORM": "offscreen"})
    _, actual = records([native], input=payload)
    exact(len(requests), len(expected), "Reference document count")
    exact(len(requests), len(actual), "Native document count")
    for request, left, right in zip(requests, expected, actual):
        label = f"Document {request['text']!r}, settings {request['settings']}"
        exact(left["ok"], right["ok"], label + " success")
        exact(left["transcript"], right["transcript"], label + " transcript")
        native_events = [{key: event[key] for key in ("kind", "text")}
                         for event in right["events"]]
        exact(left["events"], native_events, label + " output events")
    # Recalculate the generated documents with a fresh session. This exposes
    # accidental execution of generated text and duplicate list totals.
    replay = [{**request, "text": row["transcript"]} for request, row in zip(requests, actual)]
    _, repeated = records([native], input="".join(json.dumps(r) + "\n" for r in replay))
    for request, left, right in zip(requests, expected, repeated):
        exact(left["recalculated"], right["transcript"], f"Recalculation {request['text']!r}")
    print(f"Exact document parity: {len(requests)} documents and recalculations; 0 differences")
    return len(requests) * 2


def audit_bundle(bundle):
    binary_count = 0
    for path in Path(bundle).rglob("*"):
        if not path.is_file() or path.is_symlink():
            continue
        magic = path.read_bytes()[:4]
        if magic not in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe"):
            continue
        binary_count += 1
        dependencies = REAL_RUN(["otool", "-L", str(path)], capture_output=True, text=True, check=True).stdout
        if any(token in dependencies for token in ("QtCore", "QtGui", "QtWidgets", "qwt.framework", "/opt/homebrew")):
            raise AssertionError(f"Non-native dependency in {path}:\n{dependencies}")
    if not binary_count:
        raise AssertionError("Bundle contains no Mach-O executable")
    print(f"Native bundle: {binary_count} binaries; no Qt, Qwt or Homebrew dependencies")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--oracle", required=True)
    parser.add_argument("--native", required=True)
    parser.add_argument("--document-oracle")
    parser.add_argument("--bundle")
    args = parser.parse_args()
    native = str(Path(args.native).resolve())
    core_parity(str(Path(args.oracle).resolve()), native)
    if args.document_oracle:
        document_parity(str(Path(args.document_oracle).resolve()), native)
    if args.bundle:
        audit_bundle(args.bundle)


if __name__ == "__main__":
    main()
