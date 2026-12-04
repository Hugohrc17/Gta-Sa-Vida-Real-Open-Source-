"""Testes da garagem e das concessionárias. Uso: python tools/testar_carros.py"""
import os, re, sys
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
C = require 'devremoto.carreira'; B = require 'devremoto.banco'; S = require 'devremoto.sim'; CR = require 'devremoto.carros'
function fixo(v) return function() return v end end
function novo() local c = C.novoEstado(); S.inicializar(c, fixo(0.5)); return c end
''')
g = lua.globals()
CR_, B, S, C = g.CR, g.B, g.S, g.C


def _tres(r):
    r = tuple(r) if not isinstance(r, tuple) else r
    return (r + (None, None, None))[:3]


class _Env:
    def comprar(self, *a): return _tres(CR_.comprar(*a))
    def vender(self, *a): return _tres(CR_.vender(*a))


def emprego(c, salario, nivel='pleno'):
    C.contratar(c, lua.table_from({'empresa': 'X', 'area': 'Back-end', 'nivel': nivel, 'mercado': 'local', 'moeda': 'BRL',
                                   'salario': salario, 'contrato': 'CLT', 'jornada': 8, 'vr': 0}))


# ---------------- catálogo ----------------
CR = CR_
K = CR.catalogo
ids = [car.id for car in K.carros.values()]
check(len(ids) == len(set(ids)), f'{len(ids)} carros com ids únicos')
check(all(any(l in K.concessionarias for l in car.conc.values()) for car in K.carros.values()),
      'todo carro está em alguma concessionária existente')
for loja in ('ottos', 'wang', 'vegas'):
    n = len(list(CR.carrosDaLoja(loja).values()))
    check(n >= 8, f'{loja}: {n} carros no catálogo')
check(CR.lojaPerto(-1655.0, 1210.0)[0] == 'ottos', "dentro da zona do Otto's Autos")
check(CR.lojaPerto(0.0, 0.0) is None, 'longe das lojas: nenhuma')
p = CR.placaNova(g.fixo(0.5))
check(re.fullmatch(r'[A-Z]{3}\d[A-Z]\d\d', p) is not None, 'placa no padrão Mercosul: ' + p)

# ---------------- Pix ----------------
c = g.novo(); c.banco.saldo = 500000
ok, msg, car = _Env().comprar(c, 'premier', 'ottos', 'pix', None, 0)
check(ok and c.banco.saldo == 500000 - 229900 and car.modelo == 426, 'Pix: Premier por $229.900 debitado da conta')
c2 = g.novo(); c2.banco.saldo = 1000
ok, msg, _ = _Env().comprar(c2, 'premier', 'ottos', 'pix', None, 0)
check(not ok, 'Pix sem saldo: ' + msg)

# ---------------- financiamento ----------------
c3 = g.novo(); c3.banco.saldo = 80000; c3.banco.score = 800
emprego(c3, 15000)
par, total, tm = CR.simularFinanciamento(c3, 229900, 60000, 48)
check(par > (229900 - 60000) / 48 and total > 229900, f'financiamento: parcela ${par}, total ${total}, juros {tm * 100:.1f}% a.m.')
ok, msg, _ = _Env().comprar(c3, 'premier', 'ottos', 'financiado', lua.table_from({'entrada': 10000, 'parcelas': 48}), 0)
check(not ok and 'Entrada mínima' in msg, 'entrada abaixo de 20% é recusada: ' + msg)
ok, msg, car3 = _Env().comprar(c3, 'premier', 'ottos', 'financiado', lua.table_from({'entrada': 60000, 'parcelas': 48}), 0)
check(ok and car3.financ.restantes == 48 and c3.banco.saldo == 20000, 'financiado: entrada debitada e 48 parcelas: ' + msg)
c3.banco.saldo = 50000
for _ in range(5):
    c3.dia += 1
    CR.novoDia(c3)
check(car3.financ.restantes == 43 and c3.banco.saldo < 50000, 'parcelas debitadas por dia (restam 43)')

c4 = g.novo(); c4.banco.saldo = 70000
ok, msg, _ = _Env().comprar(c4, 'infernus', 'vegas', 'financiado', lua.table_from({'entrada': 700000, 'parcelas': 60}), 0)
check(not ok, 'sem saldo: ' + msg)
c4.banco.saldo = 800000
ok, msg, _ = _Env().comprar(c4, 'infernus', 'vegas', 'financiado', lua.table_from({'entrada': 700000, 'parcelas': 60}), 0)
check(not ok and 'renda' in msg, 'sem renda para a parcela: crédito negado: ' + msg)
c4.banco.saldo = 2_000_000
emprego(c4, 4000)
ok, msg, _ = CR.comprar(c4, 'previon', 'ottos', 'financiado', lua.table_from({'entrada': 15000, 'parcelas': 24}), 0) if False else (0, '', 0)

# ---------------- atrasos e retomada ----------------
c5 = g.novo(); c5.banco.saldo = 100000; c5.banco.score = 900
emprego(c5, 20000, 'senior')
ok, msg, car5 = _Env().comprar(c5, 'sultan', 'wang', 'financiado', lua.table_from({'entrada': 70000, 'parcelas': 60}), 0)
check(ok, 'compra do Sultan financiada: ' + msg)
c5.banco.saldo = 0
s0 = c5.banco.score
for _ in range(3):
    c5.dia += 1
    CR.novoDia(c5)
check(c5.banco.score < s0, f'parcelas atrasadas derrubam o score ({s0} -> {c5.banco.score})')
check(len(list(CR.ativos(c5).values())) == 0, 'após 3 atrasos o banco retoma o carro')

# ---------------- seguro e perda total ----------------
c6 = g.novo(); c6.banco.saldo = 600000
ok, _, car6 = _Env().comprar(c6, 'premier', 'ottos', 'pix', lua.table_from({'seguro': True}), 0)
s_antes = c6.banco.saldo
c6.dia += 1
CR.novoDia(c6)
check(abs(c6.banco.saldo - (s_antes - 229900 * 0.005)) < 0.01, 'seguro cobrado por dia (0,5% do preço)')
antes = c6.banco.saldo
txt = CR.perdaTotal(c6, car6.id)
check('seguro pagou' in txt and c6.banco.saldo > antes, 'perda total com seguro: ' + txt)
c7 = g.novo(); c7.banco.saldo = 300000
ok, _, car7 = _Env().comprar(c7, 'previon', 'ottos', 'pix', None, 0)
antes = c7.banco.saldo
txt = CR.perdaTotal(c7, car7.id)
check('NÃO tinha seguro' in txt and c7.banco.saldo == antes, 'perda total sem seguro: sem indenização')

# ---------------- depreciação e revenda ----------------
c8 = g.novo(); c8.banco.saldo = 300000
ok, _, car8 = _Env().comprar(c8, 'previon', 'ottos', 'pix', None, 0)
v0 = CR.valorAtual(c8, car8)
c8.dia += 12
v1 = CR.valorAtual(c8, car8)
check(v1 < v0 and v0 == 69900, f'depreciação: ${v0} -> ${v1} em 12 meses')
car8.estado = 50
check(CR.valorAtual(c8, car8) < v1, 'estado ruim reduz o valor')
s = c8.banco.saldo
ok, msg, _ = _Env().vender(c8, car8.id)
check(ok and c8.banco.saldo > s and len(list(CR.ativos(c8).values())) == 0, 'revenda: ' + msg)

car3.financ.restantes = 40
ok, msg, _ = _Env().vender(c3, car3.id)
check(not ok and 'saldo devedor' in msg, 'não vende com dívida maior que a oferta: ' + msg)
c3.banco.saldo = 10_000_000
ok, msg = CR.quitar(c3, car3.id)
check(ok and car3.financ is None, 'quitação do financiamento: ' + msg)

# ---------------- limite da garagem ----------------
c10 = g.novo(); c10.banco.saldo = 5_000_000
for _ in range(6):
    _Env().comprar(c10, 'previon', 'ottos', 'pix', None, 0)
ok, msg, _ = _Env().comprar(c10, 'previon', 'ottos', 'pix', None, 0)
check(not ok and 'comporta' in msg, 'garagem cheia (6 carros): ' + msg)


# ---------------- registrar um carro que o jogador já tem ----------------
c11 = g.novo(); c11.banco.saldo = 10000
ok, msg, r1 = CR.registrar(c11, 426, 80, 3, 5, lua.table_from({'x': 10.0, 'y': 20.0, 'z': 5.0, 'h': 90.0, 'interior': 0}), 0)
r1 = _tres((ok, msg, r1))
check(r1[0] and r1[2].nome == 'Premier' and r1[2].preco == 229900 and r1[2].estado == 80, 'registrar: modelo do catálogo usa nome e preço do catálogo')
check(c11.banco.saldo == 10000 - 500, 'registrar: taxa de emplacamento de $500 cobrada')
ok, msg = CR.registrar(c11, 426, 80, 3, 5, lua.table_from({'x': 10.5, 'y': 20.0, 'z': 5.0, 'h': 90.0, 'interior': 0}), 0)
check(not ok and 'já está registrado' in msg, 'registrar: o mesmo carro não entra duas vezes: ' + msg)
r2 = _tres(CR.registrar(c11, 9999, 100, 0, 0, lua.table_from({'x': 500.0, 'y': 500.0, 'z': 5.0, 'h': 0.0, 'interior': 0}), 0))
check(r2[0] and r2[2].preco == 90000 and 'estimado' in r2[1], 'registrar: modelo fora do catálogo tem valor estimado: ' + str(r2[1]))
c12 = g.novo(); c12.banco.saldo = 100
ok, msg = CR.registrar(c12, 426, 100, 0, 0, lua.table_from({'x': 1.0, 'y': 1.0, 'z': 1.0, 'h': 0.0, 'interior': 0}), 0)
check(not ok and 'emplacamento' in msg, 'registrar sem dinheiro para a taxa: ' + msg)
print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
