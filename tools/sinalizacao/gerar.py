"""Gera lombadas e placas de trânsito brasileiras pelo mapa inteiro, a partir dos path nodes do jogo.

Usa os modelos dos mods já instalados (precisa deles no modloader):
  - Lombadas Brasileiras (MixMods): 15465-15468 lombadas, 15473 placa de aviso
  - TCGTABR - Placas de Trânsito: 19970 PARE, 19976 80 km/h, 19977 radar, 19962/19963 curva
Regras (aprendidas medindo os mods de LS):
  - lombada no centro da pista, alinhada com ela, só em rua LOCAL de cidade: 1 faixa por sentido, sem marca de
    rodovia, trânsito normal, trecho reto e plano, área urbana (vários cruzamentos por perto), longe de cruzamento;
  - placa do lado direito de quem vem, virada para o motorista, a ~5,6 m do centro (mais em vias largas);
  - PARE na rua secundária de cruzamentos sem semáforo; 80 km/h + radar antes de cada radar do mod;
    curva perigosa em estrada (fora da cidade).
Saída: modloader/Sinalizacao BR (DevRemoto)/  (Loader.txt + data/maps/devremoto_sinal.ipl)
Uso: python tools/sinalizacao/gerar.py [--instalar]
"""
import math, os, random, re, sys
from collections import defaultdict

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import comum, nodes  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(AQUI))
GTA = 'D:/GTA San Andreas'
MODL = GTA + '/modloader/'
SAIDA = os.path.join(RAIZ, 'modloader', 'Sinalizacao BR (DevRemoto)')

LOMBADAS = [15465, 15466, 15467, 15468]
PLACA_LOMB, PARE, VEL80, RADAR, CURVA_D, CURVA_E = 15473, 19970, 19976, 19977, 19962, 19963
NOMES = {15465: 'lomb_mixmods_a', 15466: 'lomb_mixmods_b', 15467: 'lomb_mixmods_c', 15468: 'lomb_mixmods_d',
         15473: 'lomb_sign', 19970: 'SAMPRoadSign13', 19976: 'SAMPRoadSign21', 19977: 'SAMPRoadSign22',
         19962: 'SAMPRoadSign33', 19963: 'SAMPRoadSign34'}
Z_PLACA_LOMB = 1.37            # pivô do modelo da placa de lombada (medido nos mods)
MEIA_LOMBADA = 4.84            # meio comprimento do modelo (eixo x local, medido no .dff)

ESPACO_LOMBADA = 160           # m entre lombadas
ESPACO_PARE = 20
DIST_CRUZ_MIN = 28             # lombada longe de cruzamento
RAIO_URBANO, CRUZ_URBANO = 220, 4   # área urbana: >= 4 cruzamentos num raio de 220 m


def faixas(n):
    return max([f[0] + f[1] for f in n['faixas']] or [2])


def semaforo(n):
    return any(f[2] for f in n['faixas'])


LARGURA_FAIXA = 3.7
FOLGA_CALCADA = 1.9


def lateral(faixas_na_direcao):
    # 1 faixa no sentido de quem vem = 5,6 m (igual as placas feitas a mao em LS); cada faixa extra afasta mais
    return max(1, faixas_na_direcao) * LARGURA_FAIXA + FOLGA_CALCADA


def faixas_sentido(a, b):
    # Faixas no sentido a->b (ficam a direita de quem vai de a para b). O no fica na linha central da pista.
    for x, y, inv in ((a, b, False), (b, a, True)):
        if y['id'] in x['links']:
            k = x['links'].index(y['id'])
            if k < len(x['faixas']):
                esq, dr, _sem, dx, dy = x['faixas'][k]
                along = (dx * (y['x'] - x['x']) + dy * (y['y'] - x['y'])) > 0
                if inv:
                    along = not along
                return dr if along else esq
    return 1



class Grade:
    def __init__(self, cel=60.0):
        self.c, self.d = cel, defaultdict(list)

    def add(self, x, y, v=None):
        self.d[(int(x // self.c), int(y // self.c))].append((x, y, v))

    def perto(self, x, y, r):
        cx, cy, k = int(x // self.c), int(y // self.c), int(r // self.c) + 1
        for gx in range(cx - k, cx + k + 1):
            for gy in range(cy - k, cy + k + 1):
                for p in self.d.get((gx, gy), ()):
                    if (p[0] - x) ** 2 + (p[1] - y) ** 2 <= r * r:
                        yield p


def heading(dx, dy):
    return math.degrees(math.atan2(-dx, dy)) % 360


def radares_do_mod():
    s = open(os.path.join(RAIZ, 'moonloader', 'lib', 'devremoto', 'documentos.lua'), encoding='utf-8').read()
    bloco = re.search(r'M\.RADARES = \{(.*?)\n\}', s, re.S).group(1)
    return [(float(a), float(b)) for a, b in re.findall(r'\{\s*(-?\d+)\s*,\s*(-?\d+)\s*\}', bloco)]


def gerar(seed=7):
    rnd = random.Random(seed)
    g = nodes.carregar()
    ruas = comum.Ruas(g)
    usar = {k: n for k, n in g.items() if not n['barco'] and not n['emergencia']}

    cruz = Grade()
    for n in usar.values():
        if len(n['links']) >= 3:
            cruz.add(n['x'], n['y'], n)

    # o que já existe (LS) para não duplicar
    existentes = Grade()
    for arq in ['Lombadas Brasileiras (MixMods)/lomb_mixmods.ipl', 'TCGTABR - Placas de Trânsito/data/maps/TC_Transito.ipl']:
        p = MODL + arq
        if os.path.exists(p):
            for o in comum.ler_ipl(p):
                existentes.add(o['x'], o['y'], o['id'])

    def tem_existente(x, y, r, ids):
        return any(p[2] in ids for p in existentes.perto(x, y, r))

    out = []                       # (id, x, y, z, heading)
    feitos = Grade()

    def colocar(mid, x, y, z, h):
        out.append((mid, x, y, z, h % 360))
        feitos.add(x, y, mid)

    def ja_feito(x, y, r, ids):
        return any(p[2] in ids for p in feitos.perto(x, y, r))

    def placa(mid, ax, ay, bx, by, z, dist_antes, nfaixas, dz=0.0):
        """placa para quem vai de A para B, `dist_antes` m antes de B, do lado direito."""
        dx, dy = bx - ax, by - ay
        L = math.hypot(dx, dy) or 1
        ux, uy = dx / L, dy / L
        d = min(dist_antes, L * 0.8)
        px, py = bx - ux * d, by - uy * d
        lat = lateral(nfaixas)
        # direita de quem vai no sentido (ux, uy) no mapa do GTA: (uy, -ux)
        colocar(mid, px + uy * lat, py - ux * lat, z + dz, heading(ux, uy))

    # ---------------- lombadas ----------------
    n_lomb = 0
    segs = list(ruas.segs)
    rnd.shuffle(segs)
    for a, b in segs:
        if a['rodovia'] or b['rodovia'] or a['estacionamento'] or b['estacionamento']:
            continue
        if len(a['links']) != 2 or len(b['links']) != 2:
            continue
        if a['trafego'] > 1 or faixas(a) != 2 or faixas(b) != 2:
            continue
        L = math.hypot(b['x'] - a['x'], b['y'] - a['y'])
        if L < 8 or abs(b['z'] - a['z']) / L > 0.05:
            continue
        # trecho reto: os vizinhos seguem a mesma direção
        ux, uy = (b['x'] - a['x']) / L, (b['y'] - a['y']) / L
        reto = True
        for n, sinal in ((a, -1), (b, 1)):
            for l in n['links']:
                m = g[l]
                if m is a or m is b:
                    continue
                vx, vy = (m['x'] - n['x']) * sinal, (m['y'] - n['y']) * sinal
                vl = math.hypot(vx, vy) or 1
                if (vx * ux + vy * uy) / vl < math.cos(math.radians(12)):
                    reto = False
        if not reto:
            continue
        mx, my, mz = (a['x'] + b['x']) / 2, (a['y'] + b['y']) / 2, (a['z'] + b['z']) / 2
        cs = list(cruz.perto(mx, my, RAIO_URBANO))
        if len(cs) < CRUZ_URBANO or any(True for _ in cruz.perto(mx, my, DIST_CRUZ_MIN)):
            continue
        if ja_feito(mx, my, ESPACO_LOMBADA, LOMBADAS) or tem_existente(mx, my, ESPACO_LOMBADA, set(range(15465, 15473))):
            continue
        h = heading(ux, uy)
        mod = rnd.choice(LOMBADAS)
        for lado in (-1, 1):       # duas lombadas lado a lado: o modelo tem 9,7 m e as ruas são mais largas
            colocar(mod, mx + uy * MEIA_LOMBADA * lado, my - ux * MEIA_LOMBADA * lado, mz, h)
        lat = lateral(1)
        colocar(PLACA_LOMB, mx + uy * lat, my - ux * lat, mz + Z_PLACA_LOMB, h)            # direita de quem vai A->B
        colocar(PLACA_LOMB, mx - uy * lat, my + ux * lat, mz + Z_PLACA_LOMB, h + 180)      # direita de quem vai B->A
        n_lomb += 1

    # ---------------- PARE em cruzamentos sem semáforo ----------------
    n_pare = 0
    for n in usar.values():
        if len(n['links']) < 3 or n['rodovia'] or semaforo(n):
            continue
        viz = [g[l] for l in n['links'] if not g[l]['barco']]
        if len(viz) < 3 or any(semaforo(v) for v in viz):
            continue
        if tem_existente(n['x'], n['y'], 30, {PARE}):
            continue
        # via principal: o par de vizinhos mais alinhado (e com mais faixas); as outras ganham PARE
        def dirv(v):
            dx, dy = v['x'] - n['x'], v['y'] - n['y']
            d = math.hypot(dx, dy) or 1
            return dx / d, dy / d
        melhor, par = None, None
        for i in range(len(viz)):
            for j in range(i + 1, len(viz)):
                a1, a2 = dirv(viz[i]), dirv(viz[j])
                alinh = -(a1[0] * a2[0] + a1[1] * a2[1]) + 0.1 * (faixas(viz[i]) + faixas(viz[j]))
                if melhor is None or alinh > melhor:
                    melhor, par = alinh, (i, j)
        for k, v in enumerate(viz):
            if k in par or v['rodovia']:
                continue
            if ja_feito(n['x'], n['y'], ESPACO_PARE, {PARE}) and k > 0:
                pass
            placa(PARE, v['x'], v['y'], n['x'], n['y'], n['z'], 10.0, faixas_sentido(v, n))
            n_pare += 1

    # ---------------- 80 km/h + radar antes de cada radar ----------------
    n_radar = 0
    for rx, ry in radares_do_mod():
        r = ruas.mais_proximo(rx, ry, 3)
        if not r:
            continue
        _d, i, t, zr, _lat = r
        a, b = ruas.segs[i]
        px, py = a['x'] + (b['x'] - a['x']) * t, a['y'] + (b['y'] - a['y']) * t
        for (sx, sy), nf in (((a['x'], a['y']), faixas_sentido(a, b)), ((b['x'], b['y']), faixas_sentido(b, a))):      # os dois sentidos
            dx, dy = px - sx, py - sy
            L = math.hypot(dx, dy) or 1
            ox, oy = px - dx / L * 60, py - dy / L * 60                # 60 m antes do radar
            placa(VEL80, ox - dx / L, oy - dy / L, ox, oy, zr, 0.0, nf)
            placa(RADAR, ox - dx / L, oy - dy / L, ox + dx / L * 6, oy + dy / L * 6, zr, 0.0, nf)
            n_radar += 1

    # ---------------- curva perigosa (fora da cidade) ----------------
    n_curva = 0
    for n in usar.values():
        if len(n['links']) != 2 or n['rodovia']:
            continue
        if len(list(cruz.perto(n['x'], n['y'], RAIO_URBANO))) >= CRUZ_URBANO:
            continue
        p, q = g[n['links'][0]], g[n['links'][1]]
        v1 = (n['x'] - p['x'], n['y'] - p['y']); v2 = (q['x'] - n['x'], q['y'] - n['y'])
        l1, l2 = math.hypot(*v1) or 1, math.hypot(*v2) or 1
        ang = math.degrees(math.atan2(v1[0] * v2[1] - v1[1] * v2[0], v1[0] * v2[0] + v1[1] * v2[1]))
        if abs(ang) < 32 or ja_feito(n['x'], n['y'], 250, {CURVA_D, CURVA_E}):
            continue
        # sentido P->N->Q: ang > 0 = vira à esquerda (anti-horário)
        placa(CURVA_E if ang > 0 else CURVA_D, p['x'], p['y'], n['x'], n['y'], n['z'], 40.0, faixas_sentido(p, n))
        placa(CURVA_D if ang > 0 else CURVA_E, q['x'], q['y'], n['x'], n['y'], n['z'], 40.0, faixas_sentido(q, n))
        n_curva += 1

    return out, {'lombadas': n_lomb, 'PARE': n_pare, 'radares': n_radar, 'curvas': n_curva}


def alargar_originais():
    """Troca cada lombada do mod original (LS) por duas lado a lado. Guarda o arquivo original em .orig."""
    p = MODL + 'Lombadas Brasileiras (MixMods)/lomb_mixmods.ipl'
    orig = p + '.orig'
    if not os.path.exists(p):
        return 0
    if not os.path.exists(orig):
        import shutil
        shutil.copyfile(p, orig)
    linhas, n = [], 0
    for l in open(orig, 'rb').read().decode('latin1').splitlines():
        partes = [x.strip() for x in l.split(',')]
        if len(partes) >= 11 and partes[0].isdigit() and 15465 <= int(partes[0]) <= 15472:
            x, y, z = map(float, partes[3:6]); rz, rw = float(partes[8]), float(partes[9])
            h = math.radians(comum.heading_de_quat(rz, rw))
            # eixo x local do modelo no mapa: (cos h, sin h)
            ex, ey = math.cos(h), math.sin(h)
            for lado in (-1, 1):
                q = list(partes)
                q[3], q[4] = '%.6f' % (x + ex * MEIA_LOMBADA * lado), '%.6f' % (y + ey * MEIA_LOMBADA * lado)
                linhas.append(', '.join(q))
            n += 1
        else:
            linhas.append(l)
    open(p, 'wb').write(('\r\n'.join(linhas) + '\r\n').encode('latin1'))
    return n


def escrever(out):
    os.makedirs(os.path.join(SAIDA, 'data', 'maps'), exist_ok=True)
    linhas = ['# Sinalização BR (DevRemoto) - gerado por tools/sinalizacao/gerar.py a partir dos path nodes do jogo',
              '# Requer: Lombadas Brasileiras (MixMods) e TCGTABR - Placas de Trânsito', 'inst']
    for mid, x, y, z, h in out:
        rz, rw = comum.quat_de_heading(h)
        linhas.append('%d, %s, 0, %.3f, %.3f, %.3f, 0, 0, %.8f, %.8f, -1' % (mid, NOMES[mid], x, y, z, rz, rw))
    linhas.append('end')
    open(os.path.join(SAIDA, 'data', 'maps', 'devremoto_sinal.ipl'), 'w', encoding='latin1', newline='\r\n').write('\n'.join(linhas) + '\n')
    open(os.path.join(SAIDA, 'Loader.txt'), 'w', encoding='latin1', newline='\r\n').write(
        '(Deixe este arquivo dentro do ModLoader - lido pelo ModLoader como linha do gta.dat)\n\nIPL data\\maps\\devremoto_sinal.ipl\n')


if __name__ == '__main__':
    out, stats = gerar()
    escrever(out)
    por_cidade = defaultdict(int)
    for mid, x, y, *_ in out:
        cid = 'LS' if (x > 0 and y < -500) else 'SF' if (x < -1000 and y > -1000) else 'LV' if (x > 500 and y > 500) else 'interior'
        por_cidade[cid] += 1
    print(stats, 'objetos:', len(out), dict(por_cidade))
    if '--instalar' in sys.argv:
        import shutil
        dest = MODL + os.path.basename(SAIDA)
        if os.path.exists(dest):
            shutil.rmtree(dest)
        shutil.copytree(SAIDA, dest)
        print('instalado em', dest, '| lombadas originais alargadas:', alargar_originais())
