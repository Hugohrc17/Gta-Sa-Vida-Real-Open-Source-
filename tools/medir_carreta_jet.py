"""Mede a carretinha do jet (utiltr1.dff) e o jet ski (seadoo.dff) do Mod Jetski. Uso: python -I tools/medir_carreta_jet.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import img_tools as T
base = r"D:\GTA San Andreas\modloader\Mod Jetski\gta3img"
for nome in ('utiltr1.dff', 'seadoo.dff'):
    g = T.dff_geometrias(open(os.path.join(base, nome), 'rb').read())
    print('==', nome, len(g), 'geometrias')
    for i, (v, tr) in enumerate(g):
        if not v: continue
        xs, ys, zs = zip(*v)
        print(f' geo {i}: n={len(v)} x[{min(xs):.2f},{max(xs):.2f}] y[{min(ys):.2f},{max(ys):.2f}] z[{min(zs):.2f},{max(zs):.2f}]')
    if nome.startswith('utiltr1'):
        todos = [p for v, _ in g for p in v]
        # perfil de altura: para cada faixa de y, maior z entre vertices com |x| < 0.35 (onde o casco apoia) e fora dele
        print(' y   zmax(|x|<.35)  zmax(.35..0.8)')
        y = -2.4
        while y < 2.2:
            a = [p[2] for p in todos if y <= p[1] < y + 0.2 and abs(p[0]) < 0.35]
            b = [p[2] for p in todos if y <= p[1] < y + 0.2 and 0.35 <= abs(p[0]) < 0.8]
            print(f' {y:5.1f} {max(a) if a else float("nan"):6.2f} {max(b) if b else float("nan"):6.2f}')
            y += 0.2
