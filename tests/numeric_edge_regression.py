#!/usr/bin/env python3
"""Regressions for reproduced numerical errors and safe recovery.

Nearest-even round and dimensionless sign/heaviside follow the original
Delphi CalcUnit.pas (v_round and the u_0 grammar actions).
Reciprocal inverse definitions: https://dlmf.nist.gov/4.23#ii and
https://dlmf.nist.gov/4.37#ii. Expected values below are independent fixtures.
"""
import json
import math
from pathlib import Path
import subprocess
import sys

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/tests/calculator_cli').resolve())
cases = []


def value(expression, real, imaginary=0, dimensions=None):
    cases.append((expression, {'ok': True, 'real': real, 'imag': imaginary,
                              'dimensions': dimensions or {}}))


def error(expression):
    cases.append((expression, {'ok': False}))
    value('2,5+1', 3.5)  # A failed expression must not poison the next one.


for expression, expected in [
    ('round(0,5)', 0), ('round(1,5)', 2), ('round(2,5)', 2), ('round(3,5)', 4),
    ('round(-0,5)', 0), ('round(-1,5)', -2), ('round(-2,5)', -2), ('round(-3,5)', -4),
    ('round(2,499999)', 2), ('round(2,500001)', 3),
    ('round(-2,499999)', -2), ('round(-2,500001)', -3),
    ('int(-1,9)', -1), ('trunc(-1,9)', -1), ('floor(-1,9)', -2), ('ceil(-1,9)', -1),
    ('arccot(1)', math.pi / 4), ('arccot(-1)', -math.pi / 4), ('arccot(0)', math.pi / 2),
    ('arcsec(2)', math.pi / 3), ('arccsc(2)', math.pi / 6),
    ('arccoth(2)', .5493061443340548457), ('arcsech(0,5)', 1.3169578969248167086),
    ('arccsch(2)', .4812118250596034475),
    ('cot(arccot(2))', 2), ('sec(arcsec(2))', 2), ('csc(arccsc(2))', 2),
    ('coth(arccoth(2))', 2), ('sech(arcsech(0,5))', .5), ('csch(arccsch(2))', 2),
    ('sign(-2m)', -1), ('sign(0m)', 0), ('sign(2m)', 1),
    ('heaviside(-2m)', 0), ('heaviside(0m)', 1), ('heaviside(2m)', 1),
    ('sign(-2m)+1', 0), ('heaviside(2m)+1', 2),
    ('logn(2;8)', 3), ('logn(0,5;8)', -3), ('0!', 1), ('5!', 120),
    ('bcd(0x1234)', 1234), ('tobcd(1234)', 4660), ('bcd(tobcd(1234))', 1234),
]:
    value(expression, expected)

# Keep ordinary complex arithmetic available; errors are about undefined or
# non-finite results, not a blanket restriction to real-valued calculations.
value('sqrt(3+4i)', 2, 1)
value('exp(1i*pi)', -1)
value('ln(1i)', 0, math.pi / 2)
value('abs((3+4i)*1m)', 5, dimensions={'m': 1})
value('norm((3+4i)*1m)', 25, dimensions={'m': 2})

for expression in [
    'logn(0;2)', 'logn(1;2)', 'logn(2;0)', 'ln(0)', '0^-1',
    'exp(12000)', 'round(exp(12000))', 'trunc(0^-1)', '1e4932*1e4932',
    '1e4932km', 'cot(0)', 'csc(0)', 'coth(0)', 'csch(0)',
    'arcsec(0)', 'arccsc(0)', 'arcsech(0)', 'arccsch(0)',
    'arctanh(1)', 'arccoth(1)', '1755!',
    'bcd(0xFA)', 'bcd(0x1A)', 'tobcd(10000000000000000)', 'tobcd(8000000000000000)',
]:
    error(expression)

cases.append(('saved=7', {'ok': True}))
for expression in ('saved=exp(12000)', 'saved=logn(0;2)', 'saved*=1e4932', 'saved+=1/0'):
    error(expression)
    value('saved', 7)
cases.extend([
    ('unstable(x)=round(exp(x))', {'ok': True}),
    ('unstable(12000)', {'ok': False}),
])
value('unstable(0)', 1)
value('saved', 7)

process = subprocess.run([binary, *[expression for expression, _ in cases]],
                         capture_output=True, text=True, timeout=45)
if process.returncode:
    sys.exit(f'FAIL: calculator crashed or exited {process.returncode}\n{process.stderr}\n{process.stdout[-2000:]}')
records = [json.loads(line) for line in process.stdout.splitlines()]
if len(records) != len(cases):
    sys.exit(f'FAIL: expected {len(cases)} records, got {len(records)}')
failures = []
for (expression, expected), actual in zip(cases, records):
    for key, target in expected.items():
        observed = actual.get(key)
        if key in ('real', 'imag'):
            matches = observed is not None and math.isclose(float(observed), target,
                                                           rel_tol=2e-12, abs_tol=1e-12)
        elif key == 'dimensions':
            matches = observed is not None and {k: float(v) for k, v in observed.items()} == target
        else:
            matches = observed == target
        if not matches:
            failures.append(f'{expression}: {key}: expected {target!r}, got {observed!r}')
for failure in failures:
    print('FAIL', failure)
print(f'{len(cases)} numerical edge cases; {len(failures)} failed assertions')
sys.exit(bool(failures))
