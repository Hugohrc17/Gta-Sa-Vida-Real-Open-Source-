"""Procura bombas de gasolina nos IPLs do jogo (texto e binários do gta3.img) e agrupa em postos."""
import struct, glob, os, sys, re
IMG = r'D:\GTA San Andreas\models\gta3.img'
MODELOS = {1676, 1686, 3465, 1244}
pts = []
d = open(IMG, 'rb').read()
n = struct.unpack_from('<I', d, 4)[0]
for i in range(n):
    off, sz, szc, nome = struct.unpack_from('<IHH24s', d, 8 + i * 32)
    nome = nome.split(b'\0')[0].decode('latin1').lower()
    if not nome.endswith('.ipl'):
        continue
    b = d[off * 2048: off * 2048 + (sz or szc) * 2048]
    if b[:4] != b'bnry':
        continue
    cnt, = struct.unpack_from('<I', b, 4)
    ioff, = struct.unpack_from('<I', b, 0x1C)
    for k in range(cnt):
        x, y, z, qx, qy, qz, qw, mid, inter, lod = struct.unpack_from('<7fIIi', b, ioff + k * 40)
        if mid in MODELOS and inter == 0:
            pts.append((mid, x, y, z))
for f in glob.glob(r'D:\GTA San Andreas\data\maps\**\*.ipl', recursive=True):
    sec = None
    for l in open(f, errors='ignore'):
        l = l.strip()
        if l in ('inst', 'end'):
            sec = l == 'inst'
            continue
        if sec:
            p = [a.strip() for a in l.split(',')]
            if len(p) >= 6 and p[0].isdigit() and int(p[0]) in MODELOS and p[2] == '0':
                pts.append((int(p[0]), float(p[3]), float(p[4]), float(p[5])))
print(len(pts), 'bombas')
grupos = []
for m, x, y, z in pts:
    for g in grupos:
        if (g[0] - x) ** 2 + (g[1] - y) ** 2 < 40 ** 2:
            g[2].append((x, y, z)); break
    else:
        grupos.append([x, y, [(x, y, z)]])
for g in sorted(grupos, key=lambda g: g[0]):
    xs = [p[0] for p in g[2]]; ys = [p[1] for p in g[2]]; zs = [p[2] for p in g[2]]
    print(f'{sum(xs)/len(xs):9.1f} {sum(ys)/len(ys):9.1f} {sum(zs)/len(zs):6.1f}  bombas={len(g[2])}')
