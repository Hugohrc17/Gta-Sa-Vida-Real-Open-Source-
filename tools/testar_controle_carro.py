"""Testes do painel de comandos do carro (lógica com API simulada). Uso: python tools/testar_controle_carro.py"""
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
CC = require 'devremoto.controle_carro'
t = 0
log = {}
vivos = { [7] = true, [8] = true }
motor = { [7] = true, [8] = true }
alvoH, alvoDentro = 7, true
coronas = 0
api = {
  agora = function() return t end,
  alvo = function() return alvoH, alvoDentro end,
  existe = function(h) return vivos[h] == true end,
  modelo = function(h) return 547 end,
  motorLigado = function(h) return motor[h] end,
  ligarMotor = function(h, v) motor[h] = v; log[#log+1] = 'motor ' .. h .. ' ' .. tostring(v) end,
  travar = function(h, v) log[#log+1] = 'trava ' .. tostring(v) end,
  porta = function(h, id, a) log[#log+1] = 'porta ' .. id .. ' ' .. tostring(a) end,
  luzes = function(h, m) log[#log+1] = 'luzes ' .. m end,
  offset = function(h, x, y, z) return x, y, z end,
  dimensoes = function(m) return nil end,
  corona = function() coronas = coronas + 1 end,
  som = function() log[#log+1] = 'som' end,
}
ctl = CC.novo(api)
function ultimo() return log[#log] end
''')
g = lua.globals()
ctl = g.ctl

check(ctl.abrir() and ctl.aberto, 'painel abre com carro por perto')
g.alvoH = None
g.ctl.fechar()
check(not ctl.abrir() and not ctl.aberto and 'perto' in ctl.msg, 'sem carro: não abre e avisa')
g.alvoH = 7

ctl.abrir()
# motor: desliga na hora; liga só depois da partida
r = ctl.tecla(1)
check(g.motor[7] is False and r == 'Motor desligado.', 'motor desliga')
ctl.tecla(1)
check(g.motor[7] is False and ctl.estadoTexto('motor') == 'ligando...', 'partida: ainda não ligou')
g.t = 500; ctl.quadro()
check(g.motor[7] is False, 'partida: 500 ms ainda girando')
g.t = 1000; ctl.quadro()
check(g.motor[7] is True and ctl.estadoTexto('motor') == 'ligado', 'partida concluída em 900 ms')
g.alvoDentro = False
ctl.tecla(1)
check(g.motor[7] is True, 'fora do carro não mexe no motor')
g.alvoDentro = True

# capô/mala
ctl.tecla(2); check(g.ultimo() == 'porta 0 true' and ctl.estadoTexto('capo') == 'aberto', 'capô abre')
ctl.tecla(2); check(g.ultimo() == 'porta 0 false' and ctl.estadoTexto('capo') == 'fechado', 'capô fecha')
ctl.tecla(3); check(g.ultimo() == 'porta 1 true' and ctl.estadoTexto('mala') == 'aberta', 'mala abre')

# trava com piscada dos faróis
g.t = 2000
ctl.tecla(4)
check(ctl.estadoTexto('trava') == 'travado', 'trava ativa')
ctl.quadro()
check(g.ultimo() == 'luzes 2', 'trava: faróis piscam')
g.t = 2400; ctl.quadro()
check(g.ultimo() == 'luzes 0', 'trava: faróis voltam ao automático')
ctl.tecla(4); check(ctl.estadoTexto('trava') == 'destravado', 'destrava')

# farol: automático -> ligado -> desligado -> automático
ctl.tecla(5); check(ctl.estadoTexto('farol') == 'ligado', 'farol ligado')
g.t = 3000; ctl.quadro(); check(g.ultimo() == 'luzes 2', 'farol ligado é reaplicado a cada frame')
ctl.tecla(5); check(ctl.estadoTexto('farol') == 'desligado', 'farol desligado')
ctl.tecla(5); check(ctl.estadoTexto('farol') == 'automático', 'farol automático')

# setas: uma por vez, alternam; desenham só na fase ligada
ctl.tecla(6); check(ctl.estadoTexto('esq') == 'LIGADA', 'seta esquerda liga')
ctl.tecla(7); check(ctl.estadoTexto('esq') == 'desligada' and ctl.estadoTexto('dir') == 'LIGADA', 'seta direita substitui a esquerda')
g.t = 700 * 10; g.coronas = 0; ctl.quadro()
check(g.coronas == 2, f'seta: 2 coronas na fase ligada ({g.coronas})')
g.t = 700 * 10 + 400; g.coronas = 0; ctl.quadro()
check(g.coronas == 0, 'seta: apagada na outra metade do ciclo')
ctl.tecla(8); g.t = 7000; g.coronas = 0; ctl.quadro()
check(g.coronas == 4, f'pisca-alerta: 4 coronas ({g.coronas})')
check(ctl.setaDoMotorista() == 'alerta', 'indicador do painel de instrumentos mostra o alerta')
ctl.tecla(8); ctl.quadro(); check(ctl.setaDoMotorista() is None, 'alerta desliga')

# carro destruído / sumiu: estado descartado e painel fecha
g.vivos[7] = False
ctl.quadro()
check(not ctl.aberto, 'carro sumiu: painel fecha sozinho')
g.alvoH = None
check(ctl.tecla(1) is not None and not ctl.aberto, 'tecla sem carro não quebra')
check(ctl.tecla(9) is None, 'tecla fora do painel é ignorada')

# dois carros mantêm estados separados
g.alvoH = 8; g.alvoDentro = True
ctl.abrir(); ctl.tecla(2)
g.alvoH = 7; g.vivos[7] = True
check(ctl.estadoTexto('capo') in ('fechado', 'aberto'), 'estados por carro')
print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
