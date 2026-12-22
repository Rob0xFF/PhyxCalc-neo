#!/usr/bin/env python3
"""Original decimal auto mode and unambiguous comma arguments, plus fixed overrides."""
import json
import math
from pathlib import Path
import subprocess
import sys

binary = str(Path(sys.argv[1] if len(sys.argv) > 1 else 'build/tests/calculator_cli').resolve())
failures = []
checked = 0


def run(arguments, cases, label):
    global checked
    process = subprocess.run([binary, *arguments], capture_output=True, text=True, timeout=45)
    if process.returncode:
        sys.exit(f'FAIL: {label}: calculator exit {process.returncode}\n{process.stderr}')
    records = [json.loads(line) for line in process.stdout.splitlines()]
    if len(records) != len(cases):
        sys.exit(f'FAIL: {label}: expected {len(cases)} records, got {len(records)}')
    for (expression, expected), actual in zip(cases, records):
        checked += 1
        for key, target in {'ok': True, **expected}.items():
            observed = actual.get(key)
            if key in ('real', 'imag', 'si_real', 'si_imag'):
                matches = observed is not None and math.isclose(float(observed), target,
                                                               rel_tol=2e-12, abs_tol=1e-12)
            elif key == 'dimensions':
                matches = observed is not None and {k: float(v) for k, v in observed.items()} == target
            else:
                matches = observed == target
            if not matches:
                failures.append(f'{label}: {expression}: {key}: expected {target!r}, got {observed!r}')


for mode, separator in [('comma', ','), ('point', '.')]:
    cases = []

    def value(expression, expected, formatted=None, imaginary=0):
        fields = {'real': expected, 'imag': imaginary, 'dimensions': {}}
        if formatted is not None:
            display = formatted.replace('.', separator)
            fields.update(format1=display, format2=display, format3=display,
                          formatted_number=display)
        cases.append((expression, fields))

    value('1,5+2', 3.5, '3.5')
    value('1.5+2', 3.5, '3.5')
    value(',5+,25', .75, '0.75')
    value('.5+.25', .75, '0.75')
    value('-1,25+0.5', -.75, '-0.75')
    value('1,25e-3', .00125, '0.00125')
    value('1,25E+3', 1250, '1250')
    value('1,234', 1.234, '1.234')  # Never a thousands separator.
    value('1,5+2,25i', 1.5, '1.5+2.25i', imaginary=2.25)
    value('1.5+2.25i', 1.5, '1.5+2.25i', imaginary=2.25)
    value('i2,5', 0, '2.5i', imaginary=2.5)
    value('sqrt(2,25)', 1.5, '1.5')
    value('max(1,5;2,25)', 2.25, '2.25')
    value('max(1,5,2,25)', 2.25, '2.25')
    value('max(1,5)', 5, '5')
    value('max((1,2),3)', 3, '3')
    value('max(1,(2,3))', 2.3, '2.3')
    value('max(1,2;3)', 3, '3')
    value('max(1;2,3)', 2.3, '2.3')
    value('max(1.2,3.4)', 3.4, '3.4')
    value('max(1,2.3)', 2.3, '2.3')
    value('max(min(1.5,2.25),0.5)', 1.5, '1.5')
    value('min(1.5;2.25)', 1.5, '1.5')
    value('avg(1,5;2.5)', 2, '2')
    value('gcd(48;18)', 6, '6')
    value('gcd(48,18)', 6, '6')
    value('logn(3,81)', 4, '4')
    value('IF(1,2,3)', 2, '2')
    value('lcm(12;18)', 36, '36')
    value('logn(3;81)', 4, '4')
    value('polar(2,5;0)', 2.5, '2.5')
    value('IF(1;2,5;3,5)', 2.5, '2.5')
    value('max(min(1,5;2,25);0,5)', 1.5, '1.5')
    value('1,5 // , commas in comments do not change numbers', 1.5, '1.5')
    cases.extend([
        ('1,25m+50cm', {'si_real': 1.75, 'dimensions': {'m': 1},
                        'format2': '1' + separator + '75m'}),
        ('1,5l->m^3', {'real': .0015, 'converted': 'm^3',
                       'formatted_number': '0' + separator + '0015'}),
        ('0,125', {'real': .125, 'fraction': '1/8'}),
        ('scale(x)=x*1,5', {}),
        ('scale(2,5)', {'real': 3.75}),
        ('combine(a,b)=a+2*b', {}),
        ('combine(1,5,2,25)', {'real': 6}),
        ('combine(1,5;2,25)', {'real': 6}),
        ('combine(1.5;2.25)', {'real': 6}),
        ('combine(0;0)=', {}),
        ('combine(a;b)=a-b', {}),
        ('combine(1,5;2,25)', {'real': -.75}),
        ('first=1,5;second=2,25;first+second', {'real': 3.75}),
        ('data([x*1,5];x;0;1;0,5)', {}),
        ('data([x],x,0,1)', {}),
        ('"name,with.dot"=1,5', {}),
        ('name,with.dot', {'real': 1.5}),
        ('name.with.dot', {'ok': False}),  # Quoted names must not be globally normalized.
        ('guard=9', {}),
    ])
    for expression in ('1,2,3', '1.2,3', '1,2.3', '1.234,56',
                       'max(1,2,3)', 'max(1,2,3+4)',
                       'combine(1,2,3)', 'IF(1,2,3,4)',
                       'max(1,max(2,3,4))', 'guard=max(1,2,3)',
                       'guard=2,missing=3', 'guard=2,3,4'):
        cases.append((expression, {'ok': False}))
    cases.extend([
        ('guard', {'real': 9}),  # Failed comma statements must have no assignment effects.
        ('missing', {'ok': False}),
        ('2,5+1', {'real': 3.5, 'format1': '3' + separator + '5'}),
    ])
    run([f'--decimal-separator={mode}', *[expression for expression, _ in cases]], cases, mode)

# Changing display settings must preserve variables and user-defined function bodies.
switches = [
    '--decimal-separator=comma', 'saved=1,25', 'shift(x)=x+0,5', 'shift(saved)',
    '--decimal-separator=point', 'saved', 'shift(saved)', '1,5+2',
    '--decimal-separator=comma', 'saved', 'shift(saved)', '1.5+2',
]
run(switches, [
    ('saved=1,25', {}), ('shift(x)=x+0,5', {}),
    ('shift(saved)', {'real': 1.75, 'format1': '1,75'}),
    ('saved', {'real': 1.25, 'format1': '1.25'}),
    ('shift(saved)', {'real': 1.75, 'format1': '1.75'}),
    ('1,5+2', {'real': 3.5, 'format1': '3.5'}),
    ('saved', {'real': 1.25, 'format1': '1,25'}),
    ('shift(saved)', {'real': 1.75, 'format1': '1,75'}),
    ('1.5+2', {'real': 3.5, 'format1': '3,5'}),
], 'setting changes')

# Automatic output tracks numeric tokens, including cached function bodies.
# Integer literals and argument commas preserve the preceding decimal choice.
automatic = [
    ('1,5', {'real': 1.5, 'format1': '1,5'}),
    ('3/2', {'real': 1.5, 'format1': '1,5'}),
    ('max(1,2)', {'real': 2}),
    ('3/2', {'real': 1.5, 'format1': '1,5'}),
    ('1.25', {'real': 1.25, 'format1': '1.25'}),
    ('max(1,2)', {'real': 2}),
    ('3/2', {'real': 1.5, 'format1': '1.5'}),
    ('1,5+2.25', {'real': 3.75, 'format1': '3.75'}),
    ('1.5+2,25', {'real': 3.75, 'format1': '3,75'}),
    ('1.5 // ,5 is only a comment', {'real': 1.5, 'format1': '1.5'}),
    ('"comma,name"=2', {}),
    ('comma,name/4', {'real': .5, 'format1': '0.5'}),
    ('saved=1,25', {}),
    ('saved', {'real': 1.25, 'format1': '1,25'}),
    ('shift(x)=x+0.5', {}),
    ('shift(saved)', {'real': 1.75, 'format1': '1.75'}),
    ('1,5', {'real': 1.5, 'format1': '1,5'}),
    ('shift(saved)', {'real': 1.75, 'format1': '1.75'}),
    ('1,1_2', {'real': 1.5, 'format1': '1,5'}),
    ('1.1_2', {'real': 1.5, 'format1': '1.5'}),
    ('1,5->_h', {'text': '1,8_h'}),
    ('1.5->_h', {'text': '1.8_h'}),
    ('max(1,2,3)', {'ok': False}),
    ('saved', {'real': 1.25, 'format1': '1.25'}),
]
run(['--decimal-separator=auto', *[expression for expression, _ in automatic]], automatic, 'automatic')
run(['--decimal-separator=point', '1,25', '--decimal-separator=auto', '3/2',
     '--decimal-separator=comma', '1.25', '--decimal-separator=auto', '3/2'], [
    ('1,25', {'real': 1.25, 'format1': '1.25'}),
    ('3/2', {'real': 1.5, 'format1': '1,5'}),
    ('1.25', {'real': 1.25, 'format1': '1,25'}),
    ('3/2', {'real': 1.5, 'format1': '1.5'}),
], 'return to automatic')

for failure in failures:
    print('FAIL', failure)
print(f'{checked} decimal-separator cases; {len(failures)} failed assertions')
sys.exit(bool(failures))
