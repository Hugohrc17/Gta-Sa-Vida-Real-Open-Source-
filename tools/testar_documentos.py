"""Testes de documentos e transito. Uso: python tools/testar_documentos.py"""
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
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; CR = require 'devremoto.carros'; D = require 'devremoto.documentos'
function fixo(v) return function() return v end end
function novo(saldo) local c = C.novoEstado(); S.inicializar(c, fixo(0.5)); c.banco.saldo = saldo or 1000000; return c end
function carro(c) local a, b, car = CR.comprar(c, 'previon', 'ottos', 'pix', nil, 0); return car end
function t(x) return x end
''')
g = lua.globals()
D, CR = g.D, g.CR


def tup(r):
    if not isinstance(r, tuple):
        r = (r,)
    return (r + (None, None, None))[:3]


def T(**kw):
    return lua.table_from(kw)


def cnh(c, validade=120):
    c.docs.cnh = T(numero='12345678901', categoria='B', emitida=c.dia, validade=c.dia + validade, status='ok')


qs = list(D.QUESTOES.values())
check(len(qs) >= 25, f'{len(qs)} questoes no banco')
idx = list(D.sortearProva(g.fixo(0.3), 10).values())
check(len(idx) == 10 and len(set(idx)) == 10, 'prova sorteia 10 questoes distintas')

# CNH
c = g.novo(2000)
ok, msg, _ = tup(D.matricular(c, 0, 'debito'))
check(not ok and c.banco.saldo == 2000, 'matricula sem saldo recusada')
c = g.novo(10000)
ok, msg, _ = tup(D.matricular(c, 0, 'debito'))
check(ok and c.banco.saldo == 10000 - 2430, 'matricula debita 2430: ' + str(msg))
ok, msg, _ = tup(D.matricular(c, 0, 'debito'))
check(not ok, 'nao matricula duas vezes')
ok, msg, _ = tup(D.iniciarTeorica(c, 0, 'debito'))
print('      (teorica logo apos matricula:', ok, msg, ')')
c.dia = c.dia + 1
s0 = c.banco.saldo
ok, msg, _ = tup(D.iniciarTeorica(c, 0, 'debito'))
check(ok and c.banco.saldo == s0, 'primeira prova teorica gratuita: ' + str(msg))
ok, msg, _ = tup(D.resultadoTeorica(c, 5, 10))
check(not ok, 'reprovado com 5/10')
ok, _, _ = tup(D.iniciarTeorica(c, 0, 'debito'))
check(ok and c.banco.saldo == s0 - 120, 'reteorica custa 120')
ok, msg, _ = tup(D.resultadoTeorica(c, 7, 10))
check(ok, 'aprovado com 7/10: ' + str(msg))
ok, msg, _ = tup(D.fazerPratica(c, 0, 'debito', g.fixo(0.0)))
check(not ok and c.docs.cnh is None, 'pratica sem aulas recusada: ' + str(msg))
ok, msg, _ = tup(D.comprarAulas(c, 2, 0, 'debito'))
check(ok, 'compra 2 aulas')
check(abs(D.chancePratica(c) - 0.37) < 1e-6, f'chance com 2 aulas {D.chancePratica(c)}')
D.comprarAulas(c, 50, 0, 'debito')
check(D.chancePratica(c) <= 0.95 + 1e-9, 'chance limitada a 95%')
c.banco.saldo = 1000000
ok, msg, _ = tup(D.fazerPratica(c, 0, 'debito', g.fixo(0.99)))
check(not ok and c.docs.cnh is None, 'reprovado na pratica')
ok, msg, _ = tup(D.fazerPratica(c, 0, 'debito', g.fixo(0.01)))
check(ok and c.docs.cnh is not None, 'aprovado na pratica: CNH emitida')
check(c.docs.cnh.categoria == 'B' and D.cnhValida(c), 'CNH B valida')
ok, msg, _ = tup(D.matricular(c, 0, 'debito'))
check(not ok, 'quem tem CNH nao se matricula')
ok, msg, _ = tup(D.renovarCnh(c, 0, 'debito'))
check(not ok, 'renovacao cedo demais recusada: ' + str(msg))
c.dia = c.docs.cnh.validade - 1
v0 = c.docs.cnh.validade
ok, msg, _ = tup(D.renovarCnh(c, 0, 'debito'))
check(ok and c.docs.cnh.validade > v0, 'renovacao estende a validade')
c.dia = c.docs.cnh.validade + 1
check(not tup(D.cnhValida(c))[0], 'CNH vencida detectada')

# IPVA / licenciamento
c = g.novo(); car = g.carro(c)
check(car is not None and D.regular(c, car), 'carro novo regular')
c.dia = car.docs.ipva_ate - 2
v, nota, _ = tup(D.ipvaValor(c, car, 69900))
print('      IPVA a vista:', v, nota)
s0 = c.banco.saldo
ok, msg, _ = tup(D.pagarIpva(c, car, 69900, 0, 'debito'))
check(ok and c.banco.saldo == s0 - v, 'IPVA pago: ' + str(msg))
ok, msg, _ = tup(D.pagarLicenciamento(c, car, 0, 'debito'))
print('      licenciamento:', ok, msg)
c.dia = car.docs.ipva_ate + 3
check(not D.ipvaEmDia(c, car), 'IPVA vencido')
v2, nota2, _ = tup(D.ipvaValor(c, car, 69900))
check(v2 > v, f'IPVA atrasado mais caro ({v2} > {v})')

# multas
c = g.novo(); car = g.carro(c); cnh(c)
r = D.fiscalizar(c, T(vel=150, carro=car, segundos=1), g.fixo(0.99))
check(r is None, 'rng alto: sem autuacao')
r = D.fiscalizar(c, T(vel=90, carro=car, segundos=1), g.fixo(0.0))
check(r is not None and r.tipo == 'radar_media', 'radar media a 90 km/h')
r = D.fiscalizar(c, T(vel=150, carro=car, segundos=1), g.fixo(0.0))
check(r is None, 'cooldown entre autuacoes')
c.agora = c.agora + 200
r = D.fiscalizar(c, T(vel=150, carro=car, segundos=1), g.fixo(0.0))
check(r is not None and r.tipo == 'radar_gravissima', 'gravissima a 150 km/h')
print('      pontos:', D.pontos(c), 'status:', c.docs.cnh.status)

c = g.novo(); car = g.carro(c); cnh(c)
m, _, _ = tup(D.autuar(c, car, 'radar_grave'))
mid = m.id if m is not None and hasattr(m, 'id') else None
print('      autuar ->', m)
if mid is not None:
    val, desc, _ = tup(D.valorMulta(c, m))
    check(val < 195.23, f'desconto de multa em dia ({val})')
    s0 = c.banco.saldo
    ok, msg, _ = tup(D.pagarMulta(c, mid, 0, 'debito'))
    check(ok and c.banco.saldo < s0, 'multa paga: ' + str(msg))
    m2, _, _ = tup(D.autuar(c, car, 'radar_media'))
    ok, msg, _ = tup(D.recorrer(c, m2.id, g.fixo(0.0)))
    print('      recurso aceito:', ok, msg)
    m3, _, _ = tup(D.autuar(c, car, 'radar_media'))
    ok, msg, _ = tup(D.recorrer(c, m3.id, g.fixo(0.99)))
    check(not ok, 'recurso negado')
    ok, msg, _ = tup(D.recorrer(c, m3.id, g.fixo(0.0)))
    check(not ok, 'so recorre uma vez')
    c.dia = c.dia + 10
    check(D.multasVencidas(c) >= 1, 'multa vencida contada')
    ok, msg, _ = tup(D.pagarLicenciamento(c, car, 0, 'debito'))
    print('      licenciamento com multa vencida:', ok, msg)

# blitz / apreensao
c = g.novo(); car = g.carro(c)
r = D.fiscalizar(c, T(vel=30, carro=car, segundos=1), g.fixo(0.0))
check(r is not None and r.tipo == 'sem_cnh' and r.apreender, 'sem CNH: multa e apreensao')
D.apreender(c, car)
check(car.apreendido, 'carro apreendido')
c.dia = c.dia + 3
check(D.custoPatio(c, car) == 1100 + 3 * 120, f'patio {D.custoPatio(c, car)}')
c.banco.saldo = 100
ok, _, _ = tup(D.liberar(c, car, 0, 'debito'))
check(not ok and car.apreendido, 'sem saldo nao libera')
c.banco.saldo = 100000
ok, _, _ = tup(D.liberar(c, car, 0, 'debito'))
check(ok and not car.apreendido, 'liberado apos pagar')

# lembretes
c = g.novo(); car = g.carro(c)
c.dia = car.docs.ipva_ate - 2 * D.MES
ev = list(D.novoDia(c, CR.ativos(c)).values())
check(any('IPVA' in e for e in ev), 'lembrete de IPVA')
c.dia = car.docs.ipva_ate + 1
ev = list(D.novoDia(c, CR.ativos(c)).values())
check(len(ev) > 0, 'aviso de vencido')

# compra online
c = g.novo(); c.agora = 1000
ok, msg, car = tup(CR.comprarOnline(c, 'onix', 'ottos', 'pix', None, 0, T(modo='retirada')))
check(ok and car.pos.chao and car.entrega is None and c.banco.saldo == 1000000 - 79900, 'retirada: carro pronto na frente da loja, sem frete: ' + str(msg))
ok, msg, _ = tup(CR.comprarOnline(c, 'onix', 'vegas', 'pix', None, 0, T(modo='retirada')))
check(not ok, 'loja que nao vende o carro: recusado (' + str(msg) + ')')
s0 = c.banco.saldo
ok, msg, _ = tup(CR.comprarOnline(c, 'onix', 'ottos', 'pix', None, 0, T(modo='frete')))
check(not ok and c.banco.saldo == s0, 'frete sem destino recusado')
ok, msg, car = tup(CR.comprarOnline(c, 'onix', 'wang', 'pix', None, 0, T(modo='frete', dest=T(x=10.0, y=20.0, z=5.0, h=90.0))))
check(ok and car.pos is None and car.entrega.estado == 'aguardando' and c.banco.saldo == s0 - 79900 - 450, 'frete: debita preco + 450 e o carro fica a caminho')
check(len(list(CR.processarEntregas(c).values())) == 0, 'antes do prazo nada chega')
c.agora = c.agora + 1440
arr = list(CR.processarEntregas(c).values())
check(len(arr) == 1 and car.entrega.estado == 'no_local' and car.pos.x == 10.0, 'apos 1 dia o caminhao chega ao destino')
check(len(list(CR.processarEntregas(c).values())) == 0, 'entrega nao chega duas vezes')
CR.descarregado(car)
check(car.entrega is None, 'descarregado limpa a entrega')
c2 = g.novo(70000)
ok, msg, _ = tup(CR.comprarOnline(c2, 'onix', 'ottos', 'pix', None, 0, T(modo='retirada')))
check(not ok, 'sem saldo: recusado')
c2.banco.saldo = 80000
ok, msg, _ = tup(CR.comprarOnline(c2, 'onix', 'ottos', 'pix', None, 0, T(modo='frete', dest=T(x=1.0, y=1.0))))
check(not ok and c2.banco.saldo == 80000, 'saldo cobre o carro mas nao o frete: recusado sem debitar')

# cor e moto
c = g.novo()
ok, msg, car = tup(CR.comprar(c, 'onix', 'ottos', 'pix', T(cor1=79), 0))
check(ok and car.cor1 == 79 and car.cor2 == 79, 'cor escolhida na compra')
ok, msg, mo = tup(CR.comprar(c, 'pcj600', 'wang', 'pix', None, 0))
check(ok and mo.modelo == 461, 'moto comprada')
s0 = c.banco.saldo
ok, msg, _ = tup(CR.pintar(c, car.id, 3, 0))
check(ok and car.cor1 == 3 and c.banco.saldo == s0 - 1200, 'pintura cobra e troca a cor')
ok, msg, _ = tup(CR.pintar(c, car.id, 3, 0))
check(not ok, 'mesma cor: recusado')
ok, msg, _ = tup(CR.pintar(c, car.id, 999, 0))
check(not ok, 'cor fora da paleta: recusado')
check(any(d.cat == 'Moto' for d in CR.carrosDaLoja('ottos').values()), 'motos nas lojas')

# negociacao de divida e avisos
c = g.novo(); c.agora = 1000
ok, msg, car = tup(CR.comprar(c, 'onix', 'ottos', 'financiado', T(entrada=24000, parcelas=24), 0))
check(ok, 'financiou o Onix: ' + str(msg))
c.dia = 14
c.banco.saldo = 100
av = list(CR.avisarVencimento(c, g.CL).values()) if hasattr(g, 'CL') else []
CRl = CR.avisarVencimento(c, None)
check(len(list(CRl.values())) == 1, 'dia anterior ao vencimento sem saldo: aviso')
c.dia = 12
check(len(list(CR.avisarVencimento(c, None).values())) == 0, 'longe do vencimento: sem aviso')
op, _, _ = tup(CR.opcaoNegociar(c, car))
check(op is not None and op.parcela < car.financ.parcela and op.parcelas == car.financ.restantes + 12, 'proposta: mais parcelas, parcela menor')
ok, msg, _ = tup(CR.negociar(c, car.id, 0))
check(not ok, 'sem saldo para a entrada do acordo: recusado')
c.banco.saldo = 100000
car.financ.atrasos = 2
ok, msg, _ = tup(CR.negociar(c, car.id, 0))
check(ok and car.financ.atrasos == 0 and car.renegociado, 'acordo fechado zera os atrasos: ' + str(msg))
ok, msg, _ = tup(CR.negociar(c, car.id, 0))
check(not ok, 'so renegocia uma vez')
# contas mensais: so cobra no dia de vencimento
c = g.novo(); car = g.carro(c); car.seguro = True
c.dia = 3
import_ok = True
print('      dias por mes:', g.C.dados.dias_por_mes)

print('\n' + ('TUDO OK' if falhas == 0 else f'{falhas} FALHA(S)'))
sys.exit(1 if falhas else 0)
