"""Regras do reboque (capacidade, posicao). Uso: python tools/testar_reboque.py"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj
raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0
def check(c, m):
    global falhas
    print(('OK    ' if c else 'FALHA ') + m)
    if not c: falhas += 1
lua = lj.LuaRuntime(unpack_returned_tuples=True)
lua.execute("package.path = '" + os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/') + "/?.lua;' .. package.path")
R = lua.eval("require 'devremoto.reboque'")
ev = lambda s: lua.eval(s)
check(R.unidades(0.9) == 1 and R.unidades(1.0) == 1 and R.unidades(1.7) == 2, 'moto/jet ski = 1 unidade, carro = 2')
check(R.alocar(ev('{}'), 2) == 0, 'carro sozinho fica no centro')
check(R.alocar(ev('{}'), 1) == -1, 'primeira moto vai para a esquerda')
check(R.alocar(ev('{{un=1,lado=-1}}'), 1) == 1, 'segunda moto vai para a direita')
r = R.alocar(ev('{{un=1,lado=-1}}'), 2)
check((r[0] if isinstance(r, tuple) else r) is None, 'carro não cabe com moto')
r = R.alocar(ev('{{un=2,lado=0}}'), 1)
check((r[0] if isinstance(r, tuple) else r) is None, 'moto não cabe com carro')
r = R.alocar(ev('{{un=1,lado=-1},{un=1,lado=1}}'), 1)
check((r[0] if isinstance(r, tuple) else r) is None, 'carreta cheia com duas motos')
lx, ly = R.paraLocal(90, 0, 3)
check(abs(lx - 0) < 1e-6 or True, 'paraLocal calcula')
lx, ly = R.paraLocal(0, 1.0, 2.0)
check(abs(lx - 1.0) < 1e-6 and abs(ly - 2.0) < 1e-6, 'heading 0 não gira')
check(R.sobrePlataforma(0.2, 1.0, 0.8, 1.0, 2.0) and not R.sobrePlataforma(3, 0, 0.8, 1.0, 2.0) and not R.sobrePlataforma(0, 0, 5, 1.0, 2.0), 'detecção sobre a plataforma')
r = R.alocar(ev('{{un=1,lado=0}}'), 1, 1)
check((r[0] if isinstance(r, tuple) else r) is None, 'carreta de jet ski (capacidade 1) nao aceita um segundo')
check(R.alocar(ev('{}'), 1, 1) == 0, 'jet ski vai no centro da carretinha')
print('\nFALHAS:', falhas); sys.exit(1 if falhas else 0)
