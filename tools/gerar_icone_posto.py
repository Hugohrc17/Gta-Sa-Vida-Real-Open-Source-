"""Gera o ícone de posto de gasolina para o radar/mapa: substitui no hud.txd as texturas dos blips que o jogo não usa
(radar_impound, radar_light, radar_runway) por uma bomba de combustível. Uso: python tools/gerar_icone_posto.py
Saída: modloader/Icone Posto/hud.txd (o ModLoader aplica por cima do models/hud.txd, que não é alterado)."""
import os, struct, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import txd_writer

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORIGINAL = r'D:\GTA San Andreas\models\hud.txd'
SAIDA = os.path.join(RAIZ, 'modloader', 'Icone Posto')
SUBSTITUIR = ('radar_impound', 'radar_light', 'radar_runway')


def icone(tam=64):
    s = 4                                               # desenha em 4x e reduz (bordas suaves)
    im = Image.new('RGBA', (tam * s, tam * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = tam * s / 64.0
    d.ellipse((2 * u, 2 * u, 62 * u, 62 * u), fill=(255, 255, 255, 255))                 # aro branco
    d.ellipse((6 * u, 6 * u, 58 * u, 58 * u), fill=(224, 52, 44, 255))                   # fundo vermelho
    cor = (255, 255, 255, 255)
    d.rounded_rectangle((20 * u, 16 * u, 38 * u, 47 * u), radius=3 * u, fill=cor)         # corpo da bomba
    d.rectangle((23 * u, 20 * u, 35 * u, 28 * u), fill=(224, 52, 44, 255))                # visor
    d.rectangle((17 * u, 46 * u, 41 * u, 50 * u), fill=cor)                               # base
    d.line((38 * u, 24 * u, 44 * u, 24 * u, 46 * u, 28 * u, 46 * u, 40 * u), fill=cor, width=int(3 * u))   # mangueira
    d.ellipse((43 * u, 38 * u, 49 * u, 44 * u), fill=cor)                                  # bico
    return im.resize((tam, tam), Image.LANCZOS)


def filhos(d, off, fim):
    r = []
    while off + 12 <= fim:
        t, s, v = struct.unpack_from('<III', d, off)
        r.append((t, v, d[off + 12: off + 12 + s]))
        off += 12 + s
    return r


def main():
    d = open(ORIGINAL, 'rb').read()
    t0, v0, corpo = struct.unpack_from('<III', d, 0)[0], struct.unpack_from('<III', d, 0)[2], d[12:]
    itens = filhos(d, 12, len(d))
    novos, trocadas = [], []
    img = icone()
    for t, v, dados in itens:
        if t == 0x15:
            est = filhos(dados, 0, len(dados))[0][2]
            nome = est[8:40].split(b'\0')[0].decode('latin1')
            if nome in SUBSTITUIR:
                dados = txd_writer.textura(nome, img)[12:]
                trocadas.append(nome)
        novos.append((t, v, dados))
    assert sorted(trocadas) == sorted(SUBSTITUIR), trocadas
    out = b''.join(struct.pack('<III', t, len(x), v) + x for t, v, x in novos)
    os.makedirs(SAIDA, exist_ok=True)
    open(os.path.join(SAIDA, 'hud.txd'), 'wb').write(struct.pack('<III', t0, len(out), v0) + out)
    img.resize((256, 256), Image.LANCZOS).save(os.path.join(RAIZ, 'tools', 'previa_icone_posto.png'))
    print('hud.txd gerado com', len(trocadas), 'blips trocados:', trocadas)


main()
