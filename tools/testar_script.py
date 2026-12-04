"""Teste de integração do dev_remoto.lua com stubs do MoonLoader e relógio simulado.
Uso: python tools/testar_script.py
"""
import json, os, sys, tempfile
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0
def check(cond, msg):
    global falhas
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond: falhas += 1

tmp = tempfile.mkdtemp()
os.makedirs(os.path.join(tmp, 'config'))
# save antigo v2 (versão anterior do mod) com estação e emprego
v2 = {"versao": 2, "estacao": {"x": 100.0, "y": 200.0, "z": 10.0, "heading": 0.0, "interior": 6},
      "sentar": {"frente": 0, "direita": 0, "z": 0, "rot": 0},
      "objetos": [{"nome": "mesa", "modelo": 2008, "frente": 0.8, "direita": -0.92, "z": -1, "rot": 0, "colisao": True},
                  {"nome": "cadeira", "modelo": 1714, "frente": -0.05, "direita": 0, "z": -1, "rot": 180, "colisao": False}],
      "carreira": {"minutos_trabalhados": 600, "dia": 3, "minutos_hoje": 0, "total_ganho": 2500, "centavos_pendentes": 0,
                   "historico": [], "vagas": [], "vagas_dia": 3,
                   "emprego": {"empresa": "Capivara Labs", "area": "Back-end", "nivel": "jr", "mercado": "local",
                               "moeda": "BRL", "salario": 2400, "desde_dia": 1, "minutos_na_empresa": 600}}}
json.dump(v2, open(os.path.join(tmp, 'config', 'dev_remoto.json'), 'w'))

lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
g = lua.globals()
g.getWorkingDirectory = lambda: tmp
g.doesDirectoryExist = lambda d: os.path.isdir(d)
g.createDirectory = lambda d: os.makedirs(d, exist_ok=True) or True
g.decodeJson = lambda s: lua.table_from(json.loads(s), recursive=True)

lua.execute(r'''
-- imgui falso (só registra janelas)
local subs = {}
local function V(x, y) return { x = x or 0, y = y or 0 } end
local enum = function() return setmetatable({}, { __index = function() return 1 end }) end
local dl = setmetatable({}, { __index = function() return function() end end })
package.loaded['mimgui'] = setmetatable({
  new = { bool = function(v) return { [0] = v } end }, ImVec2 = V, ImVec4 = function(r, g, b, a) return { x = r, y = g, z = b, w = a } end,
  Col = enum(), Cond = enum(), WindowFlags = enum(), StyleVar = enum(),
  OnFrame = function(cond, f) local s = { cond = cond, f = f }; subs[#subs + 1] = s; return s end,
  OnInitialize = function(f) f() end, GetStyle = function() return { Colors = {} } end, GetTime = function() return 0 end,
  CalcTextSize = function(s) return V(#s * 7, 14) end, GetContentRegionAvail = function() return V(500, 400) end,
  GetWindowSize = function() return V(900, 600) end, GetCursorScreenPos = function() return V(0, 0) end,
  GetWindowDrawList = function() return dl end, ColorConvertFloat4ToU32 = function() return 0 end,
  GetWindowPos = function() return V(0, 0) end, GetFont = function() return {} end, GetFontSize = function() return 14 end,
  Begin = function() return true end, BeginChild = function() return true end,
  BeginTabBar = function() return true end, BeginTabItem = function() return true end,
  Button = function() return false end, Selectable = function() return false end, InvisibleButton = function() return false end,
  IsItemHovered = function() return false end, GetFont = function() return {} end,
}, { __index = function() return function() end end })
function desenharUI() for _, s in ipairs(subs) do if s.cond() then s.f({}) end end end

-- estado simulado do jogo
SIM = { frame = 0, hora = 8, min = 0, dinheiro = 1000, teclas = {}, vida = 50, objetos = 0, controle = true,
        congelado = false, anim = nil, prints = {} }
local function noop() end
for _, n in ipairs({ 'script_name', 'script_version', 'requestModel', 'loadAllModelsNow', 'markModelAsNoLongerNeeded',
  'setObjectHeading', 'linkObjectToInterior', 'setObjectDynamic', 'freezeObjectPosition', 'setObjectCollision',
  'requestAnimation', 'removeAnimation', 'clearCharTasksImmediately', 'setCharHeading', 'drawSphere',
  'addOneOffSound', 'removeWaypoint', 'setInteriorVisible', 'requestCollision', 'loadScene', 'setCameraBehindPlayer' }) do _G[n] = noop end
SIM.fades = 0
function taskUseMobilePhone(_, v) SIM.celularNaMao = v end
function placeWaypoint(x, y, z) SIM.gps = { x, y } return true end
function getTargetBlipCoordinates() return false end
function storeWantedLevel() return true, 0 end
function getCharArmour() return 0 end
function doFade(entrada) if not entrada then SIM.fades = SIM.fades + 1 end end
function setCharInterior(_, i) SIM.interior = i end
function getGroundZFor3dCoord() return 15.0 end
function setCharCoordinates(_, x, y, z) SIM.teleporte = { x, y, z } end
PRINTS = {}
function print(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end PRINTS[#PRINTS + 1] = table.concat(t, ' ') end
PLAYER_PED, PLAYER_HANDLE = 1, 0
function hasModelLoaded() return true end
MODELOS_INEXISTENTES = {}
function isModelInCdimage(m) return not MODELOS_INEXISTENTES[m] end
function hasAnimationLoaded() return true end
function createObject(m, x, y, z) SIM.objetos = SIM.objetos + 1; SIM.objetos_pos[SIM.objetos] = { x, y, z }; SIM.modelos = SIM.modelos or {}; SIM.modelos[SIM.objetos] = m; return SIM.objetos end
function doesObjectExist(o) return SIM.modelos ~= nil and SIM.modelos[o] ~= nil end
function deleteObject(o) if SIM.modelos then SIM.modelos[o] = nil end; SIM.objetos_pos[o] = nil; SIM.apagados = (SIM.apagados or 0) + 1 end
function getAllObjects() local t = {} for o in pairs(SIM.modelos or {}) do t[#t + 1] = o end return t end
function getObjectModel(o) return SIM.modelos[o] end
function doesFileExist(p) local f = io.open(p, 'r'); if f then f:close() return true end return false end
function isPlayerPlaying() return true end
function isCharDead() return false end
function doesCharExist(ped) return ped ~= PLAYER_PED end
function getPlayerChar() return true, 1 end   -- caso suspeito no jogo real: o mod não pode depender disso
function isCharOnFoot() return true end
function isPauseMenuActive() return false end
SIM.pos = { 100.0, 200.0, 10.0 }
SIM.posPed = {}
function getCharCoordinates(ped) local p = SIM.posPed[ped] or SIM.pos; return p[1], p[2], p[3] end
SIM.objetos_pos = {}
function getObjectCoordinates(o) local p = SIM.objetos_pos[o]; if p then return true, p[1], p[2], p[3] end return false end
local proxVeic, proxPed = 500, 50
SIM.veiculos = {}
function createCar(m, x, y, z) proxVeic = proxVeic + 1; SIM.carro = { id = proxVeic, m = m, x = x, y = y, z = z }; SIM.veiculos[proxVeic] = SIM.carro; return proxVeic end
function customPlateForNextCar(m, placa) SIM.placa = placa end
function changeCarColour() end
function setCarHeading() end
function setCarHealth(h, v) SIM.saude = v end
function isCarDead(h) return SIM.carroMorto == true end
function deleteCar(h) SIM.veiculos[h] = nil; SIM.carrosApagados = (SIM.carrosApagados or 0) + 1 end
function getCarHealth() return SIM.saude or 1000 end
function getCarSpeed() return 0 end
function getCarHeading() return 90.0 end
function getCarCharIsUsing() return SIM.handleCarro or 777 end
function removeWaypoint() end
SIM.blipsCarro = 0
function addBlipForCar() SIM.blipsCarro = SIM.blipsCarro + 1 return 88 end
function createCharInsideCar(car, tipo, m) proxPed = proxPed + 1; SIM.entregador = { id = proxPed, m = m, tipo = tipo }; return proxPed end
function getClosestCarNode(x, y, z) return x, y, z end
function taskCarDriveToCoord(ped, car, x, y, z) SIM.carro.x, SIM.carro.y, SIM.carro.z = x, y, z end
function getCarCoordinates(car) if car == 777 or car == 778 then return 300.0, 310.0, 12.0 end local v = SIM.veiculos[car] or SIM.carro; return v.x, v.y, v.z end
function doesVehicleExist(h) return SIM.veiculos[h] ~= nil or h == 500 or h == 777 or h == 778 end
function addBlipForChar() return 77 end
function removeBlip() end
SIM.entregadorNoCarro = true
function taskLeaveCar() SIM.entregadorNoCarro = false end
function isCharInAnyCar(ped) if ped == PLAYER_PED then return SIM.jogadorNoCarro == true end return SIM.entregadorNoCarro end
function isCharSittingInAnyCar(ped) return SIM.jogadorNoCarro == true end
function getCarModel(h) return 560 end
function getCarColours() return 7, 9 end
function getGroundZFor3dCoord() return 15.0 end
function taskGoStraightToCoord(ped, x, y, z) SIM.posPed[ped] = { x, y, z }; SIM.etapas = (SIM.etapas or '') .. 'andou;' end
function taskEnterCarAsDriver() SIM.entregadorNoCarro = true end
function isCharInCar() return SIM.entregadorNoCarro end
function taskCarDriveWander() SIM.etapas = (SIM.etapas or '') .. 'foi_embora;' end
function markCharAsNoLongerNeeded() SIM.etapas = (SIM.etapas or '') .. 'limpou_ped;' end
function markCarAsNoLongerNeeded() end
function getCharHeading() return 0.0 end
SIM.interior_atual = 6
function getActiveInterior() return SIM.interior_atual end
function getDistanceBetweenCoords3d(a, b, c, d, e, f) return math.sqrt((a-d)^2 + (b-e)^2 + (c-f)^2) end
function setCharCoordinatesNoOffset(_, x, y, z) SIM.sentouEm = { x, y, z } end
function setPlayerControl(_, v) SIM.controle = v end
function freezeCharPosition(_, v) SIM.congelado = v end
function taskPlayAnim(_, nome) SIM.anim = nome end
function isCharPlayingAnim(_, nome) return SIM.anim == nome end
function printStringNow(t) SIM.prints[#SIM.prints + 1] = t end
function testCheat() return false end
function getGameTimer() return SIM.frame * 50 end
function getTimeOfDay() return SIM.hora, SIM.min end
function setTimeOfDay(h, m) SIM.hora, SIM.min = h, m end
function getPlayerMoney() return SIM.dinheiro end
function givePlayerMoney(_, v) SIM.dinheiro = SIM.dinheiro + v end
function getCharHealth() return SIM.vida end
function setCharHealth(_, v) SIM.vida = v end
function isKeyJustPressed(k) return SIM.teclas[k] == true end
function getScreenResolution() return 1920, 1080 end
function thisScript() return 'eu' end
-- memória simulada do HUD de dinheiro (bytes reais do gta_sa.exe 1.0 US)
MEM = { [0x58F607] = 0xE8, [0x58F608] = 0xF4, [0x58F609] = 0xB0, [0x58F60A] = 0x18, [0x58F60B] = 0x00 }
local function comSinal(v) v = v or 0; return v > 127 and v - 256 or v end
package.loaded['memory'] = {
  getint8 = function(a) return comSinal(MEM[a]) end,
  setint8 = function(a, v) MEM[a] = v % 256 return true end,
  fill = function(a, v, n) for i = 0, n - 1 do MEM[a + i] = v end end,
}
math.randomseed(42); math.randomseed = function() end   -- resultado reproduzível

-- wait() avança 1 frame: aplica roteiro, desenha a UI e anda o relógio a cada 20 frames (1 min de jogo)
local roteiro = {}
function emFrame(n, fn) roteiro[n] = fn end
function wait()
  SIM.frame = SIM.frame + 1
  SIM.teclas = {}
  if roteiro[SIM.frame] then roteiro[SIM.frame]() end
  if TECLA_AUTO then TECLA_AUTO() end
  desenharUI()
  if SIM.frame % 20 == 0 then
    SIM.min = SIM.min + 1
    if SIM.min >= 60 then SIM.min = 0; SIM.hora = (SIM.hora + 1) % 24 end
  end
  if SIM.frame >= SIM.fim then error('FIM_SIMULACAO') end
end
''')

src = open(os.path.join(raiz, 'moonloader', 'dev_remoto.lua'), encoding='utf-8').read()
src = src.replace("  menuTeste = TesteUI.criar(ctx)\n", "  menuTeste = TesteUI.criar(ctx)\n  _G.__dev = function() return ctx, cfg, estado, pc, cel end\n", 1)
assert '_G.__dev' in src, 'gancho de teste não inserido (a linha âncora mudou no dev_remoto.lua)'
src = src.replace("local estado = 'livre'", "estado = 'livre'", 1)  # global para inspeção
lua.execute(src)

lua.execute(r'''
VK = { Y = 0x59, C = 0x43, P = 0x50 }
emFrame(5, function() SIM.teclas[VK.Y] = true end)                       -- senta no PC
emFrame(40, function() local ctx = __dev(); ctx.iniciarSessao('emprego') end)
-- resolve tarefas automaticamente digitando a próxima letra
TECLA_AUTO = function()
  local ctx = __dev and __dev() or nil
  if not ctx or not ctx.hud.tarefa then return end
  if SIM.frame % 3 ~= 0 then return end
  local t = ctx.hud.tarefa
  if t.t.sequencia == '' then SIM.teclas[VK.Y] = true
  else SIM.teclas[string.byte(t.t.sequencia:sub(t.pos, t.pos))] = true end
end
SIM.fim = 40 + 20 * 125   -- ~2h de expediente
''')
try:
    g.main()
except Exception as e:
    if 'FIM_SIMULACAO' not in str(e): raise
ctx, cfg, estado, pc, cel = g.__dev()
c = cfg.carreira
SIM = g.SIM
check(cfg.versao == 3 and c.versao == 3, 'save v2 migrado para v3')
check(c.emprego and c.emprego.empresa == 'Capivara Labs' and c.emprego.contrato == 'CLT', 'emprego antigo preservado (CLT)')
check(SIM.objetos == 2, 'mesa e cadeira criadas')
check(SIM.sentouEm and abs(SIM.sentouEm[2] - 200.0) < 1e-6 and abs(SIM.sentouEm[3] - 10.0) < 1e-6, 'sentou com NoOffset no Z salvo')
check(g.estado == 'sessao' and ctx.hud.sessao == 'emprego', 'expediente em andamento')
check(SIM.anim == 'OFF_Sit_Type_Loop' and SIM.controle == False and SIM.congelado == True, 'digitando, sem controle e congelado')
check(SIM.vida == 100 or not c.emprego.saude, 'plano de saúde (se tiver) restaurou a vida')
ganho = cfg.carreira.salario_mes
esperado = 2400 * 0.85 / 8 * 2
check(ganho > 0, f'salário acumulando no mês (${ganho:.0f})')
esperado = 2400 * 0.85 / 8 * c.minutos_hoje / 60 / 5
check(ganho >= esperado * 0.95, f'recebeu salário proporcional: ${ganho:.0f} (esperado >= ~{esperado:.0f} por {c.minutos_hoje} min)')
check(c.minutos_hoje >= 90, f'minutos trabalhados hoje: {c.minutos_hoje} (eventos como queda de internet pausam)')
check(c.emprego.satisfacao >= 57, f'tarefas resolvidas mantiveram/subiram a satisfação: {c.emprego.satisfacao}')
salvo = json.load(open(os.path.join(tmp, 'config', 'dev_remoto.json'), encoding='utf-8'))
check(salvo['versao'] == 3 and 'carreira' in salvo and '_pagar' not in salvo['carreira'], 'JSON salvo sem campos temporários')

# segunda fase: pausar com Y, levantar e abrir o celular
lua.execute(r'''
local base = SIM.frame
TECLA_AUTO = nil
local ctx = __dev(); ctx.hud.tarefa = nil
emFrame(base + 2, function() SIM.teclas[VK.Y] = true end)
emFrame(base + 10, function() __dev().levantar() end)
emFrame(base + 20, function() SIM.teclas[VK.P] = true end)
SIM.fim = base + 30
''')
try:
    g.main()
except Exception as e:
    if 'FIM_SIMULACAO' not in str(e): raise
ctx, cfg, estado, pc, cel = g.__dev()
check(g.estado == 'livre' and SIM.controle == True and SIM.congelado == False, 'pausou e levantou: controle devolvido')
check(cel.estaAberto(), 'celular abre com P')
check(cfg.carreira.salario_mes > 0, 'salário do mês segue acumulado ao pausar')

# terceira fase: ligação, banco e corrida
lua.execute(r'''
local base = SIM.frame
SIM.dinheiro = 5000
local function D() local ctx, cfg = __dev(); return ctx, cfg.carreira end
emFrame(base + 2, function() local ctx, c = D(); select(2, __dev()).celular_animacao = true; c._chamada = nil; ctx.ligar('mae', 'Mãe') end)
emFrame(base + 4, function() RESULT_CEL = SIM.celularNaMao end)
emFrame(base + 5, function() local ctx = D(); ctx.opcaoLigacao('fim') end)
emFrame(base + 7, function() RESULT_CEL2 = SIM.celularNaMao end)
emFrame(base + 8, function()
  local ctx, c = D()
  ctx.agir(function()
    local B = require 'devremoto.banco'
    local ok, msg = B.depositar(c, 3000, ctx.carteira())
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end)
end)
emFrame(base + 12, function()
  local ctx = D()
  ctx.chamarCorrida({ nome = 'Teste', x = 500.0, y = 600.0, z = 12.0, interior = 0, exato = true }, 50)
end)
SIM.fim = base + 12 + 20 * 12
''')
try:
    g.main()
except Exception as e:
    if 'FIM_SIMULACAO' not in str(e): raise
ctx, cfg, estado, pc, cel = g.__dev()
c = cfg.carreira
check(g.RESULT_CEL == True and g.RESULT_CEL2 == False, 'CJ pega o celular na ligação e guarda ao desligar')
check(any(r.nome == 'Mãe' for r in c.celular.recentes.values()), 'ligação aparece nos recentes')
check(SIM.dinheiro == 2000, f'depósito de $3000 tirou da carteira (carteira ${SIM.dinheiro})')
check(SIM.fades >= 1 and SIM.sentouEm and abs(SIM.sentouEm[1] - 500.0) < 1e-6, 'corrida: fade e teletransporte para o destino')
check(any('Corrida' in e.desc for e in c.banco.extrato.values()), 'corrida paga pelo banco')


# HUD de dinheiro
mem = g.MEM
check(all(mem[0x58F607 + i] == 0x90 for i in range(5)), 'HUD de dinheiro escondido (5 bytes NOP em 0x58F607)')
g.onScriptTerminate('eu', False)
check([mem[0x58F607 + i] for i in range(5)] == [0xE8, 0xF4, 0xB0, 0x18, 0x00], 'bytes originais restaurados ao descarregar o script')
lua.execute("MEM[0x58F607] = 0x12")   # outra versão do jogo
lua.execute("estado = 'livre'")
lua.execute("local f = __dev and select(1, __dev()) ; if f then f.alternarHudDinheiro() end")

# celular: desbloquear, tela inicial e todos os apps (como no jogo)
lua.execute(r"""
local ctx, cfg, estado, pc, cel = __dev()
cel.abrir()
cel.bloqueado = true
for _ = 1, 5 do desenharUI() end
cel.bloqueado = false; cel.pagina = nil
for _ = 1, 10 do desenharUI() end
for _, app in ipairs({ 'telefone', 'zap', 'email', 'mapa', 'devlink', 'trabalho', 'banco', 'bolsa', 'corrida', 'rango',
  'agenda', 'loja', 'saude', 'calc', 'ajustes' }) do
  cel.irPara(app)
  for _ = 1, 3 do desenharUI() end
end
cel.fechar()
""")
erros = [p for p in g.PRINTS.values() if 'ERRO na interface' in p]
for e in erros[:5]: print('     ', e[:300])
check(not erros, f'celular: tela inicial e 15 apps sem erros de interface ({len(erros)} erro(s))')

# robustez: a função de posição do personagem falha (personagem carregando) e o mod continua
lua.execute(r"""
local base = SIM.frame
local original = getCharCoordinates
emFrame(base + 3, function() getCharCoordinates = function() error("opcode '00A0' call caused an unhandled exception") end end)
emFrame(base + 6, function() getCharCoordinates = original end)
local _, cfg0 = __dev()
MIN_ANTES = cfg0.carreira.agora
SIM.fim = base + 20 * 6
""")
try:
    g.main()
except Exception as e:
    if 'FIM_SIMULACAO' not in str(e): raise
ctx, cfg, estado, pc, cel = g.__dev()
erros = [p for p in g.PRINTS.values() if 'o mod continua rodando' in p]
check(erros and cfg.carreira.agora > g.MIN_ANTES, f'erro transitório registrado e o mod seguiu rodando ({len(erros)} aviso(s) no log)')

# DevShop: entrega com entregador de ponta a ponta
lua.execute(r"""
local base = SIM.frame
local LV = require 'devremoto.loja_virtual'
emFrame(base + 2, function()
  local ctx, cfg = __dev()
  local c = cfg.carreira
  cfg.endereco = { x = 140.0, y = 200.0, z = 10.0, heading = 0.0 }   -- porta a 40 m da estação
  SIM.interior_atual = 0                                               -- na rua
  SIM.pos = { 140.0, 200.0, 10.0 }
  c.banco.saldo = 20000
  LV.garantirEstoque(c); c.loja.estoque.notebook = 3
  RES_COMPRA = select(2, LV.comprar(c, 'notebook', 'pix', nil, 0))
  local pd = c.loja.pedidos[1]
  pd.separar = c.agora; pd.saida = c.agora + 1; pd.limite = c.agora + 500
  PEDIDO = pd.id
  ctx.agir(function() return { msg = 'salvar' } end)   -- força salvar (o teste reinicia o script entre fases)
end)
SIM.fim = base + 20 * 6
""")
lua.execute("estado = 'livre'")
def rodar():
    try:
        g.main()
    except Exception as e:
        if 'FIM_SIMULACAO' not in str(e): raise
    ctx, cfg, estado, pc, cel = g.__dev()
    return cfg.carreira
c = rodar()
pd = [p for p in c.loja.pedidos.values() if p.id == g.PEDIDO][0]
check('aprovado' in str(g.RES_COMPRA), 'compra do notebook aprovada: ' + str(g.RES_COMPRA))
check(g.SIM.carro is not None and g.SIM.carro.m == 482 and g.SIM.entregador.m == 155, 'entregador (NPC 155) veio de van (Burrito 482)')
etapas = str(g.SIM.etapas)
check('andou' in etapas and 'foi_embora' in etapas, 'entregador: dirigiu, andou até a porta e foi embora (' + etapas + ')')
check(pd.status == 'na_porta', 'caixa na porta (status ' + str(pd.status) + ')')
check(any(m == 19903 for m in g.SIM.modelos.values()), 'caixa de notebook (dr_caixa_nb 19903) criada na porta')
lua.execute(r"""
local base = SIM.frame
emFrame(base + 1, function() local _, _, _, _, cel = __dev(); cel.fechar() end)
for f = 3, 9 do emFrame(base + f, function() SIM.teclas[0x59] = true end) end   -- Y para pegar a caixa
SIM.fim = base + 10
""")
c = rodar()
pd = [p for p in c.loja.pedidos.values() if p.id == g.PEDIDO][0]
check(pd.status == 'retirado' and c.loja.inventario.notebook == 1, 'pegou a caixa: notebook no inventário')
lua.execute(r"""
local base = SIM.frame
emFrame(base + 2, function() local ctx = __dev(); ctx.colocarNotebook() end)
SIM.fim = base + 8
""")
c = rodar()
check(c.loja.notebook is not None and any(m == 19901 for m in g.SIM.modelos.values()), 'notebook montado no chão (dr_notebook 19901)')
lua.execute(r"""
local base = SIM.frame
emFrame(base + 2, function() local ctx = __dev(); ctx.guardarNotebook() end)
SIM.fim = base + 6
""")
c = rodar()
check(c.loja.notebook is None and c.loja.inventario.notebook == 1 and 'guardado' in str(g.__dev()[0].mensagem()[0]), 'notebook guardado de volta no inventário')

# Menu de Teste: aperta todos os botões e confere os efeitos
lua.execute(r"""
local base = SIM.frame
local acoes = { 'dinheiro_carteira', 'dinheiro_conta', 'status_cheio', 'banco_nivel', 'avancar_1h', 'avancar_6h', 'proximo_dia',
  'pedido_teste', 'entregar_agora', 'dar_notebook', 'dar_gamer', 'contratar', 'mais_mes', 'virar_pleno', 'virar_senior',
  'oferta_agora', 'ligacao', 'remover_pc', 'colocar_pc', 'ir_estacao', 'ir_porta' }
emFrame(base + 2, function()
  local ctx, cfg = __dev()
  ANTES = { carteira = SIM.dinheiro, conta = cfg.carreira.banco.saldo, dia = cfg.carreira.dia, nivel = cfg.carreira.banco.nivel }
  PRINTS_ANTES = #PRINTS
end)
for i, a in ipairs(acoes) do
  emFrame(base + 3 + i * 3, function() local ctx = __dev(); ctx.teste[a]() end)
end
SIM.fim = base + 3 + #acoes * 3 + 40
""")
c = rodar()
ctx, cfg, estado, pc, cel = g.__dev()
erros = [p for p in list(g.PRINTS.values())[g.PRINTS_ANTES:] if 'ERRO' in p]
for e in erros[:3]: print('     ', e[:200])
check(not erros, f'menu de teste: 21 botões sem erro ({len(erros)} erro(s))')
check(g.SIM.dinheiro >= g.ANTES.carteira + 10000, 'menu: +$10 mil na carteira')
check(c.dia > g.ANTES.dia, f'menu: pulou para o dia seguinte ({g.ANTES.dia} -> {c.dia})')
check(c.banco.nivel != g.ANTES.nivel, f'menu: subiu o nível da conta ({g.ANTES.nivel} -> {c.banco.nivel})')
check(c.emprego is not None and ctx.C.nivelProfissional(c) == 'senior', 'menu: contratado e virou Sênior')
check(c.upgrades.notebook and (c.loja.inventario.notebook or 0) >= 1, 'menu: ganhou Notebook Dev e Gamer')
check(any(m == 19902 for m in g.SIM.modelos.values()) and any(m == 19904 for m in g.SIM.modelos.values()),
      'Notebook Gamer na mesa lisa (19902 + mesa 19904)')
check(g.SIM.fades >= 3, 'menu: teletransportes (estação e porta) com fade')
check(cfg.estacao is not None, 'menu: removeu e colocou o PC de novo (estação existe)')

# robustez: modelo inexistente (ex.: .ide não registrado) não pode derrubar o mod
lua.execute(r"""
MODELOS_INEXISTENTES[19902] = true
local base = SIM.frame
SIM.fim = base + 30
""")
c = rodar()
avisos = [p for p in g.PRINTS.values() if 'modelo 19902' in p]
check(avisos and c.upgrades.notebook, 'modelo inexistente: aviso no log e o mod continuou (sem morrer)')
lua.execute("MODELOS_INEXISTENTES[19902] = nil")

# faxina: o save recria móveis da estação (órfãos); o mod apaga as cópias e mantém as suas
lua.execute(r"""
local base = SIM.frame
emFrame(base + 2, function()
  local ctx, cfg = __dev()
  local est = cfg.estacao
  local h = math.rad(est.heading)
  local function pos(f, d) return est.x - math.sin(h) * f + math.cos(h) * d, est.y + math.cos(h) * f + math.sin(h) * d end
  local mx, my = pos(0.80, -0.92)
  ORFAO_MESA = createObject(2008, mx, my, est.z - 1.0)       -- como se o save tivesse recriado
  local cx, cy = pos(-0.05, 0)
  ORFAO_CADEIRA = createObject(1714, cx, cy, est.z - 1.0)
  LONGE = createObject(2008, est.x + 30, est.y, est.z - 1.0)   -- mesa de verdade da casa, longe: não pode sumir
end)
SIM.fim = base + 20 * 4
""")
c = rodar()
mods = g.SIM.modelos
check(mods[g.ORFAO_MESA] is None and mods[g.ORFAO_CADEIRA] is None, 'faxina: mesa e cadeira órfãs (do save) apagadas')
check(mods[g.LONGE] == 2008, 'faxina: mesa longe da estação não foi tocada')
mesas = [o for o, m in mods.items() if m == 2008]
lisas = [o for o, m in mods.items() if m == 19904]
check(len(mesas) == 1 and len(lisas) == 1, f'restaram só a mesa lisa do mod e a mesa longe ({len(lisas)} lisa, {len(mesas)} de escritório)')

# setup da mesa: trocar de computador tira o anterior (sem bagunça)
lua.execute(r"""
local base = SIM.frame
local function contar(modelo) local n = 0 for _, m in pairs(SIM.modelos or {}) do if m == modelo then n = n + 1 end end return n end
function CONTAR(m) return contar(m) end
emFrame(base + 2, function() local ctx = __dev(); ctx.teste.setup_pc() end)
emFrame(base + 12, function()
  FOTO_PC = { mesa_velha = contar(2008) - 1, mesa_lisa = contar(19904), gamer = contar(19902), mac = contar(19901) }
  local ctx = __dev(); ctx.teste.setup_mac()
end)
emFrame(base + 24, function()
  FOTO_MAC = { mesa_velha = contar(2008) - 1, mesa_lisa = contar(19904), gamer = contar(19902), mac = contar(19901) }
end)
SIM.fim = base + 40
""")
c = rodar()
check(g.FOTO_PC.mesa_velha == 1 and g.FOTO_PC.gamer == 0 and g.FOTO_PC.mesa_lisa == 0,
      'mesa com PC antigo: só a mesa de escritório, sem notebook (' + str(dict(g.FOTO_PC)) + ')')
check(g.FOTO_MAC.mesa_velha == 0 and g.FOTO_MAC.mesa_lisa == 1 and g.FOTO_MAC.mac >= 1 and g.FOTO_MAC.gamer == 0,
      'mesa com MacBook: mesa lisa + só o MacBook, PC antigo e Gamer saíram (' + str(dict(g.FOTO_MAC)) + ')')

# mover as coisas pelo celular/PC, de qualquer lugar
lua.execute(r"""
local base = SIM.frame
emFrame(base + 1, function() local _, _, _, _, cel = __dev(); cel.fechar() end)
emFrame(base + 2, function() local ctx = __dev(); SIM.pos = { 100.0, 200.0, 10.0 }; ctx.teste.setup_pc() end)
emFrame(base + 8, function() local ctx = __dev(); ctx.teste.dar_notebook() end)
emFrame(base + 14, function() local ctx = __dev(); ctx.colocarNotebook() end)
emFrame(base + 20, function() SIM.pos = { 300.0, 400.0, 12.0 }; local ctx = __dev(); ctx.trazerNotebook() end)
emFrame(base + 26, function() local ctx, cfg = __dev(); POS_NB = { cfg.carreira.loja.notebook.x, cfg.carreira.loja.notebook.y } end)
emFrame(base + 30, function() SIM.pos = { 310.0, 410.0, 12.0 }; local ctx = __dev(); ctx.moverEstacao() end)
emFrame(base + 36, function() local ctx, cfg = __dev(); POS_EST = { cfg.estacao.x, cfg.estacao.y }; ctx.recolherEstacao() end)
SIM.fim = base + 44
""")
c = rodar()
ctx, cfg, estado, pc, cel = g.__dev()
check(abs(g.POS_NB[1] - 300.0) < 0.01 and abs(g.POS_NB[2] - 400.0) < 0.01, 'MacBook trazido de longe para onde o jogador está agora')
check(abs(g.POS_EST[1] - 310.0) < 0.01, 'estação movida para onde o jogador está')
check(cfg.estacao is None, 'estação recolhida pelo botão')

# concessionária: comprar, carro aparece, vira perda total e some quando o jogador se afasta
lua.execute(r"""
local base = SIM.frame
local CR = require 'devremoto.carros'
emFrame(base + 1, function()
  local ctx, cfg = __dev()
  SIM.pos = { 100.0, 200.0, 10.0 }
  cfg.carreira.banco.saldo = 600000
  ctx.comprarCarro('premier', 'ottos', 'pix', { seguro = true })
end)
emFrame(base + 40, function() local ctx, cfg = __dev(); CARRO_CRIADO = SIM.carro and SIM.carro.m; PLACA = SIM.placa; SALDO1 = cfg.carreira.banco.saldo end)
emFrame(base + 45, function() local ctx = __dev(); ctx.nasceu = {}; SIM.carroMorto = true end)
emFrame(base + 80, function()
  local ctx, cfg = __dev()
  PERDIDOS = #cfg.carreira.garagem.lista
  SALDO2 = cfg.carreira.banco.saldo
end)
SIM.fim = base + 90
""")
c = rodar()
check(g.CARRO_CRIADO == 426 and g.PLACA and len(g.PLACA) == 7, 'comprar: o Premier (426) aparece na frente do jogador com placa ' + str(g.PLACA))
check(g.SALDO1 < 600000, 'compra debitou o saldo (' + str(g.SALDO1) + ')')
check(g.SALDO2 > g.SALDO1 and g.PERDIDOS == 0, 'carro destruído com seguro: indenização paga e carro removido da garagem')

# compra online: retirada na loja e frete por caminhão cegonha (aparece perto do destino, descarrega com H)
lua.execute(r"""
local base = SIM.frame
emFrame(base + 1, function()
  local ctx, cfg = __dev()
  SIM.carroMorto = false
  SIM.pos = { 500.0, 600.0, 10.0 }
  cfg.carreira.garagem.lista = {}
  cfg.carreira.banco.saldo = 900000
  ctx.comprarCarroOnline('previon', 'ottos', 'pix', {}, 'frete', 'aqui')
end)
emFrame(base + 30, function()
  local ctx, cfg = __dev()
  local car = cfg.carreira.garagem.lista[1]
  ON_ENTREGA = car and car.entrega and car.entrega.estado
  ON_SEM_VEICULO = SIM.carro == nil or SIM.carro.m ~= 436
  car.entrega.chega = 0                 -- o prazo de 1 dia passou
end)
emFrame(base + 120, function()
  local ctx, cfg = __dev()
  local car = cfg.carreira.garagem.lista[1]
  ON_CHEGOU = car.entrega and car.entrega.estado
  local n = 0
  for _ in pairs(ctx.entrega.caminhoes) do n = n + 1 end
  ON_CAMINHOES = n
  SIM.teclas[0x48] = true
end)
emFrame(base + 125, function()
  local ctx, cfg = __dev()
  SIM.teclas[0x48] = false
  local car = cfg.carreira.garagem.lista[1]
  ON_DESCARREGOU = car.entrega == nil
  ON_POS = car.pos ~= nil
end)
SIM.fim = base + 130
""")
rodar()
check(g.ON_ENTREGA == 'aguardando' and g.ON_SEM_VEICULO, 'frete: carro fica a caminho e nao aparece no mundo')
check(g.ON_CHEGOU == 'no_local' and g.ON_CAMINHOES == 1, f'frete: caminhao aparece perto do destino ({g.ON_CHEGOU}, {g.ON_CAMINHOES})')
check(g.ON_DESCARREGOU and g.ON_POS, 'descarregar com H entrega o carro')

# registrar o carro em que o jogador já está
lua.execute(r"""
local base = SIM.frame
emFrame(base + 1, function()
  local ctx, cfg = __dev()
  SIM.carroMorto = false
  cfg.carreira.garagem.lista = {}
  cfg.carreira.banco.saldo = 5000
  SIM.jogadorNoCarro = false
  ctx.registrarCarro()                      -- a pé: tem que recusar
end)
emFrame(base + 4, function() local ctx = __dev(); MSG_A_PE = ctx.mensagem() end)
emFrame(base + 5, function() SIM.blipsCarro = 0; SIM.jogadorNoCarro = true; local ctx = __dev(); ctx.registrarCarro() end)
emFrame(base + 9, function()
  local ctx, cfg = __dev()
  MSG_REG = ctx.mensagem()
  NA_GARAGEM = #cfg.carreira.garagem.lista
  CARRO_REG = cfg.carreira.garagem.lista[1]
  ctx.registrarCarro()                      -- de novo: tem que recusar
end)
emFrame(base + 13, function() local ctx = __dev(); MSG_DUP = ctx.mensagem(); BLIPS_DENTRO = SIM.blipsCarro; SIM.jogadorNoCarro = false end)
SIM.fim = base + 20
""")
c = rodar()
check('Entre no carro' in str(g.MSG_A_PE), 'registrar a pé: pede para entrar no carro')
check(g.NA_GARAGEM == 1 and g.CARRO_REG.modelo == 560 and g.CARRO_REG.nome == 'Sultan' and g.CARRO_REG.cor1 == 7,
      'registrar dentro do Sultan: entra na garagem com modelo e cor do carro')
check('já está registrado' in str(g.MSG_DUP), 'registrar o mesmo carro de novo: recusado')
check(g.BLIPS_DENTRO == 0, 'sem ícone de mapa no carro em que o jogador está sentado (' + str(g.BLIPS_DENTRO) + ' ícone(s))')

# carro registrado que o jogo apaga ao longe NÃO é perda total: volta pela última posição
lua.execute(r"""
local base = SIM.frame
emFrame(base + 1, function()
  local ctx, cfg = __dev()
  SIM.carroMorto = false; SIM.jogadorNoCarro = false
  cfg.carreira.garagem.lista = {}
  cfg.carreira.banco.saldo = 5000
  SIM.handleCarro = 778
  SIM.jogadorNoCarro = true
  ctx.registrarCarro()
end)
emFrame(base + 6, function() SIM.jogadorNoCarro = false; SIM.hand778Some = true end)
emFrame(base + 40, function()
  local ctx, cfg = __dev()
  LISTA_DEPOIS = #cfg.carreira.garagem.lista
  POS_GUARDADA = cfg.carreira.garagem.lista[1] and cfg.carreira.garagem.lista[1].pos ~= nil
  SALDO_DESPAWN = cfg.carreira.banco.saldo
end)
SIM.fim = base + 45
""")
lua.execute("function doesVehicleExist(h) if h == 778 and SIM.hand778Some then return false end return SIM.veiculos[h] ~= nil or h == 500 or h == 777 or h == 778 end")
c = rodar()
check(g.LISTA_DEPOIS == 1 and g.POS_GUARDADA, 'carro registrado apagado pelo jogo ao longe continua na garagem (não é perda total)')
lua.execute("SIM.hand778Some = nil; SIM.handleCarro = nil")
# ícone do carro no mapa: vermelho, por coordenada, só longe do carro; entrar/sair perto não cria nem remove nada
lua.execute(r"""
SIM.hand778Some = nil
SIM.blipCoord, SIM.blipRem, SIM.corBlip = 0, 0, nil
function addBlipForCoord() SIM.blipCoord = SIM.blipCoord + 1 return 900 + SIM.blipCoord end
function changeBlipColour(b, c) SIM.corBlip = c end
function setBlipAsShortRange() end
function removeBlip() SIM.blipRem = SIM.blipRem + 1 end
local base = SIM.frame
emFrame(base + 1, function()
  local ctx, cfg = __dev()
  cfg.carreira.garagem.lista = {}
  cfg.carreira.banco.saldo = 5000
  SIM.pos = { 300.0, 312.0, 12.0 }
  SIM.handleCarro = 778
  SIM.jogadorNoCarro = true
  ctx.registrarCarro()
end)
emFrame(base + 6, function() SIM.jogadorNoCarro = false end)
emFrame(base + 45, function() PERTO_ADD, PERTO_REM = SIM.blipCoord, SIM.blipRem end)
for i = 0, 4 do
  emFrame(base + 50 + i * 30, function() SIM.jogadorNoCarro = true end)
  emFrame(base + 65 + i * 30, function() SIM.jogadorNoCarro = false end)
end
emFrame(base + 215, function() CICLOS_ADD, CICLOS_REM = SIM.blipCoord, SIM.blipRem; SIM.pos = { 900.0, 900.0, 10.0 } end)
emFrame(base + 270, function() LONGE_ADD = SIM.blipCoord end)
emFrame(base + 330, function() LONGE_ADD2 = SIM.blipCoord end)
SIM.fim = base + 335
""")
c = rodar()
check(g.PERTO_ADD == 0, f'perto do carro: nenhum ícone criado ({g.PERTO_ADD})')
check(g.CICLOS_ADD == 0 and g.CICLOS_REM == g.PERTO_REM, f'5 entradas/saídas perto: nenhum ícone criado ou removido ({g.CICLOS_ADD})')
check(g.LONGE_ADD == 1 and g.LONGE_ADD2 == 1, f'longe do carro: 1 ícone criado e mantido ({g.LONGE_ADD}, depois {g.LONGE_ADD2})')
check(g.SIM.corBlip == 0, 'ícone do carro é vermelho')
print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
