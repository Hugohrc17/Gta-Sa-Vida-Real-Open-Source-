"""Junta todas as colisões individuais (tools/out/col/*.col) em UM arquivo: modloader/DevRemoto Objetos/dr_objetos.col.
Motivo: o jogo só tem 3 vagas livres de arquivo .col; um arquivo COL pode ter vários modelos (casados pelo nome).
Uso: python tools/blender/empacotar_col.py
"""
import glob, os, struct, sys

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ORIGEM = os.path.join(RAIZ, 'tools', 'out', 'col')
DESTINO = os.path.join(RAIZ, 'modloader', 'DevRemoto Objetos')

blocos, nomes = b'', []
for arq in sorted(glob.glob(os.path.join(ORIGEM, '*.col'))):
    d = open(arq, 'rb').read()
    assert d[:4] == b'COL3', f'{arq}: não é COL3'
    off = 0
    while off < len(d):                      # cada bloco: 'COL3' + tamanho(4) + dados
        assert d[off:off + 4] == b'COL3'
        tam = struct.unpack_from('<I', d, off + 4)[0]
        nomes.append(d[off + 8: off + 30].split(b'\0')[0].decode('ascii'))
        blocos += d[off: off + 8 + tam]
        off += 8 + tam
os.makedirs(DESTINO, exist_ok=True)
for velho in glob.glob(os.path.join(DESTINO, 'dr_*.col')):
    os.remove(velho)                         # as colisões individuais não podem ficar na pasta (cada uma ocuparia uma vaga)
open(os.path.join(DESTINO, 'dr_objetos.col'), 'wb').write(blocos)
print('dr_objetos.col:', len(blocos), 'bytes, modelos:', nomes)
