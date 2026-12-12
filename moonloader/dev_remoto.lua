-- dev_remoto.lua - Carreira de desenvolvedor remoto (GTA SA single player, MoonLoader)
--
-- No jogo:
--   DEVAQUI    (cheat) cria a estação onde você está: você fica na cadeira, de frente para o monitor.
--   Y          perto do marcador: senta e liga o DevOS.
--   Y          durante o expediente: pausa e volta ao PC.   C: toma café.   Letras: resolvem tarefas.
--   P          abre/fecha o celular (a pé, fora do PC). Tecla configurável no JSON.
--   DEVRELOAD  (cheat) recarrega o layout do JSON.
--
-- Funções do MoonLoader: docs/moonloader_funcoes.txt. mimgui: docs/mimgui_api.md.

script_name('Dev Remoto')
script_version('0.4.0')

local imgui = require 'mimgui'
local memory = require 'memory'   -- módulo do MoonLoader (precisa de require)
local C     = require 'devremoto.carreira'
local P     = require 'devremoto.processo'
local Tr    = require 'devremoto.trabalho'
local L     = require 'devremoto.loja'
local E     = require 'devremoto.email'
local S     = require 'devremoto.sim'
local LV    = require 'devremoto.loja_virtual'
local CR    = require 'devremoto.carros'
local ConcUI = require 'devremoto.ui.concessionaria'
local B     = require 'devremoto.banco'
local CL    = require 'devremoto.celular_logica'
local json  = require 'devremoto.json'
local Tema  = require 'devremoto.ui.tema'
local PcUI  = require 'devremoto.ui.pc'
local CelUI = require 'devremoto.ui.celular'
local TesteUI = require 'devremoto.ui.teste'
local Hud   = require 'devremoto.ui.hud'
local CCtl  = require 'devremoto.controle_carro'
local F     = require 'devremoto.combustivel'
local Doc   = require 'devremoto.documentos'
local PostoUI = require 'devremoto.ui.posto'
local InstrUI = require 'devremoto.ui.painel_instrumentos'
local PainelCarroUI = require 'devremoto.ui.painel_carro'
local D, U  = C.dados, C.util

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
local CONFIG_DIR  = getWorkingDirectory() .. '\\config'
local CONFIG_PATH = CONFIG_DIR .. '\\dev_remoto.json'
local VERSAO_CONFIG = 3

-- Posturas de trabalho (animações verificadas em anim/anim.img, ver docs/notas_jogo.md)
local POSTURAS = {
  mesa = { arquivo = 'INT_OFFICE', entrar = 'OFF_Sit_In', parado = 'OFF_Sit_Idle_Loop', trabalhando = 'OFF_Sit_Type_Loop' },
  chao = { arquivo = 'BEACH', parado = 'ParkSit_M_loop', trabalhando = 'ParkSit_M_loop' },   -- notebook no chão
}
local postura = POSTURAS.mesa

local VK_Y, VK_C, VK_A, VK_Z = 0x59, 0x43, 0x41, 0x5A
local MODELO_CELULAR = 330   -- 'cellphone' em data/default.ide
local TOQUE_MS, TOQUE_MAX_MS = 2500, 25000
-- Contador de dinheiro do HUD (SA 1.0 US): em 0x58F607 fica a chamada (E8 rel32) para CFont::PrintString
-- que desenha o dinheiro. Trocar os 5 bytes por NOP (0x90) esconde só o dinheiro; o restante do HUD fica.
-- Fonte: tópico do Silent no GTAForums (topic/487816); bytes conferidos no gta_sa.exe do usuário.
local HUD_DINHEIRO = 0x58F607
local HUD_DINHEIRO_ORIGINAL = { 0xE8, 0xF4, 0xB0, 0x18, 0x00 }
local CHEAT_POSICIONAR = 'DEVAQUI'
local CHEAT_RECARREGAR = 'DEVRELOAD'
local CHEAT_PORTA = 'DEVPORTA'
local CHEAT_CASA_JUNIPER, CHEAT_CASA_PALISADES, CHEAT_CASA_REMOVER = 'DEVHOL', 'DEVPAL', 'DEVCASARM'
local CHEAT_TESTE = 'DEVTESTE'
local DISTANCIA_MARCADOR = 20.0
local TOAST_MS = 6000

local PADRAO = {
  versao = VERSAO_CONFIG,
  raio_interacao = 1.2,
  tempo_sentar_ms = 1200,
  tecla_celular = 0x50,          -- P (código virtual-key do Windows)
  blip_carro = true,             -- ícone vermelho do carro da garagem no mapa (só aparece longe do carro)
  tecla_painel_carro = 0x4C,     -- L (K e J são atalhos do RZL-Trainer): painel de comandos do carro (teclas 1-8 acionam os itens)
  som_notificacao = 1057,        -- ID de som do jogo para notificações (a confirmar no jogo; 0 desliga)
  celular_tamanho = 0.70,        -- altura do celular em fração da tela (0.40 a 1.00)
  -- DevShop: modelos verificados em data/*.ide (notebook: provisório até o modelo do Blender)
  notebook_modelo = 19901,       -- dr_notebook (MacBook Pro, modloader/DevRemoto Objetos)
  notebook_gamer_modelo = 19902, -- dr_notebook_g: aparece na mesa da estação quando você tem o Notebook Gamer
  notebook_gamer_mesa = { frente = 0.62, direita = -0.55, z = -0.20, rot = 200.0 },   -- posição do notebook em cima da mesa
  setup_mesa = { modelo = 19904, frente = 0.88, direita = -0.42, z = -1.0, rot = 0.0 },   -- mesa lisa (dr_mesa) para notebooks
  notebook_sentar_z = 0.0,       -- ajuste fino da altura sentado no chão
  entrega = { moto = 448, van = 482, entregador = 155, caixa = 1220 },   -- pizzaboy, burrito, wmypizz, cardboardbox2
  celular_animacao = false,      -- CJ segura o celular (taskUseMobilePhone). DESLIGADO: fechou o jogo no teste de 2026-12-01
  esconder_dinheiro_hud = true,  -- esconde o contador de dinheiro do HUD (o saldo fica no celular)
  sentar = { frente = 0.0, direita = 0.0, z = 0.0, rot = 0.0 },
  objetos = {
    { nome = 'mesa',    modelo = 2008, frente = 0.80,  direita = -0.92, z = -1.0, rot = 0.0,   colisao = true },
    { nome = 'cadeira', modelo = 1714, frente = -0.05, direita = 0.0,   z = -1.0, rot = 180.0, colisao = false },
  },
}

------------------------------------------------------------------------
-- Estado
------------------------------------------------------------------------
local cfg
local pc, cel
local objetosCriados = {}
local estado = 'livre'          -- 'livre' | 'sentado' | 'sessao'
local fila = {}
local msgTexto, msgTipo
local ultimaHora, ultimoAgora = -1, -1
local minutosSemSalvar = 0
local ultimaChecagem = 0
local ctx
local colocarNotebook, guardarNotebook, trazerNotebook   -- definidas mais abaixo
local abastecerCarro, posto, ultimoBlipPosto, instrErroVisto, liberarCarro
local comprarCarroOnline, comprarCarro, localizarCarro, venderCarro, registrarCarro, conc   -- carros: definidas mais abaixo (bloco da casa/entregas)
local corridaPendente
local ultimaNotif
local ultimoToque = 0

------------------------------------------------------------------------
-- Config / save
------------------------------------------------------------------------
local function carregarConfig()
  local dados
  if doesFileExist(CONFIG_PATH) then
    local f = io.open(CONFIG_PATH, 'r')
    if f then
      local texto = f:read('*a')
      f:close()
      local ok, d = pcall(decodeJson, texto)
      if ok and type(d) == 'table' then dados = d
      else print('[dev_remoto] JSON inválido em ' .. CONFIG_PATH .. ', usando padrão') end
    end
  end
  dados = dados or {}
  local versao = dados.versao or 1
  if versao < 2 then
    dados.sentar, dados.objetos = nil, nil
    dados.salario_por_ciclo, dados.ciclo_ms, dados.estatisticas = nil, nil, nil
  end
  dados.versao = VERSAO_CONFIG
  U.preencher(dados, PADRAO)
  if type(dados.objetos) ~= 'table' or #dados.objetos == 0 then dados.objetos = U.copia(PADRAO.objetos) end
  if dados.notebook_modelo == 2190 then dados.notebook_modelo = PADRAO.notebook_modelo end   -- trocava o provisório
  if type(dados.carreira) ~= 'table' then dados.carreira = C.novoEstado() end
  S.inicializar(dados.carreira)
  return dados
end

local function salvarConfig()
  if not doesDirectoryExist(CONFIG_DIR) then createDirectory(CONFIG_DIR) end
  local f = io.open(CONFIG_PATH, 'w')
  if not f then print('[dev_remoto] Não foi possível salvar ' .. CONFIG_PATH) return end
  f:write(json.encode(cfg), '\n')
  f:close()
  minutosSemSalvar = 0
end

------------------------------------------------------------------------
-- Mensagens e notificações
------------------------------------------------------------------------
local function setMensagem(texto, tipo) msgTexto, msgTipo = texto, tipo end

local function toast(titulo, texto, cor)
  table.insert(ctx.hud.toasts, { titulo = titulo, texto = texto, cor = cor, ate = getGameTimer() + TOAST_MS })
  while #ctx.hud.toasts > 6 do table.remove(ctx.hud.toasts, 1) end
end

local function tocarSom()
  if (cfg.som_notificacao or 0) > 0 and cfg.carreira.celular.som then
    -- protegido: logo após carregar o jogo o personagem pode não estar pronto (causou a parada do script)
    pcall(function()
      local x, y, z = getCharCoordinates(PLAYER_PED)
      addOneOffSound(x, y, z, cfg.som_notificacao)
    end)
  end
end

------------------------------------------------------------------------
-- Geometria e móveis
------------------------------------------------------------------------
local function offsetMundo(est, frente, direita)
  local h = math.rad(est.heading)
  return est.x - math.sin(h) * frente + math.cos(h) * direita,
         est.y + math.cos(h) * frente + math.sin(h) * direita
end

local modelosAusentes = {}
local function modeloExiste(modelo)
  if isModelInCdimage(modelo) then return true end
  if not modelosAusentes[modelo] then
    modelosAusentes[modelo] = true
    print('[dev_remoto] modelo ' .. tostring(modelo) .. ' não existe no jogo (verifique o .ide no gta.dat / ModLoader); objeto ignorado')
  end
  return false
end

local function carregarModelo(modelo)
  if not modeloExiste(modelo) then return false end
  requestModel(modelo)
  loadAllModelsNow()
  for _ = 1, 300 do
    if hasModelLoaded(modelo) then return true end
    wait(0)
  end
  print('[dev_remoto] Falha ao carregar modelo ' .. tostring(modelo))
  return false
end

local function removerObjetos()
  for _, obj in ipairs(objetosCriados) do
    if doesObjectExist(obj) then deleteObject(obj) end
  end
  objetosCriados = {}
end

-- Móveis da estação + o Notebook Gamer em cima da mesa (se você comprou).
local function defsEstacao()
  local s = LV.setups[cfg.carreira and LV.setupAtual(cfg.carreira) or 'pc']
  local lista = {}
  for _, def in ipairs(cfg.objetos) do
    if def.nome == 'mesa' and s.comp then
      local m = cfg.setup_mesa    -- mesa lisa no lugar da mesa do jogo (que traz o PC antigo embutido)
      lista[#lista + 1] = { nome = 'mesa', modelo = m.modelo, frente = m.frente, direita = m.direita, z = m.z, rot = m.rot,
        colisao = true }
    else
      lista[#lista + 1] = def
    end
  end
  if s.comp then
    local m = cfg.notebook_gamer_mesa
    lista[#lista + 1] = { modelo = s.comp, frente = m.frente, direita = m.direita, z = m.z, rot = m.rot, colisao = false }
  end
  return lista
end

-- A estação só existe no imóvel onde foi montada: interiores iguais de outras casas não podem receber os móveis.
function estacaoAtiva()
  local est = cfg.estacao
  if not est then return false end
  if (est.interior or 0) == 0 then return true end
  local d = ctx and ctx.imovelDentro
  if not d then return true end
  if est.imovel then return est.imovel == d.id end
  local im = ctx.IM and ctx.IM.POR_ID[d.id]
  if im and im.px then
    local dx, dy = est.x - im.px, est.y - im.py
    return dx * dx + dy * dy < 30 * 30
  end
  return true
end

local function criarObjetos()
  removerObjetos()
  local est = cfg.estacao
  if not est or not estacaoAtiva() then return end
  for _, def in ipairs(defsEstacao()) do
    if def.ativo ~= false and carregarModelo(def.modelo) then
      local x, y = offsetMundo(est, def.frente or 0, def.direita or 0)
      local obj = createObject(def.modelo, x, y, est.z + (def.z or 0))
      setObjectHeading(obj, est.heading + (def.rot or 0))
      linkObjectToInterior(obj, est.interior)
      setObjectDynamic(obj, false)
      freezeObjectPosition(obj, true)
      if def.colisao == false then setObjectCollision(obj, false) end
      markModelAsNoLongerNeeded(def.modelo)
      objetosCriados[#objetosCriados + 1] = obj
    end
  end
end

local function objetosIntactos()
  if not cfg.estacao then return true end
  if not estacaoAtiva() then return #objetosCriados == 0 end
  local esperados = 0
  for _, def in ipairs(defsEstacao()) do
    if def.ativo ~= false and not modelosAusentes[def.modelo] then esperados = esperados + 1 end
  end
  if #objetosCriados ~= esperados then return false end
  for _, obj in ipairs(objetosCriados) do
    if not doesObjectExist(obj) then return false end
  end
  return true
end

------------------------------------------------------------------------
-- Personagem e sessões no PC
------------------------------------------------------------------------
local function carregarAnimacao(arquivo)
  requestAnimation(arquivo)
  for _ = 1, 300 do
    if hasAnimationLoaded(arquivo) then return true end
    wait(0)
  end
  return false
end

local function animLoop(nome)
  taskPlayAnim(PLAYER_PED, nome, postura.arquivo, 4.0, true, false, false, false, -1)
end

-- Senta numa posição (x, y, z = centro do personagem em pé) com a postura dada e abre o DevOS.
local function sentarEm(x, y, z, heading, novaPostura, so)
  postura = novaPostura
  pc.setSO(so or 'windows')
  if not carregarAnimacao(postura.arquivo) then printStringNow('~r~Falha ao carregar animacao', 2000) return end
  clearCharTasksImmediately(PLAYER_PED)
  -- NoOffset: Z exato salvo (setCharCoordinates soma altura e deixava o personagem flutuando)
  setCharCoordinatesNoOffset(PLAYER_PED, x, y, z)
  setCharHeading(PLAYER_PED, heading)
  setPlayerControl(PLAYER_HANDLE, false)
  freezeCharPosition(PLAYER_PED, true)
  if postura.entrar then
    taskPlayAnim(PLAYER_PED, postura.entrar, postura.arquivo, 4.0, false, false, false, true, -1)
    wait(cfg.tempo_sentar_ms)
  end
  animLoop(postura.parado)
  estado = 'sentado'
  P.garantirDia(cfg.carreira)
  setMensagem(nil)
  pc.abrir()
end

local function sentar()
  local est, s = cfg.estacao, cfg.sentar
  local x, y = offsetMundo(est, s.frente, s.direita)
  sentarEm(x, y, est.z + s.z, est.heading + s.rot, POSTURAS.mesa, LV.setups[LV.setupAtual(cfg.carreira)].so)
end

local function sentarNotebook()
  local nb = cfg.carreira.loja.notebook
  if not nb then return end
  sentarEm(nb.x, nb.y, nb.z + (cfg.notebook_sentar_z or 0), nb.heading, POSTURAS.chao, 'mac')
end

local function finalizarTarefa(sucesso, frac)
  local tf = ctx.hud.tarefa
  if not tf then return end
  ctx.hud.tarefa = nil
  local txt = Tr.resolverTarefa(cfg.carreira, tf.t, sucesso, frac)
  if txt then toast(sucesso and 'Tarefa entregue' or 'Tarefa falhou', txt, sucesso and Tema.cor.verde or Tema.cor.vermelho) end
end

local function iniciarSessao(modo)
  local c = cfg.carreira
  local pode, motivo = Tr.podeSessao(c, modo)
  if not pode then setMensagem(motivo, 'erro') return end
  pc.fechar()
  animLoop(postura.trabalhando)
  estado = 'sessao'
  ctx.hud.sessao = modo
  if modo == 'emprego' and c.emprego.saude and c.saude_dia ~= c.dia and getCharHealth(PLAYER_PED) < 100 then
    c.saude_dia = c.dia
    setCharHealth(PLAYER_PED, 100)
    toast('Plano de saúde', 'Vida restaurada ao começar o expediente.', Tema.cor.verde)
  end
end

local function pausarSessao(motivo)
  ctx.pulando = nil
  if ctx.hud.tarefa then finalizarTarefa(false, 0) end
  ctx.hud.sessao = nil
  C.fecharSalarioDia(cfg.carreira)
  estado = 'sentado'
  animLoop(postura.parado)
  if motivo then setMensagem(motivo, 'info') end
  salvarConfig()
  pc.abrir()
end

local function levantar()
  if ctx.hud.tarefa then finalizarTarefa(false, 0) end
  ctx.hud.sessao = nil
  C.fecharSalarioDia(cfg.carreira)
  pc.fechar()
  estado = 'livre'
  freezeCharPosition(PLAYER_PED, false)
  clearCharTasksImmediately(PLAYER_PED)
  setPlayerControl(PLAYER_HANDLE, true)
  removeAnimation(postura.arquivo)
  salvarConfig()
end

local function tomarCafe()
  local ok, txt = Tr.tomarCafe(cfg.carreira)
  if pc.estaAberto() then setMensagem(txt, ok and 'ok' or 'erro') end
  toast(ok and 'Café' or 'Sem café', txt, ok and Tema.cor.verde or Tema.cor.vermelho)
end

------------------------------------------------------------------------
-- HUD de dinheiro
------------------------------------------------------------------------
local hudDinheiroEscondido = false

local function bytesHudDinheiro()
  local b = {}
  for i = 0, 4 do b[i + 1] = memory.getint8(HUD_DINHEIRO + i, true) % 256 end
  return b
end

local function iguais(a, b)
  for i = 1, #b do if a[i] ~= b[i] then return false end end
  return true
end

-- Retorna true se conseguiu aplicar o estado pedido.
local function definirHudDinheiro(esconder)
  local atual = bytesHudDinheiro()
  local nops = { 0x90, 0x90, 0x90, 0x90, 0x90 }
  if esconder then
    if iguais(atual, nops) then hudDinheiroEscondido = true return true end
    if not iguais(atual, HUD_DINHEIRO_ORIGINAL) then
      print('[dev_remoto] HUD de dinheiro: bytes inesperados (outra versão do jogo?). Nada foi alterado.')
      return false
    end
    print('[dev_remoto] HUD de dinheiro: escondendo')
    memory.fill(HUD_DINHEIRO, 0x90, 5, true)
    hudDinheiroEscondido = true
    print('[dev_remoto] HUD de dinheiro: ok')
  else
    if hudDinheiroEscondido and iguais(atual, nops) then
      for i, v in ipairs(HUD_DINHEIRO_ORIGINAL) do memory.setint8(HUD_DINHEIRO + i - 1, v, true) end
    end
    hudDinheiroEscondido = false
  end
  return true
end

------------------------------------------------------------------------
-- Celular: ligações, corridas e utilidades do jogo
------------------------------------------------------------------------
-- O CJ segura o celular enquanto ele estiver aberto ou numa ligação ativa (a pé, fora do PC).
-- taskUseMobilePhone: tira do bolso (phone_in), segura (phone_talk) e guarda (phone_out).
local celularNaMao = false
local function atualizarAnimCelular()
  local ch = cfg.carreira._chamada
  local quer = cfg.celular_animacao and estado == 'livre' and isCharOnFoot(PLAYER_PED) and not isCharDead(PLAYER_PED)
    and (cel.estaAberto() or (ch ~= nil and ch.estado == 'ativa'))
  quer = quer and true or false
  if quer ~= celularNaMao then
    print('[dev_remoto] anim celular: ' .. tostring(quer))   -- diagnóstico: última linha antes de um travamento
    if quer then
      requestModel(MODELO_CELULAR)
      loadAllModelsNow()
    end
    taskUseMobilePhone(PLAYER_PED, quer)
    celularNaMao = quer
    print('[dev_remoto] anim celular ok')
  end
end
local function animCelular() atualizarAnimCelular() end

local function encerrarLigacao(tipoRecente)
  local c = cfg.carreira
  local ch = c._chamada
  if not ch then return end
  CL.registrarRecente(c, ch.nome, tipoRecente or (ch.estado == 'ativa' and 'atendida' or 'recusada'))
  c._chamada = nil
  animCelular(false)
end

local function iniciarLigacao(ch, ativa)
  ch.estado = ativa and 'ativa' or 'tocando'
  ch.inicio_ms = getGameTimer()
  ch.inicioT = os.clock()
  cfg.carreira._chamada = ch
  if ativa then animCelular(true) end
end

local function opcaoLigacao(acao)
  local c = cfg.carreira
  local ch = c._chamada
  if not ch then return end
  local msg, tipo, roleta
  if acao == 'abrir_email' then
    local m = E.buscar(c, ch.email)
    if m then m.lido = true end
    encerrarLigacao('atendida')
    cel.irPara('email')
    cel.emailSel = ch.email
    return { msg = 'Proposta aberta no e-mail.', tipo = 'info' }
  elseif acao == 'recusar' then
    local m = E.buscar(c, ch.email)
    if m then P.recusarProposta(c, m) end
    msg, tipo = 'Você recusou a proposta.', 'info'
  elseif acao == 'chefe_melhorar' then C.ajustarSatisfacao(c, 4); msg, tipo = 'O chefe gostou da atitude. (+4 satisfação)', 'ok'
  elseif acao == 'chefe_ajuda' then C.ajustarSatisfacao(c, 2); msg, tipo = 'O chefe vai redistribuir as demandas. (+2 satisfação)', 'ok'
  elseif acao == 'chefe_desligar' then C.ajustarSatisfacao(c, -6); msg, tipo = 'Você desligou na cara do chefe... (-6 satisfação)', 'erro'
  elseif acao == 'aumento' then
    local ok, chance, txt = CL.pedirAumento(c)
    msg, tipo = txt, ok and 'ok' or 'erro'
    if chance > 0 then roleta = { chance, ok, 'Pedido de aumento' } end
  elseif acao == 'avisar_falta' then
    c.falta_avisada = c.dia
    msg, tipo = 'Falta avisada: hoje não conta como falta.', 'ok'
  end
  encerrarLigacao('atendida')
  return msg and { msg = msg, tipo = tipo, roleta = roleta } or nil
end

local function teletransportar(d)
  doFade(false, 600)
  wait(700)
  local interior = d.interior or 0
  setCharInterior(PLAYER_PED, interior)
  setInteriorVisible(interior)
  requestCollision(d.x, d.y)
  loadScene(d.x, d.y, d.z or 20.0)
  if d.exato and d.z then
    setCharCoordinatesNoOffset(PLAYER_PED, d.x, d.y, d.z)
  else
    wait(400)
    local z = getGroundZFor3dCoord(d.x, d.y, 1000.0)
    if not z or z <= 0 then z = 20.0 end
    setCharCoordinates(PLAYER_PED, d.x, d.y, z)
  end
  setCameraBehindPlayer()
  wait(500)
  doFade(true, 600)
end

local function executarCorrida(cor)
  local c = cfg.carreira
  if estado ~= 'livre' or not isCharOnFoot(PLAYER_PED) or isCharDead(PLAYER_PED) then
    c.banco.saldo = c.banco.saldo + cor.preco
    B.extrato(c, cor.preco, 'Estorno de corrida', 'entrada')
    toast('Corrida', 'O motorista não te encontrou. Valor estornado.', Tema.cor.amarelo)
    return
  end
  if cel.estaAberto() then cel.fechar() end
  toast('Corrida', 'Motorista chegou! Indo para ' .. cor.destino.nome, Tema.cor.verde)
  teletransportar(cor.destino)
end

local function distanciaAte(x, y, z)
  local px, py, pz = getCharCoordinates(PLAYER_PED)
  return getDistanceBetweenCoords3d(px, py, z and pz or 0, x, y, z or 0)
end

------------------------------------------------------------------------
-- Contexto compartilhado com a interface
------------------------------------------------------------------------
local function carteira() return getPlayerMoney(PLAYER_HANDLE) end

local function criarContexto()
  ctx = {
    C = C, P = P, T = Tr, L = L, E = E, D = D, U = U, B = B, CL = CL,
    c = function() return cfg.carreira end,
    carteira = carteira,
    F = F,
    DOC = Doc,
    liberarCarro = function(...) liberarCarro(...) end,
    abastecer = function(...) abastecerCarro(...) end,
    saldo = function() return B.saldoDisponivel(cfg.carreira, carteira()) end,
    -- paga com conta/cartão (preferência no Ipê Bank) e completa com a carteira
    debitar = function(valor, desc)
      local ok = B.pagar(cfg.carreira, valor, desc or 'Compra', carteira())
      if not ok then givePlayerMoney(PLAYER_HANDLE, -math.floor(valor)) end
    end,
    agir = function(fn, depois) fila[#fila + 1] = { fn = fn, depois = depois } end,
    mensagem = function() return msgTexto, msgTipo end,
    sessao = function() return ctx.hud.sessao end,
    iniciarSessao = function(modo) fila[#fila + 1] = { fn = function() iniciarSessao(modo) end } end,
    -- Pula o resto do expediente: avança o relógio do jogo e o trabalho dos minutos pulados é contado como feito (tarefas não aparecem).
    pularExpediente = function()
      fila[#fila + 1] = { fn = function()
        local c = cfg.carreira
        if not c.emprego then return { msg = 'Você não tem emprego.', tipo = 'erro' } end
        if estado ~= 'sessao' then iniciarSessao('emprego') end
        if estado ~= 'sessao' or ctx.hud.sessao ~= 'emprego' then return end
        local rest = Tr.limiteHoje(c) - c.minutos_hoje
        local h, m = getTimeOfDay()
        rest = math.min(rest, 23 * 60 + 59 - (h * 60 + m))      -- não atravessa a meia-noite (viraria o dia no meio do expediente)
        if rest < 1 then return { msg = 'Já está no fim do dia: não dá para pular mais.', tipo = 'erro' } end
        ctx.pulando = true
        local alvo = h * 60 + m + rest
        setTimeOfDay(math.floor(alvo / 60), alvo % 60)
        return { msg = string.format('Pulou %s de expediente.', U.horasMin(rest)), tipo = 'ok' }
      end }
    end,
    levantar = function() fila[#fila + 1] = { fn = levantar } end,
    tomarCafe = function() fila[#fila + 1] = { fn = tomarCafe } end,
    hudDinheiro = function() return cfg.esconder_dinheiro_hud end,
    alternarHudDinheiro = function()
      fila[#fila + 1] = { fn = function()
        local novo = not cfg.esconder_dinheiro_hud
        if definirHudDinheiro(novo) then
          cfg.esconder_dinheiro_hud = novo
          return { msg = novo and 'Dinheiro escondido do HUD do jogo.' or 'Dinheiro voltou a aparecer no HUD.', tipo = 'ok' }
        end
        return { msg = 'Não foi possível alterar o HUD nesta versão do jogo.', tipo = 'erro' }
      end }
    end,
    LV = LV,
    CR = CR,
    IM = require 'devremoto.imoveis', NAM = require 'devremoto.namoro',
    NEC = require 'devremoto.necessidades', LAZ = require 'devremoto.atividades',
    dormir = function() if ctx.atividadesMundo then ctx.atividadesMundo.dormir() end end,
    comprarCarro = function(...) comprarCarro(...) end,
    comprarCarroOnline = function(...) comprarCarroOnline(...) end,
    pintarCarro = function(id, cor) fila[#fila + 1] = { fn = function() return ctx.pintarAgora(id, cor) end } end,
    localizarCarro = function(id) localizarCarro(id) end,
    venderCarro = function(id) venderCarro(id) end,
    registrarCarro = function() registrarCarro() end,
    trazerNotebook = function() fila[#fila + 1] = { fn = trazerNotebook } end,
    temEstacao = function() return cfg.estacao ~= nil end,
    moverEstacao = function()
      fila[#fila + 1] = { fn = function()
        local ok, msg = definirEstacaoAqui()
        return { msg = ok and 'Estação movida para onde você está, de frente para onde olha.' or msg, tipo = ok and 'ok' or 'erro' }
      end }
    end,
    recolherEstacao = function()
      fila[#fila + 1] = { fn = function()
        local ok, msg = removerEstacao()
        return { msg = msg, tipo = ok and 'ok' or 'erro' }
      end }
    end,
    trocarSetup = function(id)
      fila[#fila + 1] = { fn = function()
        local ok, msg = LV.trocarSetup(cfg.carreira, id)
        if ok then criarObjetos(); pcall(limparOrfaos); salvarConfig() end
        return { msg = msg, tipo = ok and 'ok' or 'erro' }
      end }
    end,
    colocarNotebook = function() fila[#fila + 1] = { fn = colocarNotebook } end,
    guardarNotebook = function() fila[#fila + 1] = { fn = guardarNotebook } end,
    noCarro = function() return isCharInAnyCar(PLAYER_PED) or isCharSittingInAnyCar(PLAYER_PED) end,
    temPorta = function() return enderecoEntrega() ~= nil end,
    ondeNotebook = function()
      local nb = cfg.carreira.loja.notebook
      if not nb then return nil end
      local px, py, pz = getCharCoordinates(PLAYER_PED)
      local d = getDistanceBetweenCoords3d(px, py, pz, nb.x, nb.y, nb.z)
      return string.format('%.0f m daqui%s', d, nb.interior ~= getActiveInterior() and ' (outro interior)' or '')
    end,
    tamanhoCelular = function() return math.max(0.40, math.min(1.0, tonumber(cfg.celular_tamanho) or 0.70)) end,
    fecharCelular = function() fila[#fila + 1] = { fn = function() cel.fechar() end } end,
    pcAberto = function() return pc.estaAberto() end,
    carregando = function() return estado ~= 'livre' or ctx.inst ~= nil end,
    ultimaNotificacao = function() return ultimaNotif end,
    posicao = function()
      local x, y, z = getCharCoordinates(PLAYER_PED)
      return x, y, z, getActiveInterior()
    end,
    estacao = function() return cfg.estacao end,
    distancia = distanciaAte,
    gps = function(x, y, z)
      fila[#fila + 1] = { fn = function()
        if ctx.semBlips then return { msg = 'GPS desligado para o teste de travamento (apague config/sem_blips.txt para voltar).', tipo = 'erro' } end
        removeWaypoint()
        placeWaypoint(x, y, z or 0)
        return { msg = 'Destino marcado no GPS.', tipo = 'ok' }
      end }
    end,
    destinoMapa = function()
      local ok, x, y, z = getTargetBlipCoordinates()
      return ok, x, y, z
    end,
    procurado = function()
      local _, nivel = storeWantedLevel(PLAYER_HANDLE)
      return (nivel or 0) > 0
    end,
    vida = function() return getCharHealth(PLAYER_PED) end,
    colete = function() return getCharArmour(PLAYER_PED) end,
    chamarCorrida = function(destino, preco)
      fila[#fila + 1] = { fn = function()
        local c = cfg.carreira
        if c.celular.corrida then return { msg = 'Você já tem uma corrida a caminho.', tipo = 'erro' } end
        if B.saldoDisponivel(c, carteira()) < preco then return { msg = 'Saldo insuficiente.', tipo = 'erro' } end
        ctx.debitar(preco, 'Corrida: ' .. destino.nome)
        local ok, msg = CL.pedirCorrida(c, destino, preco)
        return { msg = msg, tipo = ok and 'ok' or 'erro' }
      end }
    end,
    ligar = function(tipo, nome)
      fila[#fila + 1] = { fn = function()
        if cfg.carreira._chamada then return end
        iniciarLigacao({ tipo = tipo, nome = nome }, true)
      end }
    end,
    atenderLigacao = function()
      fila[#fila + 1] = { fn = function()
        local ch = cfg.carreira._chamada
        if ch then ch.estado = 'ativa'; ch.inicioT = os.clock(); animCelular(true) end
      end }
    end,
    recusarLigacao = function()
      fila[#fila + 1] = { fn = function()
        local c = cfg.carreira
        local ch = c._chamada
        if ch and ch.tipo == 'recrutador' then
          CL.zap(c, ch.nome, 'Oi! Tentei te ligar. Mandei a proposta da ' .. (ch.empresa or 'empresa') .. ' por e-mail, dá uma olhada!')
        end
        encerrarLigacao('recusada')
      end }
    end,
    opcaoLigacao = function(acao) fila[#fila + 1] = { fn = function() return opcaoLigacao(acao) end } end,
    teclas = {}, capturando = false,
    hud = { sessao = nil, tarefa = nil, toasts = {}, agora_ms = 0 },
  }
end

local function executarFila()
  while #fila > 0 do
    local item = table.remove(fila, 1)
    local ok, r = pcall(item.fn)
    if not ok then
      print('[dev_remoto] erro em ação: ' .. tostring(r))
      setMensagem('Erro: ' .. tostring(r), 'erro')
    elseif type(r) == 'table' then
      if r.msg then setMensagem(r.msg, r.tipo) end
      local alvo = (cel and cel.estaAberto()) and cel or pc
      alvo.mostrarResultado(r)
      if item.depois then item.depois(r) end
      salvarConfig()
    end
  end
end

------------------------------------------------------------------------
-- Relógio e simulação
------------------------------------------------------------------------
local function processarSessaoMinuto(c)
  if ctx.pulando then
    -- pulando o expediente: exaustão e bloqueio de evento não interrompem o pulo (a energia fica no mínimo, 1)
    if c.atributos.energia < 1 then c.atributos.energia = 1 end
    c.bloqueio_ate = 0
  end
  local r = Tr.minuto(c, ctx.hud.sessao)
  for _, ev in ipairs(r.eventos) do toast('Trabalho', ev, Tema.cor.amarelo) end
  if r.tarefa and not ctx.hud.tarefa and not ctx.pulando then
    ctx.hud.tarefa = { t = r.tarefa, pos = 1, inicio_ms = getGameTimer() }
  end
  if r.parar then pausarSessao(r.parar) end
end

local function aplicarTickCelular(c, r)
  if not r then return end
  for _, item in ipairs(r.comida or {}) do
    if item.vida then
      local v = getCharHealth(PLAYER_PED)
      if v < 100 then setCharHealth(PLAYER_PED, math.min(100, v + item.vida)) end
    end
  end
  if r.corrida then corridaPendente = r.corrida end
  if r.ligar_chefe then
    local ch = CL.ligacaoChefe(c)
    if ch then iniciarLigacao(ch, false) end
  end
end

local function atualizarRelogio()
  local c = cfg.carreira
  local h, m = getTimeOfDay()
  if ultimaHora >= 0 and h < ultimaHora then
    for _, ev in ipairs(S.novoDia(c)) do toast('Novo dia', ev, Tema.cor.destaque2) end
    salvarConfig()
  end
  ultimaHora = h
  S.atualizarRelogio(c, h, m)
  local alvo = c.agora
  if ultimoAgora < 0 then ultimoAgora = alvo end
  local passos = math.min(alvo - ultimoAgora, 1440)
  local info = { aberto = cel.estaAberto(), carregando = estado ~= 'livre' or ctx.inst ~= nil, dormindo = ctx.dormindo }
  for i = 1, passos do
    c.agora = alvo - passos + i
    local emSessao = estado == 'sessao' and ctx.hud.sessao ~= nil
    if emSessao then processarSessaoMinuto(c) end
    aplicarTickCelular(c, S.tickMinuto(c, emSessao, nil, info))
    if c.agora % 60 == 0 then
      local txt, subiu = B.atualizarNivel(c, carteira())
      if txt then toast('Ipê Bank', txt, subiu and Tema.cor.amarelo or Tema.cor.vermelho) end
    end
  end
  c.agora = alvo
  ultimoAgora = alvo
  ctx.dormindo = nil
  minutosSemSalvar = minutosSemSalvar + math.max(0, passos)
  if minutosSemSalvar >= 30 then salvarConfig() end
end

local function processarDinheiroENotificacoes()
  local c = cfg.carreira
  -- pagamentos da carreira: conta (padrão) ou carteira
  local v = C.pegarPagamento(c)
  if v ~= 0 then
    if c.banco.salario_na_conta and v > 0 then c.banco.saldo = c.banco.saldo + v
    else givePlayerMoney(PLAYER_HANDLE, v) end
  end
  local d = B.pegarDeltaCarteira(c)
  if d ~= 0 then givePlayerMoney(PLAYER_HANDLE, d) end

  local tocar = false
  for _, n in ipairs(E.pegarNotificacoes(c)) do
    CL.notificar(c, 'email', 'E-mail: ' .. (n.de or ''), n.assunto)
    local ch = CL.talvezLigar(c, n)
    if ch then iniciarLigacao(ch, false) end
  end
  for _, n in ipairs(CL.pegarNotificacoes(c)) do
    toast(n.titulo, n.texto, Tema.cor.destaque2)
    ultimaNotif = { titulo = n.titulo, texto = n.texto, t = os.clock() }
    tocar = true
  end
  if tocar then
    tocarSom()
    salvarConfig()   -- notificações marcam mudanças importantes (ex.: etapas de pedidos)
  end

  -- telefone tocando
  local ch = c._chamada
  if ch and ch.estado == 'tocando' then
    local agora = getGameTimer()
    if agora - ch.inicio_ms > TOQUE_MAX_MS then
      if ch.tipo == 'recrutador' then
        CL.zap(c, ch.nome, 'Te liguei agora há pouco! Mandei a proposta por e-mail, dá uma olhada.')
      end
      encerrarLigacao('perdida')
      toast('Ligação perdida', ch.nome, Tema.cor.vermelho)
    elseif agora - ultimoToque > TOQUE_MS then
      ultimoToque = agora
      toast('Ligação: ' .. ch.nome, 'Aperte ' .. string.char(cfg.tecla_celular) .. ' para atender', Tema.cor.verde)
      tocarSom()
    end
  end

  local agora = getGameTimer()
  local lista = ctx.hud.toasts
  for i = #lista, 1, -1 do
    if agora >= lista[i].ate then table.remove(lista, i) end
  end
  ctx.hud.agora_ms = agora
end

local function alternarCelular()
  print('[dev_remoto] celular: ' .. (cel.estaAberto() and 'fechar' or 'abrir'))
  if cel.estaAberto() then
    local ch = cfg.carreira._chamada
    if ch and ch.estado == 'ativa' then encerrarLigacao('atendida') end
    cel.fechar()
  else
    setMensagem(nil)
    cel.abrir()
  end
end

local function letraPressionada()
  for k = VK_A, VK_Z do
    if isKeyJustPressed(k) then return string.char(k) end
  end
end

local function processarTarefa()
  local tf = ctx.hud.tarefa
  local t = tf.t
  local decorrido = getGameTimer() - tf.inicio_ms
  local frac = 1 - decorrido / t.tempo_ms
  if frac <= 0 then finalizarTarefa(false, 0) return end
  if t.sequencia == '' then
    if isKeyJustPressed(VK_Y) then finalizarTarefa(true, frac) end
    return
  end
  local letra = letraPressionada()
  if letra then
    if letra == t.sequencia:sub(tf.pos, tf.pos) then
      tf.pos = tf.pos + 1
      if tf.pos > #t.sequencia then finalizarTarefa(true, frac) end
    elseif letra ~= 'C' and letra ~= 'Y' then
      tf.inicio_ms = tf.inicio_ms - 700 -- errou: perde tempo
    end
  end
end

------------------------------------------------------------------------
-- Casa (porta), entregas da DevShop e notebook montado
------------------------------------------------------------------------
local interacaoOcupada = false   -- algo mais perto (caixa/notebook) já está usando o Y neste frame
local entrega          -- entrega em andamento: { pedido, car, ped, blip, etapa, t0 }
local caixas = {}      -- [pedidoId] = objeto da caixa na porta
local notebookObj      -- objeto do notebook montado

local function distJogador(x, y, z)
  local px, py, pz = getCharCoordinates(PLAYER_PED)
  return getDistanceBetweenCoords3d(px, py, pz, x, y, z)
end

local function carregarModelos(lista)
  for _, m in ipairs(lista) do
    if not modeloExiste(m) then return false end
  end
  for _, m in ipairs(lista) do requestModel(m) end
  loadAllModelsNow()
  for _ = 1, 300 do
    local ok = true
    for _, m in ipairs(lista) do if not hasModelLoaded(m) then ok = false end end
    if ok then return true end
    wait(0)
  end
  return false
end

-- Porta de entrega: a do imóvel onde você mora agora (se vendeu/alugou Dillimore) ou a porta marcada com DEVPORTA.
function enderecoEntrega()
  local okm, im = pcall(function() return ctx.IM.moradia(cfg.carreira) end)
  if okm and im then return { x = im.ex, y = im.ey, z = im.ez, heading = im.ea or 0 } end
  return cfg.endereco
end

-- Onde as caixas ficam: na porta (se marcada) ou ao lado da estação de trabalho.
local function localEntrega()
  local porta = enderecoEntrega()
  if porta then
    return { x = porta.x, y = porta.y, z = porta.z, interior = 0, heading = porta.heading }
  end
  local est = cfg.estacao
  if est then
    local x, y = offsetMundo(est, -1.2, 0.8)
    return { x = x, y = y, z = est.z, interior = est.interior, heading = est.heading }
  end
end

local function encerrarEntrega(deixarCaixa)
  local e = entrega
  if not e then return end
  entrega = nil
  if deixarCaixa then LV.marcarNaPorta(cfg.carreira, e.pedido) end
  salvarConfig()
  if e.blip then pcall(removeBlip, e.blip) end
  if e.ped and doesCharExist(e.ped) then markCharAsNoLongerNeeded(e.ped) end
  if e.car and doesVehicleExist(e.car) then markCarAsNoLongerNeeded(e.car) end
end

local function iniciarEntrega(pd)
  local porta = enderecoEntrega()
  local modeloVeic = pd.veiculo == 'van' and cfg.entrega.van or cfg.entrega.moto
  if not carregarModelos({ modeloVeic, cfg.entrega.entregador }) then return end
  -- ponto de partida: nó de rua a ~150 m da porta
  local ang = math.random() * 2 * math.pi
  local nx, ny, nz = getClosestCarNode(porta.x + math.cos(ang) * 150, porta.y + math.sin(ang) * 150, porta.z)
  local car = createCar(modeloVeic, nx, ny, nz + 0.5)
  local ped = createCharInsideCar(car, 4, cfg.entrega.entregador)   -- 4 = civil masculino
  markModelAsNoLongerNeeded(modeloVeic)
  markModelAsNoLongerNeeded(cfg.entrega.entregador)
  pd.npc = true
  local cx, cy, cz = getClosestCarNode(porta.x, porta.y, porta.z)  -- estaciona na rua mais próxima da porta
  taskCarDriveToCoord(ped, car, cx, cy, cz, 14.0, 0, 0, 2)
  entrega = { pedido = pd.id, car = car, ped = ped, blip = addBlipForChar(ped), etapa = 'dirigindo',
    t0 = getGameTimer(), rua = { x = cx, y = cy, z = cz } }
  toast('DevShop', 'O entregador está chegando! (veja o ícone no mapa)', Tema.cor.destaque2)
  salvarConfig()
  print('[dev_remoto] entrega: entregador criado para o pedido #' .. pd.id)
end

local function atualizarEntrega()
  local e = entrega
  local porta = enderecoEntrega()
  if not e or not porta then return end
  if not doesCharExist(e.ped) or not doesVehicleExist(e.car) or isCharDead(e.ped) then
    encerrarEntrega(true)
    return
  end
  local agora = getGameTimer()
  local dt = agora - e.t0
  local px, py, pz = getCharCoordinates(e.ped)
  if distJogador(porta.x, porta.y, porta.z) > 400 then encerrarEntrega(true) return end   -- você saiu de perto
  if e.etapa == 'dirigindo' then
    local cx, cy, cz = getCarCoordinates(e.car)
    if getDistanceBetweenCoords3d(cx, cy, cz, e.rua.x, e.rua.y, e.rua.z) < 10 or dt > 90000 then
      taskLeaveCar(e.ped, e.car)
      e.etapa, e.t0 = 'descendo', agora
    end
  elseif e.etapa == 'descendo' then
    if not isCharInAnyCar(e.ped) or dt > 5000 then
      taskGoStraightToCoord(e.ped, porta.x, porta.y, porta.z, 4, 25000)   -- 4 = andando
      e.etapa, e.t0 = 'andando', agora
    end
  elseif e.etapa == 'andando' then
    if getDistanceBetweenCoords3d(px, py, pz, porta.x, porta.y, porta.z) < 1.6 or dt > 30000 then
      LV.marcarNaPorta(cfg.carreira, e.pedido)
      taskEnterCarAsDriver(e.ped, e.car, 15000)
      e.etapa, e.t0 = 'voltando', agora
    end
  elseif e.etapa == 'voltando' then
    if isCharInCar(e.ped, e.car) or dt > 16000 then
      taskCarDriveWander(e.ped, e.car, 20.0, 0)
      e.etapa, e.t0 = 'indo', agora
    end
  elseif e.etapa == 'indo' then
    if dt > 15000 then encerrarEntrega(false) end
  end
end

local function atualizarCaixas()
  local c = cfg.carreira
  local loc = localEntrega()
  local naPorta = LV.pedidosNaPorta(c)
  local perto = loc and getActiveInterior() == loc.interior and distJogador(loc.x, loc.y, loc.z) < 120
  local ativos = {}
  for i, pd in ipairs(naPorta) do
    ativos[pd.id] = true
    local modeloCaixa = pd.caixa or cfg.entrega.caixa
    if perto and not (caixas[pd.id] and doesObjectExist(caixas[pd.id])) and carregarModelos({ modeloCaixa }) then
      local ang = (i - 1) * 0.9
      local obj = createObject(modeloCaixa, loc.x + math.cos(ang) * 0.5, loc.y + math.sin(ang) * 0.5, loc.z - 1.0)
      linkObjectToInterior(obj, loc.interior)
      freezeObjectPosition(obj, true)
      caixas[pd.id] = obj
    end
  end
  -- remove caixas retiradas ou fora de alcance
  for id, obj in pairs(caixas) do
    if not ativos[id] or not perto then
      if doesObjectExist(obj) then deleteObject(obj) end
      caixas[id] = nil
    end
  end
  -- pegar a caixa
  if perto and estado == 'livre' and isCharOnFoot(PLAYER_PED) and not cel.estaAberto() then
    for id, obj in pairs(caixas) do
      local ok, ox, oy, oz = getObjectCoordinates(obj)
      if ok and distJogador(ox, oy, oz + 1.0) < 1.8 then
        interacaoOcupada = true
        printStringNow('Aperte ~y~Y~w~ para pegar a encomenda', 100)
        if isKeyJustPressed(VK_Y) then
          local okR, msg = LV.retirar(c, id)
          if okR then
            deleteObject(obj)
            caixas[id] = nil
            toast('DevShop', msg, Tema.cor.verde)
            salvarConfig()
          end
        end
        break
      end
    end
  end
end

local function removerNotebookObj()
  if notebookObj and doesObjectExist(notebookObj) then deleteObject(notebookObj) end
  notebookObj = nil
end

local function atualizarNotebook()
  local nb = cfg.carreira.loja.notebook
  if not nb then removerNotebookObj() return end
  local perto = getActiveInterior() == nb.interior and distJogador(nb.x, nb.y, nb.z) < 100
  if perto and not (notebookObj and doesObjectExist(notebookObj)) and carregarModelos({ cfg.notebook_modelo }) then
    local x, y = offsetMundo(nb, 0.55, 0)
    notebookObj = createObject(cfg.notebook_modelo, x, y, nb.z - 1.0)
    setObjectHeading(notebookObj, nb.heading + 180.0)
    linkObjectToInterior(notebookObj, nb.interior)
    freezeObjectPosition(notebookObj, true)
    setObjectCollision(notebookObj, false)
  elseif not perto then
    removerNotebookObj()
  end
  if perto and estado == 'livre' and isCharOnFoot(PLAYER_PED) and not cel.estaAberto()
      and distJogador(nb.x, nb.y, nb.z) < 1.3 then
    interacaoOcupada = true
    printStringNow('Aperte ~y~Y~w~ para usar o notebook', 100)
    if isKeyJustPressed(VK_Y) then sentarNotebook() end
  end
end

colocarNotebook = function()
  if estado ~= 'livre' or not isCharOnFoot(PLAYER_PED) then return { msg = 'Fique a pé para montar o notebook.', tipo = 'erro' } end
  local x, y, z = getCharCoordinates(PLAYER_PED)
  local ok, msg = LV.colocarNotebook(cfg.carreira, x, y, z, getCharHeading(PLAYER_PED), getActiveInterior())
  return { msg = msg, tipo = ok and 'ok' or 'erro' }
end

-- Recolhe o MacBook montado, de qualquer distância (pelo celular/PC).
guardarNotebook = function()
  local nb = cfg.carreira.loja.notebook
  if not nb then return { msg = 'Nenhum notebook montado.', tipo = 'erro' } end
  removerNotebookObj()
  local ok, msg = LV.guardarNotebook(cfg.carreira)
  local x, y = offsetMundo(nb, 0.55, 0)
  pcall(limparOrfaos, { { modelo = cfg.notebook_modelo, x = x, y = y, z = nb.z - 1.0 } })
  return { msg = msg, tipo = ok and 'ok' or 'erro' }
end

-- Recolhe o MacBook de onde estiver e monta de novo onde você está agora.
trazerNotebook = function()
  if not cfg.carreira.loja.notebook then return { msg = 'Nenhum notebook montado.', tipo = 'erro' } end
  if estado ~= 'livre' or not isCharOnFoot(PLAYER_PED) then
    return { msg = 'Fique a pé para montar o notebook aqui.', tipo = 'erro' }
  end
  guardarNotebook()
  local r = colocarNotebook()
  if r.tipo == 'ok' then r.msg = 'MacBook movido para onde você está.' end
  return r
end

local function atualizarCasaEEntregas()
  interacaoOcupada = false
  if entrega then
    atualizarEntrega()
  elseif enderecoEntrega() and getActiveInterior() == 0 then
    local pd = LV.proximoACaminho(cfg.carreira)
    local porta = enderecoEntrega()
    if pd and distJogador(porta.x, porta.y, porta.z) < 250 then iniciarEntrega(pd) end
  end
  atualizarCaixas()
  atualizarNotebook()
end

------------------------------------------------------------------------
-- Garagem: carros do jogador no mundo (aparecem perto, somem longe, posição salva, ícone no mapa)
------------------------------------------------------------------------
local carrosVivos = {}      -- [idDoCarro] = handle do veículo
local carrosBlips = {}      -- [idDoCarro] = { blip, vivo = bool }
local carroDoJogador        -- id do carro em que o jogador está agora
local carroAtualH           -- handle do carro em que o jogador está agora (nil se a pé)
local diagCarros = 0        -- quantas passadas de diagnóstico ainda serão registradas no log
local ultimoCarros = 0
local DIST_APARECER, DIST_SUMIR = 120.0, 260.0

local function removerBlipCarro(id)
  local b = carrosBlips[id]
  if b and b.blip then pcall(removeBlip, b.blip) end
  carrosBlips[id] = nil
end

-- Ícone do carro no mapa: vermelho, por coordenada (não preso ao veículo) e SÓ quando você está longe do carro.
-- Entrar e sair do carro não cria nem remove ícone: criar/remover o ícone a cada entrada e saída causava a queda
-- de FPS acumulada (o teste de 2026-12-02 sem o ícone ficou estável em 33 ms por quadro).
local BLIP_PERTO, BLIP_LONGE = 8.0, 16.0   -- só some quando você está praticamente ao lado do carro
local function atualizarBlipCarro(car, vivo)
  if cfg.blip_carro == false or ctx.semBlips then removerBlipCarro(car.id) return end
  local h = carrosVivos[car.id]
  if vivo and carroAtualH and h == carroAtualH then removerBlipCarro(car.id) return end   -- dentro do carro: sem ícone
  local x, y, z
  if vivo and h and doesVehicleExist(h) then x, y, z = getCarCoordinates(h)
  elseif car.pos then x, y, z = car.pos.x, car.pos.y, car.pos.z or 20.0 end
  if not x then removerBlipCarro(car.id) return end
  local px, py = getCharCoordinates(PLAYER_PED)
  local d2 = (x - px) ^ 2 + (y - py) ^ 2
  if d2 < BLIP_PERTO ^ 2 then removerBlipCarro(car.id) return end        -- perto: sem ícone
  local b = carrosBlips[car.id]
  if d2 < BLIP_LONGE ^ 2 and not (b and (b.x - x) ^ 2 + (b.y - y) ^ 2 > 625) then return end   -- faixa de histerese: mantém, a menos que o ícone esteja em lugar errado
  if b and (b.x - x) ^ 2 + (b.y - y) ^ 2 < 100 then return end            -- já marcado no lugar certo
  removerBlipCarro(car.id)
  local ok, blip = pcall(addBlipForCoord, x, y, z)
  if ok and blip then
    pcall(changeBlipColour, blip, 0)      -- índice 0 = vermelho (o valor RGBA 0xE02424FF era ignorado e o ícone saía amarelo)
    pcall(changeBlipScale, blip, 3)                             -- vermelho (os postos usam ícone próprio)
    pcall(setBlipAsShortRange, blip, false)
    carrosBlips[car.id] = { blip = blip, x = x, y = y }
  end
end

local function criarVeiculoCarro(car)
  if not carregarModelos({ car.modelo }) then return nil end
  if not car.registrado then customPlateForNextCar(car.modelo, car.placa) end   -- placa personalizada só nos carros comprados
  local p = car.pos
  print(string.format("[dev_remoto] criando carro modelo %d (%s)", car.modelo, tostring(car.nome)))
  if ctx_diag then ctx_diag.registrar(string.format('criando carro modelo %d (%s)', car.modelo, tostring(car.nome))) end
  ctx.trace_ate = getGameTimer() + 10000
  ctx.t('createCar: antes')
  local pz0 = p.z
  if p.chao or not pz0 then
    -- retirada na loja: a loja tem vários andares, então não dá para usar o chão do centro dela (era o teto).
    -- Usa a rua (nó de tráfego) mais próxima da entrada e grava o ponto definitivo no carro.
    local _, _, pzJ = getCharCoordinates(PLAYER_PED)
    local okN, nx, ny, nz = pcall(getClosestCarNode, p.x, p.y, pzJ)
    if okN and nx then
      car.pos = { x = nx, y = ny, z = nz, h = p.h or 0.0, interior = 0 }
    else
      local okz, zc = pcall(getGroundZFor3dCoord, p.x, p.y, pzJ + 5.0)
      car.pos = { x = p.x, y = p.y, z = (okz and zc and zc > -50) and zc or pzJ, h = p.h or 0.0, interior = 0 }
    end
    p = car.pos
    pz0 = p.z
    if ctx_diag then ctx_diag.registrar(string.format('carro de retirada posicionado na rua em (%.0f,%.0f,%.0f)', p.x, p.y, p.z)) end
  end
  if (p.interior or 0) == 0 and not p.chao then
    -- posição dentro de uma estrutura (ex.: o carro foi estacionado "dentro" da garagem da casa): com teto por cima,
    -- o carro nascia preso na construção e a física o empurrava para o telhado. Leva para a rua mais próxima.
    local okT, zt = pcall(getGroundZFor3dCoord, p.x, p.y, pz0 + 10.0)
    if okT and zt and zt > -50 and zt - pz0 > 2.0 then
      local okN, nx, ny, nz = pcall(getClosestCarNode, p.x, p.y, pz0)
      if okN and nx then
        if ctx_diag then ctx_diag.registrar(string.format('carro %s estava sob um teto (z=%.1f, teto=%.1f) em (%.0f,%.0f); movido para a rua em (%.0f,%.0f)', tostring(car.nome), pz0, zt, p.x, p.y, nx, ny)) end
        car.pos = { x = nx, y = ny, z = nz, h = p.h or 0.0, interior = 0 }
        p = car.pos
        pz0 = p.z
      end
    end
  end
  local h = createCar(car.modelo, p.x, p.y, pz0 + 0.6)
  ctx.t('createCar: depois')
  setCarHeading(h, p.h or 0.0)
  changeCarColour(h, car.cor1 or 0, car.cor2 or 0)
  setCarHealth(h, math.max(250, math.floor((car.estado or 100) * 10)))
  if not car.registrado then markModelAsNoLongerNeeded(car.modelo) end
  -- proteção de nascimento: carro congelado e à prova de fogo/colisão até o chão carregar (evitava cair, ficar em
  -- cima da garagem e pegar fogo logo depois de carregar o save)
  pcall(freezeCarPosition, h, true)
  pcall(setCarProofs, h, true, true, true, true, true)
  ctx.protecao = ctx.protecao or {}
  ctx.protecao[car.id] = { h = h, t0 = getGameTimer() }
  ctx.nasceu = ctx.nasceu or {}
  ctx.nasceu[car.id] = getGameTimer()
  carrosVivos[car.id] = h
  atualizarBlipCarro(car, true)
  return h
end

local function salvarPosCarro(car, h)
  local x, y, z = getCarCoordinates(h)
  car.pos = { x = x, y = y, z = z, h = getCarHeading(h), interior = 0 }
end

local function removerVeiculoCarro(car)
  local h = carrosVivos[car.id]
  if h and doesVehicleExist(h) then
    salvarPosCarro(car, h)
    deleteCar(h)
  end
  carrosVivos[car.id] = nil
  atualizarBlipCarro(car, false)
end

local function gerenciarCarros()
  local c = cfg.carreira
  local px, py, pz = getCharCoordinates(PLAYER_PED)
  local emCarro = isCharInAnyCar(PLAYER_PED) and getCarCharIsUsing(PLAYER_PED) or nil
  carroAtualH = emCarro
  local novoDoJogador
  if diagCarros > 0 then
    diagCarros = diagCarros - 1
    print(string.format('[dev_remoto] garagem: tick (dentro do carro %s, %d carro(s) na garagem)', tostring(emCarro), #CR.ativos(c)))
  end
  -- aviso: o V HUD congela o jogo ao dirigir perto do cruzamento da Ammu-Nation de Blueberry (testado em 2026-12-03)
  do
    local pertoBB = emCarro and ((px - 245.0) ^ 2 + (py + 78.0) ^ 2 < 300.0 ^ 2)
    if pertoBB and not ctx.avisouBB then
      ctx.avisouBB = true
      toast('Zona instável', 'Blueberry (Ammu-Nation): o V HUD trava o jogo aqui. Salve antes ou desvie do cruzamento.', Tema.cor.vermelho)
      if ctx_diag then ctx_diag.registrar('aviso: perto da zona de travamento do V HUD (Blueberry)') end
    elseif not pertoBB then
      ctx.avisouBB = false
    end
  end
  -- fiscalização de trânsito (radar, blitz): vale para qualquer carro que o jogador dirija
  if emCarro then
    local okF, errF = pcall(function()
      local carroG
      for _, car in ipairs(CR.ativos(c)) do if carrosVivos[car.id] == emCarro then carroG = car end end
      local r = Doc.fiscalizar(c, { vel = getCarSpeed(emCarro) * 3.6, carro = carroG, segundos = 1,
        radar_perto = ctx.radares and ctx.radares.perto(px, py) or false })
      if r then
        local m = r.multa
        toast(r.tipo:find('^radar') and 'RADAR!' or 'BLITZ!', string.format('%s: $%s%s. Veja em Meu Carro > Multas.', m.desc,
          U.dinheiro(m.valor), m.pts > 0 and (' e ' .. m.pts .. ' pontos') or ''), Tema.cor.vermelho)
        if r.suspensa then toast('CNH suspensa', 'Seu direito de dirigir foi suspenso.', Tema.cor.vermelho) end
        if r.apreender and carroG then
          Doc.apreender(c, carroG)
          toast('Carro apreendido', 'O ' .. carroG.nome .. ' foi levado ao pátio. Libere em Meu Carro > Impostos.', Tema.cor.vermelho)
        end
        tocarSom()
        salvarConfig()
      end
    end)
    if not okF and not ctx.fiscErroVisto then
      ctx.fiscErroVisto = true
      print('[dev_remoto] ERRO na fiscalização (o mod continua): ' .. tostring(errF))
    end
  end
  for _, cg in ipairs(CR.processarEntregas(c)) do
    toast('Entrega', 'O caminhão com o seu ' .. cg.nome .. ' chegou ao endereço combinado.', Tema.cor.verde)
    salvarConfig()
  end
  for _, car in ipairs(CR.ativos(c)) do
    local h = carrosVivos[car.id]
    local pr = ctx.protecao and ctx.protecao[car.id]
    if pr then
      local ms = getGameTimer() - pr.t0
      if not doesVehicleExist(pr.h) then
        ctx.protecao[car.id] = nil
      elseif ms > 3000 then
        local cx, cy, cz = getCarCoordinates(pr.h)
        local okz, gz = pcall(getGroundZFor3dCoord, cx, cy, cz + 3.0)
        if (okz and gz and gz > -50) or ms > 12000 then     -- chão carregado (ou esperou demais): solta o carro
          pcall(freezeCarPosition, pr.h, false)
          if ms > 8000 then pcall(setCarProofs, pr.h, false, false, false, false, false) end
          if ms > 8000 or not (okz and gz and gz > -50) then ctx.protecao[car.id] = nil end
        end
      end
    end
    if car.entrega and car.entrega.estado == 'no_local' then
      pcall(ctx.entrega.tick, car, px, py)          -- caminhão cegonha: aparece quando você chega perto
      atualizarBlipCarro(car, false)
    elseif car.apreendido then
      if h and doesVehicleExist(h) then
        if emCarro == h then pcall(taskLeaveCar, PLAYER_PED, h) else removerVeiculoCarro(car) end
      end
      removerBlipCarro(car.id)
    elseif h then
      local existe = doesVehicleExist(h)
      ctx.recriou = ctx.recriou or {}
      local recriar = false
      local recemNasceu = ctx.nasceu and ctx.nasceu[car.id] and getGameTimer() - ctx.nasceu[car.id] < 15000 and (ctx.realocou or {})[car.id] ~= 2
      if not existe and car.pos and not recemNasceu and (car.registrado or (ctx.recriou[car.id] or 0) < 3) then
        recriar = true
        ctx.recriou[car.id] = (ctx.recriou[car.id] or 0) + 1
        if ctx_diag then ctx_diag.registrar(string.format('carro %s sumiu do mundo sem ser destruído (tentativa %d); será recriado em (%.0f,%.0f)',
          tostring(car.nome), ctx.recriou[car.id], car.pos.x, car.pos.y)) end
      end
      if recriar then
        -- carro registrado era um carro "solto" do jogo: o jogo o apagou ao longe (não foi destruído).
        -- Volta a ser criado por nós, na última posição conhecida, quando você chegar perto.
        carrosVivos[car.id] = nil
        atualizarBlipCarro(car, false)
        print('[dev_remoto] carro registrado saiu do mundo; será recriado na última posição: ' .. car.nome)
      elseif (not existe or isCarDead(h)) and ctx.nasceu and ctx.nasceu[car.id] and getGameTimer() - ctx.nasceu[car.id] < 15000
          and (ctx.realocou or {})[car.id] ~= 2 and car.pos then
        -- morreu logo depois de nascer: o jogo (garagem/obra) destruiu o carro naquele ponto. Não é perda total:
        -- leva o carro para a rua mais próxima e recria
        ctx.realocou = ctx.realocou or {}
        ctx.realocou[car.id] = (ctx.realocou[car.id] or 0) + 1
        local px0, py0, pz0 = car.pos.x, car.pos.y, car.pos.z or 20.0
        if existe then pcall(deleteCar, h) end
        carrosVivos[car.id] = nil
        local okN, nx, ny, nz = pcall(getClosestCarNode, px0, py0, pz0)
        if okN and nx then car.pos = { x = nx, y = ny, z = nz, h = car.pos.h or 0.0, interior = 0 } end
        ctx.nasceu[car.id] = nil
        if ctx_diag then ctx_diag.registrar(string.format('carro %s destruído logo ao nascer em (%.0f,%.0f); movido para a rua em (%.0f,%.0f)',
          tostring(car.nome), px0, py0, car.pos.x, car.pos.y)) end
        toast('Garagem', 'O carro estava em um local que o jogo bloqueia (garagem). Ele foi levado para a rua mais próxima.', Tema.cor.amarelo)
        salvarConfig()
      elseif (not existe or isCarDead(h)) and (CR.POR_ID[car.tipo] or {}).reboque and car.pos then
        -- carreta destruída (ex.: encostou na água): não é perda total, volta a nascer na última posição segura
        if existe then pcall(deleteCar, h) end
        carrosVivos[car.id] = nil
        removerBlipCarro(car.id)
        toast('Carreta', 'A carreta foi recuperada na última posição.', Tema.cor.amarelo)
      elseif not existe or isCarDead(h) then
        -- destruído: perda total (com seguro, indenização)
        carrosVivos[car.id] = nil
        removerBlipCarro(car.id)
        local txt = CR.perdaTotal(c, car.id)
        if txt then toast('Perda total', txt, Tema.cor.vermelho); salvarConfig() end
      else
        car.estado = math.max(0, math.min(100, getCarHealth(h) / 10))
        if emCarro == h then
          novoDoJogador = car.id
          local dkm = getCarSpeed(h) / 1000.0                     -- ~1 s por chamada; velocidade em m/s
          car.km = (car.km or 0) + dkm
          local defC = CR.POR_ID[car.tipo]
          local antes = car.combustivel or 0
          local vel = getCarSpeed(h)
          local acel = math.max(0, vel - (ctx.velAnt and ctx.velAnt[car.id] or vel))      -- m/s ganhos em ~1 s
          ctx.velAnt = ctx.velAnt or {}
          ctx.velAnt[car.id] = vel
          F.consumir(car, defC, dkm, vel, acel)
          if F.vazio(car, defC) then
            if isCarEngineOn(h) then
              switchCarEngine(h, false)
              toast('Sem combustível', 'O motor apagou. Chame ajuda ou empurre até um posto.', Tema.cor.vermelho)
            end
          elseif antes > F.AVISO_PCT and (car.combustivel or 0) <= F.AVISO_PCT and not F.eletrico(defC) then
            toast('Combustível baixo', string.format('Reserva: %.0f km de autonomia. Procure um posto.', F.autonomia(car, defC)), Tema.cor.amarelo)
          end
          ctx.hudComb = F.eletrico(defC) and nil or { pct = car.combustivel or 0, aut = F.autonomia(car, defC), nome = car.nome }
          salvarPosCarro(car, h)
          if carrosBlips[car.id] then removerBlipCarro(car.id) end
        else
          atualizarBlipCarro(car, true)      -- carro parado, fora de você: ícone no mapa
          local cx, cy = getCarCoordinates(h)
          -- todo carro vivo lembra onde está (a bolinha do mapa e o recriar usavam a última posição em que você dirigiu, ex.: em casa)
          if getCarSpeed(h) < 40 then
            local _, _, cz = getCarCoordinates(h)
            car.pos = { x = cx, y = cy, z = cz, h = getCarHeading(h), interior = 0 }
          end
          if (cx - px) ^ 2 + (cy - py) ^ 2 < 64 then ctx.trace_ate = math.max(ctx.trace_ate or 0, getGameTimer() + 3000) end   -- diagnóstico: rastro ao chegar perto do carro (porta abrindo)
          if (cx - px) ^ 2 + (cy - py) ^ 2 > DIST_SUMIR ^ 2 then removerVeiculoCarro(car) end
        end
      end
    elseif car.pos and getActiveInterior() == 0 then
      atualizarBlipCarro(car, false)
      if (car.pos.x - px) ^ 2 + (car.pos.y - py) ^ 2 < DIST_APARECER ^ 2 then criarVeiculoCarro(car) end
    end
  end
  if not novoDoJogador then ctx.hudComb = nil end
  ctx.carroGaragemAtual = novoDoJogador
  if carroDoJogador and not novoDoJogador then salvarConfig() end   -- acabou de sair do carro: grava onde ficou
  carroDoJogador = novoDoJogador
  CR.limparPerdidos(c)
end

local function limparCarrosDoMundo()
  for id, h in pairs(carrosVivos) do
    if doesVehicleExist(h) then deleteCar(h) end
  end
  for id in pairs(carrosBlips) do removerBlipCarro(id) end
  carrosVivos = {}
end

-- Frete: caminhão cegonha (Packer) com o carro em cima. Você descarrega perto dele apertando H.
function montarEntrega()
  ctx.entrega = { caminhoes = {} }
  function ctx.pintarAgora(id, cor)
    local ok, msg, car = CR.pintar(cfg.carreira, id, cor, carteira())
    if ok and car then
      local h = carrosVivos[id]
      if h and doesVehicleExist(h) then pcall(changeCarColour, h, car.cor1, car.cor2) end
      salvarConfig()
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end
  local CEG = { modelo = 443, ox = 0.0, oy = -1.0, oz = 1.9 }        -- posição do carro na carroceria (ajustável)
  local function removerCaminhao(id)
    local reg = ctx.entrega.caminhoes[id]
    if not reg then return end
    if reg.carro and doesVehicleExist(reg.carro) then deleteCar(reg.carro) end
    if reg.ped and doesCharExist(reg.ped) then pcall(deleteChar, reg.ped) end
    if reg.truck and doesVehicleExist(reg.truck) then deleteCar(reg.truck) end
    ctx.entrega.caminhoes[id] = nil
  end
  function ctx.entrega.tick(car, px, py)
    local e = car.entrega
    local reg = ctx.entrega.caminhoes[car.id]
    local d = e.dest
    local d2 = (d.x - px) ^ 2 + (d.y - py) ^ 2
    if reg then
      if not doesVehicleExist(reg.truck) or d2 > 500 ^ 2 then removerCaminhao(car.id) return end
      if reg.estado == 'vindo' then
        local tx, ty, tz = getCarCoordinates(reg.truck)
        local dt = getGameTimer() - reg.t0
        if getDistanceBetweenCoords3d(tx, ty, tz, reg.rua.x, reg.rua.y, reg.rua.z) < 12 or dt > 150000 then
          if dt > 150000 then pcall(setCarCoordinates, reg.truck, reg.rua.x, reg.rua.y, reg.rua.z + 1.0) end   -- travou no trânsito: chega assim mesmo
          reg.estado = 'parado'
          pcall(freezeCarPosition, reg.truck, true)
          if reg.ped and doesCharExist(reg.ped) then
            pcall(taskLeaveCar, reg.ped, reg.truck)
            pcall(markCharAsNoLongerNeeded, reg.ped)
          end
          toast('Entrega', 'O caminhão cegonha chegou! Vá até ele e aperte H para descarregar.', Tema.cor.verde)
          if ctx_diag then ctx_diag.registrar('caminhão cegonha chegou ao destino') end
        end
      end
      return
    end
    if d2 > 400 ^ 2 or getActiveInterior() ~= 0 then return end
    local ENTREGADOR = cfg.entrega.entregador
    if not carregarModelos({ CEG.modelo, car.modelo, ENTREGADOR }) then return end
    -- o caminhão parte de uma rua a ~180 m do destino e DIRIGE até lá (não surge no destino)
    local ang = math.random() * 2 * math.pi
    local dz = d.z or 20.0
    local okN, nx, ny, nz = pcall(getClosestCarNode, d.x + math.cos(ang) * 180, d.y + math.sin(ang) * 180, dz)
    if not okN or not nx then nx, ny, nz = d.x + math.cos(ang) * 180, d.y + math.sin(ang) * 180, dz end
    local okR, rx, ry, rz = pcall(getClosestCarNode, d.x, d.y, dz)         -- onde ele estaciona: a rua mais próxima
    if not okR or not rx then rx, ry, rz = d.x, d.y, dz end
    local truck = createCar(CEG.modelo, nx, ny, nz + 1.0)
    setCarHeading(truck, math.deg(math.atan2(-(rx - nx), ry - ny)))
    pcall(lockCarDoors, truck, 2)
    local ped = createCharInsideCar(truck, 4, ENTREGADOR)
    pcall(taskCarDriveToCoord, ped, truck, rx, ry, rz, 14.0, 0, 0, 2)
    local carro = createCar(car.modelo, nx, ny, nz + 4.0)
    changeCarColour(carro, car.cor1 or 0, car.cor2 or 0)
    local okA, errA = pcall(attachCarToCar, carro, truck, CEG.ox, CEG.oy, CEG.oz, 0.0, 0.0, 0.0)
    if not okA then
      pcall(freezeCarPosition, carro, true)
      pcall(setCarCoordinates, carro, nx, ny, nz + 1.0 + CEG.oz)
    end
    pcall(lockCarDoors, carro, 2)
    markModelAsNoLongerNeeded(CEG.modelo)
    markModelAsNoLongerNeeded(ENTREGADOR)
    if not car.registrado then markModelAsNoLongerNeeded(car.modelo) end
    ctx.entrega.caminhoes[car.id] = { truck = truck, carro = carro, car = car, ped = ped, estado = 'vindo', t0 = getGameTimer(), rua = { x = rx, y = ry, z = rz } }
    toast('Entrega', 'O caminhão cegonha com o seu ' .. car.nome .. ' está chegando!', Tema.cor.destaque2)
    if ctx_diag then ctx_diag.registrar(string.format('caminhão cegonha saiu de (%.0f,%.0f) para (%.0f,%.0f) (anexar=%s %s)', nx, ny, rx, ry, tostring(okA), okA and '' or tostring(errA))) end
  end
  function ctx.entrega.quadro()
    if next(ctx.entrega.caminhoes) == nil then return end
    if isCharInAnyCar(PLAYER_PED) then return end
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    for id, reg in pairs(ctx.entrega.caminhoes) do
      if reg.estado == 'parado' and doesVehicleExist(reg.truck) then
        local tx, ty, tz = getCarCoordinates(reg.truck)
        if (tx - px) ^ 2 + (ty - py) ^ 2 < 196 then
          printStringNow('~w~Aperte ~y~H~w~ para descarregar o carro', 120)
          if isKeyJustPressed(0x48) then
            local car = reg.car
            local th = math.rad(getCarHeading(reg.truck))
            local x, y = tx + math.sin(th) * 10.0, ty - math.cos(th) * 10.0
            local okz, zc = pcall(getGroundZFor3dCoord, x, y, tz + 5.0)
            if reg.carro and doesVehicleExist(reg.carro) then deleteCar(reg.carro) end
            car.pos = { x = x, y = y, z = (okz and zc and zc > -50) and zc or tz, h = math.deg(th), interior = 0 }
            CR.descarregado(car)
            criarVeiculoCarro(car)
            pcall(markCarAsNoLongerNeeded, reg.truck)
            ctx.entrega.caminhoes[id] = nil
            salvarConfig()
            toast('Entrega', 'Carro descarregado. Boa viagem!', Tema.cor.verde)
          end
        end
      end
    end
  end


end

-- Compra pelo PC/celular: retirada na loja ou frete até a estação de trabalho / onde você está.
comprarCarroOnline = function(tipoId, loja, pagamento, opcoes, modo, destino)
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local entrega = { modo = modo }
    if modo == 'frete' then
      if destino == 'estacao' then
        local est = cfg.estacao
        if not est then return { msg = 'Você ainda não montou a estação de trabalho. Escolha "Onde estou".', tipo = 'erro' } end
        if (est.interior or 0) ~= 0 then return { msg = 'A estação fica dentro de um interior: o caminhão não chega lá. Escolha "Onde estou" (na rua).', tipo = 'erro' } end
        entrega.dest = { x = est.x + 6.0, y = est.y + 6.0, z = est.z, h = est.heading or 0.0 }
      else
        if getActiveInterior() ~= 0 then return { msg = 'Saia do interior: o caminhão precisa de espaço na rua.', tipo = 'erro' } end
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local hd = math.rad(getCharHeading(PLAYER_PED))
        entrega.dest = { x = px - math.sin(hd) * 10.0, y = py + math.cos(hd) * 10.0, z = pz, h = getCharHeading(PLAYER_PED) }
      end
    end
    local ok, msg, car = CR.comprarOnline(c, tipoId, loja, pagamento, opcoes, carteira(), entrega)
    if ok then salvarConfig(); toast('Concessionária online', msg, Tema.cor.verde) end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end

-- Entrega o carro recém-comprado na frente do jogador (loja) e já cria o veículo.
comprarCarro = function(tipoId, loja, pagamento, opcoes)
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local ok, msg, car = CR.comprar(c, tipoId, loja, pagamento, opcoes, carteira())
    if ok and car then
      local px, py, pz = getCharCoordinates(PLAYER_PED)
      local h = math.rad(getCharHeading(PLAYER_PED))
      local x, y = px - math.sin(h) * 6.0, py + math.cos(h) * 6.0
      local z = getGroundZFor3dCoord(x, y, pz + 20.0)
      if not z or z <= -50 then z = pz end
      car.pos = { x = x, y = y, z = z, h = (math.deg(h) + 90) % 360, interior = 0 }
      criarVeiculoCarro(car)
      salvarConfig()
      toast('Concessionária', msg .. ' Seu carro está na sua frente.', Tema.cor.verde)
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end

-- Libera o carro do pátio (depois de pagar) e o entrega na frente do jogador.
liberarCarro = function(id, meio)
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local car = CR.achar(c, id)
    if not car then return { msg = 'Carro não encontrado.', tipo = 'erro' } end
    local ok, msg = Doc.liberar(c, car, carteira(), meio)
    if ok then
      local px, py, pz = getCharCoordinates(PLAYER_PED)
      local h = math.rad(getCharHeading(PLAYER_PED))
      local x, y = px - math.sin(h) * 6.0, py + math.cos(h) * 6.0
      local z = getGroundZFor3dCoord(x, y, pz + 20.0)
      if not z or z <= -50 then z = pz end
      car.pos = { x = x, y = y, z = z, h = (math.deg(h) + 90) % 360, interior = 0 }
      criarVeiculoCarro(car)
      salvarConfig()
      toast('Pátio', msg, Tema.cor.verde)
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end

-- Registra o carro em que o jogador está (qualquer carro do jogo ou de mod) na garagem.
registrarCarro = function()
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local dentro = isCharInAnyCar(PLAYER_PED)
    local sentado = isCharSittingInAnyCar(PLAYER_PED)
    local h = (dentro or sentado) and getCarCharIsUsing(PLAYER_PED) or nil
    print(string.format('[dev_remoto] registrar carro: dentro=%s sentado=%s handle=%s', tostring(dentro), tostring(sentado), tostring(h)))
    if not h or h == 0 or not doesVehicleExist(h) then
      return { msg = 'Entre no carro que quer registrar (como motorista) e tente de novo.', tipo = 'erro' }
    end
    for _, v in pairs(carrosVivos) do
      if v == h then return { msg = 'Este carro já está registrado.', tipo = 'erro' } end
    end
    local x, y, z = getCarCoordinates(h)
    local cor1, cor2 = getCarColours(h)
    local estado = math.max(1, math.min(100, getCarHealth(h) / 10))
    local ok, msg, car = CR.registrar(c, getCarModel(h), estado, cor1, cor2,
      { x = x, y = y, z = z, h = getCarHeading(h), interior = 0 }, carteira())
    if ok and car then
      carrosVivos[car.id] = h          -- passa a ser acompanhado como um carro da garagem (posição, perda total)
      carroAtualH = h                  -- o jogador está dentro dele: ícone de mapa só quando ele sair
      diagCarros = 12
      print('[dev_remoto] registrar: carro ' .. car.id .. ' entrou na garagem (handle ' .. tostring(h) .. ')')
      salvarConfig()
      print('[dev_remoto] registrar: configuração salva')
      toast('Garagem', msg, Tema.cor.verde)
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end

localizarCarro = function(id)
  fila[#fila + 1] = { fn = function()
    local car = CR.achar(cfg.carreira, id)
    if not car or not car.pos and not carrosVivos[id] then return { msg = 'Posição do carro desconhecida.', tipo = 'erro' } end
    local x, y, z
    if carrosVivos[id] and doesVehicleExist(carrosVivos[id]) then x, y, z = getCarCoordinates(carrosVivos[id])
    else x, y, z = car.pos.x, car.pos.y, car.pos.z end
    -- o marcador amarelo "Destination" do GPS ficava por cima do ícone vermelho do carro: agora só o ícone vermelho
    removeWaypoint()
    pcall(atualizarBlipCarro, car, carrosVivos[id] ~= nil)
    return { msg = string.format('%s está marcado em vermelho no mapa (%.0f m daqui).', car.nome, distanciaAte(x, y, z)), tipo = 'ok' }
  end }
end

venderCarro = function(id)
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local car = CR.achar(c, id)
    if not car then return { msg = 'Carro não encontrado.', tipo = 'erro' } end
    local ok, msg = CR.vender(c, id)
    if ok then
      local h = carrosVivos[id]
      if h and doesVehicleExist(h) then deleteCar(h) end
      carrosVivos[id] = nil
      removerBlipCarro(id)
      salvarConfig()
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end

------------------------------------------------------------------------
-- Faxina de órfãos: o GTA salva no save os objetos criados por script e os recria ao carregar.
-- Essas cópias não são do mod (não respondem) e ficam por cima das nossas. Apagamos cópias do mesmo
-- modelo encostadas (< 0,5 m) nas posições onde o mod coloca objetos.
------------------------------------------------------------------------
local function posicoesEsperadas()
  local lista = {}
  local est = cfg.estacao
  if est then
    for _, def in ipairs(defsEstacao()) do
      local x, y = offsetMundo(est, def.frente or 0, def.direita or 0)
      lista[#lista + 1] = { modelo = def.modelo, x = x, y = y, z = est.z + (def.z or 0) }
    end
    -- cópias antigas do save de QUALQUER mesa/notebook possível (ex.: mesa velha depois de trocar para a mesa lisa)
    for _, def in ipairs(cfg.objetos) do
      local x, y = offsetMundo(est, def.frente or 0, def.direita or 0)
      lista[#lista + 1] = { modelo = def.modelo, x = x, y = y, z = est.z + (def.z or 0) }
    end
    local m, n = cfg.setup_mesa, cfg.notebook_gamer_mesa
    local mx, my = offsetMundo(est, m.frente, m.direita)
    lista[#lista + 1] = { modelo = m.modelo, x = mx, y = my, z = est.z + m.z }
    local nx, ny = offsetMundo(est, n.frente, n.direita)
    for _, modelo in ipairs({ 19901, 19902 }) do
      lista[#lista + 1] = { modelo = modelo, x = nx, y = ny, z = est.z + n.z }
    end
  end
  local nb = cfg.carreira.loja.notebook
  if nb then
    local x, y = offsetMundo(nb, 0.55, 0)
    lista[#lista + 1] = { modelo = cfg.notebook_modelo, x = x, y = y, z = nb.z - 1.0 }
  end
  local loc = localEntrega()
  if loc then
    for _, m in ipairs({ cfg.entrega.caixa, 19903 }) do
      lista[#lista + 1] = { modelo = m, x = loc.x, y = loc.y, z = loc.z - 1.0, raio = 1.2 }
    end
  end
  return lista
end

local function nossos()
  local r = {}
  for _, o in ipairs(objetosCriados) do r[o] = true end
  if notebookObj then r[notebookObj] = true end
  for _, o in pairs(caixas) do r[o] = true end
  return r
end

-- Apaga órfãos. Com 'todasPosicoes', considera também posições antigas passadas (ex.: ao remover o PC).
function limparOrfaos(extras)
  local esperadas = posicoesEsperadas()
  for _, e in ipairs(extras or {}) do esperadas[#esperadas + 1] = e end
  if #esperadas == 0 then return 0 end
  local meus = nossos()
  local apagados = 0
  for _, obj in ipairs(getAllObjects()) do
    if not meus[obj] and doesObjectExist(obj) then
      local modelo = getObjectModel(obj)
      for _, e in ipairs(esperadas) do
        if e.modelo == modelo then
          local ok, ox, oy, oz = getObjectCoordinates(obj)
          if ok and getDistanceBetweenCoords3d(ox, oy, oz, e.x, e.y, e.z) < (e.raio or 0.5) then
            deleteObject(obj)
            apagados = apagados + 1
            break
          end
        end
      end
    end
  end
  if apagados > 0 then print('[dev_remoto] faxina: ' .. apagados .. ' objeto(s) órfão(s) do save removido(s)') end
  return apagados
end

------------------------------------------------------------------------
-- Menu de Teste (cheat DEVTESTE)
------------------------------------------------------------------------
local menuTeste

function definirEstacaoAqui()
  if not isCharOnFoot(PLAYER_PED) then return false, 'Saia do veículo primeiro.' end
  local x, y, z = getCharCoordinates(PLAYER_PED)
  cfg.estacao = { x = x, y = y, z = z, heading = getCharHeading(PLAYER_PED), interior = getActiveInterior(),
    imovel = ctx and ctx.imovelDentro and ctx.imovelDentro.id or nil }
  salvarConfig()
  criarObjetos()
  print(string.format('[dev_remoto] Estação: %.3f %.3f %.3f heading %.1f interior %d',
    x, y, z, cfg.estacao.heading, cfg.estacao.interior))
  return true, 'PC (estação) colocado aqui, de frente para onde você olha.'
end

function removerEstacao()
  if not cfg.estacao then return false, 'Não há PC (estação) montado.' end
  local antigas = posicoesEsperadas()
  removerObjetos()
  cfg.estacao = nil
  limparOrfaos(antigas)
  salvarConfig()
  return true, 'PC (estação) removido. Use "Colocar PC aqui" ou DEVAQUI para montar de novo.'
end

local function avancarHoras(horas)
  local h, m = getTimeOfDay()
  local nova = h + horas
  if nova >= 24 then
    -- passa pela meia-noite em dois passos para o mod registrar a virada do dia
    setTimeOfDay(23, 59)
    wait(100)
    nova = nova - 24
  end
  setTimeOfDay(nova, m)
end

-- avança o relógio do jogo em `minutos` (passando pela meia-noite em dois passos, para o mod registrar a virada do dia)
function avancarMinutos(minutos)
  local h, m = getTimeOfDay()
  local total = h * 60 + m + math.floor(minutos)
  if total >= 1440 then
    setTimeOfDay(23, 59)
    wait(100)
    total = total - 1440
  end
  setTimeOfDay(math.floor(total / 60) % 24, total % 60)
end

local function criarAcoesTeste()
  local function acao(fn)
    return function()
      fila[#fila + 1] = { fn = function()
        local ok, msg = fn()
        salvarConfig()
        return { msg = msg or 'Feito.', tipo = ok == false and 'erro' or 'ok' }
      end }
    end
  end
  local c = function() return cfg.carreira end
  return {
    dinheiro_carteira = acao(function() givePlayerMoney(PLAYER_HANDLE, 10000) return true, '+$10.000 no bolso.' end),
    dinheiro_conta = acao(function() c().banco.saldo = c().banco.saldo + 50000 return true, '+$50.000 na conta.' end),
    status_cheio = acao(function()
      setCharHealth(PLAYER_PED, 100)
      c().atributos.energia = 100
      c().celular.bateria = 100
      return true, 'Vida, energia e bateria cheias.'
    end),
    banco_nivel = acao(function()
      local i = B.indiceNivel(c().banco.nivel)
      local prox = B.niveis[math.min(#B.niveis, i + 1)]
      c().banco.saldo = math.max(c().banco.saldo, prox.patrimonio + 1000)
      B.atualizarNivel(c(), carteira())
      return true, 'Conta agora: ' .. B.nivelDef(c()).nome
    end),
    avancar_1h = acao(function() avancarHoras(1) return true, 'Relógio +1 hora.' end),
    avancar_6h = acao(function() avancarHoras(6) return true, 'Relógio +6 horas.' end),
    proximo_dia = acao(function()
      setTimeOfDay(23, 59)
      wait(100)
      setTimeOfDay(8, 0)
      return true, 'Novo dia, 08:00.'
    end),
    pedido_teste = acao(function()
      local cc = c()
      cc.banco.saldo = cc.banco.saldo + 100
      LV.garantirEstoque(cc)
      local ok, msg = LV.comprar(cc, 'cafe', 'pix', nil, carteira())
      if not ok then return false, msg end
      local pd = cc.loja.pedidos[1]
      pd.separar, pd.saida = cc.agora, cc.agora
      pd.status = 'a_caminho'
      pd.limite = cc.agora + 120
      return true, enderecoEntrega() and 'Pedido saiu para entrega: chegue perto da porta.' or 'Pedido a caminho (sem porta: cai ao lado da estação em 2h).'
    end),
    entregar_agora = acao(function()
      local n = 0
      for _, pd in ipairs(c().loja.pedidos) do
        if pd.status ~= 'retirado' and pd.status ~= 'na_porta' then
          LV.marcarNaPorta(c(), pd.id)
          n = n + 1
        end
      end
      return true, n .. ' pedido(s) entregue(s) na porta.'
    end),
    dar_notebook = acao(function()
      local l = c().loja
      l.testado = true
      l.inventario.notebook = (l.inventario.notebook or 0) + 1
      return true, 'Notebook Dev no inventário.'
    end),
    dar_gamer = acao(function()
      c().loja.testado = true
      c().upgrades.notebook = true
      c().upgrades.mesa_lisa = true
      local ok, msg = LV.trocarSetup(c(), 'gamer')
      criarObjetos()
      return true, 'Notebook Gamer e mesa comprados. ' .. (ok and msg or 'Escolha em DevShop > Setup.')
    end),
    setup_pc = acao(function()
      local ok, msg = LV.trocarSetup(c(), 'pc')
      criarObjetos()
      return ok, msg
    end),
    setup_gamer = acao(function()
      c().upgrades.notebook = true
      c().upgrades.mesa_lisa = true
      local ok, msg = LV.trocarSetup(c(), 'gamer')
      criarObjetos()
      return ok, msg
    end),
    setup_mac = acao(function()
      c().upgrades.mesa_lisa = true
      if (c().loja.inventario.notebook or 0) < 1 and LV.setupAtual(c()) ~= 'macbook' then
        c().loja.inventario.notebook = 1
      end
      local ok, msg = LV.trocarSetup(c(), 'macbook')
      criarObjetos()
      return ok, msg
    end),
    colocar_notebook = function() fila[#fila + 1] = { fn = colocarNotebook } end,
    guardar_notebook = acao(function()
      if not c().loja.notebook then return false, 'Nenhum MacBook montado.' end
      local nb = c().loja.notebook
      removerNotebookObj()
      local ok, msg = LV.guardarNotebook(c())
      local x, y = offsetMundo(nb, 0.55, 0)
      limparOrfaos({ { modelo = cfg.notebook_modelo, x = x, y = y, z = nb.z - 1.0 } })
      return ok, msg .. ' (guardado pelo menu, de onde você estiver)'
    end),
    contratar = acao(function()
      local cc = c()
      C.contratar(cc, P.montarProposta(math.random, 'local', C.nivelProfissional(cc)))
      return true, 'Contratado na ' .. cc.emprego.empresa
    end),
    mais_mes = acao(function()
      c().exp = c().exp + D.minutos_por_mes
      local ev = {}
      C.verificarMarcos(c(), ev)
      return true, '+1 mês. ' .. table.concat(ev, ' ')
    end),
    virar_pleno = acao(function()
      c().exp = math.max(c().exp, 6 * D.minutos_por_mes)
      local ev = {}
      C.verificarMarcos(c(), ev)
      return true, 'Agora: ' .. C.nomeNivel(C.nivelProfissional(c()))
    end),
    virar_senior = acao(function()
      c().exp = math.max(c().exp, 18 * D.minutos_por_mes)
      local ev = {}
      C.verificarMarcos(c(), ev)
      return true, 'Agora: ' .. C.nomeNivel(C.nivelProfissional(c()))
    end),
    oferta_agora = acao(function()
      c().proxima_oferta = c().agora
      return true, 'Uma proposta (ou golpe) chega no próximo minuto de jogo.'
    end),
    ligacao = acao(function()
      if c()._chamada then return false, 'Já tem uma ligação em andamento.' end
      iniciarLigacao({ tipo = 'mae', nome = 'Mãe' }, false)
      return true, 'Celular tocando: aperte P para atender.'
    end),
    remover_pc = acao(function() return removerEstacao() end),
    colocar_pc = acao(function() return definirEstacaoAqui() end),
    ir_otto = acao(function()
      local l = CR.catalogo.concessionarias.ottos
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = l.x, y = l.y, z = nil, interior = 0 })
      return true, "No Otto's Autos."
    end),
    ir_wang = acao(function()
      local l = CR.catalogo.concessionarias.wang
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = l.x, y = l.y, z = nil, interior = 0 })
      return true, 'Na Wang Cars.'
    end),
    ir_blueberry = acao(function()   -- ponto onde o jogo travou duas vezes (rua principal de Blueberry)
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = 232.0, y = -75.0, z = nil, interior = 0 })
      return true, 'Em Blueberry, ao norte do ponto do travamento.'
    end),
    ir_vegas = acao(function()
      local l = CR.catalogo.concessionarias.vegas
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = l.x, y = l.y, z = nil, interior = 0 })
      return true, 'No Vegas Car Show.'
    end),
    ir_estacao = acao(function()
      local est = cfg.estacao
      if not est then return false, 'Estação não definida (use DEVAQUI).' end
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = est.x, y = est.y, z = est.z, interior = est.interior, exato = true })
      return true, 'Na estação.'
    end),
    ir_porta = acao(function()
      local p = enderecoEntrega()
      if not p then return false, 'Porta não marcada (use DEVPORTA).' end
      if menuTeste then menuTeste.fechar() end
      teletransportar({ x = p.x, y = p.y, z = p.z, interior = 0, exato = true })
      return true, 'Na porta de casa.'
    end),
  }
end

------------------------------------------------------------------------
-- Cheats
------------------------------------------------------------------------
local function processarCheats()
  local cheatCasa = (testCheat(CHEAT_CASA_JUNIPER) and 'J') or (testCheat(CHEAT_CASA_PALISADES) and 'P') or nil
  if not cheatCasa and testCheat(CHEAT_POSICIONAR) then
    local ok, msg = definirEstacaoAqui()
    printStringNow(ok and '~g~Estacao de trabalho criada aqui' or ('~r~' .. U.ascii(msg)), 3000)
  elseif testCheat(CHEAT_TESTE) then
    menuTeste.alternar()
  elseif cheatCasa then
    local palisades = cheatCasa == 'P'
    if getActiveInterior() ~= 0 or not isCharOnFoot(PLAYER_PED) then
      printStringNow('~r~Fique a pe, do lado de fora, de frente para a porta da casa', 3500)
      return
    end
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local h = getCharHeading(PLAYER_PED)
    local def = ctx.IM.novaCasaExtra(cfg.carreira, x, y, z, h, palisades and 'Palisades' or 'Juniper Hollow', 'San Fierro')
    if def then
      salvarConfig()
      print(string.format('[dev_remoto] Casa extra %s: %.3f %.3f %.3f heading %.1f (%s)', def.id, x, y, z, h, def.bairro))
      printStringNow('~g~Casa de alto padrao marcada: ' .. U.ascii(def.nome), 4000)
    else
      printStringNow('~r~Nao foi possivel criar a casa', 3000)
    end
  elseif testCheat('DEVFAZENDA') then
    if getActiveInterior() ~= 0 or not isCharOnFoot(PLAYER_PED) then
      printStringNow('~r~Fique a pe, do lado de fora, de frente para a porta da fazenda', 3500)
      return
    end
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local def = ctx.IM.ajustarFazenda(cfg.carreira, x, y, z, getCharHeading(PLAYER_PED))
    if def then
      salvarConfig()
      print(string.format('[dev_remoto] Porta de %s ajustada: %.3f %.3f %.3f', def.id, x, y, z))
      printStringNow('~g~Porta ajustada: ' .. U.ascii(def.nome), 4000)
    else
      printStringNow('~r~Nenhuma fazenda a menos de 150 m', 3000)
    end
  elseif testCheat('DEVRANCHO') then
    -- visita os ranchos do pack Bootz (um por vez) para escolher quais ficam
    local R = { { -690, 960, 'Bone County norte (1)' }, { -790, 1109, 'Bone County norte (2)' }, { 3, -28, 'Blueberry' }, { -206, 20, 'Blueberry oeste' },
                { 1950, 212, 'Red County leste' }, { 1050, -325, 'Dillimore leste' }, { -1393, -893, 'Flint County' } }
    ctx.ranchoIdx = ((ctx.ranchoIdx or 0) % #R) + 1
    local r = R[ctx.ranchoIdx]
    local alvo = isCharInAnyCar(PLAYER_PED) and storeCarCharIsInNoSave(PLAYER_PED) or nil
    if alvo then warpCharFromCarToCoord(PLAYER_PED, r[1], r[2], 0) end
    requestCollision(r[1], r[2]); loadScene(r[1], r[2], 50.0); wait(600)
    local ok, gz = pcall(getGroundZFor3dCoord, r[1], r[2], 300.0)
    setCharCoordinates(PLAYER_PED, r[1], r[2], (ok and gz and gz > -50) and gz + 1.0 or 60.0)
    printStringNow('~g~Rancho ' .. ctx.ranchoIdx .. '/' .. #R .. ': ' .. r[3] .. '~n~~w~Digite DEVRANCHO para o proximo', 5000)
  elseif testCheat(CHEAT_CASA_REMOVER) then
    local ok, msg = ctx.IM.removerUltimaExtra(cfg.carreira)
    if ok then salvarConfig() end
    printStringNow((ok and '~g~' or '~r~') .. U.ascii(msg), 3500)
  elseif testCheat(CHEAT_PORTA) then
    if getActiveInterior() ~= 0 or not isCharOnFoot(PLAYER_PED) then
      printStringNow('~r~Fique a pe, do lado de fora da porta', 3000)
      return
    end
    local x, y, z = getCharCoordinates(PLAYER_PED)
    cfg.endereco = { x = x, y = y, z = z, heading = getCharHeading(PLAYER_PED) }
    salvarConfig()
    printStringNow('~g~Porta de casa marcada: entregas chegam aqui', 3000)
    print(string.format('[dev_remoto] Porta: %.3f %.3f %.3f', x, y, z))
  elseif testCheat('DEVREBOQUE') then
    if ctx.reboqueMundo then ctx.reboqueMundo.criar() end
  elseif testCheat('DEVCARRETA') then
    if ctx.reboqueMundo then ctx.reboqueMundo.criar(607) end
  elseif testCheat(CHEAT_RECARREGAR) then
    local carreira = cfg.carreira
    cfg = carregarConfig()
    cfg.carreira = carreira
    criarObjetos()
    printStringNow('~g~Config do Dev Remoto recarregada', 2000)
  end
end


-- Velocímetro e marcha: dados lidos aqui (loop principal) e só desenhados pela interface.
local function atualizarInstrumentos()
  if not isCharInAnyCar(PLAYER_PED) then ctx.inst = nil return end
  local h = getCarCharIsUsing(PLAYER_PED)
  if not h or h == 0 or not doesVehicleExist(h) then ctx.inst = nil return end
  local vel = getCarSpeed(h) * 3.6
  local marcha = 'N'
  if vel > 1.0 then
    marcha = '1'
    local okm, g = pcall(function() return memory.getint8(getCarPointer(h) + 0x49) end)
    if okm and g and g >= 1 and g <= 6 then marcha = tostring(g) end
    local okv, vx, vy = pcall(getCarSpeedVector, h)
    if okv and vx then
      local rad = math.rad(getCarHeading(h))
      local frente = vx * -math.sin(rad) + vy * math.cos(rad)
      if frente < -0.5 then marcha = 'R' end
    end
  end
  ctx.inst = { vel = vel, marcha = marcha }
end

------------------------------------------------------------------------
-- Postos de gasolina
------------------------------------------------------------------------
local postoBlip = nil            -- { id, blip }: só o posto mais próximo aparece no minimapa
local postosTodos = {}            -- no mapa grande (pausa) aparecem todos
local BLIP_POSTO = 55             -- radar_light/impound/runway: o ícone de bomba vem do modloader/Icone Posto
local function novoBlipPosto(p)
  local ok, b = pcall(addSpriteBlipForCoord, p.x, p.y, p.z, BLIP_POSTO)
  if ok and b then pcall(setBlipAsShortRange, b, false) return b end
end
local function limparBlipsPostos()
  if postoBlip then pcall(removeBlip, postoBlip.blip); postoBlip = nil end
  for _, b in ipairs(postosTodos) do pcall(removeBlip, b) end
  postosTodos = {}
end
local function atualizarBlipsPostos()
  if cfg.postos_no_mapa == false then
    if postoBlip or #postosTodos > 0 then limparBlipsPostos() end
    return
  end
  -- Mapa grande (pausa): todos os postos. A pausa congela o script, então os ícones são criados já no ESC.
  local agora = getGameTimer()
  if ctx.tEsc and agora - ctx.tEsc > 600 and not isPauseMenuActive() then ctx.tEsc = nil end   -- ESC que não abriu a pausa
  if isPauseMenuActive() or ctx.tEsc then
    if #postosTodos == 0 then
      limparBlipsPostos()
      for _, p in ipairs(F.postos) do postosTodos[#postosTodos + 1] = novoBlipPosto(p) end
    end
    return
  end
  if #postosTodos > 0 then limparBlipsPostos() end
  local px, py = getCharCoordinates(PLAYER_PED)
  local p = getActiveInterior() == 0 and F.postoMaisProximo(px, py, 900) or nil
  if postoBlip and (not p or postoBlip.id ~= p.id) then pcall(removeBlip, postoBlip.blip); postoBlip = nil end
  if p and not postoBlip then
    local b = novoBlipPosto(p)
    if b then postoBlip = { id = p.id, blip = b } end
  end
end

abastecerCarro = function(carId, tipo, modo, meio)
  fila[#fila + 1] = { fn = function()
    local c = cfg.carreira
    local car = CR.achar(c, carId)
    if not car then return { msg = 'Carro não encontrado.', tipo = 'erro' } end
    local ok, msg = F.abastecer(c, car, CR.POR_ID[car.tipo], tipo, modo, carteira(), meio)
    if ok then
      salvarConfig()
      local h = carrosVivos[carId]
      if h and doesVehicleExist(h) and carroAtualH == h then pcall(switchCarEngine, h, true) end   -- tanque cheio: religa o motor
      tocarSom()
    end
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end }
end


------------------------------------------------------------------------
-- Painel de comandos do carro (motor, capô, mala, trava, farol, setas)
------------------------------------------------------------------------
local carroCtl, carroErroVisto
local function criarControleCarro()
  local api = {
    agora = getGameTimer,
    alvo = function()
      if isCharInAnyCar(PLAYER_PED) then return getCarCharIsUsing(PLAYER_PED), true end
      local ok, h = pcall(storeClosestEntities, PLAYER_PED)
      if ok and h and h ~= 0 and doesVehicleExist(h) then
        local px, py, pz = getCharCoordinates(PLAYER_PED)
        local cx, cy, cz = getCarCoordinates(h)
        if getDistanceBetweenCoords3d(px, py, pz, cx, cy, cz) <= 6.0 then return h, false end
      end
      return nil, false
    end,
    existe = function(h) return h ~= nil and doesVehicleExist(h) end,
    modelo = getCarModel,
    motorLigado = isCarEngineOn,
    ligarMotor = function(h, v) switchCarEngine(h, v) end,
    travar = function(h, v) lockCarDoors(h, v and 2 or 1) end,
    porta = function(h, id, aberta)
      if aberta then openCarDoor(h, id) else openCarDoorABit(h, id, 0.0) end
    end,
    luzes = function(h, modo) forceCarLights(h, modo) end,
    offset = getOffsetFromCarInWorldCoords,
    dimensoes = function(m)
      local ok, a, b, c, d, e, f = pcall(getModelDimensions, m)
      if ok and a then return a, b, c, d, e, f end
      return nil
    end,
    corona = function(x, y, z, r, g, b) drawCorona(x, y, z, 0.28, 0, 0, r, g, b) end,
    som = function() tocarSom() end,
    semCombustivel = function(h)
      for id, vh in pairs(carrosVivos) do
        if vh == h then
          local car = CR.achar(cfg.carreira, id)
          return car ~= nil and F.vazio(car, CR.POR_ID[car.tipo])
        end
      end
      return false
    end,
  }
  carroCtl = CCtl.novo(api)
  return carroCtl
end

local function atualizarControleCarro()
  if not carroCtl then return end
  local okq, errq = pcall(carroCtl.quadro)
  if not okq and not carroErroVisto then
    carroErroVisto = true
    print('[dev_remoto] ERRO no painel do carro (o mod continua): ' .. tostring(errq))
  end
  if isKeyJustPressed(cfg.tecla_painel_carro or 0x4C) then
    local ok3, e3 = pcall(carroCtl.alternar)
    if not ok3 then print('[dev_remoto] ERRO ao abrir o painel do carro: ' .. tostring(e3)) end
  end
  if carroCtl.aberto then
    if cel.estaAberto() or isPauseMenuActive() then carroCtl.fechar(); return end
    for n = 1, 8 do
      if isKeyJustPressed(0x30 + n) then
        local ok2, e2 = pcall(carroCtl.tecla, n)
        if not ok2 then print('[dev_remoto] ERRO no comando do carro ' .. n .. ': ' .. tostring(e2)) end
      end
    end
  end
end

------------------------------------------------------------------------
-- Loop principal
-- (global de propósito: a função main já está no limite de 60 upvalues)
function limparBlipsAntigos()
    local base, achados, removidos = 0xBA86F0, 0, 0
    for i = 0, 174 do
      local e = base + i * 40
      local flags = memory.getuint8(e + 37)
      if flags % 4 >= 2 then                                   -- bit 1 = em uso
        local ent, spr = memory.getuint32(e + 4), memory.getuint8(e + 36)
        local x, y = memory.getfloat(e + 8), memory.getfloat(e + 12)
        local cont = memory.getuint16(e + 20)
        achados = achados + 1
        local tipo = memory.getuint8(e + 38)
        ctx_diag.registrar(string.format('blip #%d: sprite=%d ent=%d tipo=%d pos=(%.0f,%.0f) cor=%08X', i, spr, ent, tipo, x, y, memory.getuint32(e)))
        if spr == 0 and ent == 0 and math.abs(x) < 3100 and math.abs(y) < 3100 then
          local ok = pcall(removeBlip, cont * 65536 + i)
          if ok then removidos = removidos + 1 end
        end
      end
    end
    ctx_diag.registrar(string.format('limpeza de ícones: %d em uso, %d de coordenada removidos', achados, removidos))
end

------------------------------------------------------------------------
function main()
  while not isPlayerPlaying(PLAYER_HANDLE) do wait(100) end
  math.randomseed(os.time())

  ctx_diag = require 'devremoto.diagnostico'
  ctx_diag.iniciar(getWorkingDirectory() .. '/dev_remoto.log')
  pcall(ctx_diag.aparar)
  cfg = carregarConfig()
  if cfg.blip_carro == false then cfg.blip_carro = true end   -- era uma chave de teste (2026-12-02)
  if cfg.tecla_painel_carro == 0x4B then cfg.tecla_painel_carro = 0x4C end   -- K era atalho do RZL-Trainer (teleportava para outro carro)
  salvarConfig()
  criarContexto()
  montarEntrega()
  -- teste de travamento (VHud): com o arquivo config/sem_blips.txt o mod não cria ícones nem rota de GPS, e limpa a rota gravada no save
  ctx.semBlips = doesFileExist(getWorkingDirectory() .. '/config/sem_blips.txt')
  if ctx.semBlips then pcall(removeWaypoint) end
  ctx.diag = ctx_diag
  ctx.t = function(msg)       -- rastro: só grava nas janelas de diagnóstico (entrar no carro / criar carro)
    ctx.passo = msg
    if (ctx.trace_ate or 0) > getGameTimer() then ctx_diag.trace(string.format('%d  %s', getGameTimer(), msg)) end
  end
  ctx.teclaCelularNome = string.char(cfg.tecla_celular)
  imgui.OnInitialize(function()
    print('[dev_remoto] mimgui inicializando: aplicando tema')
    Tema.aplicar()
    print('[dev_remoto] mimgui inicializado')
  end)
  -- Inicializa o mimgui logo ao carregar (janela vazia por alguns frames). Nos testes, quando o celular
  -- era a primeira janela da sessão a inicializar o mimgui, o jogo fechava; abrindo o PC antes, não.
  local framesInit = 0
  imgui.OnFrame(function() framesInit = framesInit + 1 return framesInit <= 3 end, function() end).HideCursor = true
  pc = PcUI.criar(ctx)
  cel = CelUI.criar(ctx)
  ctx.teste = criarAcoesTeste()
  menuTeste = TesteUI.criar(ctx)
  conc = ConcUI.criar(ctx)
  posto = PostoUI.criar(ctx)
  Hud.criar(ctx)
  ctx.carroCtl = criarControleCarro()
  ctx.teclaPainelNome = string.char(cfg.tecla_painel_carro or 0x4C)
  PainelCarroUI.criar(ctx)
  InstrUI.criar(ctx)
  ctx.imoveisMundo = require('devremoto.imoveis_mundo').criar(ctx)
  ctx.radares = require('devremoto.radares_mundo').criar(ctx)
  ctx.salvar = salvarConfig
  ctx.namoroMundo = require('devremoto.namoro_mundo').criar(ctx)
  ctx.atividadesMundo = require('devremoto.atividades_mundo').criar(ctx)
  ctx.reboqueMundo = require('devremoto.reboque_mundo').criar(ctx)
  ctx.avancarMinutos = avancarMinutos
  if cfg.esconder_dinheiro_hud then definirHudDinheiro(true) end
  pcall(limparOrfaos)
  -- Remove ícones de coordenada "sem sprite" (setas amarelas "Destination") que versões antigas do mod deixaram
  -- no mapa e que ficaram gravados no save. Lê a tabela de blips do jogo (CRadar::ms_RadarTrace, 175 x 40 bytes).
  pcall(limparBlipsAntigos)
  local okObj, errObj = pcall(criarObjetos)
  if not okObj then print('[dev_remoto] ERRO ao criar os móveis (o mod continua): ' .. tostring(errObj)) end
  print('[dev_remoto] v0.4.0 carregado. Estação definida: ' .. tostring(cfg.estacao ~= nil))

  -- Cada frame roda protegido: um erro inesperado (ex.: personagem ainda carregando) vai para o log
  -- e o mod continua funcionando, em vez de o script morrer.
  local errosVistos = {}
  local diagFeito = false
  local function quadro()
    -- O identificador do jogador pode mudar (ex.: Limit Adjuster recria o pool de peds): renova a cada frame.
    local okPed, ped = getPlayerChar(PLAYER_HANDLE)
    if okPed and ped then PLAYER_PED = ped end
    if not diagFeito then
      diagFeito = true
      local rx, ry = getScreenResolution()
      print(string.format('[dev_remoto] diagnóstico: resolução %dx%d, isPlayerPlaying=%s',
        rx, ry, tostring(isPlayerPlaying(PLAYER_HANDLE))))
    end
  executarFila()
  if corridaPendente then
    local cor = corridaPendente
    corridaPendente = nil
    executarCorrida(cor)
  end

  if isPlayerPlaying(PLAYER_HANDLE) then
    do   -- detector de travadas: o intervalo entre dois quadros do mod passou de 300 ms
      local agoraQ = getGameTimer()
      if ctx.ultimoQuadro and agoraQ - ctx.ultimoQuadro > 300 then
        local okq, dq = pcall(function() return tostring(isCharInAnyCar(PLAYER_PED)) end)
        ctx_diag.registrar(string.format('TRAVADA de %d ms (dentro=%s, passo anterior=%s)', agoraQ - ctx.ultimoQuadro, okq and dq or '?', tostring(ctx.passo)))
        ctx_diag.trace(string.format('%d  >>> TRAVADA de %d ms', agoraQ, agoraQ - ctx.ultimoQuadro))
      end
      ctx.ultimoQuadro = agoraQ
    end
    do   -- ao entrar/sair de um carro: registra e liga o rastro passo a passo por 10 s
      local dentroA = isCharInAnyCar(PLAYER_PED)
      if dentroA ~= ctx.dentroAntes then
        ctx.dentroAntes = dentroA
        ctx.trace_ate = getGameTimer() + 10000
        local mod = '-'
        if dentroA then
          local okm, m = pcall(function() return getCarModel(getCarCharIsUsing(PLAYER_PED)) end)
          mod = okm and tostring(m) or '?'
        end
        ctx_diag.registrar((dentroA and 'ENTROU no carro, modelo ' .. mod or 'SAIU do carro'))
        ctx_diag.trace('=== ' .. (dentroA and 'entrou no carro' or 'saiu do carro') .. ' (modelo ' .. mod .. ') ===')
      end
    end
    ctx.t('animCelular')
    atualizarAnimCelular()
    do   -- batimento de diagnóstico: o que o mod estava fazendo e quanta memória o jogo usava antes de um crash
      local agoraD = getGameTimer()
      if agoraD - (ctx.ultimoBatimento or 0) > 15000 then
        ctx.ultimoBatimento = agoraD
        local okD = pcall(function()
          local px, py, pz = getCharCoordinates(PLAYER_PED)
          local m = ctx_diag.memoria()
          local i = ctx.inst
          local okS, usado, limite = pcall(function() local mm = require 'memory'; return mm.getint32(0x8E4CB4, false), mm.getint32(0x8A5A80, false) end)
          ctx_diag.registrar(string.format('ok  pos=(%.0f,%.0f) carro=%s vel=%s estado=%s pausa=%s mem=%s stream=%s',
            px, py, tostring(isCharInAnyCar(PLAYER_PED)), i and string.format('%.0f', i.vel) or '-', tostring(estado),
            tostring(isPauseMenuActive()), m and string.format('RAM %.0f MB / privada %.0f MB', m.ram, m.priv) or 'n/d',
            okS and string.format('%.0f/%.0f MB', usado / 1048576, limite / 1048576) or 'n/d'))
        end)
        if not okD then ctx_diag.registrar('ok  (batimento falhou)') end
      end
    end
    do
      ctx.t('instrumentos')
      local okI, errI = pcall(atualizarInstrumentos)
      if not okI then ctx.inst = nil; if not instrErroVisto then instrErroVisto = true; print('[dev_remoto] ERRO nos instrumentos (o mod continua): ' .. tostring(errI)) end end
    end
    do
      local agoraB = getGameTimer()
      local esc = isKeyJustPressed(0x1B)
      if esc then ctx.tEsc = agoraB end
      if esc or agoraB - (ultimoBlipPosto or 0) > 1500 then
        ultimoBlipPosto = agoraB
        ctx.t('blips postos')
        pcall(atualizarBlipsPostos)
      end
    end
    if ctx.entrega then pcall(ctx.entrega.quadro) end
    ctx.t('relogio')
    atualizarRelogio()
    ctx.t('dinheiro e notificacoes')
    processarDinheiroENotificacoes()
    ctx.t('casa e entregas')
    atualizarCasaEEntregas()
    if ctx.imoveisMundo then
      ctx.t('imoveis')
      local okIm, errIm = pcall(ctx.imoveisMundo.quadro)
      if not okIm and not imoveisErroVisto then imoveisErroVisto = true; print('[dev_remoto] ERRO nos imoveis (o mod continua): ' .. tostring(errIm)) end
    end
    if ctx.namoroMundo then
      local okN, errN = pcall(ctx.namoroMundo.quadro)
      if not okN and not ctx.namoroErroVisto then ctx.namoroErroVisto = true; print('[dev_remoto] ERRO no namoro (o mod continua): ' .. tostring(errN)) end
    end
    if ctx.reboqueMundo then
      local okR, errR = pcall(ctx.reboqueMundo.quadro)
      if not okR and not ctx.reboqueErroVisto then ctx.reboqueErroVisto = true; print('[dev_remoto] ERRO no reboque (o mod continua): ' .. tostring(errR)) end
    end
    if ctx.atividadesMundo then
      local okA, errA = pcall(ctx.atividadesMundo.quadro)
      if not okA and not ctx.lazerErroVisto then ctx.lazerErroVisto = true; print('[dev_remoto] ERRO no lazer (o mod continua): ' .. tostring(errA)) end
    end
    if ctx.radares then
      local okR, errR = pcall(ctx.radares.quadro)
      if not okR and not ctx.radarErroVisto then ctx.radarErroVisto = true; print('[dev_remoto] ERRO nos radares (o mod continua): ' .. tostring(errR)) end
    end
    do
      local agoraC = getGameTimer()
      if agoraC - ultimoCarros > 1000 then
        ultimoCarros = agoraC
        ctx.t('gerenciarCarros')
        local okC, errC = pcall(gerenciarCarros)
        ctx.t('gerenciarCarros fim')
        if not okC and not carrosErroVisto then
          carrosErroVisto = true
          print('[dev_remoto] ERRO na garagem (o mod continua): ' .. tostring(errC))
        end
      end
    end

    if isCharDead(PLAYER_PED) then
      if estado ~= 'livre' then levantar() end
      if cel.estaAberto() then cel.fechar() end
      if cfg.carreira._chamada then encerrarLigacao('perdida') end
    end

    if estado == 'sessao' then
      if not isCharPlayingAnim(PLAYER_PED, postura.trabalhando) then animLoop(postura.trabalhando) end
      if ctx.hud.tarefa then
        processarTarefa()
      else
        if isKeyJustPressed(VK_Y) then pausarSessao() end
        if isKeyJustPressed(VK_C) then tomarCafe() end
        if isKeyJustPressed(0x46) and ctx.hud.sessao == 'emprego' and not ctx.pulando then ctx.pularExpediente() end   -- F
      end

    elseif estado == 'sentado' then
      if ctx.capturando then
        local letra = letraPressionada()
        if letra then table.insert(ctx.teclas, letra) end
      elseif isKeyJustPressed(cfg.tecla_celular) then
        alternarCelular()
      end

    elseif estado == 'livre' and not isPauseMenuActive() then
      if isKeyJustPressed(cfg.tecla_celular) then alternarCelular() end   -- a pé ou no carro
      ctx.t('painel do carro')
      atualizarControleCarro()
      ctx.t('painel do carro fim')

      if not cel.estaAberto() then
        processarCheats()
        local agora = getGameTimer()
        if agora - ultimaChecagem > 1000 then
          ultimaChecagem = agora
          limparOrfaos()
          if not objetosIntactos() then criarObjetos() end
          -- os móveis da estação sumiam (só o visual) depois de ficar longe/carregar o mapa: recria quando você chega perto
          local e2 = cfg.estacao
          if e2 and (e2.interior or 0) == 0 then
            local qx, qy = getCharCoordinates(PLAYER_PED)
            local d2 = (qx - e2.x) ^ 2 + (qy - e2.y) ^ 2
            if d2 < 80 ^ 2 then
              if not ctx.estPerto then ctx.estPerto = true; criarObjetos() end
            elseif d2 > 160 ^ 2 then ctx.estPerto = false end
          end
        end
        local est = cfg.estacao
        if est and getActiveInterior() == est.interior and isCharOnFoot(PLAYER_PED) and estacaoAtiva() then
          local px, py, pz = getCharCoordinates(PLAYER_PED)
          local dist = getDistanceBetweenCoords3d(px, py, pz, est.x, est.y, est.z)
          if dist < DISTANCIA_MARCADOR then drawSphere(est.x, est.y, est.z - 1.0, 0.6) end
          if dist < cfg.raio_interacao and not interacaoOcupada then
            printStringNow('Aperte ~y~Y~w~ para usar o PC', 100)
            if isKeyJustPressed(VK_Y) then sentar() end
          end
        end
        if ctx.imoveisMundo and not interacaoOcupada then
          local okIm, errIm = pcall(ctx.imoveisMundo.interagir)
          if not okIm and not imoveisErroVisto then imoveisErroVisto = true; print('[dev_remoto] ERRO nos imoveis (o mod continua): ' .. tostring(errIm)) end
        end
        -- postos: dirigindo um carro da garagem, parado, perto da bomba
        if not interacaoOcupada and not posto.estaAberto() and ctx.carroGaragemAtual and isCharInAnyCar(PLAYER_PED) and getActiveInterior() == 0 then
          local px, py = getCharCoordinates(PLAYER_PED)
          local pst = F.postoPerto(px, py)
          local hc = getCarCharIsUsing(PLAYER_PED)
          if pst and getCarSpeed(hc) <= F.VELOCIDADE_MAX then
            printStringNow('Aperte ~y~Y~w~ para abastecer: ' .. U.ascii(pst.nome), 100)
            if isKeyJustPressed(VK_Y) then setMensagem(nil); posto.abrir(ctx.carroGaragemAtual, pst) end
          end
        end
        -- concessionárias (zona em volta de cada loja): Y abre o catálogo
        if not interacaoOcupada and not conc.estaAberto() and isCharOnFoot(PLAYER_PED) and getActiveInterior() == 0 then
          local px, py = getCharCoordinates(PLAYER_PED)
          local lojaId, loja = CR.lojaPerto(px, py)
          if lojaId then
            printStringNow('Aperte ~y~Y~w~ para ver os carros: ' .. U.ascii(loja.nome), 100)
            if isKeyJustPressed(VK_Y) then setMensagem(nil); conc.abrir(lojaId) end
          end
        end
      end
    end
  end
  end

  while true do
    wait(0)
    ctx.t('--- novo quadro')
    local ok, err = pcall(quadro)
    ctx.t('quadro ok')
    if not ok then
      local chave = tostring(err):sub(1, 160)
      if not errosVistos[chave] then
        errosVistos[chave] = true
        print('[dev_remoto] ERRO (o mod continua rodando): ' .. tostring(err))
      end
      wait(250)
    end
  end
end

function onScriptTerminate(s, quitGame)
  if s ~= thisScript() then return end
  if hudDinheiroEscondido then pcall(definirHudDinheiro, false) end
  -- Ao fechar o jogo o mundo já está sendo descarregado: opcodes de objeto causavam exceção.
  if quitGame then return end
  pcall(removerObjetos)
  pcall(limparCarrosDoMundo)
  pcall(limparBlipsPostos)
  if ctx and ctx.imoveisMundo then pcall(ctx.imoveisMundo.limpar) end
  if ctx and ctx.radares then pcall(ctx.radares.limpar) end
  if ctx and ctx.namoroMundo then pcall(ctx.namoroMundo.limpar) end
  if ctx and ctx.atividadesMundo then pcall(ctx.atividadesMundo.limpar) end
  if ctx and ctx.reboqueMundo then pcall(ctx.reboqueMundo.limpar) end
  if estado ~= 'livre' then
    freezeCharPosition(PLAYER_PED, false)
    clearCharTasksImmediately(PLAYER_PED)
    setPlayerControl(PLAYER_HANDLE, true)
  end
end
