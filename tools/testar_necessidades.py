"""Necessidades, humor e atividades de lazer. Uso: python tools/testar_necessidades.py"""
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
math.randomseed(1)
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; N = require 'devremoto.necessidades'
L = require 'devremoto.atividades'; U = C.util; CL = require 'devremoto.celular_logica'
function novo(hora, dia)
  local c = C.novoEstado(); S.inicializar(c, function() return 0.5 end)
  c.banco.saldo = 5000; c.dia = dia or 1; c.agora = (dia or 1) * 1440 + (hora or 12) * 60
  return c
end
''')
g = lua.globals()
g.N.ATIVO = True      # o sistema vem desligado por padrao; os testes ligam


def disp(c, a):
    r = g.L.disponivel(c, a)
    return r if isinstance(r, tuple) else (r, None)


C, S, N, L, U, CL = g.C, g.S, g.N, g.L, g.U, g.CL

c = g.novo(12, 1)
check(all(N.valor(c, b.id) > 0 for b in N.BARRAS.values()), 'cinco barras iniciam preenchidas')
h0 = N.humor(c)
check(0 <= h0 <= 100 and N.rotuloHumor(h0) in ('Ótimo', 'Bom', 'Normal'), f'humor inicial {h0:.0f} ({N.rotuloHumor(h0)})')

# queda com o tempo: 8 h sem comer
f0 = N.valor(c, 'fome')
for _ in range(8 * 60):
    N.tickMinuto(c, None)
check(N.valor(c, 'fome') < f0 - 80 or N.valor(c, 'fome') == 0, f'fome cai com o tempo ({f0:.0f} -> {N.valor(c, "fome"):.0f})')
check(N.valor(c, 'sono') > 0 and N.valor(c, 'sono') < 85, 'sono cai mais devagar que a fome')
check(N.humor(c) < h0, 'humor piora com barras baixas')
check(N.fator(c) < 1.0, f'desempenho reduzido: {N.fator(c):.2f}')

# aviso uma vez só e rearmar
c = g.novo()
c.necess.fome = 30
av1 = N.tickMinuto(c, None)
c.necess.fome = 25.1
av2 = N.tickMinuto(c, None)
check(len(list(av1.values())) == 0 and len(list(av2.values())) == 1, 'avisa ao cruzar 25 e não repete')
c.necess.fome = 60
N.tickMinuto(c, None)
c.necess.fome = 20
check(len(list(N.tickMinuto(c, None).values())) == 1, 'avisa de novo depois de recuperar')

# crítico gasta energia
c = g.novo()
c.necess.fome = 5
e0 = c.atributos.energia
for _ in range(10):
    N.tickMinuto(c, None)
check(c.atributos.energia < e0, 'fome crítica tira energia')

# dormir recupera sono
c = g.novo()
c.necess.sono = 10
for _ in range(60):
    N.tickMinuto(c, lua.eval('{ dormindo = true }'))
check(N.valor(c, 'sono') > 50, f'dormir recupera o sono ({N.valor(c, "sono"):.0f})')

# aplicar efeitos com limites
c = g.novo()
c.necess.fome = 90
txt = N.aplicar(c, lua.eval('{ fome = 40, diversao = -10, energia = 5 }'))
check(N.valor(c, 'fome') == 100 and 'energia' in txt and 'diversão' in txt, 'efeitos respeitam 0-100: ' + txt)

# Rango dá fome
CL_item = [i for i in CL.cardapio.values() if i.id == 'pizza'][0]
check(CL_item.fome and CL_item.fome >= 50, 'pizza mata a fome')

# dia da semana: dia 1 = segunda; dias 6 e 7 = fim de semana
check(not U.fimDeSemana(1) and not U.fimDeSemana(5) and U.fimDeSemana(6) and U.fimDeSemana(7) and not U.fimDeSemana(8), 'fim de semana: dias 6 e 7 de cada semana')

# lotação da praia: fim de semana ao meio-dia lota; madrugada esvazia
util_h = L.lotacao('praia_sm', 3, 12)
fds_h = L.lotacao('praia_sm', 6, 12)
noite = L.lotacao('praia_sm', 6, 3)
check(fds_h > util_h > noite, f'lotação: fds {fds_h} > dia útil {util_h} > madrugada {noite}')
check(fds_h <= 26 + 4, 'não passa do limite de peds do mundo')

# atividades: horário, custo, repetição
c = g.novo(12, 1)
a = L.POR_ID['banho_mar']
ok, msg = disp(c, a)
check(ok, 'banho de mar liberado ao meio-dia')
c2 = g.novo(2, 1)
ok, msg = disp(c2, a)
check(not ok and 'Só das' in msg, 'banho de mar fechado de madrugada: ' + msg)
d0, h0 = N.valor(c, 'diversao'), N.valor(c, 'higiene')
ok, msg, mins = L.executar(c, 'banho_mar', 0)
check(ok and mins == 40 and N.valor(c, 'diversao') > d0 and N.valor(c, 'higiene') > h0, 'banho dá diversão e higiene')
d1 = N.valor(c, 'diversao')
c.agora = c.agora + 30
ok, msg, _ = L.executar(c, 'banho_mar', 0)
ganho2 = N.valor(c, 'diversao') - d1
check(ok and ganho2 < (d1 - d0) and 'rendeu menos' in msg, f'repetir logo rende metade ({d1 - d0:.0f} -> {ganho2:.0f})')
c.agora = c.agora + 400
d2 = N.valor(c, 'diversao')
L.executar(c, 'banho_mar', 0)
check(N.valor(c, 'diversao') - d2 >= (d1 - d0) - 1 or N.valor(c, 'diversao') == 100, 'depois de um tempo rende cheio de novo')

# custo: ambulante cobra
c = g.novo(12, 1)
c.banco.saldo = 100
ok, msg, mins = L.executar(c, 'ambulante', 0)
check(ok and c.banco.saldo == 88, f'ambulante cobra $12 do banco (saldo {c.banco.saldo})')
c.banco.saldo = 0
ok, msg, _ = L.executar(c, 'ambulante', 0)
check(not ok, 'sem dinheiro não compra: ' + str(msg))
c = g.novo(20, 1)
check(not disp(c, L.POR_ID['volei'])[0], 'vôlei fecha à noite')
# pôr do sol atravessa 17-20h
c = g.novo(18, 1)
check(disp(c, L.POR_ID['por_do_sol'])[0], 'pôr do sol às 18h')

# apelo no Tinder reflete o humor
Nm = lua.eval("require 'devremoto.namoro'")
c = g.novo()
c.necess.fome, c.necess.sono, c.necess.higiene, c.necess.diversao, c.necess.social = 100, 100, 100, 100, 100
ap_bom = Nm.appeal(c)[0]
c.necess.fome, c.necess.sono, c.necess.higiene, c.necess.diversao, c.necess.social = 5, 5, 5, 5, 5
ap_mau = Nm.appeal(c)[0]
check(ap_bom > ap_mau, f'humor muda o apelo no Tinder ({ap_mau:.2f} -> {ap_bom:.2f})')

# novos lugares: boteco, parque, academia
for zid in ('boteco', 'parque', 'academia'):
    check(len(list(L.daZona(zid).values())) >= 1, 'zona ' + zid + ' tem atividades')
c = g.novo(20, 1)
check(disp(c, L.POR_ID['cerveja'])[0] and not disp(c, L.POR_ID['jogo_tv'])[0], 'boteco: cerveja abre, jogo na TV só no fim de semana')
c = g.novo(1, 1)
check(disp(c, L.POR_ID['sinuca'])[0], 'boteco aberto de madrugada')
c = g.novo(10, 1)
check(not disp(c, L.POR_ID['cerveja'])[0], 'boteco fechado de manhã')
c = g.novo(10, 1); c.necess.diversao = 20; c.necess.fome = 50
L.executar(c, 'pelada', 0)
check(N.valor(c, 'diversao') >= 49 and N.valor(c, 'fome') < 50, 'pelada: diversão sobe e dá fome')
check(not g.L.horaOk(L.POR_ID['pelada'], 22), 'pelada não rola de noite')

# encontro do Tinder dá diversão e social: coberto em testar_namoro (finalizar chama necessidades.aplicar)
# o save guarda tudo (JSON do carreira)
c = g.novo()
check(c.necess is not None and c.lazer is not None and c.lazer.ultimo is not None, 'estado de necessidades e lazer fica na carreira (salvo no JSON)')

print('\nFALHAS:', falhas)
sys.exit(1 if falhas else 0)
