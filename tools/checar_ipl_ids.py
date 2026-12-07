"""Lista modelos usados num IPL que nenhum IDE CARREGADO (gta.dat/default.dat + modloader) define.
Uso: python -I tools/checar_ipl_ids.py <ipl>"""
import glob, os, re, sys
root = r"D:\GTA San Andreas"
loaded = []
for dat in ('gta.dat', 'default.dat'):
    p = os.path.join(root, 'data', dat)
    if os.path.exists(p):
        for l in open(p, errors='ignore'):
            m = re.match(r'\s*IDE\s+(\S+)', l, re.I)
            if m: loaded.append(os.path.join(root, m.group(1).replace('\\', os.sep)))
files = loaded + glob.glob(root + r"\modloader\**\*.ide", recursive=True)
ids = {}
for f in files:
    if not os.path.exists(f): print('ide ausente:', f); continue
    sec = None
    for l in open(f, errors='ignore'):
        l = l.split('#')[0].strip()
        if not l: continue
        if l == 'end': sec = None; continue
        if sec is None: sec = l; continue
        p = [x.strip() for x in l.split(',')]
        if p[0].isdigit(): ids[int(p[0])] = f
bad = {}; on = False
for l in open(sys.argv[1], errors='ignore'):
    l = l.strip()
    if l == 'inst': on = True; continue
    if l == 'end': on = False; continue
    if on:
        p = [x.strip() for x in l.split(',')]
        if int(p[0]) not in ids: bad[int(p[0])] = p[1]
print(len(ids), 'ids; indefinidos:', bad)
