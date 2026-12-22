#!/usr/bin/env python3
"""Original base-2..36 syntax and legacy integer overflow regressions.

Reference: Schirm's CalcUnit.pas, getBaseNumber/showbase/valstr.
Expected values use independent Python integer arithmetic and fixtures.
"""
import json
import math
from pathlib import Path
import subprocess
import sys

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/tests/calculator_cli').resolve())
checks = 0


def run(expressions, mode='point'):
    process = subprocess.run([binary, f'--decimal-separator={mode}', *expressions],
                             capture_output=True, text=True, timeout=60)
    if process.returncode:
        sys.exit(f'Calculator exited {process.returncode}: {process.stderr}\n{process.stdout[-1000:]}')
    rows = [json.loads(line) for line in process.stdout.splitlines()]
    assert len(rows) == len(expressions)
    return rows


cases = [('FF_h', 255), ('ff_h', 255), ('FF_16', 255), ('101_b', 5),
         ('77_o', 63), ('hallowelt_36', 48789534109169), ('1.1_2', 1.5),
         ('1,1_2', 1.5), ('.1_b', .5), (',1_b', .5), ('-a,8_h', -10.5),
         ('FF_h+1', 256), ('10_3*10_3', 9), ('sqrt(100_b)', 2),
         ('0x7FFFFFFF', 2147483647), ('0o777', 511), ('0b11111111', 255)]
for base in range(2, 37):
    cases.extend([(f'10_{base}', base), (f'100_{base}', base * base)])
for (expression, expected), row in zip(cases, run([e for e, _ in cases])):
    assert row['ok'] and math.isclose(float(row['real']), expected, rel_tol=2e-15), (expression, row)
    checks += 1

invalid = ['102_b', '8_o', 'g_h', 'z_35', '2_1', '2_37', '1->_1', '1->_37',
           '1i->_h', '1,2,3_b', '0xFFFFFFFFFFFFFFFF', '0x10000000000000000',
           '0o2000000000000000000000', '0b' + '1' * 64]
rows = run(['saved=7', *[e for bad in invalid for e in (f'saved={bad}' if '->' not in bad else bad, 'saved', '2+2')]])
for i, expression in enumerate(invalid):
    error, saved, recovery = rows[1 + 3*i:4 + 3*i]
    assert not error['ok'], (expression, error)
    assert saved['ok'] and float(saved['real']) == 7, (expression, saved)
    assert recovery['ok'] and float(recovery['real']) == 4, (expression, recovery)
    checks += 3

# Original output suffixes, fractional numbers, sign, zero and units. Output
# is parsed again to prove it retains the value, rather than only looking right.
for mode, mark in [('comma', ','), ('point', '.')]:
    fixtures = [('0->_b', '0_b'), ('10.5->_h', 'a' + mark + '8_h'),
                ('-10.5->_h', '-a' + mark + '8_h'), ('255->_h', 'ff_h'),
                ('15m->_h', 'f_hm')]
    for (expression, expected), row in zip(fixtures, run([e for e, _ in fixtures], mode)):
        assert row['ok'] and row['text'] == expected, (expression, row)
        checks += 1
    samples = [0, 1, -1, .5, 1.5, 255, 12345, 1e-20, 1234.125]
    conversions = [(base, number, f'({number})->_{base}') for base in range(2, 37) for number in samples]
    rendered = run([expression for _, _, expression in conversions], mode)
    assert all(row['ok'] and row['text'] for row in rendered)
    parsed = run([row['text'] for row in rendered], mode)
    for (_, expected, expression), row in zip(conversions, parsed):
        assert row['ok'] and math.isclose(float(row['real']), expected, rel_tol=3e-14, abs_tol=1e-35), (expression, row)
        checks += 1

print(f'{checks} radix cases; 0 failures')
