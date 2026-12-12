"""Testa fora do jogo os apps novos do celular/PC do GTA 5: E-mail, Vagas, DevShop, Meu Carro (concessionária, documentos),
Imóveis, Zap, chamadas e o expediente com freela. Natives simulados; save numa pasta temporária.
Uso: PYTHONIOENCODING=utf-8 python gta5/tools/testar_apps_novos.py"""
import os, shutil, tempfile
from lupa import LuaRuntime

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/')
TMP = tempfile.mkdtemp(prefix='vr_teste2_').replace('\\', '/')
os.makedirs(TMP + '/VidaReal')

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(r'''
local RAIZ, TMP = ...
package.path = RAIZ .. '/gta5/lua/?.lua;' .. RAIZ .. '/moonloader/lib/?.lua;' .. package.path
package.preload['ffi'] = function()
  return { cdef = function() end, load = function() return {
    shv_createTexture = function() return 1 end,
    shv_drawTexture = function(...) DESENHOS.tex = DESENHOS.tex + 1 end } end }
end
DESENHOS = { tex = 0, ret = 0, txt = 0, textos = {} }
local function ns(t) return setmetatable(t, { __index = function(_, k) return function() return 0 end end }) end
DINHEIRO_JOGO = 2000000
TIMER = 0
TECLAS = {}
function wasKeyPressed(k) return TECLAS[k] == true end
function isKeyDown(k) return true end
GRAPHICS = ns { DRAW_RECT = function() DESENHOS.ret = DESENHOS.ret + 1 end, GET_ASPECT_RATIO = function() return 16 / 9 end }
HUD = ns { ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME = function(s)
  assert(type(s) == 'string', 'texto nao string'); DESENHOS.txt = DESENHOS.txt + 1; DESENHOS.textos[#DESENHOS.textos + 1] = s end,
  GET_IS_LOADING_SCREEN_ACTIVE = function() return false end }
CLOCK = ns { GET_CLOCK_HOURS = function() return 14 end, GET_CLOCK_MINUTES = function() return 5 end }
MISC = ns { GET_GAME_TIMER = function() return TIMER end, GET_HASH_KEY = function(s) return #s * 1000 + s:byte(1) end }
PLAYER = ns { IS_PLAYER_PLAYING = function() return true end }
ENTITY = ns { GET_ENTITY_MODEL = function() return 1 end }
PED = ns { IS_PED_IN_ANY_VEHICLE = function() return false end }
STATS = ns { STAT_GET_INT = function() return true, DINHEIRO_JOGO end, STAT_SET_INT = function(h, v) DINHEIRO_JOGO = v end }
VEHICLE, TASK, AUDIO, PAD, STREAMING, OBJECT, SYSTEM, CAM, INTERIOR = ns {}, ns {}, ns {}, ns {}, ns {}, ns {}, ns {}, ns {}, ns {}
SHAPETEST = ns {}
''', RAIZ, TMP)

os.chdir(TMP)
S = lua.eval("(require 'vidareal.save')")
c, origem = S.carregar()
lua.eval("function(c) require('devremoto.banco').garantir(c) end")(c)
S.migrar(c, lua.eval("function(...) end"))
A = lua.eval("(require 'vidareal.apps')")
D = lua.eval("(require 'vidareal.desenho')")
g = lua.globals()
cel = lua.eval("{ sel = 1, acao = 1, scroll = 0 }")

desenhar = lua.eval('''function(A, D, cel, c, inp)
  D.novoQuadro()
  DESENHOS.tex, DESENHOS.ret, DESENHOS.txt, DESENHOS.textos = 0, 0, 0, {}
  local t = { x = 0.8, y = 0.37, w = 0.153, h = 0.598 }
  local r = A.desenhar(cel, t, inp or {}, c)
  for _, tx in ipairs(DESENHOS.textos) do if not utf8.len(tx) then print('UTCtrl+F9 INVALIDO:', tx) end end
  return r, DESENHOS.tex, DESENHOS.ret, DESENHOS.txt, table.concat(DESENHOS.textos, ' | ')
end''')

def tela(nome, inp=None, mostrar=True):
    r = desenhar(A, D, cel, c, lua.table_from(inp or {}))
    if mostrar: print(f'{nome:24s} txt={r[3]:3d} :: {r[4][:140]}')
    return r

def abrir(app, sub=None, det=None):
    cel.app, cel.sub, cel.det, cel.scroll, cel.cur, cel.conf, cel.nPrev, cel.titulo, cel.voltarRot = app, sub, det, 0, 1, None, 0, None, None

def enter(n=1, pos=None):
    """desenha uma vez (para contar as linhas), move o cursor para pos e aperta Enter"""
    tela('', None, False)
    if pos: cel.cur = pos
    tela('enter', {'enter': True}, False)

for app in ('email', 'vagas', 'loja', 'carro', 'imoveis', 'zap', 'banco', 'trabalho', 'casa'):
    abrir(app)
    tela(app)
    for _ in range(6): tela('', {'baixo': True}, False)

# ---- concessionária e compra
print('--- concessionária')
abrir('carro', 'conc'); tela('conc')
abrir('carro', 'conc', 'panto'); tela('conc/panto')
COMPRA = lua.eval("(require 'vidareal.compra_carro')")
CAT = lua.eval("(require 'vidareal.catalogo_carros')")
def defn(spawn):
    for i in range(1, len(CAT) + 1):
        if CAT[i].spawn == spawn: return CAT[i]
saldo0 = c.banco.saldo
n0 = len(c.garagem.lista)
ok, msg, car = COMPRA.comprar(c, defn('panto'), 'pix', lua.table_from({'seguro': True}))
print('pix:', ok, msg); assert ok and abs(saldo0 - c.banco.saldo - 8000) < 0.01 and len(c.garagem.lista) == n0 + 1
assert car.gta5.entrega and car.placa and car.docs.ipva_ate > c.dia and car.seguro
ok, msg, car2 = COMPRA.comprar(c, defn('premier'), 'financiado', lua.table_from({'parcelas': 36}))
print('financiado:', ok, msg); assert ok and car2.financ.restantes == 36 and car2.placa != car.placa
ok, msg, car3 = COMPRA.comprar(c, defn('blista'), 'credito', lua.table_from({'parcelas': 6}))
print('credito:', ok, msg)
ok, msg = COMPRA.comprar(c, defn('feltzer2'), 'pix')[0:2]; print('pix caro:', ok, msg)
# lotação da garagem
for _ in range(8):
    r = COMPRA.comprar(c, defn('panto'), 'pix')
print('lotação:', r[0], r[1])

# ---- detalhe, documentos, oficina
print('--- meu carro')
abrir('carro'); tela('carro raiz')
abrir('carro', None, car.id); tela('carro detalhe')
car.estado = 40
tela('detalhe danificado', None, False)
saldo1 = c.banco.saldo
cel.conf = None
abrir('carro', 'docs'); tela('docs')
# consertar: acha a linha da oficina varrendo o cursor
abrir('carro', None, car.id)
tela('', None, False)
achou = False
for pos in range(1, 15):
    abrir('carro', None, car.id); tela('', None, False); cel.cur = pos
    est0, s0 = car.estado, c.banco.saldo
    tela('', {'enter': True}, False)
    if car.estado == 100 and est0 == 40: achou = True; print('consertou na linha', pos, 'custo', s0 - c.banco.saldo); break
    car.estado = est0
assert achou
# vender
abrir('carro', None, car2.id); tela('', None, False)
car2.financ = None
n1 = len(c.garagem.lista)
for pos in range(1, 15):
    abrir('carro', None, car2.id); tela('', None, False); cel.cur = pos
    tela('', {'enter': True}, False)
    if cel.conf == 'vender':
        tela('', None, False); cel.cur = pos; tela('confirma', {'enter': True}, False); break
assert len(c.garagem.lista) == n1 - 1, 'venda nao removeu'
print('vendido; carros:', len(c.garagem.lista))

# ---- imóveis
print('--- imoveis')
abrir('imoveis', 'aluguel'); tela('aluguel')
abrir('imoveis', 'venda'); tela('venda')
abrir('imoveis', None, 'g508'); tela('anuncio g508')
Imo = lua.eval("(require 'devremoto.imoveis')")
s0 = c.banco.saldo
ok, msg, m = Imo.comprar(c, 'g508', 'pix', None, 0); print('comprar g508:', ok, msg); assert ok
abrir('imoveis'); tela('imoveis com casa')
m.gta5 = lua.table_from({'bairro': 'Sandy Shores', 'tipo': 'x'})
abrir('imoveis'); tela('imoveis com casa')
abrir('imoveis', None, 'g508'); tela('meu g508')
ok, msg = Imo.pagarIptu(c, 'g508', 0, 'debito'); print('iptu:', ok, msg)
ok, msg, m2 = Imo.alugar(c, 'g503', 0); print('alugar g503:', ok, msg); assert ok
abrir('imoveis', None, 'g503'); tela('meu g503')
ok, msg = Imo.rescindir(c, 'g503'); print(ok, msg)

# ---- e-mail, vagas, loja, zap
print('--- email/vagas/loja/zap')
CL = lua.eval("(require 'devremoto.celular_logica')")
CL.garantir(c)
CL.zap(c, 'Chefe', 'Bom dia! Vai entrar hoje?', lua.table_from([lua.table_from(['Ja entro!', 'chefe_ok']), lua.table_from(['Doente', 'chefe_falta'])]) if False else None)
abrir('zap'); tela('zap lista')
abrir('zap', None, 'Chefe'); tela('zap conversa')
Email = lua.eval("(require 'devremoto.email')")
abrir('email'); tela('email lista')
n_em = len(c.email.mensagens)
if n_em > 0:
    abrir('email', None, c.email.mensagens[1].id); tela('email detalhe')
abrir('vagas'); tela('vagas')
abrir('loja'); tela('loja')
LV = lua.eval("(require 'devremoto.loja_virtual')")
abrir('loja', 'inventario'); tela('inventario')
abrir('loja', 'pedidos'); tela('pedidos')


# ---- fuzz: navega aleatoriamente (Enter/setas/Backspace) em todos os apps procurando erros de Lua
import random
random.seed(7)
c.banco.saldo = 3000000
for app in ('email', 'vagas', 'loja', 'carro', 'imoveis', 'zap', 'banco', 'trabalho'):
    abrir(app)
    for i in range(400):
        k = random.choice(['enter', 'enter', 'baixo', 'baixo', 'baixo', 'cima', 'voltar'])
        r = tela('', {k: True}, False)
        if r[0] == 'fechar' or cel.app is None: abrir(app)
    print('fuzz', app, 'ok; email', len(c.email.mensagens), 'saldo', int(c.banco.saldo), 'carros', len(c.garagem.lista))

# ---- chamadas
print('--- chamadas')
CH = lua.eval("(require 'vidareal.chamadas')")
c.emprego = c.emprego or None
if c.emprego:
    ch = CL.ligacaoChefe(c)
    CH.chegar(c, ch)
    CH.quadro(c)
    g.TECLAS = lua.table_from({0x59: True}); CH.quadro(c)
    assert c._chamada.atendida
    g.TECLAS = lua.table_from({0x31: True}); CH.quadro(c)
    print('resultado:', c._chamada.resultado)
    g.TECLAS = lua.table_from({0x0D: True}); CH.quadro(c)
    assert c._chamada is None
else:
    print('(sem emprego no save: chamada do chefe não testada)')


# ---- moradia (entrar/sair de interior nativo)
print('--- moradia')
MOR = lua.eval("(require 'vidareal.moradia')")
ok, msg, mm = Imo.comprar(c, 'g507', 'pix', None, 0); print('comprar g507:', ok, msg); assert ok
mm.gta5 = lua.table_from({'bairro': 'Rockford Hills', 'tipo': 'x'})
lua.execute("POS = { x = -813.9, y = 179.4, z = 72.2 }; ENTITY.GET_ENTITY_COORDS = function() return POS end; ENTITY.GET_ENTITY_HEADING = function() return 0.0 end")
g.TECLAS = lua.table_from({0x45: True})
logf = lua.eval("function(...) print('  log:', ...) end")
MOR.quadro(c, logf, False)
assert MOR.fase == 'apagando', MOR.fase
g.TECLAS = lua.table_from({})
for _ in range(4): MOR.quadro(c, logf, False)
assert MOR.dentro == 'g507', (MOR.fase, MOR.dentro)
lua.execute("POS = { x = -802.3, y = 175.1, z = 72.8 }")
g.TECLAS = lua.table_from({0x45: True}); MOR.quadro(c, logf, False)
g.TECLAS = lua.table_from({})
for _ in range(4): MOR.quadro(c, logf, False)
assert MOR.dentro is None
# calibrar com Ctrl+F9 em outra casa
lua.execute("POS = { x = 1970.0, y = 3814.0, z = 33.4 }")
m5 = Imo.achar(c, 'g508'); m5.gta5 = lua.table_from({'bairro': 'x', 'tipo': 'x'})
g.TECLAS = lua.table_from({0x78: True}); MOR.quadro(c, logf, False)
print('interior gravado g508:', c.gta5.interiores.g508.x); g.TECLAS = lua.table_from({})

# ---- reboque (só carrega o módulo e roda um quadro sem veículo)
REB = lua.eval("(require 'vidareal.reboque')")
REB.quadro(c, logf)
CAT = lua.eval("(require 'vidareal.catalogo_carros')")
ok, msg, tr = COMPRA.comprar(c, defn('boattrailer'), 'pix'); print('carreta:', ok, msg)
abrir('carro', None, tr.id); tela('detalhe carreta')
abrir('carro', 'conc', 'seashark'); tela('conc/seashark')

# ---- engate físico (stubs): INSERT perto da carreta -> engate nativo falha -> junta física
lua.execute("""
POS = { x = 0, y = 0, z = 0 }
worldGetAllVehicles = function() return { 10, 20 } end
PED.IS_PED_IN_ANY_VEHICLE = function() return true end
PED.GET_VEHICLE_PED_IS_IN = function() return 10 end
ENTITY.DOES_ENTITY_EXIST = function() return true end
ENTITY.GET_ENTITY_MODEL = function(h) if h == 20 then return MISC.GET_HASH_KEY('boattrailer') end return MISC.GET_HASH_KEY('23rngr') end
ENTITY.GET_ENTITY_COORDS = function(h) if h == 20 then return { x = 5, y = 0, z = 0 } end return POS end
ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS = function() return { x = 0, y = -6, z = 0 } end
VEHICLE.IS_VEHICLE_ATTACHED_TO_TRAILER = function() return false end
JUNTA = 0
ENTITY.ATTACH_ENTITY_TO_ENTITY_PHYSICALLY = function(...) JUNTA = JUNTA + 1 assert(select('#', ...) == 19, 'argumentos: ' .. select('#', ...)) end
""")
g.TECLAS = lua.table_from({0x2D: True}); REB.quadro(c, logf)
g.TECLAS = lua.table_from({})
g.TIMER = g.TIMER + 2000; REB.quadro(c, logf)   # fase medir
g.TIMER = g.TIMER + 2000; REB.quadro(c, logf)   # fase nativo -> junta
assert g.JUNTA == 1, g.JUNTA
g.TECLAS = lua.table_from({0x2D: True}); REB.quadro(c, logf)   # desengata
g.TECLAS = lua.table_from({})
print('engate fisico ok')

# ---- expediente / freela
print('--- expediente')
X = lua.eval("(require 'vidareal.expediente)".replace(')', "')", 1) if False else "(require 'vidareal.expediente')")
print('sessao freela sem freela:', X.iniciarSessao(c, 'freela'))
os.chdir(RAIZ)
shutil.rmtree(TMP)
print('APPS NOVOS OK')
