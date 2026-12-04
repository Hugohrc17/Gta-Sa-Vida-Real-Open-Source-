"""Mostra o cabeçalho RenderWare (tipo, tamanho, versão) de arquivos .dff/.txd e o cabeçalho de .col.
Compara com modelos originais do jogo. Uso: python tools/inspecionar_rw.py [arquivos...]"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img_tools import listar_img, ler_entrada


def cab(d, nome):
    t, s, v = struct.unpack_from('<III', d, 0)
    print(f'  {nome:34} tipo=0x{t:02X} tamanho={s:>8} versao=0x{v:08X}  (arquivo {len(d)})')


img = r'D:\GTA San Andreas\models\gta_int.img'
idx = {n.lower(): (o, s) for n, o, s in listar_img(img)}
cab(ler_entrada(img, *idx['pc_1.dff']), 'original pc_1.dff')
cab(ler_entrada(img, *idx['cj_office.txd']), 'original cj_office.txd')
base = os.path.join(r'D:\GTA San Andreas\modloader', 'DevRemoto Objetos')
for n in ['dr_notebook.dff', 'dr_notebook.txd', 'dr_notebook_g.dff', 'dr_notebook_g.txd', 'dr_caixa_nb.dff']:
    cab(open(os.path.join(base, n), 'rb').read(), 'nosso ' + n)
c = open(os.path.join(base, 'dr_notebook.col'), 'rb').read()
print('  col:', c[:4], 'tam', struct.unpack_from('<I', c, 4)[0], 'nome', c[8:30].split(b'\0')[0], 'modelId', struct.unpack_from('<H', c, 30)[0])
