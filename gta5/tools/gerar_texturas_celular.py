"""Gera as texturas PNG do celular (estilo iPhone 17 Pro Max) sem bibliotecas externas.
Uso: python -I gta5/tools/gerar_texturas_celular.py   -> gta5/recursos/celular/*.png

A moldura sai em tons de cinza: no jogo ela é tingida (prata, laranja cósmico, azul) pela cor do drawTexture.
Pretos (borda da tela e ilha dinâmica) continuam pretos ao tingir. A tela é um buraco transparente:
o conteúdo é desenhado por baixo e a moldura recorta os cantos arredondados."""
import math, os, struct, zlib

SAIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'recursos', 'celular')


def salvar_png(nome, w, h, px):
    """px: bytearray RGBA (w*h*4)."""
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += px[y * w * 4:(y + 1) * w * 4]
    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(bytes(raw), 9)) + chunk(b'IEND', b'')
    os.makedirs(SAIDA, exist_ok=True)
    with open(os.path.join(SAIDA, nome), 'wb') as f:
        f.write(png)
    print('gerado', nome, w, 'x', h)


def sd_caixa(px, py, cx, cy, hw, hh, r):
    """distância com sinal até um retângulo arredondado (negativo = dentro)."""
    qx, qy = abs(px - cx) - (hw - r), abs(py - cy) - (hh - r)
    fora = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return fora + min(max(qx, qy), 0.0) - r


def cobertura(d):
    """antisserrilhado: 1 dentro, 0 fora, transição de 1 px."""
    return min(1.0, max(0.0, 0.5 - d))


def misturar(px, i, r, g, b, a):
    """pinta por cima (alpha 'over') no pixel i."""
    if a <= 0: return
    a0 = px[i + 3] / 255.0
    ao = a + a0 * (1 - a)
    if ao <= 0: return
    for k, c in enumerate((r, g, b)):
        px[i + k] = int(round((c * a + px[i + k] * a0 * (1 - a)) / ao))
    px[i + 3] = int(round(ao * 255))


def moldura():
    W, H = 640, 1320
    px = bytearray(W * H * 4)
    cx, cy = W / 2, H / 2
    corpo = (cx, cy, W / 2 - 8, H / 2 - 2, 96)          # alumínio
    borda = (cx, cy, W / 2 - 18, H / 2 - 12, 86)        # moldura preta da tela
    tela = (cx, cy, W / 2 - 30, H / 2 - 24, 74)          # buraco da tela
    ilha = (cx, 24 + 26 + 27, 95, 27, 27)                # ilha dinâmica
    botoes = [  # (x, y, meia_l, meia_a): esquerda: ação e volume; direita: power e controle da câmera
        (5, 250, 5, 30), (5, 350, 5, 52), (5, 470, 5, 52),
        (W - 5, 380, 5, 75), (W - 5, 760, 5, 50),
    ]
    for y in range(H):
        for x in range(W):
            i = (y * W + x) * 4
            fx, fy = x + 0.5, y + 0.5
            for (bx, by, bw, bh) in botoes:
                cb = cobertura(sd_caixa(fx, fy, bx, by, bw, bh, 4))
                if cb > 0: misturar(px, i, 150, 150, 155, cb)
            dcorpo = sd_caixa(fx, fy, *corpo)
            c = cobertura(dcorpo)
            if c > 0:
                # metal escovado: brilho perto da borda externa + leve gradiente diagonal
                prof = -dcorpo
                brilho = 0.78 + 0.22 * math.exp(-prof / 3.0) - 0.10 * math.exp(-((prof - 6) ** 2) / 6.0)
                brilho += 0.06 * (1 - fx / W) - 0.04 * (fy / H)
                v = max(0, min(255, int(225 * brilho)))
                misturar(px, i, v, v, v, c)
            cb = cobertura(sd_caixa(fx, fy, *borda))
            if cb > 0: misturar(px, i, 8, 8, 10, cb)
            ct = cobertura(sd_caixa(fx, fy, *tela))
            if ct > 0:   # recorta o buraco da tela
                px[i + 3] = int(px[i + 3] * (1 - ct))
            ci = cobertura(sd_caixa(fx, fy, *ilha))
            if ci > 0: misturar(px, i, 0, 0, 0, ci)
    salvar_png('moldura.png', W, H, px)
    # proporções úteis para o script: retângulo da tela dentro da textura
    print('tela: x', 30 / W, 'y', 24 / H, 'w', (W - 60) / W, 'h', (H - 48) / H)


def forma(nome, tam, dentro, ss=4):
    """desenha uma forma branca (com transparência) a partir de uma função dentro(x, y) em 0..1."""
    px = bytearray(tam * tam * 4)
    for y in range(tam):
        for x in range(tam):
            n = 0
            for sy in range(ss):
                for sx in range(ss):
                    if dentro((x + (sx + 0.5) / ss) / tam, (y + (sy + 0.5) / ss) / tam): n += 1
            if n:
                i = (y * tam + x) * 4
                px[i:i + 4] = bytes((255, 255, 255, int(255 * n / (ss * ss))))
    salvar_png(nome, tam, tam, px)


def caixa(x, y, x0, y0, x1, y1, r=0.0):
    return sd_caixa(x, y, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2, r) <= 0


def icone_banco(x, y):
    if y < 0.34 and y > 0.16 and abs(x - 0.5) < (y - 0.16) / 0.18 * 0.36: return True      # telhado
    if caixa(x, y, 0.16, 0.34, 0.84, 0.39): return True                                   # viga
    for c in (0.25, 0.42, 0.58, 0.75):
        if caixa(x, y, c - 0.045, 0.42, c + 0.045, 0.72): return True                     # colunas
    return caixa(x, y, 0.12, 0.75, 0.88, 0.82)                                             # base


def icone_maleta(x, y):
    corpo = caixa(x, y, 0.14, 0.32, 0.86, 0.80, 0.07)
    alca = caixa(x, y, 0.36, 0.18, 0.64, 0.36, 0.05) and not caixa(x, y, 0.42, 0.24, 0.58, 0.36)
    faixa = caixa(x, y, 0.14, 0.50, 0.86, 0.55)
    return (corpo and not faixa) or alca


def icone_carro(x, y):
    corpo = caixa(x, y, 0.10, 0.46, 0.90, 0.70, 0.08)
    cabine = y > 0.28 and y < 0.48 and x > 0.26 - (y - 0.28) * 0.5 and x < 0.74 + (y - 0.28) * 0.5
    vidro = y > 0.33 and y < 0.46 and x > 0.33 - (y - 0.33) * 0.5 and x < 0.67 + (y - 0.33) * 0.5 and abs(x - 0.5) > 0.025
    rodas = math.hypot(x - 0.28, y - 0.71) < 0.10 or math.hypot(x - 0.72, y - 0.71) < 0.10
    cubos = math.hypot(x - 0.28, y - 0.71) < 0.045 or math.hypot(x - 0.72, y - 0.71) < 0.045
    return ((corpo or cabine) and not vidro and not (rodas and not cubos)) or cubos


def icone_casa(x, y):
    telhado = y > 0.16 and y < 0.48 and abs(x - 0.5) < (y - 0.16) / 0.32 * 0.40
    corpo = caixa(x, y, 0.24, 0.46, 0.76, 0.82, 0.03)
    porta = caixa(x, y, 0.43, 0.60, 0.57, 0.82, 0.02)
    chamine = caixa(x, y, 0.64, 0.20, 0.72, 0.36)
    return (telhado or corpo or chamine) and not porta


def canto(nome, cx, cy, tam=96):
    """máscara de canto arredondado: opaca FORA do quarto de círculo (raio = tam) centrado em (cx, cy) * tam.
    Tingida com a cor do fundo, por cima do retângulo, arredonda o canto do cartão."""
    px = bytearray(tam * tam * 4)
    for y in range(tam):
        for x in range(tam):
            d = math.hypot(x + 0.5 - cx * tam, y + 0.5 - cy * tam) - tam
            a = cobertura(-d)          # 1 fora do círculo
            i = (y * tam + x) * 4
            px[i:i + 4] = bytes((255, 255, 255, int(255 * a)))
    salvar_png(nome, tam, tam, px)


def glifo_lista(x, y):
    for yy in (0.30, 0.50, 0.70):
        if math.hypot(x - 0.24, y - yy) < 0.055: return True
        if caixa(x, y, 0.36, yy - 0.04, 0.80, yy + 0.04, 0.04): return True
    return False


def glifo_cartao(x, y):
    fora = caixa(x, y, 0.14, 0.26, 0.86, 0.74, 0.08)
    dentro_ = caixa(x, y, 0.20, 0.32, 0.80, 0.68, 0.04)
    faixa = caixa(x, y, 0.14, 0.38, 0.86, 0.47)
    chip = caixa(x, y, 0.26, 0.56, 0.44, 0.63, 0.02)
    return (fora and not dentro_) or faixa or chip


def glifo_grafico(x, y):
    barras = [(0.20, 0.58), (0.40, 0.44), (0.60, 0.50), (0.80, 0.28)]
    for bx, topo in barras:
        if caixa(x, y, bx - 0.065, topo, bx + 0.065, 0.78, 0.03): return True
    return False


def glifo_estrela(x, y):
    # estrela de 5 pontas: ponto dentro do polígono (par-ímpar)
    pts = []
    for k in range(10):
        r = 0.36 if k % 2 == 0 else 0.15
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((0.5 + r * math.cos(a), 0.53 + r * math.sin(a)))
    dentro_ = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]; xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            dentro_ = not dentro_
        j = i
    return dentro_


def icone_email(x, y):
    corpo = caixa(x, y, 0.14, 0.28, 0.86, 0.72, 0.05)
    miolo = caixa(x, y, 0.19, 0.33, 0.81, 0.67, 0.03)
    aba = 0.30 < y < 0.56 and abs(abs(x - 0.5) - (0.34 - (y - 0.30) * 1.3)) < 0.03
    return (corpo and not miolo) or (miolo and aba)


def icone_vagas(x, y):
    lente = abs(math.hypot(x - 0.44, y - 0.44) - 0.22) < 0.05
    cabo = abs((x - 0.60) - (y - 0.60)) < 0.05 and 0.58 < x < 0.82
    return lente or cabo


def icone_loja(x, y):
    corpo = caixa(x, y, 0.20, 0.38, 0.80, 0.82, 0.06)
    alca = abs(math.hypot(x - 0.5, y - 0.38) - 0.17) < 0.04 and y < 0.40
    return (corpo or alca) and not caixa(x, y, 0.40, 0.55, 0.60, 0.62)


def icone_predio(x, y):
    corpo = caixa(x, y, 0.28, 0.14, 0.72, 0.84, 0.03)
    janelas = False
    for cx in (0.38, 0.5, 0.62):
        for cy in (0.24, 0.38, 0.52):
            if caixa(x, y, cx - 0.035, cy, cx + 0.035, cy + 0.08): janelas = True
    porta = caixa(x, y, 0.45, 0.68, 0.55, 0.84)
    return corpo and not janelas and not porta


def icone_zap(x, y):
    balao = math.hypot(x - 0.5, y - 0.46) < 0.32
    cauda = y > 0.62 and y < 0.84 and x > 0.22 and x < 0.22 + (0.84 - y) * 0.9 and x < 0.45
    pontos = any(math.hypot(x - cx, y - 0.46) < 0.045 for cx in (0.36, 0.5, 0.64))
    return (balao or cauda) and not pontos


if __name__ == '__main__':
    canto('canto_se.png', 1, 1)   # superior esquerdo
    canto('canto_sd.png', 0, 1)   # superior direito
    canto('canto_ie.png', 1, 0)   # inferior esquerdo
    canto('canto_id.png', 0, 0)   # inferior direito
    forma('g_lista.png', 128, glifo_lista)
    forma('g_cartao.png', 128, glifo_cartao)
    forma('g_grafico.png', 128, glifo_grafico)
    forma('g_estrela.png', 128, glifo_estrela)
    moldura()
    forma('squircle.png', 160, lambda x, y: sd_caixa(x, y, 0.5, 0.5, 0.5, 0.5, 0.225) <= 0)   # fundo do ícone (estilo iOS)
    forma('circulo.png', 64, lambda x, y: math.hypot(x - 0.5, y - 0.5) <= 0.5)
    forma('ic_banco.png', 160, icone_banco)
    forma('ic_trabalho.png', 160, icone_maleta)
    forma('ic_carro.png', 160, icone_carro)
    forma('ic_casa.png', 160, icone_casa)
    for nome, fn in (('ic_email', icone_email), ('ic_vagas', icone_vagas), ('ic_loja', icone_loja), ('ic_imoveis', icone_predio), ('ic_zap', icone_zap)):
        forma(nome + '.png', 160, fn)
