#!/usr/bin/env python3
"""Stateful native ABI and Classic current-line parity against LineParser."""
import argparse
from decimal import Decimal
import json
import os
from pathlib import Path
import subprocess


def run(binary, requests, oracle=False):
    result = subprocess.run([str(binary)], input="".join(json.dumps(r, ensure_ascii=False) + "\n" for r in requests),
                            capture_output=True, text=True, timeout=90,
                            env={**os.environ, **({"QT_QPA_PLATFORM": "offscreen"} if oracle else {})})
    if result.returncode:
        raise AssertionError(f"{binary} exited {result.returncode}: {result.stderr}")
    rows = [json.loads(line) for line in result.stdout.split("\n") if line]
    assert len(rows) == len(requests), (len(rows), len(requests))
    return rows


def line_parity(native, oracle):
    scenarios = []
    for operator, values in (("12+", ["4", "3", "5"]), ("20-", ["4", "3"]),
                             ("24/", ["2", "3"]), ("2*", ["2+3"])):
        lines = [operator, *values, ""]
        scenarios.append([{"text": "\n".join(lines[:index + 1]), "line": index, "advance": True}
                          for index in range(len(lines))])
    scenarios += [
        [{"text": "/* block", "line": 0},
         {"text": "/* block\nnot an expression", "line": 1},
         {"text": "/* block\nnot an expression\n*/ 2+3", "line": 2}],
        [{"text": "1+", "line": 0},
         {"text": "1+\n/* comment", "line": 1},
         {"text": "1+\n/* comment\n", "line": 2},
         {"text": "1+\n/* comment\n\n*/ 2", "line": 3},
         {"text": "1+\n/* comment\n\n*/ 2\n", "line": 4}],
        [{"text": "1+2", "line": 0},
         {"text": "1+4\n=3\n", "line": 0, "advance": False, "caret": 2},
         {"text": "1+4\n=5\n", "line": 1},
         {"text": "1+4\n=5\n#+2", "line": 2}],
        [{"text": "saved=7", "line": 0},
         {"text": "saved=7\nsaved=exp(12000)", "line": 1},
         {"text": "saved=7\nsaved=exp(12000)\n=> old error\nsaved", "line": 3}],
        [{"text": "a=1,5;b=2.25;a+b", "line": 0},
         {"text": "a=1,5;b=2.25;a+b\n=3.75\na+b", "line": 2, "advance": False}],
        [{"text": "α=2", "line": 0},
         {"text": "α=2\nα+3", "line": 1},
         {"text": "α=2\nα+3\n=5\n/* 😀 */ 1/0", "line": 3, "advance": False, "caret": 20}],
        [{"text": "alpha=2", "line": 0, "advance": False, "caret": 4},
         {"text": "α=2\nalpha+3", "line": 1, "advance": False, "caret": 7}],
    ]
    expected = run(oracle, [{"steps": steps} for steps in scenarios], oracle=True)
    checks = 0
    for steps, reference in zip(scenarios, expected):
        actual = run(native, [{"op": "evaluateLine", **step} for step in steps])
        for index, (left, right) in enumerate(zip(reference["steps"], actual)):
            for key in ("ok", "transcript", "caret"):
                assert left[key] == right[key], (steps[index], key, left[key], right[key])
                checks += 1
            events = [{key: event[key] for key in ("kind", "text")} for event in right["events"]]
            assert left["events"] == events, (steps[index], "events", left["events"], events)
            checks += 1
    print(f"Classic current-line parity: {checks} exact checks; 0 differences")
    return checks


def state_checks(native):
    smoot = {"name": "Smoot", "symbol": "smoot", "definition": "1,7018m"}
    requests = [
        {"op": "record", "text": "saved=7"},
        {"op": "validateUnit", "unit": smoot},
        {"op": "snapshot"},
        {"op": "configure", "customUnits": [smoot]},
        {"op": "record", "text": "saved"},
        {"op": "record", "text": "2smoot->m"},
        {"op": "configure", "customUnits": [smoot, {"symbol": "leg", "definition": "2m"},
                                                  {"symbol": "m", "definition": "3m"}]},
        {"op": "snapshot"},
        {"op": "record", "text": "saved"},
        *[{"op": "validateUnit", "unit": {"symbol": "probeunit", "definition": definition}}
          for definition in ("rand()m", "2+", "-2m", "(1+2i)m", "1/0", "1m;2m", "1m//note")],
        {"op": "record", "text": "saved"},
        {"op": "reset"},
        {"op": "record", "text": "2smoot->m"},
        {"op": "record", "text": "saved"},
        {"op": "evaluate", "reset": True, "text": "data([x^2];x;0;2;1)"},
        {"op": "configure", "settings": {"precision": 0}},
        {"op": "evaluate", "reset": True, "text": "9007199254740993-9007199254740992"},
    ]
    rows = run(native, requests)
    checks = 0

    def check(condition, message):
        nonlocal checks
        assert condition, message
        checks += 1

    check(rows[1]["ok"], "valid custom unit")
    check(not any(u["symbol"] == "smoot" for u in rows[2]["units"]), "unit validation must not mutate session")
    check(rows[3]["ok"] and any(u["symbol"] == "smoot" for u in rows[3]["units"]), "install custom unit")
    check(rows[4]["real"] == "7", "install preserves variables")
    check(rows[5]["formatted_number"] == "3.4036", "custom scale; definition validation must not change document decimal choice")
    check(not rows[6]["ok"], "reject standard-unit collision")
    check(not any(u["symbol"] == "leg" for u in rows[7]["units"]), "invalid unit batch is atomic")
    check(rows[8]["real"] == "7", "failed batch preserves variables")
    for row, request in zip(rows[9:16], requests[9:16]):
        check(not row["ok"], "reject unstable/incomplete unit: " + request["unit"]["definition"])
    check(rows[16]["real"] == "7", "validation preserves variables")
    check(rows[18]["formatted_number"] == "3.4036", "reset retains durable custom definitions")
    check(not rows[19]["ok"], "reset removes document variables")
    dataset = rows[20]["datasets"][0]
    check([v["real"] for v in dataset["columns"][0]] == ["0", "1", "2"], "dataset x values")
    check([v["real"] for v in dataset["columns"][1]] == ["0", "1", "4"], "dataset y values")
    check(all(isinstance(v["real"], str) and isinstance(v["imag"], str)
              for column in dataset["columns"] for v in column), "dataset values remain exact strings")
    check(not rows[21]["ok"], "reject invalid settings")
    check(rows[22]["precisionBits"] == 64 and rows[22]["events"][0]["text"] == "=1", "64-bit mantissa after rejected setting")
    print(f"Native bridge state: {checks} checks; 0 failures")
    return checks


def document_edges(native, oracle):
    texts = ["1+2\r\n3+4\r\n", "1+2\r3+4\r", "1+2\u20293+4\u2029",
             "1+2\u20283+4", "1+2\u00a0", "1+2\x00", "/* 😀 */ 1/0",
             "12+\r\n4\r\n3\r\n5\r\n", "alpha=2\r\nalpha+3\r\n"]
    requests = [{"op": "evaluate", "reset": True, "text": text} for text in texts]
    expected, actual = run(oracle, requests, oracle=True), run(native, requests)
    for text, left, right in zip(texts, expected, actual):
        for key in ("ok", "transcript"):
            assert left[key] == right[key], (repr(text), key, left[key], right[key])
        events = [{key: event[key] for key in ("kind", "text")} for event in right["events"]]
        assert left["events"] == events, (repr(text), "events", left["events"], events)
    print(f"Document Unicode/line endings: {len(texts) * 3} exact checks; 0 differences")


def random_state(native):
    # Random draws cannot match independent processes; assert their range and
    # state behavior, without reducing numeric strings to binary64.
    rows = run(native, [{"op": "record", "text": expression}
                       for expression in ["rand()"] * 32 + ["randi(7)"] * 32 + ["randg(5;0)"] * 8])
    values = [Decimal(row["real"]) for row in rows[:32]]
    assert all(0 <= value < 1 for value in values) and len(set(values)) > 1
    assert all(Decimal(row["real"]) in range(7) for row in rows[32:64])
    assert all(row["real"] == "5" for row in rows[64:])
    process = subprocess.Popen([str(native)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, text=True)
    try:
        def send(request):
            process.stdin.write(json.dumps(request) + "\n")
            process.stdin.flush()
            line = process.stdout.readline()
            assert line, "native engine exited during incremental state check"
            return json.loads(line)
        first = send({"op": "evaluate", "reset": True, "text": "sample=rand()"})
        original = next(v["real"] for v in first["variables"] if v["name"] == "sample")
        second = send({"op": "evaluate", "reset": False, "text": "sample"})
        current = next(v["real"] for v in second["variables"] if v["name"] == "sample")
        assert original == current, "Appending an expression must not redraw previous random assignments"
        third = send({"op": "evaluate", "reset": False, "text": "#+1"})
        assert third["ok"] and len(third["events"]) == 1
    finally:
        process.stdin.close()
        process.wait(timeout=10)
    print("Random/state semantics: 75 checks; 0 failures")


def recalculation_state(native):
    # Explicit Recalculate is LineParser::parseAll on the current calculator;
    # only New/Open starts with an empty calculator and dataset collection.
    rows = run(native, [
        {"op": "evaluate", "reset": True, "text": "saved=7\n3"},
        {"op": "evaluate", "reset": False, "text": "saved+#"},
        {"op": "evaluate", "reset": False, "text": "data([x];x;0;2;1)"},
        {"op": "evaluate", "reset": False, "text": "data([x^2];x;0;2;1)"},
        {"op": "evaluate", "reset": False, "text": "saved"},
        {"op": "evaluate", "reset": True, "text": "saved"},
    ])
    assert rows[0]["ok"] and rows[0]["events"][0]["text"] == "=3"
    assert rows[1]["ok"] and rows[1]["events"][0]["text"] == "=10", "recalculate preserves variable and #"
    assert rows[2]["ok"] and len(rows[2]["datasets"]) == 1
    assert rows[3]["ok"] and len(rows[3]["datasets"]) == 2, "recalculate appends datasets"
    assert rows[2]["datasets"][0] == rows[3]["datasets"][0], "earlier dataset is unchanged"
    assert [v["real"] for v in rows[3]["datasets"][1]["columns"][1]] == ["0", "1", "4"]
    assert rows[4]["ok"] and rows[4]["events"][0]["text"] == "=7", "dataset evaluation preserves variables"
    assert len(rows[4]["datasets"]) == 2
    assert not rows[5]["ok"], "New/Open clears variables"
    assert rows[5]["datasets"] == [], "New/Open clears datasets"
    print("Recalculate/New state: 10 checks; 0 failures")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native", required=True, type=Path)
    parser.add_argument("--document-oracle", required=True, type=Path)
    args = parser.parse_args()
    line_parity(args.native.resolve(), args.document_oracle.resolve())
    state_checks(args.native.resolve())
    document_edges(args.native.resolve(), args.document_oracle.resolve())
    random_state(args.native.resolve())
    recalculation_state(args.native.resolve())


if __name__ == "__main__":
    main()
