"""Compara um carro otimizado com o original: versão RW, nomes das peças (frames), cores/texturas dos materiais e TXD.
Uso: python tools/verificar_carro.py original.dff otimizado.dff otimizado.txd
"""
import collections, struct, sys, os

NOMES = {1: 'Struct', 2: 'String', 3: 'Extension', 6: 'Texture', 7: 'Material', 8: 'MaterialList', 14: 'FrameList',
         15: 'Geometry', 16: 'Clump', 26: 'GeometryList', 20: 'Atomic', 0x253F2FE: 'HAnim'}


def chunks(d, off, fim):
    while off + 12 <= fim:
        t, s, v = struct.unpack_from('<III', d, off)
        yield t, off + 12, s, v
        off += 12 + s


def ler_dff(d):
    """Retorna (nomes dos frames, lista de (cor RGBA, textura) dos materiais, versão RW)."""
    frames, materiais = [], []
    versao = struct.unpack_from('<I', d, 8)[0]

    def andar(off, fim):
        for t, o, s, v in chunks(d, off, fim):
            if t == 14:                                   # FrameList: nomes estão nas extensões de cada frame
                n = struct.unpack_from('<I', d, o + 12 + 12)[0]
                p = o + 12 + struct.unpack_from('<I', d, o + 4)[0]
                # as extensões vêm depois da struct, uma por frame
                off2 = o + 12 + struct.unpack_from('<I', d, o + 4)[0]
                for t2, o2, s2, v2 in chunks(d, off2, o + s):
                    if t2 == 3:
                        for t3, o3, s3, v3 in chunks(d, o2, o2 + s2):
                            if t3 == 0x253F2FE:
                                frames.append(d[o3: o3 + s3].split(b'\0')[0].decode('latin1'))
            elif t == 7:                                   # Material
                est = next(chunks(d, o, o + s))
                cor = tuple(d[est[1] + 4: est[1] + 8])
                tex = None
                for t2, o2, s2, v2 in chunks(d, o, o + s):
                    if t2 == 6:
                        for t3, o3, s3, v3 in chunks(d, o2, o2 + s2):
                            if t3 == 2:
                                tex = d[o3: o3 + s3].split(b'\0')[0].decode('latin1')
                                break
                        break
                materiais.append((cor, tex))
            elif t in (16, 26, 15, 8, 3):
                andar(o, o + s)
    andar(0, len(d))
    return frames, materiais, versao


def nomes_txd(d):
    res = []
    off = 12 + 12 + struct.unpack_from('<I', d, 16)[0]
    while off + 12 <= len(d):
        t, s, v = struct.unpack_from('<III', d, off)
        if t == 0x15:
            e = off + 12 + 12
            res.append(d[e + 8: e + 8 + 32].split(b'\0')[0].decode('latin1'))
        off += 12 + s
    return res


orig, novo, txd = [open(a, 'rb').read() for a in sys.argv[1:4]]
fo, mo, vo = ler_dff(orig)
fn, mn, vn = ler_dff(novo)
erros = 0


def check(cond, msg):
    global erros
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond:
        erros += 1


check(vn == 0x1803FFFF, f'versão RenderWare do GTA SA (0x{vn:08X})')
so, sn = set(fo), set(fn)
padrao = {f for f in so if f.isascii()}
check(padrao <= sn, f'todas as peças com nome padrão mantidas: {len(padrao)} de {len(so)} (faltando: {sorted(padrao - sn)[:6]})')
co, cn = collections.Counter(mo), collections.Counter(mn)
check(sum(co.values()) > 0, f'materiais: original {sum(co.values())}, otimizado {sum(cn.values())}')
check(set(t.lower() for c, t in co if t) == set(t.lower() for c, t in cn if t), 'mesmos nomes de textura nos materiais (o jogo ignora maiúsculas)')
cores_o, cores_n = set(c for c, t in co), set(c for c, t in cn)
check(cores_o == cores_n, f'mesmas cores de material, inclusive as de repintura (diferenças: {sorted(cores_o ^ cores_n)[:4]})')
nt = set(nomes_txd(txd))
usadas = set(t.lower() for c, t in cn if t)
nt = set(x.lower() for x in nt)
check(not (usadas - nt - {'vehiclelights128', 'vehicleenvmap128'}),
      f'todas as texturas usadas existem no TXD ({len(nt)} no txd; sem textura: {sorted(usadas - nt)})')
print('TUDO OK' if erros == 0 else f'{erros} FALHA(S)')
sys.exit(1 if erros else 0)
