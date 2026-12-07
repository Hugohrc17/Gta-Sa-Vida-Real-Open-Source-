"""Leitura dos path nodes do GTA SA (nodes0.dat..nodes63.dat dentro do gta3.img).
Formato: https://gtamods.com/wiki/Paths_(GTA_SA)
Só os nós de VEÍCULO interessam (ruas). Cada nó vira:
  { 'id': (area, no), 'x','y','z', 'flags', 'links': [(area, no), ...], 'lanes': [(esq, dir, semaforo, dx, dy), ...] }
"""
import math, os, struct, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
import img_tools  # noqa: E402

IMG = 'D:/GTA San Andreas/models/gta3.img'


def _ler_area(d):
    n_nodes, n_veh, n_ped, n_navi, n_links = struct.unpack_from('<5I', d, 0)
    off = 20
    nos = []
    for i in range(n_nodes):
        x, y, z, _h, link_id, area, no, larg, _ff, flags = struct.unpack_from('<3hhHHHBBI', d, off + 8)
        nos.append({'x': x / 8, 'y': y / 8, 'z': z / 8, 'link': link_id, 'area': area, 'no': no,
                    'largura': larg / 8, 'flags': flags, 'veic': i < n_veh})
        off += 28
    navis = []
    for i in range(n_navi):
        nx, ny, area, no, dx, dy, flags = struct.unpack_from('<hhHHbbI', d, off)
        navis.append({'x': nx / 8, 'y': ny / 8, 'dx': dx / 100, 'dy': dy / 100,
                      'esq': (flags >> 8) & 7, 'dir': (flags >> 11) & 7, 'semaforo': (flags >> 16) & 3,
                      'trem': (flags >> 18) & 1})
        off += 14
    links = [struct.unpack_from('<HH', d, off + i * 4) for i in range(n_links)]
    off += n_links * 4 + 768
    navilinks = [struct.unpack_from('<H', d, off + i * 2)[0] for i in range(n_links)]
    off += n_links * 2
    comprimentos = list(d[off:off + n_links])
    return nos, navis, links, navilinks, comprimentos


def carregar():
    """Devolve dict (area, no) -> nó de veículo, com links e faixas resolvidos."""
    entradas = {n.lower(): (o, s) for n, o, s in img_tools.listar_img(IMG)}
    areas = {}
    for a in range(64):
        e = entradas.get('nodes%d.dat' % a)
        if e:
            areas[a] = _ler_area(img_tools.ler_entrada(IMG, *e))
    navi_por_area = {a: v[1] for a, v in areas.items()}
    grafo = {}
    for a, (nos, navis, links, navilinks, comp) in areas.items():
        for n in nos:
            if not n['veic']:
                continue
            k = n['flags'] & 15
            ls, faixas = [], []
            for j in range(n['link'], n['link'] + k):
                la, ln = links[j]
                ls.append((la, ln))
                nl = navilinks[j]
                na, ni = nl >> 10, nl & 1023
                lst = navi_por_area.get(na)
                if lst and ni < len(lst):
                    v = lst[ni]
                    faixas.append((v['esq'], v['dir'], v['semaforo'], v['dx'], v['dy']))
            grafo[(n['area'], n['no'])] = {
                'id': (n['area'], n['no']), 'x': n['x'], 'y': n['y'], 'z': n['z'], 'flags': n['flags'],
                'largura': n['largura'], 'links': ls, 'faixas': faixas,
                'rodovia': bool(n['flags'] >> 13 & 1), 'trafego': n['flags'] >> 4 & 3,
                'barco': bool(n['flags'] >> 7 & 1), 'emergencia': bool(n['flags'] >> 8 & 1),
                'estacionamento': bool(n['flags'] >> 21 & 1),
            }
    # remove links para nós que não são de veículo
    for n in grafo.values():
        n['links'] = [l for l in n['links'] if l in grafo]
    return grafo


def direcao(a, b):
    dx, dy = b['x'] - a['x'], b['y'] - a['y']
    d = math.hypot(dx, dy) or 1
    return dx / d, dy / d


if __name__ == '__main__':
    g = carregar()
    graus = {}
    for n in g.values():
        graus[len(n['links'])] = graus.get(len(n['links']), 0) + 1
    print(len(g), 'nós de veículo; graus:', dict(sorted(graus.items())))
    print('rodovia:', sum(n['rodovia'] for n in g.values()), 'barco:', sum(n['barco'] for n in g.values()))
