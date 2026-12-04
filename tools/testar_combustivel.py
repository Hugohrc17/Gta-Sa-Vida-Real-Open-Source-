"""Testes do combustível e dos postos. Uso: python tools/testar_combustivel.py"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0


def check(cond, msg):
    global falhas
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond:
        falhas += 1


lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
lua.execute(r'''
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; CR = require 'devremoto.carros'; F = require 'devremoto.combustivel'
function fixo(v) return function() return v end end
function novo() local c = C.novoEstado(); S.inicializar(c, fixo(0.5)); return c end
function carro(c, tipo) local ok, msg, car = CR.comprar(c, tipo, 'ottos', 'pix', nil, 0); return car end
function res(...) return {...} end
''')
g = lua.globals()
F, CR = g.F, g.CR


def pr(r):
    return (tuple(r) + (None, None))[:2]


c = g.novo(); c.banco.saldo = 1_000_000
car = g.carro(c, 'previon'); d = CR.POR_ID['previon']
check(car.combustivel == 60, 'carro novo sai com 60% do tanque')
check(abs(F.litros(car, d) - 30) < 1e-6, 'litros no tanque: 60% de 50 L = 30 L')
aut = F.autonomia(car, d)
check(15 < aut < 40, f'autonomia do Previon com 30 L: {aut:.0f} km (escala do mapa)')
F.consumir(car, d, 10.0)
esperado = 60 - 10 / F.autonomiaAlvo(d) * 100
check(abs(car.combustivel - esperado) < 1e-6, f'10 km consomem {60 - car.combustivel:.2f} p.p. do tanque')
rg = CR.POR_ID['rancher']; onix = CR.POR_ID['onix']
check(abs(F.autonomiaAlvo(rg) - 30) < 0.5, f'Ranger tanque cheio: {F.autonomiaAlvo(rg):.0f} km')
check(F.autonomiaAlvo(onix) > F.autonomiaAlvo(rg) > F.autonomiaAlvo(CR.POR_ID['washing']), 'popular > picape > sedan de luxo (autonomia)')
check(F.fatorEstilo(rg, 10, 0) == 1.0 and F.fatorEstilo(rg, 40, 0) > 1.6 and F.fatorEstilo(rg, 10, 6) > 1.5, 'velocidade alta e arrancada gastam bem mais')
check(F.fatorEstilo(rg, 10, 5) > F.fatorEstilo(CR.POR_ID['previon'], 10, 5) - 1e-9, 'motor forte gasta mais ao acelerar')
F.consumir(car, d, 100000)
check(car.combustivel == 0 and F.vazio(car, d), 'não fica negativo; tanque vazio é detectado')
F.consumir(car, d, -5)
check(car.combustivel == 0, 'km negativo é ignorado')

# etanol rende menos
a = g.carro(c, 'previon'); b = g.carro(c, 'previon')
F.abastecer(c, a, d, 'etanol', 'cheio', 0, 'debito'); F.abastecer(c, b, d, 'gasolina', 'cheio', 0, 'debito')
check(F.autonomia(a, d) < F.autonomia(b, d), 'etanol rende menos que gasolina')
check(a.tipo_comb == 'etanol' and a.gasto_comb > 0, 'guarda o combustível usado e o gasto total')

# abastecimento
c2 = g.novo(); c2.banco.saldo = 10000
car2 = g.carro(c2, 'previon') if False else None
c2.banco.saldo = 1_000_000
car2 = g.carro(c2, 'previon'); car2.combustivel = 10
c2.banco.saldo = 100
ok, msg = pr(F.abastecer(c2, car2, d, 'gasolina', 'cheio', 0, 'debito'))
check(not ok and car2.combustivel == 10, 'sem saldo: não abastece e não debita: ' + str(msg))
ok, msg = pr(F.abastecer(c2, car2, d, 'gasolina', 'cheio', 1000, 'debito'))
check(ok and car2.combustivel == 100, 'conta + dinheiro completam: ' + str(msg))
check(c2.banco.saldo == 0, 'conta zerada primeiro; resto sai do dinheiro (delta ' + str(c2._carteira_delta) + ')')
ok, msg = pr(F.abastecer(c2, car2, d, 'gasolina', 'cheio', 1000, 'debito'))
check(not ok and 'cheio' in msg, 'tanque cheio: recusa')
c3 = g.novo(); c3.banco.saldo = 1_000_000
car3 = g.carro(c3, 'previon'); car3.combustivel = 0
antes = c3.banco.saldo
ok, msg = pr(F.abastecer(c3, car3, d, 'gasolina', 100, 0, 'debito'))
check(ok and abs(car3.combustivel - (100 / 6.29 / 50 * 100)) < 0.01 and c3.banco.saldo == antes - 100, 'abastecer $100 dá 15,9 L')
ok, _ = pr(F.abastecer(c3, car3, d, 'diesel', 'cheio', 0, 'debito'))
check(not ok, 'combustível inexistente é recusado')
ok, _ = pr(F.abastecer(c3, car3, g.lua.table_from({'consumo': 0, 'eletrico': True, 'tanque': 100}) if False else lua.table_from({'consumo': 0, 'eletrico': True, 'tanque': 100}), 'gasolina', 'cheio', 0, 'debito'))
check(not ok, 'elétrico não abastece e não consome')
check(F.consumir(lua.table_from({'combustivel': 50}), lua.table_from({'eletrico': True, 'consumo': 0}), 50) == 50, 'elétrico não gasta')
# crédito
c4 = g.novo(); c4.banco.saldo = 1_000_000
car4 = g.carro(c4, 'previon'); car4.combustivel = 0
fat = c4.banco.cartao.aberta
ok, _ = pr(F.abastecer(c4, car4, d, 'gasolina', 'cheio', 0, 'credito'))
check(ok and c4.banco.cartao.aberta > fat, 'pagamento no crédito entra na fatura')
# carro fora do catálogo (registrado): usa padrão
r = lua.table_from({'combustivel': 60})
check(abs(F.litros(r, None) - 30) < 1e-6 and F.autonomia(r, None) > 0, 'carro sem definição usa tanque e consumo padrão')
# postos
p = F.postoPerto(1941.6, -1778.4)
check(p is not None and p.id == 'idlewood', 'posto de Idlewood encontrado')
check(F.postoPerto(0.0, 0.0) is None, 'longe de postos: nenhum')
check(F.postoPerto(1941.6 + 30, -1778.4) is None, '30 m do posto: fora do raio')
n = len(list(F.postos.values()))
ids = [x.id for x in F.postos.values()]
check(n >= 15 and len(ids) == len(set(ids)), f'{n} postos com ids únicos')
print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
