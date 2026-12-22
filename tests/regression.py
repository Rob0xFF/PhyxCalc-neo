#!/usr/bin/env python3
"""Exercise the real parser, definitions, arithmetic and all display modes."""
import json
import math
from pathlib import Path
import subprocess
import sys

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/tests/calculator_cli').resolve())
cases = []

def value(expression, expected, dimensions=None, **fields):
    cases.append((expression, dict(si_real=expected, si_imag=0,
                                  dimensions=dimensions or {}, **fields)))

def error(expression):
    cases.append((expression, {'ok': False}))

value('2+3*4', 14)
value('(2+3)*4', 20)
value('(2)³', 8)
value('0xff', 255)
value('0xAb', 171)
value('sin(30°)', .5)
value('cos(60°)', .5)
value('sqrt(4m^2)', 2, {'m': 1})
value('root3(8m^3)', 2, {'m': 1})
value('(1m)^0+1', 2)
value('1l+1m^3', 1.001, {'m': 3})
value('1m^3+1l', 1.001, {'m': 3})
value('1min*1Hz', 60, unit='')
value('1min+1s', 61, {'s': 1}, prefixed='61s')
value('1min-1s', 59, {'s': 1})
value('1J+1W*1h', 3601, {'kg': 1, 'm': 2, 's': -2})
value('1bar*1m^2', 100000, {'kg': 1, 'm': 1, 's': -2})
value('(1min)^2/(1s)^2', 3600)
value('1kg*1m/1s^2', 1, {'kg': 1, 'm': 1, 's': -2})
value('1N*1min', 60, {'kg': 1, 'm': 1, 's': -1})
value('1lb*1m/1s^2', .453592, {'kg': 1, 'm': 1, 's': -2})
value('{1min}', 60)
value('{2cm}', .02)
value('R_*1mol*1K/1J', 8.314510)
value('1lm/1cd', 1)
value('1Lj/(1yr*c0_)', 1)
value('1dm^3', .001, {'m': 3})
value('2cm^2', .0002, {'m': 2})
value('(2cm)^2', .0004, {'m': 2})
value('100cm^2', .01, {'m': 2})
value('2m^0', 2)
value('1cm^-2', 10000, {'m': -2})
value('sqrt(4min^2)', 120, {'s': 1})
value('1kWh', 3600000, {'kg': 1, 'm': 2, 's': -2})
value('1Wh', 3600, {'kg': 1, 'm': 2, 's': -2})
value('1l', .001, {'m': 3}, format3='0.001m³', format2='1l')
value('1°C', 274.15, {'K': 1})
value('0°C->K', 273.15, converted='K')
value('0°C->°F', 32, converted='°F')
value('32°F->°C', 0, converted='°C')
value('100°C->°F', 212, converted='°F')
value('20m/s->km/h', 72, converted='km/h')
value('1l->m^3', .001, converted='m^3')
value('1ml->cm^3', 1, converted='cm^3')
value('1kWh->J', 3600000, converted='J')
value('1Wh->J', 3600, converted='J')
value('1cm^2->mm^2', 100, converted='mm^2')
value('gcd(0;5)', 5)
value('gcd(5;0)', 5)
value('gcd(0;0)', 0)
value('gcd(48;18)', 6)
value('lcm(0;0)', 0)
value('lcm(12;18)', 36)
error('1m+1s')
# Original conversion retains the physical dimension through a correction
# factor. The displayed coefficient and suffix must parse back to one metre.
value('1m->s', 1, converted='s*1m/s')
value('1s*1m/s', 1, dimensions={'m': 1})
error('1mod0')
error('1<<-1')
error('1<<64')
error('root0(8m^3)')
error('sin(1m)')
value('2+2', 4)  # errors must not poison the next expression
cases.append(('duration=1min', {'ok': True}))
value('duration+1s', 61, {'s': 1})
value('duration+1s', 61, {'s': 1})  # cached parse tree and variable copies
value('duration->s', 60, converted='s')
value('duration', 60, {'s': 1})  # formatting and conversions must not mutate it

try:
    process = subprocess.run([binary, *(expr for expr, _ in cases)],
                             capture_output=True, text=True, timeout=45)
except subprocess.TimeoutExpired:
    sys.exit('FAIL: calculator timed out (possible arithmetic infinite loop)')
if process.returncode:
    print(process.stdout)
    sys.exit(f'FAIL: calculator exit {process.returncode}\n{process.stderr}')
records = [json.loads(line) for line in process.stdout.splitlines()]
if len(records) != len(cases):
    sys.exit(f'FAIL: expected {len(cases)} records, got {len(records)}')
failures = []
for (expression, expected), actual in zip(cases, records):
    expected.setdefault('ok', True)
    for key, target in expected.items():
        observed = actual.get(key)
        if key in ('si_real', 'si_imag'):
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
print(f'{len(cases)} regression cases; {len(failures)} failed assertions')
sys.exit(bool(failures))
