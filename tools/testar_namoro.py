"""Namoro (Fase 1): perfis, Tinder, conversa, encontros. Uso: python tools/testar_namoro.py"""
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
math.randomseed(42)
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; N = require 'devremoto.namoro'; CL = require 'devremoto.celular_logica'
IM = require 'devremoto.imoveis'; U = C.util
function fixo(v) return function() return v end end
function thread(c, nome) for _, t in ipairs(c.celular.zap) do if t.contato == nome then return t end end end
''')
g = lua.globals(); C, S, N, CL, IM = g.C, g.S, g.N, g.CL, g.IM

c = C.novoEstado(); S.inicializar(c, None)
pess = list(c.namoro.pessoas.values())
check(len(pess) == 28, f'{len(pess)} pretendentes (6 nativas + 22 geradas)')
check(len({p.id for p in pess}) == 28 and len({p.nome for p in pess}) == 28, 'ids e nomes únicos')
check(len({p.casa for p in pess}) == 28, 'cada uma mora numa casa diferente')
check(all(IM.POR_ID[p.casa] is not None for p in pess), 'todas as casas existem no catálogo de imóveis')
nat = {p.id: p for p in pess if p.nativa}
check(set(nat) == {'denise', 'helena', 'michelle', 'katie', 'millie', 'barbara'} and nat['denise'].modelo == 195 and nat['barbara'].modelo == 190, 'as 6 namoradas nativas com os modelos do jogo')
check(all(len(p.tracos) == 2 and p.tracos[1] != p.tracos[2] for p in pess), 'duas personalidades diferentes por pessoa')

ap, lista, fc = N.appeal(c)
check(0.05 <= ap <= 0.90, f'seu apelo no app: {ap:.2f}')
p = N.proximo(c)
check(p is not None and p.estado == 'novo', 'carta do dia: ' + p.nome)
ch = N.chanceMatch(c, p)
check(0.08 <= ch <= 0.92, f'chance de match {ch:.2f}')

# curtir -> match garantido (rng 0)
ok, msg, match = N.curtir(c, p.id, g.fixo(0.0))
check(ok and match and p.estado == 'match' and p.rodada == 1, 'match: ' + msg)
t = g.thread(c, p.nome)
check(t is not None and t.respostas is not None and len(list(t.respostas.values())) == 3, 'ela mandou mensagem no Zap com 3 respostas')
tom_certo = p.tracos[1]
fav = N.K.tracos[tom_certo].tom
afin0 = p.afinidade
# responde 3 rodadas com o tom favorito
for r in range(3):
    t = g.thread(c, p.nome)
    idx = list(N.K.tons_ordem.values()).index(fav) + 1
    CL.responderZap(c, p.nome, idx)
check(p.estado == 'pode_marcar' and p.afinidade > afin0, f'conversa concluída com o tom certo ({fav}): afinidade {afin0} -> {p.afinidade}')

# marcar encontro
hs = list(N.horarios(c).values())
check(len(hs) >= 3, f'{len(hs)} horários disponíveis')
ok, msg = N.marcar(c, p.id, 'pizza', hs[0])
check(ok, msg)
ok, msg = N.marcar(c, p.id, 'praia', hs[1])
check(not ok, 'não marca dois encontros com a mesma pessoa: ' + msg)
ag = list(CL.agenda(c).values())
check(any('Encontro com' in str(i.texto) for i in ag), 'encontro aparece na agenda')
e = N.encontroDe(c, p.id)
c.agora = hs[0] - 10
check(N.encontroAberto(c) is not None, 'janela do encontro aberta')
c.banco.saldo = 5000
ok, msg = N.cobrar(c, e, 0)
check(ok and c.banco.saldo < 5000, 'conta do encontro paga: ' + msg)
c.necess.diversao, c.necess.social = 10, 10
d, det, _ = N.finalizar(c, e.id, lua.eval("{cenas={'%s','%s'}, atraso=0, voltou=true}" % (fav, fav)))
check(c.necess.diversao >= 30 and c.necess.social >= 30, 'encontro rende diversão e social')
check(d > 10 and e.estado == 'feito', f'encontro excelente: +{d} ({det})')
check(p.afinidade >= N.AFIN_FICANDO and p.estado == 'ficando', f'estágio ficando (afinidade {p.afinidade})')

# faltar ao encontro
hs = list(N.horarios(c).values())
c.agora = hs[0] - 200
ok, _ = N.marcar(c, p.id, 'praia', hs[0])
e2 = N.encontroDe(c, p.id)
afin1 = p.afinidade
c.agora = hs[0] + N.JANELA_DEPOIS + 5
N.tickMinuto(c)
check(e2.estado == 'perdido' and p.afinidade < afin1, 'faltar ao encontro derruba a afinidade')

# encontro ruim: atraso, sem pagar, tom errado
c2 = C.novoEstado(); S.inicializar(c2, None)
q = N.pessoa(c2, 'helena')
q.estado = 'pode_marcar'
hs = list(N.horarios(c2).values()); ok, _ = N.marcar(c2, 'helena', 'balada', hs[0])
e3 = N.encontroDe(c2, 'helena'); e3.pago = False
errado = 'descontraido'
d2, _, _ = N.finalizar(c2, e3.id, lua.eval("{cenas={'%s','%s'}, atraso=30, voltou=false}" % (errado, errado)))
check(d2 < 0, f'encontro ruim com a Helena (atrasado, sem pagar, tom errado): {d2}')

# limite de curtidas
c3 = C.novoEstado(); S.inicializar(c3, None)
for i in range(12):
    pp = N.proximo(c3); N.curtir(c3, pp.id, g.fixo(0.99))
ok, msg = N.curtir(c3, N.proximo(c3).id, g.fixo(0.99))
check(not ok and 'curtidas' in msg, 'limite diário de curtidas: ' + msg)

print('\n' + ('TUDO OK' if falhas == 0 else f'{falhas} FALHA(S)'))
sys.exit(1 if falhas else 0)
