"""Testa fora do jogo o celular do GTA 5 (gta5/lua): todas as telas, a sincronização do dinheiro e o save.
Os natives do GTA são simulados; o save vai para uma pasta temporária (nada no jogo nem no SA é alterado).
Uso: python gta5/tools/testar_celular.py"""
import os, shutil, tempfile
from lupa import LuaRuntime

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/')
TMP = tempfile.mkdtemp(prefix='vr_teste_').replace('\\', '/')
os.makedirs(TMP + '/VidaReal')

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(r'''
local RAIZ, TMP = ...
package.path = RAIZ .. '/gta5/lua/?.lua;' .. RAIZ .. '/moonloader/lib/?.lua;' .. package.path
-- ffi falso (texturas)
package.preload['ffi'] = function()
  return { cdef = function() end, load = function() return {
    shv_createTexture = function() return 1 end,
    shv_drawTexture = function(...) DESENHOS.tex = DESENHOS.tex + 1 end } end }
end
DESENHOS = { tex = 0, ret = 0, txt = 0, textos = {} }
local function ns(t) return setmetatable(t, { __index = function(_, k) return function() return 0 end end }) end
DINHEIRO_JOGO = 2000000
TIMER = 0
KEYS = {}
function wasKeyPressed(k) return KEYS[k] == true end
GRAPHICS = ns { DRAW_RECT = function() DESENHOS.ret = DESENHOS.ret + 1 end, GET_ASPECT_RATIO = function() return 16 / 9 end }
HUD = ns { ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME = function(s)
  assert(type(s) == 'string', 'texto nao string'); DESENHOS.txt = DESENHOS.txt + 1; DESENHOS.textos[#DESENHOS.textos + 1] = s end,
  GET_IS_LOADING_SCREEN_ACTIVE = function() return false end }
CLOCK = ns { GET_CLOCK_HOURS = function() return 14 end, GET_CLOCK_MINUTES = function() return 5 end }
MISC = ns { GET_GAME_TIMER = function() return TIMER end, GET_HASH_KEY = function(s) return #s end }
PLAYER = ns { IS_PLAYER_PLAYING = function() return true end }
ENTITY = ns { GET_ENTITY_MODEL = function() return #'player_one' end }
PED = ns { IS_PED_IN_ANY_VEHICLE = function() return false end }
STATS = ns { STAT_GET_INT = function() return true, DINHEIRO_JOGO end, STAT_SET_INT = function(h, v) DINHEIRO_JOGO = v end }
''', RAIZ, TMP)

os.chdir(TMP)   # o save é relativo à pasta do jogo
S = lua.eval("(require 'vidareal.save')")
c, origem = S.carregar()
print('carregar 1:', origem, 'saldo', c.banco.saldo)
assert origem == 'importado do SA'
lua.eval("function(c) require('devremoto.banco').garantir(c) end")(c)

A = lua.eval("(require 'vidareal.apps')")
D = lua.eval("(require 'vidareal.desenho')")
DIN = lua.eval("(require 'vidareal.dinheiro')")
lua.eval('function(D) D.carregarTexturas("", {"moldura","squircle","circulo","ic_banco","ic_trabalho","ic_carro","canto_se","canto_sd","canto_ie","canto_id","g_lista","g_cartao","g_grafico","g_estrela"}) end')(D)
log = lua.eval("function(...) print('  log:', ...) end")

desenhar = lua.eval('''function(A, D, cel, c, inp)
  D.novoQuadro()
  DESENHOS.tex, DESENHOS.ret, DESENHOS.txt, DESENHOS.textos = 0, 0, 0, {}
  local t = { x = 0.8, y = 0.37, w = 0.153, h = 0.598 }
  local r = A.desenhar(cel, t, inp or {}, c)
  return r, DESENHOS.tex, DESENHOS.ret, DESENHOS.txt, table.concat(DESENHOS.textos, ' | ')
end''')
cel = lua.eval("{ sel = 1, acao = 1, scroll = 0 }")
tabela = lua.eval("function(t) return t end")

def tela(nome, inp=None):
    r = desenhar(A, D, cel, c, lua.table_from(inp or {}))
    print(f'{nome:22s} tex={r[1]:3d} ret={r[2]:3d} txt={r[3]:3d} :: {r[4][:150]}')
    return r

tela('inicio')
for app in ('banco', 'trabalho', 'carro'):
    cel.app, cel.sub, cel.scroll = app, None, 0
    tela(app)
    for _ in range(12): tela(app + ' (rolando)', {'baixo': True}) if False else desenhar(A, D, cel, c, lua.table_from({'baixo': True}))
    print('   rolagem maxima:', round(cel.scroll, 4))
for sub in ('extrato', 'cartao', 'investir', 'nivel'):
    cel.app, cel.sub, cel.scroll = 'banco', sub, 0
    tela('banco/' + sub)
# navegação: voltar sai do sub, depois do app, depois fecha
cel.app, cel.sub = 'banco', 'extrato'
tela('voltar 1', {'voltar': True}); assert cel.sub is None and cel.app == 'banco'
tela('voltar 2', {'voltar': True}); assert cel.app is None
r = tela('voltar 3', {'voltar': True}); assert r[0] == 'fechar'
# Enter na ação do banco abre o sub
cel.app = 'banco'; cel.acao = 2
tela('enter acao', {'enter': True}); assert cel.sub == 'cartao'

# ---- dinheiro
g = lua.globals()
saldo0 = c.banco.saldo
g.TIMER = 1000; DIN.tick(c, log)
print('1a vez: jogo', g.DINHEIRO_JOGO, 'original guardado', c.gta5.dinheiro_original)
assert g.DINHEIRO_JOGO == int(saldo0) and c.gta5.dinheiro_original == 2000000
# compra de 25.000 na oficina em duas peças
g.DINHEIRO_JOGO = g.DINHEIRO_JOGO - 15000; g.TIMER = 2000; DIN.tick(c, log)
g.DINHEIRO_JOGO = g.DINHEIRO_JOGO - 10000; g.TIMER = 3000; DIN.tick(c, log)
print('depois da compra: saldo', c.banco.saldo, 'extrato[1]', c.banco.extrato[1].desc, c.banco.extrato[1].valor)
assert abs(c.banco.saldo - (saldo0 - 25000)) < 0.01 and c.banco.extrato[1].valor == -25000
# missão paga 5.000
g.DINHEIRO_JOGO = g.DINHEIRO_JOGO + 5000; g.TIMER = 4000; DIN.tick(c, log)
assert abs(c.banco.saldo - (saldo0 - 20000)) < 0.01 and c.banco.extrato[1].desc == 'Entrada de dinheiro'
# o mod paga salário na conta -> o jogo acompanha
c.banco.saldo = c.banco.saldo + 100000; g.TIMER = 5000; DIN.tick(c, log)
assert g.DINHEIRO_JOGO == int(c.banco.saldo), (g.DINHEIRO_JOGO, c.banco.saldo)
print('salario refletido no jogo:', g.DINHEIRO_JOGO)
# novo carregamento do script: a conta manda
DIN.ultimo = None; g.DINHEIRO_JOGO = 123; g.TIMER = 6000; DIN.tick(c, log)
assert g.DINHEIRO_JOGO == int(c.banco.saldo)

# ---- save: grava e relê
S.salvar(c)
c2, origem2 = S.carregar()
print('carregar 2:', origem2, 'saldo', c2.banco.saldo, 'original', c2.gta5.dinheiro_original)
assert origem2 == 'save do GTA 5' and abs(c2.banco.saldo - c.banco.saldo) < 0.01
assert os.path.exists(TMP + '/VidaReal/save.json.bak')

# sintaxe do fase0.lua
with open(RAIZ + '/gta5/lua/fase0.lua', encoding='utf-8') as f:
    r = lua.eval('function(s) return load(s, "fase0.lua") end')(f.read())
assert not isinstance(r, tuple) or r[0], r
os.chdir(RAIZ)
shutil.rmtree(TMP)
print('TUDO OK')


# ======================= garagem (mundo simulado) =======================
print('\n--- garagem ---')
lua2 = LuaRuntime(unpack_returned_tuples=True)
TMP2 = tempfile.mkdtemp(prefix='vr_gar_').replace('\\', '/')
os.makedirs(TMP2 + '/VidaReal')
os.chdir(TMP2)
lua2.execute(r'''
local RAIZ = ...
package.path = RAIZ .. '/gta5/lua/?.lua;' .. RAIZ .. '/moonloader/lib/?.lua;' .. package.path
package.preload['ffi'] = function() return { cdef = function() end, load = function() return {
  shv_createTexture = function() return 1 end, shv_drawTexture = function() end } end } end
local function ns(t) return setmetatable(t, { __index = function(_, k) return function() return 0 end end }) end
TIMER, DIN_JOGO = 0, 0
MUNDO = { veics = {}, prox = 100, eu = { x = 0, y = 0, z = 0 }, dentro = nil, interior = {}, blips = {}, proxBlip = 1, gps = nil }
function MUNDO.novo(modelo, x, y, z, placa)
  local h = MUNDO.prox; MUNDO.prox = h + 1
  MUNDO.veics[h] = { modelo = modelo, p = { x = x, y = y, z = z }, placa = placa or 'GTA 123 ', mission = false, mods = {}, cor = { 5, 7 } }
  return h
end
GRAPHICS = ns { GET_ASPECT_RATIO = function() return 16 / 9 end }
HUD = ns {
  GET_IS_LOADING_SCREEN_ACTIVE = function() return false end,
  ADD_BLIP_FOR_ENTITY = function(h) local b = MUNDO.proxBlip; MUNDO.proxBlip = b + 1; MUNDO.blips[b] = { ent = h } return b end,
  ADD_BLIP_FOR_COORD = function(x, y, z) local b = MUNDO.proxBlip; MUNDO.proxBlip = b + 1; MUNDO.blips[b] = { x = x } return b end,
  DOES_BLIP_EXIST = function(b) return MUNDO.blips[b] ~= nil end,
  REMOVE_BLIP = function(b) MUNDO.blips[b] = nil return 0 end,
  GET_FILENAME_FOR_AUDIO_CONVERSATION = function(l) if l == 'RNGR23' then return 'Ranger WT' elseif l == 'FORD' then return 'Ford' end return 'NULL' end,
  SET_NEW_WAYPOINT = function(x, y) MUNDO.gps = { x, y } end,
}
CLOCK = ns {}
MISC = ns { GET_GAME_TIMER = function() return TIMER end, GET_HASH_KEY = function(s) return #s end }
PLAYER = ns { IS_PLAYER_PLAYING = function() return true end, PLAYER_PED_ID = function() return 1 end }
STATS = ns { STAT_GET_INT = function() return true, DIN_JOGO end, STAT_SET_INT = function(h, v) DIN_JOGO = v end }
INTERIOR = ns { GET_INTERIOR_FROM_ENTITY = function(h) return MUNDO.interior[h] or 0 end }
STREAMING = ns { HAS_MODEL_LOADED = function() return true end }
ENTITY = ns {
  DOES_ENTITY_EXIST = function(h) return MUNDO.veics[h] ~= nil end,
  IS_ENTITY_DEAD = function(h) return false end,
  GET_ENTITY_MODEL = function(h) if h == 1 then return #'player_one' end return MUNDO.veics[h].modelo end,
  GET_ENTITY_COORDS = function(h) if h == 1 then return MUNDO.eu end local v = MUNDO.veics[h] return { x = v.p.x, y = v.p.y, z = v.p.z } end,
  GET_ENTITY_HEADING = function() return 90 end, GET_ENTITY_SPEED = function() return 0 end,
  SET_ENTITY_AS_MISSION_ENTITY = function(h) MUNDO.veics[h].mission = true end,
  SET_ENTITY_AS_NO_LONGER_NEEDED = function(h) if MUNDO.veics[h] then MUNDO.veics[h].mission = false end end,
}
PED = ns { IS_PED_IN_ANY_VEHICLE = function() return MUNDO.dentro ~= nil end, GET_VEHICLE_PED_IS_IN = function() return MUNDO.dentro or 0 end }
VEHICLE = ns {
  GET_VEHICLE_NUMBER_PLATE_TEXT = function(h) return MUNDO.veics[h].placa end,
  SET_VEHICLE_NUMBER_PLATE_TEXT = function(h, p) MUNDO.veics[h].placa = p end,
  GET_DISPLAY_NAME_FROM_VEHICLE_MODEL = function() return 'RNGR23' end,
  GET_MAKE_NAME_FROM_VEHICLE_MODEL = function() return 'FORD' end,
  GET_VEHICLE_COLOURS = function(h) return MUNDO.veics[h].cor[1], MUNDO.veics[h].cor[2] end,
  SET_VEHICLE_COLOURS = function(h, a, b) MUNDO.veics[h].cor = { a, b } end,
  GET_VEHICLE_EXTRA_COLOURS = function() return 0, 0 end,
  GET_VEHICLE_MOD = function(h, i) return MUNDO.veics[h].mods[i] or -1 end,
  SET_VEHICLE_MOD = function(h, i, m) MUNDO.veics[h].mods[i] = m end,
  GET_VEHICLE_BODY_HEALTH = function() return 900 end,
  CREATE_VEHICLE = function(m, x, y, z) return MUNDO.novo(m, x, y, z) end,
  GET_VEHICLE_NEON_ENABLED = function() return false end, IS_TOGGLE_MOD_ON = function() return false end,
  GET_IS_VEHICLE_PRIMARY_COLOUR_CUSTOM = function() return false end, GET_IS_VEHICLE_SECONDARY_COLOUR_CUSTOM = function() return false end,
  GET_VEHICLE_MOD_VARIATION = function() return false end,
}
function worldGetAllVehicles() local r = {} for h in pairs(MUNDO.veics) do r[#r + 1] = h end return r end
MUNDO.objs = {}
function worldGetAllObjects() local r = {} for h in pairs(MUNDO.objs) do r[#r + 1] = h end return r end
KEYS = {}
function wasKeyPressed(k) return KEYS[k] == true end
PAD = { DISABLE_CONTROL_ACTION = function() end, DISABLE_ALL_CONTROL_ACTIONS = function() end,
  GET_DISABLED_CONTROL_NORMAL = function() return 0.0 end, IS_DISABLED_CONTROL_JUST_PRESSED = function() return false end }
AUDIO = ns {}
local ent = ENTITY
local m0, c0 = ent.GET_ENTITY_MODEL, ent.GET_ENTITY_COORDS
ent.GET_ENTITY_MODEL = function(h) if MUNDO.objs[h] then return MUNDO.objs[h].modelo end return m0(h) end
ent.GET_ENTITY_COORDS = function(h, a) if MUNDO.objs[h] then return MUNDO.objs[h].p end return c0(h, a) end
VEHICLE.GET_PED_IN_VEHICLE_SEAT = function() return 1 end
OBJECT = { GET_CLOSEST_OBJECT_OF_TYPE = function(x, y, z, r, m)
  for h, o in pairs(MUNDO.objs) do
    if o.modelo == m and (o.p.x - x) ^ 2 + (o.p.y - y) ^ 2 < r * r then return h end
  end
  return 0
end }
HORA, MIN = 9, 0
CLOCK = { GET_CLOCK_HOURS = function() return HORA end, GET_CLOCK_MINUTES = function() return MIN end,
  SET_CLOCK_TIME = function(h, m) HORA, MIN = h, m end }
VEHICLE.SET_VEHICLE_ENGINE_ON = function(h, on) MUNDO.motor = on end
''', RAIZ)

S2 = lua2.eval("(require 'vidareal.save')")
c, _ = S2.carregar()
lua2.eval("function(c) require('devremoto.banco').garantir(c) end")(c)
GAR = lua2.eval("(require 'vidareal.garagem')")
A2 = lua2.eval("(require 'vidareal.apps')")
D2 = lua2.eval("(require 'vidareal.desenho')")
g2 = lua2.globals()
logs = []
log2 = lua2.eval("function(f) return function(...) local t = {} for i = 1, select('#', ...) do t[#t+1] = tostring(select(i, ...)) end f(table.concat(t, ' ')) end end")(lambda s: (logs.append(s), print('  log:', s)))
def tick(ms):
    g2.TIMER = g2.TIMER + ms
    GAR.tick(c, log2)
M = g2.MUNDO
# carro do save do jogo, com o Franklin dentro
v = M.novo(777, 10, 10, 0, 'OLD 123 ')
M.veics[v].mods[11] = 3         # motor nível 3
M.dentro = v
saldo0 = c.banco.saldo
ok, msg = GAR.registrar(c)
print('registrar:', ok, msg)
assert ok and abs(c.banco.saldo - (saldo0 - 500)) < 0.01
car = [x for x in c.garagem.lista.values() if x.gta5][0]
assert car.nome == 'Ford Ranger WT' and M.veics[v].placa == car.placa and car.gta5.visual.mods['11'] == 3
ok2, msg2 = GAR.registrar(c); print('de novo:', ok2, msg2); assert not ok2
# tela Meu Carro com o carro registrado
cel2 = lua2.eval("{ sel = 1, acao = 1, scroll = 0, app = 'carro' }")
A2.desenhar(cel2, lua2.table_from({'x': 0.8, 'y': 0.37, 'w': 0.153, 'h': 0.598}), lua2.table_from({}), c)
# dirigindo: o mod solta o carro
tick(600); assert M.veics[v].mission == False, 'deveria soltar dirigindo'
# passa na oficina (troca o motor) e desce fora de interior: guarda as peças e pega de volta
M.veics[v].mods[11] = 4; M.veics[v].p = lua2.table_from({'x': 50, 'y': 50, 'z': 0}); M.dentro = None
tick(600); assert car.gta5.visual.mods['11'] == 4 and M.veics[v].mission == True and car.pos.x == 50
# entra de novo e guarda na garagem nativa: o jogo tira o carro do mundo com o jogador perto
M.dentro = v; tick(600)
M.veics[v] = None; M.dentro = None; M.eu = lua2.table_from({'x': 52, 'y': 50, 'z': 0})
tick(600); assert car.gta5.no_jogo == True
n_antes = len(list(M.veics.keys())); tick(600); tick(600)
assert len(list(M.veics.keys())) == n_antes, 'não pode duplicar o carro guardado'
print('guardado na garagem do jogo: não recriou (ok)')
# o jogo tira o carro da garagem (mesma placa): adotado, flag limpa
v2 = M.novo(777, 53, 50, 0, car.placa + ' ')
tick(600); assert car.gta5.no_jogo is None and M.veics[v2].mission == True
print('reconhecido pela placa ao sair da garagem (ok)')
# o jogo descarta o carro com o jogador longe -> recria quando chegar perto
M.eu = lua2.table_from({'x': 900, 'y': 900, 'z': 0}); M.veics[v2] = None
tick(600); assert not car.gta5.no_jogo
M.eu = lua2.table_from({'x': 60, 'y': 50, 'z': 0}); tick(600)
novos = [h for h in M.veics.keys() if M.veics[h].placa == car.placa]
assert len(novos) == 1 and M.veics[novos[0]].mods[11] == 4, novos
print('recriado com as peças da oficina (ok)')
# GPS
GAR.localizar(car); assert M.gps is not None
print('GARAGEM OK')

# ======================= migrações =======================
print('\n--- migrações ---')
SA_ANTES = sum(1 for x in c.garagem.lista.values() if not x.gta5)
saldo_antes = c.banco.saldo
assert S2.migrar(c, log2) == True
nomes = [x.nome for x in c.garagem.lista.values()]
print('garagem depois:', nomes, '(saíram', SA_ANTES, 'do SA)')
assert all(x.gta5 for x in c.garagem.lista.values()) and len(nomes) == 1
casa = [m for m in c.imoveis.lista.values() if m.id == 'g5_vbh'][0]
print('casa:', casa.nome, 'aluguel', casa.aluguel, 'caução', casa.caucao, 'pago', round(saldo_antes - c.banco.saldo, 2))
assert casa.aluguel == 15400 and abs((saldo_antes - c.banco.saldo) - (46200 - 12960)) < 0.01   # caução das casas do SA volta
assert S2.migrar(c, log2) == False, 'migração não pode rodar duas vezes'

# ======================= gasolina =======================
print('\n--- gasolina ---')
POSTO = lua2.eval("(require 'vidareal.posto')")
car = [x for x in c.garagem.lista.values() if x.gta5][0]
h = GAR.h[car.id]
M.dentro = h; car.combustivel = 30
tab = lua2.table_from
def frame(keys=None, ms=300):
    g2.TIMER = g2.TIMER + ms
    for k in list(g2.KEYS.keys()): g2.KEYS[k] = None
    for k in (keys or []): g2.KEYS[k] = True
    lua2.eval('function(D) D.novoQuadro() end')(D2)
    POSTO.quadro(c, log2, False)
# dirige 4 km em linha reta (20 m/s)
for i in range(200):
    M.veics[h].p = tab({'x': 60 + i * 20, 'y': 50, 'z': 0}); frame()
print('depois de 4 km: tanque', round(car.combustivel, 1), '%')
assert car.combustivel < 30
# para ao lado de uma bomba
M.objs[9001] = tab({'modelo': len('prop_gas_pump_1a'), 'p': tab({'x': M.veics[h].p.x + 3, 'y': 50, 'z': 0})})
frame(ms=1100); assert POSTO.bomba == True
frame(keys=[0x45]); assert POSTO.aberto == True
saldo_antes = c.banco.saldo
frame(keys=[0x0D])
print('abasteceu: tanque', round(car.combustivel, 1), '% pago', round(saldo_antes - c.banco.saldo, 2), '| extrato:', c.banco.extrato[1].desc)
assert car.combustivel > 99 and saldo_antes > c.banco.saldo and POSTO.aberto == False
# tanque vazio desliga o motor
car.combustivel = 0.005
M.veics[h].p = tab({'x': 5000, 'y': 50, 'z': 0}); frame(); M.veics[h].p = tab({'x': 5010, 'y': 50, 'z': 0}); frame()
assert M.motor == False
print('tanque vazio: motor desligado (ok)')

# ======================= Casa e PC =======================
print('\n--- casa e PC ---')
M.dentro = None
M.eu = tab({'x': 300, 'y': 300, 'z': 20})
celc = lua2.eval("{ sel = 1, acao = 1, scroll = 0, app = 'casa' }")
r = A2.desenhar(celc, tab({'x': 0.8, 'y': 0.37, 'w': 0.153, 'h': 0.598}), tab({'enter': True}), c)
assert c.gta5.pc.x == 300 and celc.aviso, 'PC não marcado'
PC = lua2.eval("(require 'vidareal.pc')")
def framepc(keys=None):
    g2.TIMER = g2.TIMER + 16
    for k in list(g2.KEYS.keys()): g2.KEYS[k] = None
    for k in (keys or []): g2.KEYS[k] = True
    lua2.eval('function(D) D.novoQuadro() end')(D2)
    PC.quadro(c, log2, False)
framepc([0x45]); assert PC.aberto
for k in (0x31, 0x32, 0x33, 0x34, 0x35): framepc([k])
assert PC.cel.app == 'casa'
framepc([0x08]); assert PC.aberto == False, 'Backspace no início do app desliga o PC'
print('PC: marcado, abriu, trocou de app e desligou (ok)')
# ======================= expediente =======================
print('\n--- expediente ---')
X = lua2.eval("(require 'vidareal.expediente')")
X.iniciar(c, log2)
c.emprego.jornada = 8
c.minutos_hoje = 0; c.atributos.energia = 100
def relogio(h, m):
    g2.HORA, g2.MIN = h, m
    X.tick(c)
relogio(9, 0)
ok, msg = X.iniciarSessao(c); print('iniciar:', ok, msg); assert ok
mes0 = c.salario_mes or 0
for k in range(1, 61): relogio(9 + k // 60, k % 60)
print('1h de expediente: minutos_hoje', c.minutos_hoje, 'acumulado no mês +', round((c.salario_mes or 0) - mes0))
assert c.minutos_hoje == 60 and (c.salario_mes or 0) > mes0
# força uma tarefa e digita as letras
X.tarefa = None
tf = lua2.eval("function(X, c) local Tr = require 'devremoto.trabalho' X.tarefa = { t = Tr.gerarTarefa(c, math.random, 'feature'), pos = 1, inicio = MISC.GET_GAME_TIMER() } return X.tarefa end")(X, c)
seq = tf.t.sequencia
print('tarefa:', tf.t.titulo, seq)
for letra in seq:
    for k in list(g2.KEYS.keys()): g2.KEYS[k] = None
    g2.KEYS[ord(letra)] = True
    X.noExpediente = True; X.processarTeclas(c)
assert X.tarefa is None, 'tarefa deveria ter sido entregue'
# pular o resto do expediente
for k in list(g2.KEYS.keys()): g2.KEYS[k] = None
ok, msg = X.pular(c); print('pular:', ok, msg, '-> relógio', g2.HORA, g2.MIN)
X.tick(c)
print('depois do pulo: minutos_hoje', c.minutos_hoje, 'sessão', X.sessao)
assert c.minutos_hoje == 480 and X.sessao is None
# meia-noite até o dia de conta: salário e aluguel
saldo0, mes = c.banco.saldo, c.salario_mes
dia0 = c.dia
while c.dia % 5 != 0 or c.dia == dia0:
    relogio(23, 59); relogio(0, 0); relogio(1, 0)
print('dia', dia0, '->', c.dia, '| saldo', round(saldo0), '->', round(c.banco.saldo))
desc = [e.desc for e in list(c.banco.extrato.values())[:12]]
print('extrato:', desc)
assert any('Salário' in d for d in desc) and any('Casa de praia' in d for d in desc)
S2.salvar(c)
c3, _ = S2.carregar()
assert c3.gta5.pc.x == 300 and [x for x in c3.garagem.lista.values()][0].combustivel is not None
os.chdir(RAIZ)
shutil.rmtree(TMP2)
print('TUDO OK (garagem, migrações, gasolina, casa e PC)')
