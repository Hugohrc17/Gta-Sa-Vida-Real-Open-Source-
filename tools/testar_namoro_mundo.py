"""Namoro no mundo (máquina de estados do encontro) com o jogo simulado. Uso: python tools/testar_namoro_mundo.py"""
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
math.randomseed(7)
package.loaded['mimgui'] = { OnFrame = function() return {} end, ImVec2 = function(x, y) return { x = x, y = y } end, Cond = {}, WindowFlags = {} }
package.loaded['devremoto.ui.tema'] = { cor = setmetatable({}, { __index = function() return 1 end }), cor_txt = function() end }
C = require 'devremoto.carreira'; S = require 'devremoto.sim'; N = require 'devremoto.namoro'
G = { t = 1000, teclas = {}, pedNoCarro = false, px = 0, py = 0, carX = 0, carY = 0, speed = 0, pedVivo = false, apagados = 0, blips = 0, wp = 0 }
PLAYER_PED, PLAYER_HANDLE = 1, 1
isPlayerPlaying = function() return true end
isPauseMenuActive = function() return false end
getActiveInterior = function() return 0 end
getGameTimer = function() return G.t end
getCharCoordinates = function(p) if p == 1 then return G.px, G.py, 10 end return G.carX, G.carY, 10 end
getCarCoordinates = function() return G.carX, G.carY, 10 end
getCarSpeed = function() return G.speed end
isCharInAnyCar = function() return true end
getCarCharIsUsing = function() return 77 end
doesVehicleExist = function() return true end
isCharInCar = function(ped, car) return G.pedNoCarro end
createChar = function() G.pedVivo = true return 100 end
doesCharExist = function() return G.pedVivo end
isCharDead = function() return false end
deleteChar = function() G.pedVivo = false G.apagados = G.apagados + 1 end
requestModel = function() end
hasModelLoaded = function() return true end
markModelAsNoLongerNeeded = function() end
setCharHeading = function() end; setCharProofs = function() end; setCharCanBeKnockedOffBike = function() end
addBlipForCoord = function() G.blips = G.blips + 1 return G.blips end
changeBlipColour = function() end
removeBlip = function() end; removeWaypoint = function() end; placeWaypoint = function() G.wp = G.wp + 1 end
getClosestCarNode = function(x, y, z) return x, y, z end
isKeyJustPressed = function(k) local v = G.teclas[k]; G.teclas[k] = nil; return v end
wait = function() end
taskEnterCarAsPassenger = function() G.pedNoCarro = true end
taskLeaveCar = function() G.pedNoCarro = false end
taskGoStraightToCoord = function() end
getScreenResolution = function() return 1920, 1080 end
''')
g = lua.globals()
c = g.C.novoEstado(); g.S.inicializar(c, None)
c.hud = None
N = g.N
p = N.pessoa(c, 'denise'); p.estado = 'pode_marcar'
hs = list(N.horarios(c).values())
c.agora = hs[0] - 300
N.marcar(c, 'denise', 'praia', hs[0])
e = N.encontroDe(c, 'denise')
im = N.casa(p)
ctx = lua.eval("""{ hud = { toasts = {} }, c = function() return _G.CARR end, carteira = function() return 9999 end, semBlips = false }""")
g.CARR = c
M = lua.eval("require 'devremoto.namoro_mundo'")
o = M.criar(ctx)

def passo(n=1):
    for _ in range(n):
        g.G.t = g.G.t + 500
        o.quadro()

# fora da janela: nada acontece
passo(2)
check(g.G.blips == 0 and not g.G.pedVivo, 'antes da hora: sem ícone nem ped')
# janela aberta, jogador longe
c.agora = hs[0] - 10
g.G.px, g.G.py = im.sx + 500, im.sy + 500
passo(2)
check(g.G.blips >= 1, 'janela aberta: ícone da casa dela no mapa')
check(not g.G.pedVivo, 'jogador longe: ela ainda não apareceu')
# chega de carro
g.G.carX, g.G.carY, g.G.px, g.G.py, g.G.speed = im.sx + 5, im.sy, im.sx + 5, im.sy, 0
passo(1)
check(g.G.pedVivo and e.ativo, 'chegou de carro: ela aparece na porta e o encontro fica ativo')
passo(1)
check(g.G.pedNoCarro, 'ela entra no carro')
passo(2)
lugar = N.lugar('praia')
g.G.carX, g.G.carY = lugar.x, lugar.y
g.G.speed = 0
passo(2)
# cena: escolhe 2x o tom favorito
fav = N.K.tracos[p.tracos[1]].tom
tecla = {'romantico': 0x31, 'descontraido': 0x32, 'direto': 0x33}[fav]
saldo0 = c.banco.saldo
for _ in range(2):
    g.G.teclas[tecla] = True
    passo(1)
check(c.banco.saldo < saldo0 or (c._carteira_delta or 0) < 0, 'conta paga depois das duas escolhas')
# volta para casa
g.G.carX, g.G.carY = im.sx, im.sy
passo(3)
check(not g.G.pedNoCarro, 'ela desce do carro na casa dela')
passo(30)
check(e.estado == 'feito' and e.delta is not None and not g.G.pedVivo, f'encontro concluído (delta {e.delta}) e ped removida')
check(p.encontros == 1, 'contagem de encontros atualizada')

# abandono: marca outro, aparece, jogador vai embora
p.estado = 'ficando'
hs2 = list(N.horarios(c).values())
c.agora = hs2[0] - 200
N.marcar(c, 'denise', 'pizza', hs2[0]); e2 = N.encontroDe(c, 'denise')
c.agora = hs2[0] - 5
g.G.pedNoCarro = False
g.G.carX, g.G.carY, g.G.px, g.G.py, g.G.speed = im.sx + 6, im.sy, im.sx + 6, im.sy, 0
passo(1)
check(e2.ativo and g.G.pedVivo, 'segundo encontro: ela aparece')
afin = p.afinidade
g.G.px, g.G.py = im.sx + 900, im.sy
g.G.t = g.G.t + 30000
passo(2)
check(e2.estado == 'perdido' and not g.G.pedVivo and p.afinidade < afin, 'ir embora deixando ela esperando: encontro perdido e ped removida')
print('\n' + ('TUDO OK' if falhas == 0 else f'{falhas} FALHA(S)'))
sys.exit(1 if falhas else 0)
