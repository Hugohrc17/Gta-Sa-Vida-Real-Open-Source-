"""Executa toda a interface (PC, celular, modais, HUD) com um imgui falso.
Passo 1: só desenha (botões não clicados). Passo 2: todos os botões clicados.
Uso: python tools/testar_ui.py
"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
r = lua.execute(r'''
local clicar = false
local tempo = 0
local usados = {}
local function V(x, y) return { x = x or 0, y = y or 0 } end
local dl = setmetatable({}, { __index = function(_, k) return function(self, ...) usados['dl:' .. k] = true end end })
local enum = function() return setmetatable({}, { __index = function() return 1 end }) end
local subs = {}
local fake = {
  new = { bool = function(v) return { [0] = v } end },
  ImVec2 = V, ImVec4 = function(r, g, b, a) return { x = r, y = g, z = b, w = a } end,
  Col = enum(), Cond = enum(), WindowFlags = enum(), StyleVar = enum(),
  OnFrame = function(cond, f) local s = { cond = cond, f = f }; subs[#subs + 1] = s; return s end,
  OnInitialize = function(f) f() end,
  GetStyle = function() return { Colors = {} } end,
  GetTime = function() return tempo end,
  CalcTextSize = function(s) return V(#s * 7, 14) end,
  GetContentRegionAvail = function() return V(500, 400) end,
  GetWindowSize = function() return V(900, 600) end,
  GetCursorScreenPos = function() return V(10, 10) end,
  GetItemRectMin = function() return V(10, 10) end,
  GetWindowDrawList = function() return dl end,
  GetWindowPos = function() return V(100, 100) end, GetFont = function() return {} end, GetFontSize = function() return 14 end,
  GetCursorPosX = function() return 0 end, GetCursorPosY = function() return 0 end,
  ColorConvertFloat4ToU32 = function() return 0 end,
}
for _, k in ipairs({ 'Begin', 'BeginChild', 'BeginTabBar', 'BeginTabItem' }) do
  fake[k] = function() usados[k] = true return true end
end
fake.Selectable = function(label) usados.Selectable = true assert(type(label) == 'string') return false end
for _, k in ipairs({ 'Button', 'InvisibleButton' }) do
  fake[k] = function(label) usados[k] = true assert(type(label) == 'string') return clicar end
end
setmetatable(fake, { __index = function(_, k) return function(...)
  usados[k] = true
  if k:match('^Text') or k == 'SetTooltip' or k == 'BulletText' then
    local fmt = ...
    if k == 'TextColored' then fmt = select(2, ...) end
    assert(fmt == '%s', k .. ' sem %s')
  end
end end })
package.loaded['mimgui'] = fake
function getScreenResolution() return 1920, 1080 end
function isPauseMenuActive() return PAUSADO == true end

local C = require 'devremoto.carreira'; local P = require 'devremoto.processo'
local Tr = require 'devremoto.trabalho'; local L = require 'devremoto.loja'
local E = require 'devremoto.email'; local S = require 'devremoto.sim'
local B = require 'devremoto.banco'; local CL = require 'devremoto.celular_logica'
local LV = require 'devremoto.loja_virtual'
local CR = require 'devremoto.carros'
local fila, saldo = {}, 50000
local c = C.novoEstado(); S.inicializar(c)
local ctx
getWorkingDirectory = function() return '.' end
doesFileExist = function() return false end
ctx = { C = C, P = P, T = Tr, L = L, E = E, D = C.dados, U = C.util, B = B, CL = CL, LV = LV, CR = CR, IM = require 'devremoto.imoveis', NAM = require 'devremoto.namoro', NEC = require 'devremoto.necessidades', LAZ = require 'devremoto.atividades',
  comprarCarro = function() end, registrarCarro = function() end, noCarro = function() return true end, localizarCarro = function() end, venderCarro = function() end,
  trazerNotebook = function() end, moverEstacao = function() end, recolherEstacao = function() end,
  temEstacao = function() return true end, ondeNotebook = function() return '5 m daqui' end,
  trocarSetup = function() fila[#fila + 1] = function() return { msg = 's', tipo = 'ok' } end end,
  levantar = function() end,
  colocarNotebook = function() fila[#fila + 1] = function() return { msg = 'nb', tipo = 'ok' } end end,
  guardarNotebook = function() fila[#fila + 1] = function() return { msg = 'nb', tipo = 'ok' } end end,
  carteira = function() return 1234 end, carregando = function() return false end,
  ultimaNotificacao = function() return { titulo = 'Teste', texto = 'notificação', t = os.clock() } end,
  posicao = function() return 10, 20, 30, 0 end, estacao = function() return { x = 1, y = 2, z = 3, heading = 0, interior = 6 } end,
  distancia = function() return 1500 end, gps = function() end, destinoMapa = function() return true, 100, 200, 0 end,
  procurado = function() return false end, vida = function() return 70 end, colete = function() return 20 end,
  chamarCorrida = function() fila[#fila + 1] = function() return { msg = 'corrida', tipo = 'ok' } end end,
  ligar = function() end, atenderLigacao = function() end, recusarLigacao = function() end, opcaoLigacao = function() end,
  c = function() return c end, saldo = function() return saldo end,
  debitar = function(v) saldo = saldo - v end,
  agir = function(fn, depois) fila[#fila + 1] = fn end,
  mensagem = function() return 'mensagem de teste', 'ok' end,
  sessao = function() return ctx.hud.sessao end,
  iniciarSessao = function() end, levantar = function() end, tomarCafe = function() end,
  fecharCelular = function() end, pcAberto = function() return false end,
  teclas = {}, capturando = false, hud = { sessao = nil, tarefa = nil, toasts = {}, agora_ms = 0 } }

local Tema = require 'devremoto.ui.tema'; Tema.aplicar()
local pc = require('devremoto.ui.pc').criar(ctx)
local cel = require('devremoto.ui.celular').criar(ctx)
require('devremoto.ui.hud').criar(ctx)

local function frame()
  tempo = tempo + 0.1
  for _, s in ipairs(subs) do if s.cond() then s.f({}) end end
  local n = 0
  while #fila > 0 do
    local fn = table.remove(fila, 1)
    local ok, r = pcall(fn)
    assert(ok, tostring(r))
    if type(r) == 'table' then pc.mostrarResultado(r) end
    n = n + 1
  end
  return n
end

local paginas = { 'inicio', 'email', 'vagas', 'trabalho', 'loja', 'banco', 'perfil' }
local apps_extra = { 'garagem' }
local abasLoja = { 'vitrine', 'pedidos', 'inventario', 'setup', 'cursos' }
local function percorrer(ui)
  ui.abrir()
  for _, p in ipairs(paginas) do ui.setPagina(p); frame() end
  for _, a in ipairs(abasLoja) do ui.setPagina('devshop'); ui.lojaAba = a; ui.checkout = nil; frame() end
  for _, id in ipairs({ 'notebook', 'roteador', 'cafe' }) do ui.setPagina('devshop'); ui.checkout = id; frame() end
  ui.checkout = nil
  ui.setPagina(nil); frame()  -- tela inicial do celular
  ui.fechar()
end

-- estados variados
local function cenario()
  -- e-mails de todos os tipos
  for i = 1, 3 do c.vagas[i].requisito_meses = 0; assert(P.candidatar(c, c.vagas[i], function() return 0 end)) end
  c.agora = c.agora + 300; P.tick(c, function() return 0 end)
  assert(#c.candidaturas == 3 and c.candidaturas[1].etapa == 'teste', 'cenário: candidaturas em teste')
  c.proxima_oferta = c.agora; c.exp = 8 * 480; C.contratar(c, P.montarProposta(function() return 0.3 end, 'local', 'pleno'))
  P.tick(c, function() return 0.5 end)
  c.proxima_oferta = c.agora; P.tick(c, function() return 0.01 end)
  c.banco.saldo = 30000; c.banco.nivel = 'platinum'; B.comprarRV(c, 'CAPV3', 1000); B.aplicarRF(c, 'cdb', 1000)
  B.criarCaixinha(c, 'Viagem', 15000); B.contratarEmprestimo(c, 1000); B.pagar(c, 100, 'Teste', 0, 'credito')
  c.banco.noticias = { { dia = 1, texto = 'Notícia', tk = 'CAPV3', boa = true } }
  CL.salvarLocal(c, 1, 2, 3, 0); CL.pedirComida(c, 'pizza')
  LV.comprar(c, 'energetico', 'pix', nil, 0); LV.marcarNaPorta(c, c.loja.pedidos[1].id); LV.retirar(c, c.loja.pedidos[1].id)
  LV.comprar(c, 'tv', 'pix', nil, 0); c.loja.inventario.notebook = 1
  c.freela = nil; c.estudo = { alvo = 1, nome = 'Inglês Intermediário', total = 960, feitos = 100 }
  C.extratoAdd(c, 1000, 'teste'); C.extratoAdd(c, -200, 'teste2'); C.historico(c, 'algo')
end
cenario()

local apps = { 'garagem', 'imoveis', 'tinder', 'role', 'saude', 'telefone', 'zap', 'email', 'mapa', 'devlink', 'trabalho', 'banco', 'bolsa', 'corrida', 'rango', 'agenda',
  'loja', 'saude', 'calc', 'ajustes' }
local abasBanco = { 'inicio', 'cartao', 'investir', 'emprestimo', 'caixinhas', 'extrato', 'nivel', 'mover_dep', 'mover_saq' }
local function percorrerCelular()
  ctx.DOC = ctx.DOC or require 'devremoto.documentos'; ctx.liberarCarro = ctx.liberarCarro or function() end; ctx.comprarCarroOnline = ctx.comprarCarroOnline or function() end
  cel.abrir(); frame()                 -- tela de bloqueio
  cel.irPara(nil); frame()             -- tela inicial
  for _, a in ipairs(apps) do cel.modal = nil; cel.irPara(a); ACOES_CEL = (ACOES_CEL or 0) + frame() end
  for _, ab in ipairs({ 'carros', 'cnh', 'multas', 'impostos', 'comprar' }) do cel.modal = nil; cel.irPara('garagem'); cel.garAba = ab; frame() end
  cel.garAba = 'carros'
  for _, a in ipairs(abasBanco) do cel.modal = nil; cel.irPara('banco'); cel.bancoAba = a; ACOES_CEL = (ACOES_CEL or 0) + frame() end
  -- conversa do Zap
  CL.zap(c, 'Chefe', 'Bom dia!', { { 'Bom dia!', 'chefe_ok' } }); cel.irPara('zap'); cel.zapContato = 'Chefe'; frame()
  -- ligação tocando e ativa
  c._chamada = { tipo = 'mae', nome = 'Mãe', estado = 'tocando' }; frame()
  c._chamada.estado = 'ativa'; c._chamada.inicioT = 0; frame()
  c._chamada = nil
  c.celular.bateria = 0; frame(); c.celular.bateria = 80
  cel.fechar()
end
-- sistemas dos computadores (Windows e macOS): área de trabalho, janela, maximizada, menus
c.upgrades.notebook = true; c.loja.inventario.notebook = 1
for _, so in ipairs({ 'windows', 'mac' }) do
  pc.abrir(); pc.setSO(so); frame()
  for _, p in ipairs(paginas) do pc.setPagina(p); frame() end
  pc.maxim = true; frame(); pc.maxim = false
  pc.menu = true; frame(); pc.menu = false
  pc.janelaAberta = false; frame()
end
pc.setSO('windows')
-- concessionária: catálogo, detalhes e as três formas de pagamento
local Conc = require('devremoto.ui.concessionaria').criar(ctx)
CR.comprar(c, 'premier', 'ottos', 'pix', nil, 0)    -- carro na garagem para o app Meu Carro
c.banco.saldo = math.max(c.banco.saldo, 900000)
for _, loja in ipairs({ 'ottos', 'wang', 'vegas' }) do
  Conc.abrir(loja); frame()
  for _, cat in ipairs({ 'Todos', 'Popular', 'SUV', 'Superesportivo' }) do Conc.cat = cat; frame() end
  Conc.cat = 'Todos'
  for _, car in ipairs(CR.carrosDaLoja(loja)) do
    Conc.sel = car.id
    for _, pag in ipairs({ 'pix', 'credito', 'financiado' }) do Conc.pag = pag; Conc.seguro = pag == 'pix'; frame() end
  end
  Conc.fechar()
end
-- compra online (PC e celular): uma vitrine por loja, detalhes com retirada/frete
ctx.comprarCarroOnline = function() end
local Conc2 = require('devremoto.ui.concessionaria')
local co = {}
for _, loja in ipairs({ 'ottos', 'wang', 'vegas' }) do
  co.loja = loja; co.sel = nil; ctx.__online = co
  ctx.agir = ctx.agir
  for _, cat in ipairs({ 'Todos', 'Popular', 'Superesportivo' }) do co.cat = cat; Conc2.online(ctx, co, c) end
end
co.loja = 'ottos'; co.cat = 'Todos'
for _, md in ipairs({ 'retirada', 'frete' }) do
  co.modo = md; co.destino = 'estacao'; co.sel = 'onix'
  for _, pag in ipairs({ 'pix', 'credito', 'financiado' }) do co.pag = pag; Conc2.online(ctx, co, c) end
end
-- imoveis: vitrine, detalhes (compra/financiamento/aluguel/visita), meus imoveis e visitas
do
  local IM = ctx.IM
  c.banco.saldo = 3000000; c.banco.score = 800
  c.emprego = c.emprego or { empresa = 'X', salario = 30000, moeda = 'BRL', contrato = 'CLT', jornada = 8, vr = 0, saude = false, satisfacao = 80, advertencias = 0, exp_empresa = 0 }
  local ui = { pagina = 'imoveis' }
  for _, aba in ipairs({ 'comprar', 'alugar', 'meus', 'visitas' }) do
    ui.im = { aba = aba, cidade = '', tipo = '', ordem = 'preco' }
    Imo_ui = require('devremoto.ui.imoveis_ui')
    for _, cid in ipairs({ '', 'San Fierro' }) do for _, tp in ipairs({ '', 'casa', 'apto' }) do ui.im.cidade, ui.im.tipo = cid, tp; frame_imoveis = true end end
  end
  pc.setPagina('imoveis'); frame()
  pc.imoveis = nil
  for _, aba in ipairs({ 'comprar', 'alugar', 'meus', 'visitas' }) do pc.im = { aba = aba, cidade = '', tipo = '', ordem = 'preco' }; frame() end
  local v = IM.anuncios(c, { oferta = 'venda' })[1]
  local al = IM.anuncios(c, { oferta = 'aluguel' })[1]
  for _, pag in ipairs({ 'pix', 'financiado' }) do pc.im = { aba = 'comprar', sel = v.id, oferta = 'venda', pag = pag }; frame() end
  pc.im = { aba = 'alugar', sel = al.id, oferta = 'aluguel' }; frame()
  IM.agendarVisita(c, v.id, c.agora + 60)
  pc.im = { aba = 'comprar', sel = v.id, oferta = 'venda' }; frame()
  pc.im = { aba = 'visitas' }; frame()
  assert(IM.comprar(c, v.id, 'financiado', { entrada = v.preco * 0.2, parcelas = 240 }, 0))
  IM.alugar(c, al.id, 0)
  pc.im = { aba = 'meus', negId = v.id }; frame()
  c.dia = c.dia + 400; pc.im = { aba = 'meus' }; frame()
  cel.abrir(); cel.irPara('imoveis'); frame(); cel.fechar()
  pc.im = nil; c.imoveis = IM.novoEstado()
end
-- tinder: descobrir, matches (com painel de marcar encontro), encontros e perfil
do
  local N = ctx.NAM
  N.garantir(c)
  local TU = require('devremoto.ui.tinder_ui')
  local p = N.proximo(c)
  N.curtir(c, p.id, function() return 0 end)
  N.pessoa(c, 'denise').estado = 'pode_marcar'
  local hs = N.horarios(c)
  for _, aba in ipairs({ 'descobrir', 'matches', 'encontros', 'perfil' }) do
    cel.abrir(); cel.irPara('tinder')
    cel.tinder = { aba = aba, marcarId = 'denise', lugar = 'pizza', hora = hs[1] }
    frame(); cel.fechar()
  end
  N.marcar(c, 'denise', 'pizza', hs[1])
  cel.abrir(); cel.irPara('tinder'); frame(); cel.fechar()
end
-- posto de gasolina e medidor de combustível
ctx.F = require 'devremoto.combustivel'
ctx.abastecer = ctx.abastecer or function() end
ctx.carteira = ctx.carteira or function() return 500 end
local Posto = require('devremoto.ui.posto').criar(ctx)
require('devremoto.ui.painel_instrumentos').criar(ctx)
local carroG = CR.ativos(c)[1]
if not carroG then local _, _, nc = CR.comprar(c, 'previon', 'ottos', 'pix', nil, 0); carroG = nc end
assert(carroG, 'cenário: falta carro para o posto')
for _, tp in ipairs({ 'gasolina', 'aditivada', 'etanol' }) do
  Posto.tipo = tp
  for _, md in ipairs({ 'cheio', 50, 200 }) do Posto.modo = md; Posto.abrir(carroG.id, ctx.F.postos[1]); frame() end
end
Posto.fechar()
local chamadas = {}
ctx.abastecer = function(...) chamadas[#chamadas + 1] = { ... } end
Posto.abrir(carroG.id, ctx.F.postos[1]); Posto.tipo = 'gasolina'; Posto.modo = 'cheio'
Posto.enchendo = { t0 = os.clock() - 100, dur = 2, litros = 20, custo = 126, tipo = 'gasolina', modo = 'cheio', meio = 'debito', pct0 = 10, pct1 = 50 }
frame(); frame()
assert(#chamadas == 1 and chamadas[1][2] == 'gasolina', 'abastecimento concluido chama abastecer uma vez')
Posto.enchendo = { t0 = os.clock(), dur = 5, litros = 20, custo = 126, tipo = 'etanol', modo = 'cheio', meio = 'credito', pct0 = 10, pct1 = 50 }
frame(); Posto.fechar()
-- velocímetro e marcador de combustível
for _, v in ipairs({ 0, 35, 120, 190, 260 }) do
  ctx.inst = { vel = v, marcha = v == 0 and 'N' or '3' }
  for _, pct in ipairs({ 100, 40, 8, 0 }) do ctx.hudComb = { pct = pct, aut = pct * 3, nome = 'Premier' }; frame() end
end
ctx.inst = { vel = 30, marcha = 'R' }; ctx.hudComb = nil; frame()
ctx.inst = nil; ctx.hudComb = nil
-- passo 1: desenhar tudo sem clicar
percorrer(pc); percorrerCelular()
for _, a in ipairs(abasBanco) do pc.abrir(); pc.setPagina('banco'); pc.bancoAba = a; frame() end
for _, m in ipairs(c.email.mensagens) do pc.abrir(); pc.setPagina('email'); pc.emailSel = m.id
  for _ = 1, 45 do frame() end end  -- tempo para a roleta terminar
-- modais
local cand = c.candidaturas[1]
assert(cand, 'cenário: falta candidatura para teste')
if cand then
  cand.etapa = 'teste'
  pc.abrirModal('teste', { cand = cand.id })
  for _, ch in ipairs({ 'A', 'B' }) do table.insert(ctx.teclas, ch) end
  for _ = 1, 260 do frame() end  -- rodadas acabam por tempo
end
-- entrevista
local cand2 = c.candidaturas[#c.candidaturas]
assert(cand2, 'cenário: falta candidatura para entrevista')
if cand2 then cand2.etapa = 'entrevista'; pc.abrirModal('entrevista', { cand = cand2.id }); frame() end
-- HUD
ctx.hud.sessao = 'emprego'; ctx.hud.tarefa = { t = Tr.gerarTarefa(c, math.random), pos = 2, inicio_ms = 0 }
ctx.hud.toasts = { { titulo = 'Novo e-mail', texto = 'oi', ate = 1e9 } }
frame()
ctx.hud.sessao = 'estudo'; frame()
ctx.hud.tarefa = nil; ctx.hud.sessao = nil; ctx.hud.toasts = {}

-- passo 2: clicar em tudo
clicar = true
local acoes = 0
for _ = 1, 3 do
  pc.abrir()
  for _, p in ipairs(paginas) do pc.modal = nil; pc.setPagina(p); acoes = acoes + frame() end
  for _, a in ipairs(abasLoja) do pc.modal = nil; pc.setPagina('devshop'); pc.lojaAba = a; pc.checkout = nil; acoes = acoes + frame() end
  for _, id in ipairs({ 'notebook', 'monitor', 'roteador' }) do pc.setPagina('devshop'); pc.checkout = id; acoes = acoes + frame() end
  pc.checkout = nil
  for _, m in ipairs(c.email.mensagens) do
    if m.roleta then m.roleta.visto = true end
    pc.modal = nil; pc.setPagina('email'); pc.emailSel = m.id; acoes = acoes + frame()
  end
  percorrerCelular()
  for _, a in ipairs(abasBanco) do pc.modal = nil; pc.abrir(); pc.setPagina('banco'); pc.bancoAba = a; acoes = acoes + frame() end
  c.banco.saldo = 50000
end
-- roleta modal resultante
pc.abrirModal('roleta', { chance = 0.6, aprovado = true, titulo = 'X', msg = 'ok' })
for _ = 1, 45 do frame() end

local nomes = {}
for k in pairs(usados) do nomes[#nomes + 1] = k end
table.sort(nomes)
return acoes + (ACOES_CEL or 0), #nomes, table.concat(nomes, ' ')
''')
print('ações executadas pelos cliques:', r[0])
print('funções de UI exercitadas:', r[1])
print(r[2])
print('TUDO OK')
