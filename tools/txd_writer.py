"""Gera arquivos .txd (dicionário de texturas) do GTA SA para PC, a partir de PNG/JPG.
Formato: RenderWare 3.6.0.3, TextureNative plataforma D3D9, raster 8888 (32 bits, sem compressão), 1 nível.
Uso: python tools/txd_writer.py saida.txd nome1=arquivo1.png [nome2=arquivo2.png ...]
"""
import struct, sys
from PIL import Image

VERSAO_RW = 0x1803FFFF          # 3.6.0.3 (GTA SA)
TEXTURE_DICTIONARY, TEXTURE_NATIVE, STRUCT, EXTENSION = 0x16, 0x15, 0x01, 0x03
PLATAFORMA_D3D9 = 9
RASTER_8888 = 0x0500
D3DFMT_A8R8G8B8 = 21
FILTRO = 0x02 | (1 << 8) | (1 << 12)   # linear, wrap U, wrap V


def chunk(tipo, dados):
    return struct.pack('<III', tipo, len(dados), VERSAO_RW) + dados


def textura(nome, img):
    img = img.convert('RGBA')
    w, h = img.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0, f'{nome}: dimensões devem ser potência de 2 ({w}x{h})'
    assert len(nome) < 32, f'nome de textura muito longo: {nome}'
    r, g, b, a = img.split()
    bgra = Image.merge('RGBA', (b, g, r, a)).tobytes()
    tem_alfa = any(px < 255 for px in a.getdata())
    est = struct.pack('<II', PLATAFORMA_D3D9, FILTRO)
    est += nome.encode('ascii').ljust(32, b'\0') + b''.ljust(32, b'\0')
    est += struct.pack('<IIHHBBBB', RASTER_8888, D3DFMT_A8R8G8B8, w, h, 32, 1, 4, 1 if tem_alfa else 0)
    est += struct.pack('<I', len(bgra)) + bgra
    return chunk(TEXTURE_NATIVE, chunk(STRUCT, est) + chunk(EXTENSION, b''))


def gerar(saida, texturas):
    """texturas: lista de (nome, caminho_da_imagem)."""
    corpo = chunk(STRUCT, struct.pack('<HH', len(texturas), 0))
    for nome, caminho in texturas:
        corpo += textura(nome, Image.open(caminho))
    corpo += chunk(EXTENSION, b'')
    with open(saida, 'wb') as f:
        f.write(chunk(TEXTURE_DICTIONARY, corpo))


if __name__ == '__main__':
    pares = [a.split('=', 1) for a in sys.argv[2:]]
    gerar(sys.argv[1], [(n, c) for n, c in pares])
    print('txd gerado:', sys.argv[1], len(pares), 'textura(s)')
