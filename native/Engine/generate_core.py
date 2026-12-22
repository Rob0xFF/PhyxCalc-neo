#!/usr/bin/env python3
"""Mechanically adapt the established C++ engine to our own standard-library API.

The math/parser bodies and numeric backend are retained. No Qt source is copied:
Compat is independently implemented using C++ and the system Unicode library.
"""
from pathlib import Path
import re, hashlib, json, sys, xml.etree.ElementTree as ET

here = Path(__file__).resolve().parent
root = here.parents[1]
out = here / 'Core'
checking = '--check' in sys.argv
if not checking: out.mkdir(exist_ok=True)
differences = []
def emit(path, text):
    if path.exists() and path.read_text() == text: return
    if checking: differences.append(str(path.relative_to(here)))
    else: path.write_text(text)
names = ['phyxcalculator', 'phyxunit', 'phyxcompoundunit', 'phyxunitsystem',
         'phyxvariable', 'phyxvariablemanager', 'qearleyparser']
manifest = {}
for name in names:
    for suffix in ['.cpp', '.h']:
        source = root / (name + suffix)
        text = source.read_text()
        manifest[source.name] = hashlib.sha256(source.read_bytes()).hexdigest()
        text = re.sub(r'^#include <Q[^>]+>\n', '', text, flags=re.M)
        text = text.replace('#include "global.h"', '#include "NativeNumeric.h"')
        text = text.replace('#include "phynumeric.h"', '#include "../../../phynumeric.h"')
        text = '#include "../Compat/NativeSupport.h"\n' + text
        def signals(match):
            body = match.group(1)
            def signal(m):
                name, args = m.group(1), m.group(2)
                types = ', '.join(a.strip().rsplit(' ', 1)[0] for a in args.split(',')) if args.strip() else ''
                return f'std::function<void({types})> {name} = []({types}) {{}};'
            return 'public:\n' + re.sub(r'void\s+(\w+)\(([^)]*)\);', signal, body)
        text = re.sub(r'signals:\s*(.*?)(?=\n(?:public|private|protected)\s*(?:slots)?:)', signals, text, flags=re.S)
        def connection(m):
            target, signal, types, method = m.groups()
            ts = [t.strip() for t in types.split(',')] if types.strip() else []
            arguments = ', '.join(f'{t} a{i}' for i,t in enumerate(ts))
            values = ', '.join(f'a{i}' for i in range(len(ts)))
            return f'{target}->{signal} = [this]({arguments}) {{ {method}({values}); }};'
        text = re.sub(r'connect\((\w+),\s*SIGNAL\((\w+)\(([^)]*)\)\),\s*this,\s*SLOT\((\w+)\([^)]*\)\)\);', connection, text)
        text = text.replace('disconnect(m_unit, NULL, this, NULL);',
            'm_unit->offsetValue = [](PhyxFloatDataType) {};\n    m_unit->scaleValue = [](PhyxFloatDataType) {};')
        emit(out / source.name, text)
for name in ['phynumeric.h','global.h','settings/grammar.txt','settings/definitions.txt','settings/symbols.txt','l10n/phyxcalc_de.ts','l10n/phyxcalc_en.ts']:
    manifest[name] = hashlib.sha256((root/name).read_bytes()).hexdigest()
emit(out/'source-hashes.json', json.dumps(manifest, indent=2)+'\n')

numeric = (root/'global.h').read_text()
macros = '\n'.join(l for l in numeric.splitlines() if l.startswith('#define PHYX_FLOAT_') or l.startswith('#define FRACTION_'))
emit(out/'NativeNumeric.h', '#pragma once\n#include "../../../phynumeric.h"\n'+macros+'\n')
resources = {':/settings/grammar': root/'settings/grammar.txt',
             ':/settings/definitions.txt': root/'settings/definitions.txt',
             ':/settings/symbols.txt': root/'settings/symbols.txt'}
items = []
for name, path in resources.items():
    data = path.read_text()
    items.append('{"'+name+'", R"PHYX_RESOURCE('+data+')PHYX_RESOURCE"}')
emit(out/'Resources.h', '#pragma once\n#include <map>\n#include <string>\ninline const std::map<std::string,std::string> phyxResources = {\n'+',\n'.join(items)+'\n};\n')

messages = {}
for context in ET.parse(root/'l10n/phyxcalc_de.ts').getroot().findall('context'):
    if context.findtext('name') != 'PhyxCalculator': continue
    for message in context.findall('message'):
        source, translation = message.findtext('source'), message.findtext('translation')
        if source and translation: messages[source] = translation
items = ['{'+json.dumps(k,ensure_ascii=False)+','+json.dumps(v,ensure_ascii=False)+'}' for k,v in messages.items()]
translationHeader = '#pragma once\n#include <map>\n#include <string>\ninline const std::map<std::string,const char *> phyxGerman = {\n'+',\n'.join(items)+'\n};\n'
messages = {'Ungültige Einheitendefinition.': 'Invalid unit definition.'}
for context in ET.parse(root/'l10n/phyxcalc_en.ts').getroot().findall('context'):
    if context.findtext('name') != 'CustomUnitStore': continue
    for message in context.findall('message'):
        source, translation = message.findtext('source'), message.findtext('translation')
        if source and translation: messages[source] = translation
items = ['{'+json.dumps(k,ensure_ascii=False)+','+json.dumps(v,ensure_ascii=False)+'}' for k,v in messages.items()]
translationHeader += '\ninline const std::map<std::string,const char *> phyxEnglish = {\n'+',\n'.join(items)+'\n};\n'
emit(out/'Translations.h', translationHeader)
if differences:
    raise SystemExit('Generated core drift: '+', '.join(differences))
if checking: print('Generated core matches the original sources and mechanical transformation.')
