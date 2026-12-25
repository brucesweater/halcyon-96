#!/usr/bin/env python3
"""Lists string literals in the app that look like UI text but are not wrapped in T(...)."""
import re, glob, sys
SPRITE = re.compile(r'^[.kwgdtToOyYrbBnGLpPsSWC#]*$')
files = sys.argv[1:] or sorted(glob.glob('Halcyon96/**/*.swift', recursive=True) + glob.glob('Shared/**/*.swift', recursive=True) + glob.glob('HalcyonWidget/**/*.swift', recursive=True))
for f in files:
    if f.endswith(('Strings.swift', 'Language.swift')): continue
    for n, line in enumerate(open(f), 1):
        if line.strip().startswith('//'): continue
        for m in re.finditer(r'"((?:[^"\\\n]|\\.)*)"', line):
            lit = m.group(1)
            before = line[:m.start()]
            if before.rstrip().endswith('T(') or SPRITE.match(lit) or not re.search(r'[A-Za-z]{2,}', lit): continue
            print(f'{f}:{n}: {line.strip()[:150]}')
            break
