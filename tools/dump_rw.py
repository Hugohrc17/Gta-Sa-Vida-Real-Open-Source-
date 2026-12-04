"""Mostra a árvore de chunks RenderWare de arquivos .dff. Uso: python tools/dump_rw.py arq1.dff [arq2.dff ...]"""
import struct, sys, os

NOMES = {1: 'Struct', 2: 'String', 3: 'Extension', 6: 'Texture', 7: 'Material', 8: 'MaterialList', 14: 'FrameList',
         15: 'Geometry', 16: 'Clump', 26: 'GeometryList', 20: 'Atomic', 0x50E: 'BinMesh', 0x253F2F3: 'NightColors',
         0x253F2F8: 'Col', 0x120: 'MatEffects', 0x253F2F9: '2dfx', 0x253F2FA: 'ExtraColor', 0x253F2F6: 'Reflection',
         0x253F2F7: 'Specular', 0x116: 'Skin', 0x294: 'FrameName'}
CONT = (16, 26, 15, 8, 7, 3, 20, 14, 6)


def arvore(d, off, fim, nivel, saida):
    while off + 12 <= fim:
        t, s, v = struct.unpack_from('<III', d, off)
        extra = ''
        if t == 2 or t == 0x294:
            extra = ' "' + d[off + 12: off + 12 + s].split(b'\0')[0].decode('latin1') + '"'
        saida.append('  ' * nivel + f'{NOMES.get(t, hex(t))}({s}){extra}')
        if t in CONT:
            arvore(d, off + 12, off + 12 + s, nivel + 1, saida)
        off += 12 + s


for arq in sys.argv[1:]:
    d = open(arq, 'rb').read()
    saida = []
    arvore(d, 0, len(d), 0, saida)
    print('==', os.path.basename(arq), len(d), 'bytes')
    print('\n'.join(l for l in saida if not l.strip().startswith('Struct')))
