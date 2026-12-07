"""Monta countrye.ipl = IPL original do jogo + só os itens do pack Bootz dentro da caixa de Dillimore.
Uso: python -I tools/montar_rancho6.py [--aplicar]"""
import os, sys
G = r"D:\GTA San Andreas"
PACK = os.path.join(G, 'modloader', '.Ranchos Bootz (desativado)', 'data', 'maps', 'country', 'countrye.ipl')
ORIG = os.path.join(G, 'data', 'maps', 'country', 'countrye.ipl')
SAIDA = os.path.join(G, 'modloader', 'Rancho 6 Dillimore', 'data', 'maps', 'country', 'countrye.ipl')
X1, X2, Y1, Y2 = 1000, 1135, -380, -270


def insts(f):
    out, on = [], False
    for l in open(f, errors='ignore'):
        s = l.strip()
        if s == 'inst': on = True; continue
        if s == 'end': on = False; continue
        if on and s: out.append(s)
    return out


orig = set(insts(ORIG))
novos = []
for s in insts(PACK):
    if s in orig: continue
    p = [x.strip() for x in s.split(',')]
    x, y = float(p[3]), float(p[4])
    if X1 <= x <= X2 and Y1 <= y <= Y2: novos.append(s)
print(len(novos), 'itens do rancho 6')
for s in novos: print(' ', s)
if '--aplicar' in sys.argv:
    txt = open(ORIG, errors='ignore').read().replace('\r\n', '\n')
    i = txt.index('inst\n') + 5
    j = txt.index('\nend', i)
    txt = txt[:j + 1] + '\n'.join(novos) + '\n' + txt[j + 1:]
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    open(SAIDA, 'w', newline='\r\n').write(txt)
    print('gravado', SAIDA)
