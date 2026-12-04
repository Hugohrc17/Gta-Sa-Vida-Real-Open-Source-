"""Renderiza vistas de topo/frente de modelos DFF do gta_int.img (para alinhar moveis)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img_tools import *
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
img = r'D:\GTA San Andreas\models\gta_int.img'
nomes = sys.argv[1:] or ['officedesk1.dff', 'pc_1.dff', 'kb_swivelchair1.dff']
idx = {n.lower(): (o, s) for n, o, s in listar_img(img)}
fig, axs = plt.subplots(2, len(nomes), figsize=(5 * len(nomes), 9), squeeze=False)
for col, nome in enumerate(nomes):
    gs = dff_geometrias(ler_entrada(img, *idx[nome]))
    vs = [v for g in gs for v in g[0]]
    xs, ys, zs = zip(*vs)
    print(f'{nome}: X[{min(xs):.2f},{max(xs):.2f}] Y[{min(ys):.2f},{max(ys):.2f}] Z[{min(zs):.2f},{max(zs):.2f}]')
    for row, (i, j, lab) in enumerate([(0, 1, 'topo X,Y'), (0, 2, 'frente X,Z')]):
        ax = axs[row][col]
        for verts, tris in gs:
            for a, b, c in tris:
                p = [verts[a], verts[b], verts[c], verts[a]]
                ax.plot([q[i] for q in p], [q[j] for q in p], 'k-', lw=0.3)
        ax.set_title(f'{nome} {lab}'); ax.set_aspect('equal'); ax.grid(True)
        ax.axhline(0, color='r', lw=0.8); ax.axvline(0, color='r', lw=0.8)
os.makedirs(os.path.join(os.path.dirname(__file__), 'out'), exist_ok=True)
plt.tight_layout(); plt.savefig(os.path.join(os.path.dirname(__file__), 'out', 'moveis.png'), dpi=80)
