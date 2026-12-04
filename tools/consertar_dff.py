"""Devolve a um DFF otimizado (exportado pelo DragonFF) o que o jogo espera de um veículo e o DragonFF descarta:
flags e extensões de cada atomic (RightToRender, MatEffects), chunk 0x253F2FD de cada geometria, 0x253F2FA do clump
e as extensões de material (reflexo). Tudo copiado do DFF original, casando as peças pelo nome do frame.
Uso: python tools/consertar_dff.py original.dff otimizado.dff saida.dff
"""
import struct, sys

CONT = (16, 26, 15, 8, 7, 3, 20, 14, 6)


class No:
    def __init__(self, t, v, dados=None, filhos=None):
        self.t, self.v, self.dados, self.filhos = t, v, dados, filhos


def ler(d, off, fim):
    res = []
    while off + 12 <= fim:
        t, s, v = struct.unpack_from('<III', d, off)
        if t in CONT:
            res.append(No(t, v, filhos=ler(d, off + 12, off + 12 + s)))
        else:
            res.append(No(t, v, dados=d[off + 12: off + 12 + s]))
        off += 12 + s
    return res


def gravar(nos):
    out = bytearray()
    for n in nos:
        corpo = gravar(n.filhos) if n.filhos is not None else n.dados
        out += struct.pack('<III', n.t, len(corpo), n.v) + corpo
    return bytes(out)


def filho(no, t):
    return next((c for c in no.filhos if c.t == t), None)


def nomes_frames(clump):
    fl = filho(clump, 14)
    nomes = []
    for ext in (c for c in fl.filhos if c.t == 3):
        nome = None
        for p in ext.filhos or []:
            if p.t == 0x253F2FE:
                nome = p.dados.split(b'\0')[0].decode('latin1')
        nomes.append(nome)
    return nomes


def atomics(clump):
    return [c for c in clump.filhos if c.t == 20]


def frame_do_atomic(a):
    return struct.unpack_from('<I', filho(a, 1).dados, 0)[0]


def main(orig_p, novo_p, saida_p):
    orig = ler(open(orig_p, 'rb').read(), 0, len(open(orig_p, 'rb').read()))[0]
    dn = open(novo_p, 'rb').read()
    novo = ler(dn, 0, len(dn))[0]
    fo, fn = nomes_frames(orig), nomes_frames(novo)
    por_nome = {}
    for a in atomics(orig):
        nome = fo[frame_do_atomic(a)]
        por_nome[nome] = a
    n_atomic = n_geo_ext = n_mat = 0
    for a in atomics(novo):
        nome = fn[frame_do_atomic(a)]
        ref = por_nome.get(nome) or por_nome.get({'far': 'faróis'}.get(nome, ''))
        if not ref:
            continue
        est = bytearray(filho(a, 1).dados)
        struct.pack_into('<I', est, 8, struct.unpack_from('<I', filho(ref, 1).dados, 8)[0])   # flags
        filho(a, 1).dados = bytes(est)
        ext_n, ext_o = filho(a, 3), filho(ref, 3)
        if ext_n is not None and ext_o is not None:
            ext_n.filhos = [No(c.t, c.v, dados=c.dados, filhos=None) for c in ext_o.filhos]
        n_atomic += 1
    # geometrias: chunk 0x253F2FD e extensões de material
    go, gn = filho(orig, 26), filho(novo, 26)
    geos_o, geos_n = [c for c in go.filhos if c.t == 15], [c for c in gn.filhos if c.t == 15]
    for g_o, g_n in zip(geos_o, geos_n):
        ext_o, ext_n = filho(g_o, 3), filho(g_n, 3)
        ch = next((c for c in (ext_o.filhos if ext_o else []) if c.t == 0x253F2FD), None)
        if ch and ext_n is not None and not any(c.t == 0x253F2FD for c in ext_n.filhos):
            ext_n.filhos.append(No(ch.t, ch.v, dados=ch.dados))
            n_geo_ext += 1
        ml_o, ml_n = filho(g_o, 8), filho(g_n, 8)
        if ml_o and ml_n:
            mo, mn = [c for c in ml_o.filhos if c.t == 7], [c for c in ml_n.filhos if c.t == 7]
            if len(mo) == len(mn):
                for m_o, m_n in zip(mo, mn):
                    e_o, e_n = filho(m_o, 3), filho(m_n, 3)
                    if e_o is not None and e_n is not None and e_o.filhos and not e_n.filhos:
                        e_n.filhos = [No(c.t, c.v, dados=c.dados) for c in e_o.filhos]
                        n_mat += 1
    # extensão do clump
    ext_o, ext_n = filho(orig, 3), filho(novo, 3)
    extras = 0
    if ext_o is not None and ext_n is not None:
        for c in ext_o.filhos:
            if c.t == 0x253F2FA and not any(x.t == c.t for x in ext_n.filhos):
                ext_n.filhos.append(No(c.t, c.v, dados=c.dados))
                extras += 1
    open(saida_p, 'wb').write(gravar([novo]))
    print(f'atomics corrigidos: {n_atomic}, geometrias com 0x253F2FD: {n_geo_ext}, materiais com extensão: {n_mat}, extras no clump: {extras}')


if __name__ == '__main__':
    main(*sys.argv[1:4])
