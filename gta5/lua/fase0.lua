-- gta5/lua/fase0.lua - Fase 0/1 da migração (protótipo): celular estilo iPhone 17 Pro Max no LuaV.
-- F7 abre/fecha. Setas + Enter ou mouse; setas cima/baixo ou rodinha rolam; Backspace volta.
-- Carreira: save próprio do GTA 5 (VidaReal/save.json), importado do SA na primeira vez (o save do SA só é lido).
-- Dinheiro: o dinheiro do Franklin no jogo é o saldo da conta do Ipê Bank (vidareal/dinheiro.lua).
-- Carros: registrados no app Meu Carro ficam salvos pelo mod e reaparecem (vidareal/garagem.lua).
-- Gasolina: consumo e bombas dos postos do GTA 5 (vidareal/posto.lua). PC de casa: marcado no app Casa (vidareal/pc.lua).
-- Erros vão para fase0_log.txt na pasta do jogo.

-- Ctrl+Backspace recarrega os scripts no mesmo Lua: descarta os módulos para pegar as versões novas
for nome in pairs(package.loaded) do
  if nome:match('^vidareal%.') or nome:match('^devremoto%.') then package.loaded[nome] = nil end
end

------------------------------------------------------------------------
-- log
------------------------------------------------------------------------
local LOG = 'fase0_log.txt'
local function log(...)
  local t = {}
  for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end
  local f = io.open(LOG, 'a')
  if f then f:write(os.date('%H:%M:%S '), table.concat(t, ' '), '\n') f:close() end
end
-- cada erro diferente vai para o log uma vez só (o laço roda todo quadro)
local errosVistos = {}
local function logErro(nome, err)
  local k = nome .. tostring(err)
  if errosVistos[k] then return end
  errosVistos[k] = true
  log('FALHA', nome, err)
end
local function tentar(nome, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then log('FALHA', nome, err) end
  return ok, err
end
-- a sessão anterior fica em fase0_log_anterior.txt (se o jogo fechar, o log dela não se perde)
do
  os.remove('fase0_log_anterior.txt')
  os.rename(LOG, 'fase0_log_anterior.txt')
  local f = io.open(LOG, 'w') if f then f:write('== Fase 0 v4 ', os.date('%d/%m %H:%M:%S'), ' ==\n') f:close() end
end

package.path = 'D:/projetos/MODS GTA SA/moonloader/lib/?.lua;' .. package.path
math.randomseed(os.time())   -- sem isso o sorteio (placas etc.) repete a mesma sequência a cada sessão
for _ = 1, 5 do math.random() end

local D, A, S, DIN, GAR, POSTO, PC, EST, X
local c
tentar('carregar modulos', function()
  D = require 'vidareal.desenho'
  A = require 'vidareal.apps'
  S = require 'vidareal.save'
  DIN = require 'vidareal.dinheiro'
  GAR = require 'vidareal.garagem'
  POSTO = require 'vidareal.posto'
  PC = require 'vidareal.pc'
  EST = require 'vidareal.estado'
  X = require 'vidareal.expediente'
end)
tentar('carregar carreira', function()
  local origem
  c, origem = S.carregar()
  pcall(require('devremoto.banco').garantir, c)
  if S.migrar(c, log) then S.salvar(c) end
  X.iniciar(c, log)                 -- simulação do SA (vagas, e-mails, banco...) pronta para o relógio
  log('carreira:', origem, '- dia', c.dia, 'saldo', c.banco.saldo)
end)

D.carregarTexturas('F:/GTA/steamapps/common/Grand Theft Auto V/lua/vidareal/texturas/', {
  'moldura', 'squircle', 'circulo', 'ic_banco', 'ic_trabalho', 'ic_carro', 'ic_casa', 'ic_email', 'ic_vagas', 'ic_loja', 'ic_imoveis', 'ic_zap',
  'canto_se', 'canto_sd', 'canto_ie', 'canto_id', 'g_lista', 'g_cartao', 'g_grafico', 'g_estrela',
}, log)

------------------------------------------------------------------------
-- celular
------------------------------------------------------------------------
local TECLA = 0x76                        -- F7
local COR_CORPO = { 255, 150, 80 }        -- laranja cósmico (tinge a moldura cinza)
local cel = { aberto = false, fechando = false, t0 = 0, sel = 1, acao = 1, app = nil, sub = nil, scroll = 0, prop = nil, dict = nil }

-- geometria: a moldura (640x1320) ocupa 62% da altura da tela, no canto inferior direito
local function geometria()
  local aspecto = D.aspecto
  local ph = 0.62
  local pw = ph * (640 / 1320) / aspecto
  local px = 1.0 - 0.035 - pw
  local alvo = 1.0 - ph - 0.03
  local t = math.min(1, (MISC.GET_GAME_TIMER() - cel.t0) / 250)
  local e = 1 - (1 - t) ^ 3                       -- desacelera no fim (sobe como o celular do jogo)
  local py = cel.fechando and (alvo + (1.05 - alvo) * e) or (1.05 + (alvo - 1.05) * e)
  local tela = { x = px + pw * 0.046875, y = py + ph * 0.0181818, w = pw * 0.90625, h = ph * 0.9636364 }
  return px, py, pw, ph, tela, t
end

-- apaga um objeto. No LuaV o handle vai como NÚMERO (parâmetros ponteiro voltam no retorno).
local function apagarObjeto(h)
  if not h or h == 0 then return end
  pcall(ENTITY.DETACH_ENTITY, h, true, false)
  pcall(ENTITY.SET_ENTITY_AS_MISSION_ENTITY, h, true, true)
  pcall(ENTITY.DELETE_ENTITY, h)
  local ok, existe = pcall(ENTITY.DOES_ENTITY_EXIST, h)
  if ok and existe then
    pcall(OBJECT.DELETE_OBJECT, h)
    ok, existe = pcall(ENTITY.DOES_ENTITY_EXIST, h)
    if ok and existe then pcall(ENTITY.SET_ENTITY_VISIBLE, h, false, false) log('celular nao apagou, escondido', h) end
  end
end

local function maoComCelular(ligar)
  local ped = PLAYER.PLAYER_PED_ID()
  if ligar then
    cel.dict = PED.IS_PED_IN_ANY_VEHICLE(ped, false) and 'anim@cellphone@in_car@ps' or 'cellphone@'
    STREAMING.REQUEST_ANIM_DICT(cel.dict)
    local modelo = MISC.GET_HASH_KEY('prop_npc_phone_02')
    STREAMING.REQUEST_MODEL(modelo)
    local n = 0
    while (not STREAMING.HAS_ANIM_DICT_LOADED(cel.dict) or not STREAMING.HAS_MODEL_LOADED(modelo)) and n < 200 do coroutine.yield() n = n + 1 end
    TASK.TASK_PLAY_ANIM(ped, cel.dict, 'cellphone_text_read_base', 4.0, -4.0, -1, 49, 0.0, false, false, false)
    local p = ENTITY.GET_ENTITY_COORDS(ped, true)
    cel.prop = OBJECT.CREATE_OBJECT(modelo, p.x, p.y, p.z, false, false, false)
    ENTITY.ATTACH_ENTITY_TO_ENTITY(cel.prop, ped, PED.GET_PED_BONE_INDEX(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, false, 2, true, 0)
    STREAMING.SET_MODEL_AS_NO_LONGER_NEEDED(modelo)
  else
    if cel.dict then pcall(TASK.STOP_ANIM_TASK, ped, cel.dict, 'cellphone_text_read_base', 1.0) end
    pcall(TASK.CLEAR_PED_SECONDARY_TASK, ped)
    if cel.prop then apagarObjeto(cel.prop) cel.prop = nil end
  end
end

-- limpa celulares que ficaram presos na mão (versões anteriores do script)
local function limparCelularesPresos()
  local ped = PLAYER.PLAYER_PED_ID()
  local modelo = MISC.GET_HASH_KEY('prop_npc_phone_02')
  local n = 0
  for _, obj in ipairs(worldGetAllObjects() or {}) do
    local h = tonumber(obj)
    if h and ENTITY.GET_ENTITY_MODEL(h) == modelo and ENTITY.IS_ENTITY_ATTACHED_TO_ENTITY(h, ped) then
      apagarObjeto(h) n = n + 1
    end
  end
  if n > 0 then pcall(TASK.CLEAR_PED_SECONDARY_TASK, ped) end
  log('celulares presos removidos:', n)
end

local function abrir()
  cel.aberto, cel.fechando, cel.t0 = true, false, MISC.GET_GAME_TIMER()
  cel.app, cel.sub, cel.scroll = nil, nil, 0
  tentar('som abrir', AUDIO.PLAY_SOUND_FRONTEND, -1, 'Pull_Out', 'Phone_SoundSet_Franklin', true)
  tentar('mao com celular', maoComCelular, true)
end

local function fechar()
  cel.fechando, cel.t0 = true, MISC.GET_GAME_TIMER()
  tentar('som fechar', AUDIO.PLAY_SOUND_FRONTEND, -1, 'Put_Away', 'Phone_SoundSet_Franklin', true)
  tentar('guardar celular', maoComCelular, false)
end

-- controles do jogo desligados com o celular aberto (mira, tiro, celular do jogo, rodinha de armas...)
local CONTROLES = { 1, 2, 14, 15, 16, 17, 24, 25, 27, 140, 141, 142, 172, 173, 174, 175, 176, 177, 178, 199, 200, 241, 242, 257, 263 }

local function entrada()
  HUD.SET_MOUSE_CURSOR_THIS_FRAME()
  return {
    mx = PAD.GET_DISABLED_CONTROL_NORMAL(0, 239), my = PAD.GET_DISABLED_CONTROL_NORMAL(0, 240),
    clicou = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 24),
    rodaCima = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 241), rodaBaixo = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 242),
    esq = wasKeyPressed(0x25), dir = wasKeyPressed(0x27), cima = wasKeyPressed(0x26), baixo = wasKeyPressed(0x28),
    enter = wasKeyPressed(0x0D), voltar = wasKeyPressed(0x08),
  }
end

local function quadro()
  local px, py, pw, ph, t, prog = geometria()
  if cel.fechando and prog >= 1 then cel.aberto, cel.fechando = false, false return end
  for _, k in ipairs(CONTROLES) do PAD.DISABLE_CONTROL_ACTION(0, k, true) end
  local inp = entrada()
  if cel.fechando then inp = { mx = inp.mx, my = inp.my } end      -- animação de guardar: sem interação
  if A.desenhar(cel, t, inp, c) == 'fechar' then fechar() end
  D.tex('moldura', 10, px, py, pw, ph, COR_CORPO)
end

------------------------------------------------------------------------
-- laço principal (tela limpa: nada é desenhado com o celular fechado)
------------------------------------------------------------------------
setUnloadHandler(function()
  if cel.prop then pcall(maoComCelular, false) end
  if GAR then pcall(GAR.descarregar) end
  log('script descarregado')
  if X and X.sessao then pcall(X.pararSessao, c) end
  if c and S and (S.sujo or DIN.sujo or GAR.sujo or POSTO.sujo or (X and X.sujo)) then pcall(S.salvar, c) end
end)
log('script iniciado')
tentar('limpar celulares presos', limparCelularesPresos)

local proxSalvar = 0
local parado = nil        -- motivo pelo qual o mod está parado (pausa, carregamento...)

-- jogo em pausa/carregando: o mod não mexe em nada e esquece o estado "ao vivo" (ao voltar, a conta manda)
local function pausarMod(motivo)
  if parado ~= motivo then log('mod parado:', motivo) parado = motivo end
  if cel.aberto then cel.aberto, cel.fechando = false, false pcall(maoComCelular, false) end
  DIN.ultimo, DIN.prox, GAR.prox = nil, 0, 0
  POSTO.prox, POSTO.proxBusca, POSTO.ult, POSTO.aberto = 0, 0, nil, false
  if PC.aberto then pcall(PC.desligar, c) end
  if X.sessao then pcall(X.pararSessao, c, 'Jogo pausado: expediente parado.') end
  X.reset()
  proxSalvar = 0
end

while true do
  pcall(D.novoQuadro)
  local pronto = (not EST) or EST.pronto()
  if not pronto and c then
    pausarMod(EST.motivo() or 'voltando')
    coroutine.yield()
    goto continuar
  end
  if parado then log('mod voltou') parado = nil end
  if wasKeyPressed(TECLA) and not (PC and PC.aberto) then
    if cel.aberto and not cel.fechando then fechar() elseif not cel.aberto then abrir() end
  end
  if cel.aberto then
    local ok, err = pcall(quadro)
    if not ok then logErro('quadro', err) cel.aberto = false pcall(maoComCelular, false) end
  end
  if c then
    local okX, errX = pcall(X.tick, c)
    if not okX then logErro('relogio', errX) end
    local ok, err = pcall(DIN.tick, c, log)
    if not ok then logErro('dinheiro', err) end
    local okG, errG = pcall(GAR.tick, c, log)
    if not okG then logErro('garagem', errG) end
    local okR, errR = pcall(require('vidareal.reboque').quadro, c, log)
    if not okR then logErro('reboque', errR) end
    local okM, errM = pcall(require('vidareal.moradia').quadro, c, log, cel.aberto or PC.aberto)
    if not okM then logErro('moradia', errM) end
    local okC, errC = pcall(require('vidareal.chamadas').quadro, c)
    if not okC then logErro('chamadas', errC) c._chamada = nil end
    local okP, errP = pcall(PC.quadro, c, log, cel.aberto)
    if not okP then logErro('pc', errP) PC.aberto = false end
    local okF, errF = pcall(POSTO.quadro, c, log, cel.aberto or PC.aberto)
    if not okF then logErro('posto', errF) POSTO.aberto = false end
    local agora = MISC.GET_GAME_TIMER()
    if (S.sujo or DIN.sujo or GAR.sujo or POSTO.sujo or X.sujo) and agora >= proxSalvar then
      proxSalvar = agora + 3000
      if tentar('salvar', S.salvar, c) then S.sujo, DIN.sujo, GAR.sujo, POSTO.sujo, X.sujo = false, false, false, false, false end
    end
  end
  coroutine.yield()
  ::continuar::
end
