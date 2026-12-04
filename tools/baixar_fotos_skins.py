"""Baixa as fotos dos modelos de ped usadas no app Tinder (moonloader/recursos/fotos/skin_<id>.png).
Sao imagens do jogo (Rockstar) hospedadas pelo projeto open.mp; por isso nao ficam no repositorio.
Uso: python tools/baixar_fotos_skins.py"""
import os, sys, urllib.request

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
destino = os.path.join(raiz, 'moonloader', 'recursos', 'fotos')
# nativas (190-195) + modelos dos perfis gerados (namoro_catalogo.lua: K.modelos_ped)
IDS = [190, 191, 192, 193, 194, 195, 9, 10, 11, 12, 13, 40, 41, 55, 56, 87, 90, 91, 92, 93, 131, 138, 139, 140, 145, 148, 150, 151]
URL = 'https://assets.open.mp/assets/images/skins/%d.png'

os.makedirs(destino, exist_ok=True)
falhas = 0
for i in IDS:
    arq = os.path.join(destino, 'skin_%d.png' % i)
    if os.path.exists(arq):
        continue
    try:
        urllib.request.urlretrieve(URL % i, arq)
        print('baixada', i)
    except Exception as e:
        falhas += 1
        print('falhou', i, e)
sys.exit(1 if falhas else 0)
