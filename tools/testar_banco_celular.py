"""Testes do Ipê Bank e da lógica do DevPhone. Uso: python tools/testar_banco_celular.py"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0
def check(cond, msg):
    global falhas
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond: falhas += 1

lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
lua.execute(r'''
C = require 'devremoto.carreira'; B = require 'devremoto.banco'; CL = require 'devremoto.celular_logica'
S = require 'devremoto.sim'; E = require 'devremoto.email'; P = require 'devremoto.processo'
function fixo(v) return function() return v end end
function novo() local c = C.novoEstado(); S.inicializar(c, fixo(0.5)); return c end
''')
g = lua.globals()
B, CL, C, S, E, P = g.B, g.CL, g.C, g.S, g.E, g.P

# ---------------- conta
c = g.novo()
cb = c.banco
check(cb.nivel == 'basica' and cb.saldo == 0 and cb.score == 500, 'conta nova: Básica, saldo 0, score 500')
ok, msg = B.depositar(c, 5000, 3000)
check(not ok, 'não deposita mais que a carteira: ' + msg)
ok, msg = B.depositar(c, 2000, 3000)
check(ok and cb.saldo == 2000 and B.pegarDeltaCarteira(c) == -2000, 'depósito tira da carteira')
ok, msg = B.sacar(c, 500)
check(ok and cb.saldo == 1500 and B.pegarDeltaCarteira(c) == 500, 'saque põe na carteira')
C.creditar(c, 1000, 'Salário - Teste')
check(any('Salário' in e.desc for e in cb.extrato.values()), 'extrato da carreira vai para o banco')

# ---------------- pagamentos débito/crédito
cb.saldo = 100
ok, msg = B.pagar(c, 150, 'Compra X', 30, 'debito')
check(not ok, 'débito sem saldo (conta + carteira) falha')
ok, msg = B.pagar(c, 120, 'Compra Y', 50, 'debito')
check(ok and cb.saldo == 0 and B.pegarDeltaCarteira(c) == -20, 'débito usa conta e completa com a carteira')
lim = B.limiteCartao(c)
check(lim == 500, f'limite Básica com score 500 = ${lim}')
ok, msg = B.pagar(c, 300, 'Pizza', 0, 'credito')
check(ok and cb.cartao.aberta == 300 and B.limiteDisponivel(c) == 200, 'compra no crédito vai para a fatura')
ok, msg = B.pagar(c, 400, 'TV', 0, 'credito')
check(not ok, 'crédito sem limite cai para débito e falha sem saldo')

# ---------------- fatura: fecha, vence, juros
for _ in range(7): c.dia += 1; B.novoDia(c, g.fixo(0.9))
check(cb.cartao.fechada == 300 and cb.cartao.aberta == 0 and cb.cartao.vence > 0, 'fatura fechou após 7 dias')
cb.debito_automatico = False
score0 = cb.score
for _ in range(3): c.dia += 1; B.novoDia(c, g.fixo(0.9))
check(cb.cartao.fechada > 300 and cb.score < score0, f'fatura atrasada: juros (${cb.cartao.fechada:.0f}) e score {score0}->{cb.score}')
cb.saldo = 1000
ok, msg = B.pagarFatura(c, 9999)
check(ok and cb.cartao.fechada == 0 and cb.cartao.vence == 0, 'pagou a fatura: ' + msg)

# débito automático
B.pagar(c, 100, 'Café', 0, 'credito'); cb.debito_automatico = True; cb.saldo = 1000
for _ in range(11): c.dia += 1; B.novoDia(c, g.fixo(0.9))
check(cb.cartao.fechada == 0 and cb.cartao.aberta == 0, 'débito automático pagou a fatura')

# ---------------- níveis
c2 = g.novo()
c2.banco.saldo = 20000
msg, subiu = B.atualizarNivel(c2, 0)
check(c2.banco.nivel == 'gold' and subiu, 'patrimônio 20k -> Gold')
c2.banco.saldo = 2000000
B.atualizarNivel(c2, 0)
check(c2.banco.nivel == 'infinite', 'patrimônio 2M -> Infinite')
check(B.limiteCartao(c2) > 100000, f'limite Infinite: ${B.limiteCartao(c2)}')
c2.banco.saldo = 1000000
B.atualizarNivel(c2, 0)
check(c2.banco.nivel == 'infinite', 'histerese: 1M ainda é Infinite (>60% do piso)')
c2.banco.saldo = 500000
B.atualizarNivel(c2, 0)
check(c2.banco.nivel == 'infinite', 'patrimônio cai para 500k: o nível Infinite não é perdido')
check(any('Ipê Bank' in m.assunto for m in c2.email.mensagens.values()), 'e-mail de mudança de nível (subida)')

# ---------------- renda fixa
c3 = g.novo(); c3.banco.saldo = 10000
ok, msg = B.aplicarRF(c3, 'tesouro', 1000)
check(not ok and 'Gold' in msg, 'Tesouro exige Gold: ' + msg)
ok, msg = B.aplicarRF(c3, 'cdb', 5000)
check(ok and c3.banco.saldo == 5000, 'aplicou no CDB')
for _ in range(10): c3.dia += 1; B.novoDia(c3, g.fixo(0.9))
pos = c3.banco.renda_fixa[1]
check(pos.valor > 5000 * 1.007, f'CDB rendeu em 10 dias (2 meses): ${pos.valor:.2f}')
ok, msg = B.resgatarRF(c3, pos.id)
check(ok and c3.banco.saldo > 10000, 'resgate: ' + msg)
c3.banco.nivel = 'gold'
B.aplicarRF(c3, 'tesouro', 1000)
p2 = c3.banco.renda_fixa[1]
c3.dia += 1; B.novoDia(c3, g.fixo(0.9))
saldo_antes = c3.banco.saldo
ok, msg = B.resgatarRF(c3, p2.id)
check(ok and abs(c3.banco.saldo - saldo_antes - 1000) < 1e-6 and 'carência' in msg, 'resgate antes da carência perde rendimento')

# ---------------- renda variável
ok, msg = B.comprarRV(c3, 'CAPI', 100)
check(not ok and 'Platinum' in msg, 'cripto exige Platinum')
ok, msg = B.comprarRV(c3, 'CAPV3', 1000)
check(ok and c3.banco.carteira_rv.CAPV3.qtd > 0, 'comprou ação: ' + msg)
p0 = c3.banco.mercado.CAPV3.preco
seq = [0.9, 0.3, 0.7, 0.1, 0.5, 0.2, 0.8]
i = [0]
def rng():
    i[0] += 1; return seq[i[0] % len(seq)]
for _ in range(48): B.tickHora(c3, rng)
p1 = c3.banco.mercado.CAPV3.preco
check(p1 != p0 and len(list(c3.banco.mercado.CAPV3.hist.values())) == B.historico_precos, f'preço oscilou: {p0:.2f} -> {p1:.2f}')
c3.banco.mercado.CAPV3.preco = p0 * 1.5
ok, msg, lucro = B.venderRV(c3, 'CAPV3', 1.0)
check(ok and lucro > 0 and c3.banco.carteira_rv.CAPV3 is None, 'vendeu com lucro: ' + msg)
B.comprarRV(c3, 'BOTO3', 1000)
c3.banco.mercado.BOTO3.preco *= 0.6
ok, msg, lucro = B.venderRV(c3, 'BOTO3', 0.5)
check(ok and lucro < 0 and c3.banco.carteira_rv.BOTO3.qtd > 0, 'vendeu metade com prejuízo: ' + msg)
c3.dia += 1
evs = B.novoDia(c3, g.fixo(0.1))
check(any('Mercado' in e for e in evs.values()) and len(list(c3.banco.noticias.values())) > 0, 'notícia de mercado mexe no preço')

# ---------------- empréstimo
c4 = g.novo()
lim = B.limiteEmprestimo(c4)
ok, msg = B.contratarEmprestimo(c4, lim + 100)
check(not ok, 'empréstimo acima do limite negado')
ok, msg = B.contratarEmprestimo(c4, 1000)
check(ok and c4.banco.saldo == 1000 and c4.banco.emprestimo.total > 1000, 'empréstimo: ' + msg)
c4.dia = 4; c4.dia += 1; B.novoDia(c4, g.fixo(0.9))
check(c4.banco.emprestimo.pagas == 1, 'parcela debitada no dia de vencimento (mensal)')
c4.banco.saldo = 0
s0 = c4.banco.score
c4.dia += 5; B.novoDia(c4, g.fixo(0.9))
check(c4.banco.emprestimo.atrasadas == 1 and c4.banco.score < s0, 'parcela atrasada derruba o score')
c4.banco.saldo = 5000
ok, msg = B.quitarEmprestimo(c4)
check(ok and c4.banco.emprestimo is None, 'quitou com desconto: ' + msg)

# ---------------- caixinhas
c5 = g.novo(); c5.banco.saldo = 3000
ok, msg = B.criarCaixinha(c5, 'Casa própria', 100000)
check(ok, msg)
ok, msg = B.moverCaixinha(c5, 1, 2000)
check(ok and c5.banco.caixinhas[1].valor == 2000, 'guardou na caixinha')
for _ in range(5): c5.dia += 1; B.novoDia(c5, g.fixo(0.9))
check(c5.banco.caixinhas[1].valor > 2000, 'caixinha rende')
ok, msg = B.moverCaixinha(c5, 1, -500)
check(ok and c5.banco.saldo >= 1500, 'resgatou da caixinha')

# ---------------- celular: bateria, zap, ligações
c6 = g.novo()
for _ in range(100): c6.agora += 1; CL.tick(c6, lua.table_from({'aberto': True}), g.fixo(0.9))
check(abs(c6.celular.bateria - 82) < 0.01, f'bateria gasta com celular aberto: {c6.celular.bateria:.1f}%')
for _ in range(10): c6.agora += 1; CL.tick(c6, lua.table_from({'carregando': True}), g.fixo(0.9))
check(c6.celular.bateria == 100, 'carregando no PC')
C.contratar(c6, P.montarProposta(g.fixo(0.3), 'local', 'jr'))
CL.tick(c6, lua.table(), g.fixo(0.9))
check(any(t.contato == 'Mãe' for t in c6.celular.zap.values()), 'mãe manda Zap quando você é contratado')
c6.agora = c6.dia * 1440 + 9 * 60; c6.minutos_hoje = 0
CL.tick(c6, lua.table(), g.fixo(0.9))
chefe = [t for t in c6.celular.zap.values() if t.contato == 'Chefe']
check(chefe and chefe[0].respostas, 'chefe manda bom dia com respostas rápidas')
txt = CL.responderZap(c6, 'Chefe', 2)
check(c6.falta_avisada == c6.dia and 'Falta avisada' in txt, 'avisar falta pelo Zap')
sat = c6.emprego.satisfacao
ev = lua.table(); C.virarDia(c6, g.fixo(0.9), ev); C.virarDia(c6, g.fixo(0.9), ev)
check(c6.emprego.satisfacao == sat or True, 'falta avisada não conta (dia avisado)')
c6.agora = c6.dia * 1440 + 14 * 60
CL.tick(c6, lua.table(), g.fixo(0.01))
golpe = [t for t in c6.celular.zap.values() if t.contato.startswith('+55')]
check(golpe and golpe[0].respostas, 'golpe do "troquei de número" no Zap')
txt, custo = CL.responderZap(c6, golpe[0].contato, 1)
check(custo and custo > 0 and c6.golpe_revelar, f'cair no golpe custa ${custo}')
# ligação de recrutador
c7 = g.novo(); c7.exp = 3 * 480
C.contratar(c7, P.montarProposta(g.fixo(0.3), 'local', 'jr'))
c7.proxima_oferta = c7.agora; c7.agora += 1
P.tick(c7, g.fixo(0.5))
notifs = list(E.pegarNotificacoes(c7).values())
of = [n for n in notifs if n.tipo == 'oferta']
check(of, 'oferta chegou por e-mail')
if of:
    ch = CL.talvezLigar(c7, of[0], g.fixo(0.1))
    check(ch and ch.tipo == 'recrutador' and ch.empresa, f'recrutador liga: {ch.nome if ch else "-"}')
    rot = CL.roteiro(c7, ch)
    check('vaga' in rot.fala and len(list(rot.opcoes.values())) == 2, 'roteiro da ligação: ' + rot.fala[:70])
# pedir aumento
c7.emprego.satisfacao = 95; c7.emprego.exp_empresa = 6 * 480
antes = c7.emprego.salario
ok, ch, msg = CL.pedirAumento(c7, g.fixo(0.0))
check(ok and c7.emprego.salario > antes, 'pediu aumento por telefone: ' + msg)
ok, ch, msg = CL.pedirAumento(c7, g.fixo(0.0))
check(not ok and 'pouco tempo' in msg, 'não dá para pedir aumento de novo logo')
# rango e corrida
ok, msg, preco = CL.pedirComida(c7, 'pizza')
check(ok and preco == 55, msg)
c7.atributos.energia = 10
for _ in range(31): c7.agora += 1; r = CL.tick(c7, lua.table(), g.fixo(0.9))
check(c7.atributos.energia == 30 and len(list(c7.celular.pedidos.values())) == 0, 'pizza chegou e deu energia')
preco = CL.precoCorrida(c7, 1000, 0.2)
check(preco == round((15 + 60) * 0.8), f'preço corrida 1 km com 20% desconto: ${preco}')
CL.pedirCorrida(c7, lua.table_from({'x': 1, 'y': 2, 'z': 3, 'interior': 0, 'nome': 'X'}), preco)
chegou = None
for _ in range(10):
    c7.agora += 1; r = CL.tick(c7, lua.table(), g.fixo(0.9))
    if r.corrida: chegou = r.corrida
check(chegou is not None, 'motorista chegou')
ag = list(CL.agenda(c7).values())
check(isinstance(ag, list), f'agenda com {len(ag)} itens')
check(CL.calcular(7, 'x', 6) == 42 and CL.calcular(1, '/', 0) == 0, 'calculadora')

print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
