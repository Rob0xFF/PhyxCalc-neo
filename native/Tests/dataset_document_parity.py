#!/usr/bin/env python3
"""Targeted dataset-document and presentation-format parity against real Qt."""
import argparse
import json
import os
from pathlib import Path
import subprocess


def run(binary, requests, oracle=False):
    result = subprocess.run([str(binary)], input="".join(json.dumps(r) + "\n" for r in requests),
                            capture_output=True, text=True, timeout=90,
                            env={**os.environ, **({"QT_QPA_PLATFORM": "offscreen"} if oracle else {})})
    if result.returncode:
        raise AssertionError(f"{binary} exited {result.returncode}: {result.stderr}")
    rows = [json.loads(line) for line in result.stdout.split("\n") if line]
    assert len(rows) == len(requests), (len(rows), len(requests))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native", required=True, type=Path)
    parser.add_argument("--document-oracle", required=True, type=Path)
    args = parser.parse_args()
    datasets = [
        "data([x];x;0;2;1)",
        "data([x;x^2];x;0;2;1)\n2+2",
        "data([x^2];x;0m;2m;1m)",
        "datalog([x^2];x;1;100;2)",
        "datalog([x^2];x;1m;100m;2)",
        "data([x^2];x;0;1;0,3)",
        "data([(1+2i)*x];x;0;2;1)",
        "data([x];x;2;2)\n2+3",
        "before=7\ndata([1/(x-1)];x;0;2;1)\nbefore\n2+2",
        "data([x^2];x;0;2;1)\ndatalog([x];x;1;100;2)\n1,5+2",
        "datalog([x;x^2];x;1;100;2)\n2+2",
        "x=7m\ndata([x=2];x;0;2;1)\nx\n2+2",
        "data([max(x;1)];x;0;2;1)",
        "data([x+];x;0;2;1)\n2+2",
        "10+\ndata([x+];x;0;2;1)\n2\n",
        "data([x->hex];x;0;2;1)\n2+2",
    ]
    requests = [{"op": "evaluate", "reset": True, "text": text, "datasets": True}
                for text in datasets]
    for format in ("f", "F", "e", "E", "g", "G"):
        for imaginary in ("i", "j"):
            for separator in ("comma", "point"):
                requests.append({"op": "evaluate", "reset": True,
                                 "text": "1/7\n(1,25+2,5i)m->cm\n1,25e8m\n1/0",
                                 "settings": {"format": format, "imaginaryUnit": imaginary,
                                              "decimalSeparator": separator, "precision": 8}})
    reference = run(args.document_oracle.resolve(), requests, oracle=True)
    native = run(args.native.resolve(), requests)
    checks = 0
    for index, (request, left, right) in enumerate(zip(requests, reference, native)):
        label = (index, request)
        for key in ("ok", "transcript"):
            assert left[key] == right[key], (label, key, left[key], right[key])
            checks += 1
        events = [{key: event[key] for key in ("kind", "text")} for event in right["events"]]
        assert left["events"] == events, (label, "events", left["events"], events)
        checks += 1
        if request.get("datasets"):
            native_sets = [{key: dataset[key] for key in ("name", "columns", "units", "logarithmic")}
                           for dataset in right["datasets"]]
            assert left["datasets"] == native_sets, (label, "datasets", left["datasets"], native_sets)
            checks += 1
            print(f"dataset {index+1}: ok={right['ok']}, sets={len(native_sets)}, transcript={right['transcript']!r}")
    print(f"Dataset/document/format parity: {len(requests)} documents, {checks} exact checks; 0 differences")


if __name__ == "__main__":
    main()
