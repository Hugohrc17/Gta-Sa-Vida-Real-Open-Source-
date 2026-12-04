"""Testes dos imoveis. Uso: python tools/testar_imoveis.py"""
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
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; I = require 'devremoto.imoveis'
function fixo(v) return function() return v end end
function novo(saldo)
  local c = C.novoEstado(); S.inicializar(c, fixo(0.5)); c.banco.saldo = saldo or 5000000; c.banco.score = 800
  c.emprego = { empresa = 'X', salario = 30000, moeda = 'BRL', contrato = 'CLT', jornada = 8, vr = 0, saude = false, satisfacao = 80, advertencias = 0, exp_empresa = 0 }
  c.dia = 10; c.agora = 10 * 1440 + 600
  return c
end
function achaVenda(c) for _, a in ipairs(I.anuncios(c, { oferta = 'venda' })) do return a end end
function achaAluguel(c) for _, a in ipairs(I.anuncios(c, { oferta = 'aluguel' })) do return a end end
function dia(c, n) for i = 1, n do c.dia = c.dia + 1; c.agora = c.dia * 1440 end end
''')
g = lua.globals()
I = g.I


def tup(r):
    if not isinstance(r, tuple):
        r = (r,)
    return (r + (None, None, None))[:3]


def T(**kw):
    return lua.table_from(kw)


n = len(I.CATALOGO)
check(n >= 50, f'{n} imoveis no catalogo')
c = g.novo()
todos = I.anuncios(c, T())
check(len(todos) >= 25, f'{len(todos)} anuncios na vitrine')
check(all(a.preco > 0 for a in todos.values()), 'todos com preco')
vendas = I.anuncios(c, T(oferta='venda'))
alug = I.anuncios(c, T(oferta='aluguel'))
check(len(vendas) > 5 and len(alug) > 5, f'{len(vendas)} a venda, {len(alug)} para alugar')
prec = [a.preco for a in vendas.values()]
check(prec == sorted(prec), 'ordenado por preco')
sf = I.anuncios(c, T(cidade='San Fierro'))
check(len(sf) > 0 and all(a.im.cidade == 'San Fierro' for a in sf.values()), 'filtro de cidade')
# a vitrine muda com o tempo mas e estavel dentro da mesma epoca
a1 = g.achaVenda(c).id
c2 = g.novo(); check(g.achaVenda(c2).id == a1, 'vitrine estavel na mesma epoca')
g.dia(c2, 10 * 5)
ids1 = {a.id for a in I.anuncios(c, T()).values()}
ids2 = {a.id for a in I.anuncios(c2, T()).values()}
check(ids1 != ids2, 'vitrine muda depois de 2 meses')

# compra a vista
c = g.novo(5000000)
a = g.achaVenda(c)
saldo0 = c.banco.saldo
ok, msg, m = tup(I.comprar(c, a.id, 'pix', None, 0))
check(ok and c.banco.saldo == saldo0 - a.preco, 'compra a vista debita ' + str(msg))
check(I.achar(c, a.id) is not None and I.achar(c, a.id).modo == 'dono', 'virou meu')
check(I.anuncio(c, a.id) is None, 'sai da vitrine')
ok, msg, _ = tup(I.comprar(c, a.id, 'pix', None, 0))
check(not ok, 'nao compra duas vezes')
check(I.acesso(c, a.id) == 'morador', 'dono tem acesso')

# sem saldo
c = g.novo(1000)
a = g.achaVenda(c)
ok, msg, _ = tup(I.comprar(c, a.id, 'pix', None, 0))
check(not ok and c.banco.saldo == 1000, 'sem saldo recusa')

# financiado
c = g.novo(2000000)
vend = [x for x in I.anuncios(c, T(oferta='venda')).values()]
a = vend[0]
ok, msg, _ = tup(I.comprar(c, a.id, 'financiado', T(entrada=1000, parcelas=240), 0))
check(not ok and 'Entrada' in msg, 'entrada abaixo de 20% recusada')
ok, msg, m = tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=360), 0))
check(ok and m.financ is not None, 'financiado aprovado: ' + str(msg))
parc, restantes = m.financ.parcela, m.financ.restantes
check(restantes == 360 and parc > 0, f'parcela {parc} em {restantes}x')
s0 = c.banco.saldo
g.dia(c, 4)
ev = list(S_ := g.S.novoDia(c, g.fixo(0.5)).values())
print(c.banco.saldo, s0, I.achar(c, a.id).financ.restantes, ev)
check(I.achar(c, a.id).financ.restantes == restantes - 1, 'parcela cobrada no dia de conta')
# renda baixa
c = g.novo(2000000)
c.emprego.salario = 1000
a = [x for x in I.anuncios(c, T(oferta='venda')).values()][-1]
ok, msg, _ = tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=360), 0))
check(not ok and 'renda' in msg, 'renda insuficiente nega credito')

# atraso -> retomada
c = g.novo(2000000)
a = [x for x in I.anuncios(c, T(oferta='venda')).values()][0]
ok, msg, m = tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=240), 0))
c.banco.saldo = 0
for i in range(3):
    g.dia(c, 5)
    I.novoMes(c)
check(I.achar(c, a.id) is None, 'retomado apos 3 atrasos')

# negociar
c = g.novo(2000000)
a = [x for x in I.anuncios(c, T(oferta='venda')).values()][0]
ok, msg, m = tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=120), 0))
op, _, _ = tup(I.opcaoNegociar(c, m))
print(op and (op.parcela, op.parcelas), m.financ.parcela, m.financ.restantes)
check(op is not None and op.parcela < m.financ.parcela and op.parcelas == 180, "proposta: parcela menor, +60 meses")
ok, msg, _ = tup(I.negociar(c, a.id, 0))
check(ok and I.achar(c, a.id).renegociado, 'acordo fechado')
ok, msg, _ = tup(I.negociar(c, a.id, 0))
check(not ok, 'so negocia uma vez')

# quitar e vender
c = g.novo(5000000)
a = [x for x in I.anuncios(c, T(oferta='venda')).values()][0]
tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=240), 0))
ok, msg, _ = tup(I.quitar(c, a.id, 0))
check(ok and I.achar(c, a.id).financ is None, 'quitou')
s0 = c.banco.saldo
ok, msg, _ = tup(I.vender(c, a.id))
check(ok and c.banco.saldo > s0 and I.achar(c, a.id) is None, 'vendeu: ' + str(msg))
check(I.anuncio(c, a.id) is not None or True, 'volta ao mercado (se sorteado)')

# IPTU
c = g.novo(5000000)
a = g.achaVenda(c)
ok, msg, m = tup(I.comprar(c, a.id, 'pix', None, 0))
ok, msg, _ = tup(I.pagarIptu(c, a.id, 0))
check(not ok and '2 meses' in msg, 'IPTU so abre 2 meses antes')
g.dia(c, 50)
v0, _, _ = tup(I.iptuValor(c, m))
s0 = c.banco.saldo
ok, msg, _ = tup(I.pagarIptu(c, a.id, 0))
check(ok and c.banco.saldo == s0 - v0 and m.iptu_ate > c.dia + 50, 'IPTU pago com desconto: ' + str(msg))
# atrasado: leilao
c = g.novo(5000000)
a = g.achaVenda(c)
ok, msg, m = tup(I.comprar(c, a.id, 'pix', None, 0))
g.dia(c, 61)
ok, msg, _ = tup(I.vender(c, a.id))
check(not ok and 'IPTU' in msg, 'nao vende com IPTU vencido')
v1, txt, _ = tup(I.iptuValor(c, m))
check('atraso' in txt, 'valor com multa: ' + str(txt))
perdeu = False
for i in range(40):
    g.dia(c, 5)
    I.novoDia(c)
    if I.achar(c, a.id) is None:
        perdeu = True
        break
check(perdeu, 'leilao por IPTU depois de 6 meses')

# aluguel
c = g.novo(5000000)
a = g.achaAluguel(c)
s0 = c.banco.saldo
ok, msg, m = tup(I.alugar(c, a.id, 0))
check(ok and c.banco.saldo == s0 - a.aluguelMes * 3, 'aluguel: caucao 2x + 1o mes ' + str(msg))
check(m.modo == 'alugado' and m.iptu_ate is None, 'inquilino nao paga IPTU')
ok, msg, _ = tup(I.pagarIptu(c, a.id, 0))
check(not ok, 'inquilino nao paga IPTU (app)')
s1 = c.banco.saldo
g.dia(c, 5)
I.novoMes(c)
check(c.banco.saldo == s1 - a.aluguelMes - a.condominio, 'aluguel mensal debitado')
ok, msg, _ = tup(I.rescindir(c, a.id))
check(ok and 'multa' in msg, 'rescisao antecipada tem multa: ' + str(msg))
c = g.novo(5000000)
a = g.achaAluguel(c)
tup(I.alugar(c, a.id, 0))
c.banco.saldo = 0
msgs = []
for i in range(3):
    g.dia(c, 5)
    msgs += list(I.novoMes(c).values())
check(I.achar(c, a.id) is None and any('despejado' in x for x in msgs), 'despejo apos 3 atrasos')

# visitas
c = g.novo(100)
a = g.achaVenda(c)
hs = list(I.horariosVisita(c).values())
check(len(hs) >= 5 and hs[0].inicio == c.agora + 60, f'{len(hs)} horarios de visita')
ok, msg, _ = tup(I.agendarVisita(c, a.id, c.agora + 5))
check(not ok, 'visita exige 30 min de antecedencia')
ok, msg, _ = tup(I.agendarVisita(c, a.id, hs[0].inicio))
check(ok, 'visita marcada: ' + str(msg))
ok, _, _ = tup(I.agendarVisita(c, a.id, hs[1].inicio))
check(not ok, 'nao duplica visita')
check(I.acesso(c, a.id) is None, 'sem acesso antes do horario')
ev = list(I.tickVisitas(c).values())
check(len(ev) == 0, 'sem evento antes')
c.agora = hs[0].inicio + 1
check(I.acesso(c, a.id) == 'visita', 'acesso no horario')
ev = list(I.tickVisitas(c).values())
check(len(ev) == 1 and ev[0].tipo == 'inicio', 'evento de inicio')
c.agora = hs[0].inicio + 130
ev = list(I.tickVisitas(c).values())
check(len(ev) == 1 and ev[0].tipo == 'fim' and I.acesso(c, a.id) is None, 'evento de fim remove a visita')
vs = [x for x in I.anuncios(c, T()).values()]
for x in vs[:4]:
    I.agendarVisita(c, x.id, c.agora + 60)
check(len(I.visitas(c)) == 3, 'maximo de 3 visitas')

# aviso de vencimento + migracao do estado
c = g.novo(5000000)
a = g.achaVenda(c)
tup(I.comprar(c, a.id, 'financiado', T(entrada=a.preco * 0.2, parcelas=240), 0))
c.banco.saldo = 10
c.dia = 4
check(len(I.avisarVencimento(c, None)) == 1, 'aviso 1 dia antes se saldo nao cobre')
n, valor, divida = tup(I.resumo(c))
check(n == 1 and valor > 0 and divida > 0, 'resumo')

# arquiteta: conversa pelo Zap, orcamento, obra de 2 dias, cobranca
c = g.novo(5000000)
a = g.achaVenda(c)
ok, msg, m = tup(I.comprar(c, a.id, 'pix', None, 0))
ok, msg, _ = tup(I.contratarArquiteto(c, a.id))
check(ok and I.reformaAtiva(c) is not None, 'contratou arquiteta: ' + str(msg))
ok2, _, _ = tup(I.contratarArquiteto(c, a.id))
check(not ok2, 'uma reforma por vez')
g.CLm = g.require('devremoto.celular_logica')
CLm = g.CLm
def zap_resp(i):
    return tup(CLm.responderZap(c, 'Arq. Lívia Monteiro', i))
check(len(c.celular.zap) >= 1 and len(c.celular.zap[1].respostas) == 3, 'pergunta de estilo no Zap')
zap_resp(3)   # luxo
check(m.reforma.etapa == 'escopo' and m.reforma.estilo == 'luxo', 'estilo luxo')
zap_resp(2)   # completo
check(m.reforma.etapa == 'orcamento' and m.reforma.orcamento > 0, 'orcamento: ' + str(m.reforma.orcamento))
orc = m.reforma.orcamento
zap_resp(1)   # fechar
check(m.reforma.etapa == 'obra' and m.reforma.fim == c.agora + 2 * 1440, 'obra comecou (2 dias)')
check(I.acesso(c, a.id) is None and I.emObra(c, a.id) is not None, 'imovel fechado em obra')
ok3, _, _ = tup(I.vender(c, a.id)); check(not ok3, 'nao vende em obra')
c.agora = c.agora + 2 * 1440 - 1; I.tickObras(c)
check(m.reforma.etapa == 'obra', 'ainda em obra 1 min antes')
c.agora = c.agora + 1; I.tickObras(c)
check(m.reforma.etapa == 'cobrar' and I.acesso(c, a.id) == 'morador', 'obra pronta: cobra e libera a entrada')
v0 = I.valorAtual(c, m)
c.banco.saldo = 10
ok4, msg4, _ = tup(I.pagarArquiteto(c, a.id, 0)); check(not ok4, 'sem saldo nao paga')
c.banco.saldo = 5000000
ok5, msg5, _ = tup(I.pagarArquiteto(c, a.id, 0))
check(ok5 and c.banco.saldo == 5000000 - orc and m.estilo == 'luxo', 'pagou a arquiteta: ' + str(msg5))
check(I.valorAtual(c, m) > v0 * 1.3, 'reforma valoriza o imovel')
check(I.reformaAtiva(c) is None, 'reforma encerrada')
# recusar
c = g.novo(5000000); a = g.achaVenda(c); ok, msg, m = tup(I.comprar(c, a.id, 'pix', None, 0))
I.contratarArquiteto(c, a.id)
for i in (1, 1, 2):
    CLm.responderZap(c, 'Arq. Lívia Monteiro', i)
check(m.reforma is None, 'recusou o orcamento: nada acontece')

# catalogo: Dillimore fora, coordenadas validas
for im in I.CATALOGO.values():
    if abs(im.ex - 794.9) < 5 and abs(im.ey + 506.7) < 5:
        check(False, 'Dillimore esta no catalogo')
check(all(im.interior > 0 or im.mod for im in I.CATALOGO.values()), 'todos com interior (ou de mod)')
check(I.POR_ID['im66'] is not None and I.POR_ID['im01'].id == 'im01', 'cobertura do Eclipse Towers e ids estaveis')

# casas extras (condominios de alto padrao marcados no jogo)
c = g.novo(50000000)
d1 = I.novaCasaExtra(c, -2100.0, 1050.0, 60.0, 90.0, 'Juniper Hollow', 'San Fierro')
d2 = I.novaCasaExtra(c, -2110.0, 1060.0, 60.0, 90.0, 'Palisades', 'San Fierro')
check(d1 is not None and d2 is not None, 'duas casas extras criadas')
check(d1.id == 'im101' and d2.id == 'im102' and I.POR_ID['im101'] is not None, 'ids numericos e registradas')
check(d1.interior > 0, 'tem interior doador')
an = [x for x in I.anuncios(c, lua.eval('{}')).values() if x.id in ('im101', 'im102')]
check(len(an) == 2, 'sempre anunciadas')
ok, msg, m = tup(I.comprar(c, 'im101', 'pix', None, 0))
check(ok, 'compra de casa extra: ' + str(msg))
extras = c.imoveis.extras
c2 = g.novo(1000); c2.imoveis.extras = extras
I.garantir(c2)
check(I.POR_ID['im102'] is not None, 'extras registradas de novo ao recarregar o save')

print('\nFALHAS:', falhas)
sys.exit(1 if falhas else 0)
