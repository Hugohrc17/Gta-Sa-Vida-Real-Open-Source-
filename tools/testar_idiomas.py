"""Idiomas, mercados de fora, moedas e calendário. Uso: python tools/testar_idiomas.py"""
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
C = require 'devremoto.carreira'; P = require 'devremoto.processo'; T = require 'devremoto.trabalho'
L = require 'devremoto.loja'; S = require 'devremoto.sim'; D = C.dados; U = C.util
function fixo(v) return function() return v end end
function vagaDe(c, mercado, nivel)
  for _, v in ipairs(c.vagas) do if v.mercado == mercado and v.nivel == nivel and not v.candidatado then return v end end
end
''')
g = lua.globals(); C, P, T, L, S, D, U = g.C, g.P, g.T, g.L, g.S, g.D, g.U

check(U.data(1) == '1 Jan' and U.data(30) == '30 Jan' and U.data(31) == '1 Fev' and U.data(32) == '2 Fev', 'calendário: dia 32 = 2 Fev')
check(U.data(361) == '1 Jan (ano 2)', 'calendário: ano 2')

c = C.novoEstado(); S.inicializar(c, g.fixo(0.0))
c.exp = 40 * D.minutos_por_mes
for m in ('franca', 'alemanha', 'suica', 'china'):
    v = g.vagaDe(c, m, 'senior')
    check(v is not None and v.idioma is not None and v.moeda == D.mercados[m].moeda, f'vaga de {m}: idioma {v.idioma if v else None}, moeda {v.moeda if v else None}')
v = g.vagaDe(c, 'suica', 'lead')
pode, motivo, chance = P.avaliarVaga(c, v)
check(not pode and ('Alemão' in motivo or 'Francês' in motivo), 'suíça exige idioma: ' + str(motivo))
check(chance <= 0.45, f'chance de triagem da suíça é baixa ({chance:.2f})')
suica = g.vagaDe(c, 'suica', 'senior')
check(C.brutoJogo(suica) == suica.salario * 7, f'franco vale 7x: CHF {suica.salario} = ${C.brutoJogo(suica)}')
check('CHF' in C.textoSalario(suica) and 'x7' in C.textoSalario(suica), 'texto do salário mostra a conversão: ' + C.textoSalario(suica))
ch = g.vagaDe(c, 'china', 'senior')
check(abs(C.brutoJogo(ch) - ch.salario * 0.8) < 1e-6, 'yuan vale 0,8')

# curso de francês
c.banco.saldo = 1000000
ok, msg, custo, desc = L.comprarCurso(c, 99999, 'frances')
check(ok and c.estudo.idioma == 'frances' and c.estudo.total == 20 * 60, 'curso de francês comprado: ' + msg)
c.estudo.feitos = c.estudo.total - 1
c.atributos.energia = 100
c.agora = c.agora + 1
r = T.minuto(c, 'estudo', g.fixo(0.5))
check(C.nivelIdioma(c, 'frances') == 1 and C.nivelIdioma(c, 'ingles') == 0 and c.estudo is None, 'francês Intermediário concluído sem mexer no inglês')
ok, msg, _, _ = L.comprarCurso(c, 99999, 'mandarim')
check(ok and c.estudo.total == 32 * 60, 'mandarim é mais longo (32h): ' + msg)

# vaga da suíça com o idioma certo
c2 = C.novoEstado(); S.inicializar(c2, g.fixo(0.0))
c2.exp = 40 * D.minutos_por_mes
v = g.vagaDe(c2, 'suica', 'pleno')
C.setNivelIdioma(c2, v.idioma, 2)
pode, motivo, _ = P.avaliarVaga(c2, v)
check(pode or 'nível' in str(motivo) or 'Abaixo' in str(motivo), 'com o idioma no nível exigido a restrição de idioma some: ' + str(motivo))
print('\n' + ('TUDO OK' if falhas == 0 else f'{falhas} FALHA(S)'))
sys.exit(1 if falhas else 0)
