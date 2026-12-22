#!/usr/bin/env python3
"""Numerical, display, error-recovery and legacy-syntax regression checks."""
import json
import math
from pathlib import Path
import re
import subprocess
import sys

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/tests/calculator_cli').resolve())
cases = []
for row in Path(__file__).with_name('numeric_cases.tsv').read_text().splitlines():
    if not row or row.startswith('#'):
        continue
    expression, target, dimension = row.split('\t')
    if target == 'ERROR':
        expected = {'ok': False}
    else:
        dimensions = {}
        for index, group in enumerate(dimension.split('/')):
            for component in filter(None, group.split('*')):
                unit, power = re.fullmatch(r'([A-Za-z]+)(?:\^(-?\d+))?', component).groups()
                dimensions[unit] = int(power or 1) * (1 if index == 0 else -1)
        expected = {'ok': True, 'si_real': float(target), 'si_imag': 0, 'dimensions': dimensions}
    cases.append((expression, expected))
cases.extend([
    ('1/2', {'fraction': '1/2'}),
    ('0.125', {'fraction': '1/8'}),
    ('-0.5', {'fraction': '-1/2'}),
    ('1e-30', {'fraction': '1e-30'}),
    ('0->hex', {'text': '0x00'}),
    ('0->oct', {'text': '0o0'}),
    ('0->bin', {'text': '0b00000000'}),
    ('seq_a=2;seq_b=3;seq_a+seq_b', {'si_real': 5}),
    ('seq_a', {'si_real': 2}),
    ('IF(1;2;3)', {'si_real': 2}),
    ('seq_a/=0', {'ok': False}),
    ('seq_a', {'si_real': 2}),
    # Delphi parses the line's assignments before evaluating the single result.
    ('seq_a=4;1/0;seq_a=9', {'ok': False}),
    ('seq_a', {'si_real': 9}),
    ('1//ignored+2', {'si_real': 1}),
    ('1/*ignored*/+2/*second*/+3', {'si_real': 6}),
    ('log3(81)', {'si_real': 4}),
    ('2log3(81)', {'si_real': 8}),
    ('sqrt(4m^2)', {'si_real': 2}),
    ('sqrt((1°C)^2)', {'si_real': 274.15}),
    # Explicit calls take precedence over imaginary i plus a unit plus a group.
    ('im(2+3i)', {'si_real': 3, 'si_imag': 0, 'dimensions': {}}),
    ('2im(2+3i)', {'si_real': 6, 'si_imag': 0, 'dimensions': {}}),
    ('ims(x)=x+1', {'ok': True}),
    ('ims(2)', {'si_real': 3, 'si_imag': 0, 'dimensions': {}}),
    ('2ims(2)(3)', {'si_real': 18, 'si_imag': 0, 'dimensions': {}}),
    ('ims(3)', {'si_real': 4, 'si_imag': 0, 'dimensions': {}}),
    ('iN(x)=x*2', {'ok': True}),
    ('iN(3)', {'si_real': 6, 'si_imag': 0, 'dimensions': {}}),
    ('ims(0)=', {'ok': True}),
    ('ims(2)', {'si_real': 0, 'si_imag': .002, 'dimensions': {'s': 1}}),
    ('f(x)=x^2', {'ok': True}),
    ('f(2)', {'si_real': 4}),
    ('f(3)', {'si_real': 9}),
    ('f(2m)', {'si_real': 4, 'dimensions': {'m': 2}}),
    ('x=1min', {'ok': True}),
    ('f(2s)', {'si_real': 4, 'dimensions': {'s': 2}}),
    ('x', {'si_real': 60, 'dimensions': {'s': 1}}),
    ('g(x)=f(x)+1', {'ok': True}),
    ('g(2)', {'si_real': 5}),
    ('g(3)', {'si_real': 10}),
    ('bad(x)=1/x', {'ok': True}),
    ('bad(0)', {'ok': False}),
    ('x', {'si_real': 60, 'dimensions': {'s': 1}}),
])
try:
    result = subprocess.run([binary, *(expression for expression, _ in cases)],
                            capture_output=True, text=True, timeout=45)
except subprocess.TimeoutExpired:
    sys.exit('FAIL: numerical regression timed out')
if result.returncode:
    sys.exit(f'FAIL: calculator exited {result.returncode}\n{result.stderr}\n{result.stdout}')
records = [json.loads(line) for line in result.stdout.splitlines()]
if len(records) != len(cases):
    sys.exit(f'FAIL: expected {len(cases)} result records, got {len(records)}')
failures = []
for (expression, expected), actual in zip(cases, records):
    expected.setdefault('ok', True)
    for key, target in expected.items():
        observed = actual.get(key)
        if key in ('si_real', 'si_imag'):
            matches = observed is not None and math.isclose(float(observed), target, rel_tol=2e-12, abs_tol=1e-12)
        elif key == 'dimensions':
            matches = observed is not None and {k: float(v) for k, v in observed.items()} == target
        else:
            matches = observed == target
        if not matches:
            failures.append(f'{expression}: {key}: expected {target!r}, got {observed!r}')
for failure in failures:
    print('FAIL', failure)
print(f'{len(cases)} numerical regression cases; {len(failures)} failed assertions')
sys.exit(bool(failures))
