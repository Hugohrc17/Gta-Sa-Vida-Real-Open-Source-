"""Utilidades: segmentos de rua com grade espacial, leitura/escrita de IPL texto e ângulos."""
import math, re
from collections import defaultdict

CEL = 50.0


def heading_de_quat(rz, rw):
    # IPL do SA guarda o quaternion conjugado (mesma convenção de img_tools.heading_de_quat)
    return (-2 * math.degrees(math.atan2(rz, rw))) % 360


def quat_de_heading(h):
    a = math.radians(h) / 2
    return -math.sin(a), math.cos(a)        # rz, rw (conjugado)


def ler_ipl(caminho):
    out = []
    s = open(caminho, 'rb').read().decode('latin1')
    for l in s.splitlines():
        p = [x.strip() for x in l.split('#')[0].split(',')]
        if len(p) >= 11 and re.match(r'^\d+$', p[0]):
            try:
                mid = int(p[0]); x, y, z = map(float, p[3:6]); rz, rw = float(p[8]), float(p[9])
            except ValueError:
                continue
            out.append({'id': mid, 'x': x, 'y': y, 'z': z, 'h': heading_de_quat(rz, rw)})
    return out


class Ruas:
    """Segmentos entre nós ligados (sem barcos), com busca do segmento mais próximo."""

    def __init__(self, grafo):
        self.g = grafo
        self.segs = []
        vistos = set()
        for n in grafo.values():
            if n['barco']:
                continue
            for l in n['links']:
                m = grafo[l]
                if m['barco']:
                    continue
                k = tuple(sorted([n['id'], m['id']]))
                if k in vistos:
                    continue
                vistos.add(k)
                self.segs.append((n, m))
        self.grade = defaultdict(list)
        for i, (a, b) in enumerate(self.segs):
            x0, x1 = sorted([a['x'], b['x']]); y0, y1 = sorted([a['y'], b['y']])
            for cx in range(int(x0 // CEL), int(x1 // CEL) + 1):
                for cy in range(int(y0 // CEL), int(y1 // CEL) + 1):
                    self.grade[(cx, cy)].append(i)

    def mais_proximo(self, x, y, raio=1):
        cx, cy = int(x // CEL), int(y // CEL)
        melhor = None
        for gx in range(cx - raio, cx + raio + 1):
            for gy in range(cy - raio, cy + raio + 1):
                for i in self.grade.get((gx, gy), ()):
                    a, b = self.segs[i]
                    vx, vy = b['x'] - a['x'], b['y'] - a['y']
                    L2 = vx * vx + vy * vy or 1e-9
                    t = max(0, min(1, ((x - a['x']) * vx + (y - a['y']) * vy) / L2))
                    px, py = a['x'] + vx * t, a['y'] + vy * t
                    d = math.hypot(x - px, y - py)
                    if melhor is None or d < melhor[0]:
                        L = math.sqrt(L2)
                        # lateral com sinal: + = à direita de quem vai de a para b
                        lat = ((x - a['x']) * vy - (y - a['y']) * vx) / L
                        melhor = (d, i, t, a['z'] + (b['z'] - a['z']) * t, lat)
        return melhor

    def heading_seg(self, i):
        a, b = self.segs[i]
        # heading do GTA: 0 = norte (+y), cresce anti-horário
        return math.degrees(math.atan2(-(b['x'] - a['x']), b['y'] - a['y'])) % 360
