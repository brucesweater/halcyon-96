#!/usr/bin/env python3
"""Lists every English UI key and whether Strings.swift has Chinese and Spanish for it.
   Tools/check-strings.py            -> summary + missing keys
   Tools/check-strings.py --keys     -> all keys, one per line (Python repr)"""
import re, glob, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))

def unescape(s):
    s = re.sub(r'\\u\{([0-9a-fA-F]+)\}', lambda m: chr(int(m.group(1), 16)), s)
    return s.replace('\\n', '\n').replace('\\"', '"').replace('\\\\', '\\')

LIT = r'"((?:[^"\\\n]|\\.)*)"'
keys = []
def add(k):
    k = unescape(k)
    if k not in keys: keys.append(k)

for f in sorted(glob.glob('Halcyon96/**/*.swift', recursive=True) + glob.glob('Shared/**/*.swift', recursive=True) + glob.glob('HalcyonWidget/**/*.swift', recursive=True)):
    if f.endswith('Strings.swift'): continue
    src = open(f).read()
    for m in re.finditer(r'\bT\(' + LIT, src): add(m.group(1))

def block(path, start, end):
    s = open(path).read(); i = s.index(start); return s[i:s.index(end, i)]
# Keys that reach T() through a variable.
for lit in re.findall(r'case \.\w+: ' + LIT, block('Halcyon96/System/Windows.swift', 'var englishTitle', 'var defaultIcon')): add(lit)
for lit in re.findall(LIT, block('Halcyon96/Apps/SystemApps.swift', 'static let tipsEnglish', ']')): add(lit)
for lit in re.findall(r'case [^:]+: ' + LIT, block('Halcyon96/Games/QuestModel.swift', 'var name: String', 'var char')): add(lit)
for lit in re.findall(r'case [^:]+: ' + LIT, block('Halcyon96/Games/QuestMaker.swift', 'private static func hint', 'private func markDirty')): add(lit)
art = open('Shared/PetArt.swift').read()
for lit in re.findall(r'Body\(name: ' + LIT, art): add(lit)
for lit in re.findall(r'\(' + LIT + r', \[', art): add(lit)
for lit in re.findall(r'\(' + LIT + r', 0x', art): add(lit)   # colour names (ID card)
for lit in re.findall(LIT, block('Shared/PetArt.swift', 'static let patterns', '\n')): add(lit)
for lit in re.findall(LIT, block('Halcyon96/Apps/TuneBox.swift', 'static let voices', '\n')): add(lit)

for lit in re.findall(r'\("\w+", ' + LIT, block('Halcyon96/System/Haptics.swift', 'static let steps', '    ]')): add(lit)
for lit in re.findall(r'\(' + LIT + r', \.', block('Halcyon96/Apps/SystemApps.swift', 'static let sounds', '    ]')): add(lit)
for lit in re.findall(r'\(' + LIT + r', (?:nil|"AppIcon)', block('Halcyon96/Apps/SystemApps.swift', 'static let appIcons', '    ]')): add(lit)
skip = {k for k in keys if not re.search(r'[A-Za-z]', k)}
keys = [k for k in keys if k not in skip]
if '--keys' in sys.argv:
    for k in keys: print(repr(k))
    sys.exit()

tbl = open('Shared/Strings.swift').read()
def table(name):
    i = tbl.index(f'static let {name}')
    body = tbl[i:tbl.index('\n    ]', i)] if '\n    ]' in tbl[i:] else tbl[i:]
    return {unescape(a) for a, _ in re.findall(LIT + r'\s*:\s*' + LIT, body)}
zh, es = table('zh'), table('es')
mz = [k for k in keys if k not in zh]; me = [k for k in keys if k not in es]
print(f'{len(keys)} keys; missing zh {len(mz)}, es {len(me)}; unused zh {len(zh - set(keys))}, es {len(es - set(keys))}')
for k in sorted(set(mz) | set(me)): print('  missing', 'zh' if k in mz else '  ', 'es' if k in me else '  ', repr(k))
for k in sorted((zh | es) - set(keys)): print('  unused', repr(k))
sys.exit(1 if mz or me else 0)
