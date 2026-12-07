-- devremoto/imoveis_mundo.lua - Imóveis dentro do jogo: desliga as casas nativas (menos a de Dillimore), tira os ícones de
-- casa do mapa, põe ícones nos imóveis do jogador, controla portas próprias (entrar/sair com teleporte) e as visitas.
-- Criado por M.criar(ctx); o script chama obj.quadro() a cada quadro (qualquer estado) e obj.interagir() a pé, livre, sem menu.

local memory = require 'memory'
local IM = require 'devremoto.imoveis'

local M = {}

local DILLIMORE = { x = 794.884, y = -506.702 }     -- a casa onde o jogador mora: continua nativa
local SPRITE_CASA = 35                               -- ícone de casa de save do mapa
local SPRITE_VENDA, SPRITE_ALUGUEL = 32, 31          -- casa vermelha (à venda) e verde (para alugar)

local function dist2d(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

function M.criar(ctx)
  local obj = {}
  local blips = {}            -- id do imóvel -> handle do ícone
  local anuncioBlips = {}     -- id do imóvel anunciado -> handle do ícone (venda/aluguel)
  local listados = {}         -- id -> anúncio (atualizado a cada segundo)
  local mapaGrande, tEscMapa = false, 0
  local nativos = {}          -- nome do enex nativo -> último estado aplicado
  local ultimo = 0
  local ultimaVarredura = -1e9
  local logou = false
  local decor = require('devremoto.imoveis_decor').criar(ctx)
  ctx.decor = decor

  local function decorar(im)
    if im.caminhavel then return end   -- casa de mod: a mobília é do próprio mod
    local m = IM.achar(ctx.c(), im.id)
    pcall(decor.montar, im.nativo, m and m.estilo, im.interior)
  end

  local function c() return ctx.c() end
  local function log(msg) if ctx.diag then pcall(ctx.diag.registrar, 'imoveis: ' .. msg) end end
  local function avisar(titulo, texto) pcall(ctx.CL.notificar, c(), 'imoveis', titulo, texto) end

  local function ascii(s) return ctx.U.ascii and ctx.U.ascii(s) or s end

  ----------------------------------------------------------------------
  -- Ícones do mapa
  ----------------------------------------------------------------------
  local function meusHandles()
    local set = {}
    for _, h in pairs(blips) do set[h] = true end
    for _, h in pairs(anuncioBlips) do set[h] = true end
    return set
  end

  -- Remove os ícones de casa do mapa (nativos e restos de versões anteriores), menos o de Dillimore e os que são meus.
  local function varrerBlips()
    local base = 0xBA86F0
    local meus = meusHandles()
    local removidos = 0
    for i = 0, 174 do
      local e = base + i * 40
      local flags = memory.getuint8(e + 37)
      local spr = memory.getuint8(e + 36)
      if flags % 4 >= 2 and (spr == SPRITE_CASA or spr == SPRITE_VENDA or spr == SPRITE_ALUGUEL) then
        local cont = memory.getuint16(e + 20)
        local handle = cont * 65536 + i
        local x, y = memory.getfloat(e + 8), memory.getfloat(e + 12)
        if not meus[handle] and (spr ~= SPRITE_CASA or dist2d(x, y, DILLIMORE.x, DILLIMORE.y) > 60) then
          if pcall(removeBlip, handle) then removidos = removidos + 1 end
        end
      end
    end
    if removidos > 0 then log(string.format('%d ícone(s) de casa removido(s) do mapa', removidos)) end
  end

  local function atualizarMeusBlips()
    if ctx.semBlips then return end
    local ativos = {}
    for _, m in ipairs(IM.meus(c())) do ativos[m.id] = true end
    for id, h in pairs(blips) do
      if not ativos[id] then pcall(removeBlip, h); blips[id] = nil end
    end
    for id in pairs(ativos) do
      local im = IM.POR_ID[id]
      if im and not blips[id] then
        local ok, h = pcall(addSpriteBlipForCoord, im.ex, im.ey, im.ez, SPRITE_CASA)
        if ok and h then blips[id] = h end
      end
    end
  end

  local function limparAnuncios()
    for _, h in pairs(anuncioBlips) do pcall(removeBlip, h) end
    anuncioBlips = {}
  end

  -- Minimapa: só os anunciados perto (até 700 m). Mapa grande (ESC): todos. Mesmo esquema dos postos de gasolina.
  local function atualizarAnuncios(px, py, interior)
    listados = {}
    for _, a in ipairs(IM.anuncios(c(), {})) do listados[a.id] = a end
    if ctx.semBlips then limparAnuncios() return end
    local querer = {}
    for id, a in pairs(listados) do
      local im = a.im
      if mapaGrande or (interior == 0 and dist2d(px, py, im.ex, im.ey) < 700) then querer[id] = a end
    end
    for id, h in pairs(anuncioBlips) do
      if not querer[id] then pcall(removeBlip, h); anuncioBlips[id] = nil end
    end
    for id, a in pairs(querer) do
      if not anuncioBlips[id] then
        local im = a.im
        local ok, h = pcall(addSpriteBlipForCoord, im.ex, im.ey, im.ez, a.venda and SPRITE_VENDA or SPRITE_ALUGUEL)
        if ok and h then pcall(setBlipAsShortRange, h, false); anuncioBlips[id] = h end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Casas nativas: desligadas, exceto Dillimore (e a saída de quem entrou nela)
  ----------------------------------------------------------------------
  local function nomesNativos()
    local n, lista = {}, {}
    for _, im in ipairs(IM.CATALOGO) do
      if not im.mod and not n[im.nativo] then n[im.nativo] = true; lista[#lista + 1] = im.nativo end
    end
    return lista
  end
  local NOMES = nomesNativos()

  local function gerenciarNativos(px, py, interior)
    for _, nome in ipairs(NOMES) do
      local ligado = false
      if nome == 'SVCUNT' then
        -- a casa de Dillimore usa este interior: liga perto dela, e dentro de um interior que não é um imóvel do mod
        local morando = true
        local okd, d = pcall(function() return IM.dill(c()).modo end)
        if okd and d and d ~= 'morando' then morando = false end   -- vendida ou alugada: a porta nativa não abre mais
        ligado = (morando and dist2d(px, py, DILLIMORE.x, DILLIMORE.y) < 250) or (interior ~= 0 and not ctx.imovelDentro)
      end
      if nativos[nome] ~= ligado then
        local ok, err = pcall(switchEntryExit, nome, ligado)
        if ok then nativos[nome] = ligado; log('entrada nativa ' .. nome .. (ligado and ' ligada' or ' desligada'))
        elseif not logou then logou = true; log('switchEntryExit falhou: ' .. tostring(err)) end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Teleporte de/para o interior
  ----------------------------------------------------------------------
  local function teleportar(interior, x, y, z, ang)
    doFade(false, 500)
    wait(600)
    local ok, err = pcall(function()
      freezeCharPosition(PLAYER_PED, true)                 -- segura o jogador até o chão carregar (senão ele afunda e só sai pulando)
      setCharInterior(PLAYER_PED, interior)
      setInteriorVisible(interior)
      -- as coordenadas do jogo são do CHÃO; setCharCoordinates soma a altura do personagem (NoOffset o enterrava no piso)
      setCharCoordinates(PLAYER_PED, x, y, z)
      setCharHeading(PLAYER_PED, ang or 0)
      requestCollision(x, y)
      local okL, errL = pcall(loadScene, x, y, z)
      if not okL then log('loadScene falhou: ' .. tostring(errL)) end
      pcall(forceInteriorLightingForPlayer, interior ~= 0)
      setCameraBehindPlayer()
      -- espera o chão existir (até 4 s); depois recoloca um pouco acima e solta
      local t0 = getGameTimer()
      while getGameTimer() - t0 < 4000 do
        local okz, gz = pcall(getGroundZFor3dCoord, x, y, z + 2.0)
        if okz and gz and gz > -50 and getGameTimer() - t0 > 700 then break end
        wait(50)
      end
      setCharCoordinates(PLAYER_PED, x, y, z + 0.3)
    end)
    if not ok then log('teleporte falhou: ' .. tostring(err)) end
    pcall(freezeCharPosition, PLAYER_PED, false)
    wait(300)
    doFade(true, 500)      -- sempre volta a tela (antes, um erro deixava tudo escuro)
  end

  local function entrar(im, acesso)
    teleportar(im.interior, im.ix, im.iy, im.iz, im.ia)
    ctx.imovelDentro = { id = im.id, acesso = acesso }
    c().imoveis.dentro = im.id
    decorar(im)
    if acesso == 'visita' then avisar('Visita', 'Bem-vindo! Você pode olhar à vontade até o fim do horário.') end
  end

  local function sair(motivo)
    local d = ctx.imovelDentro
    local im = d and IM.POR_ID[d.id]
    pcall(decor.desligar)
    pcall(decor.desmontar)
    ctx.imovelDentro = nil
    c().imoveis.dentro = nil
    if not im then return end
    teleportar(0, im.sx, im.sy, im.sz, im.sa)
    if motivo then avisar('Imóveis', motivo) end
  end
  obj.sair = sair

  ----------------------------------------------------------------------
  -- Quadro e tarefa de 1 Hz
  ----------------------------------------------------------------------
  local function recuperarDentro(px, py, interior)
    -- depois de carregar um save dentro de um imóvel: descobre qual é
    if ctx.imovelDentro then return end
    local id = c().imoveis.dentro
    if not id and interior ~= 0 then      -- sem registro (save antigo/entrou por fora): procura um imóvel seu com este interior
      local melhor, md
      for _, cand in ipairs(IM.CATALOGO) do
        if cand.interior == interior and cand.ix and IM.acesso(c(), cand.id) then
          local dd = dist2d(px, py, cand.ix, cand.iy)
          if dd < 40 and (not md or dd < md) then melhor, md = cand, dd end
        end
      end
      id = melhor and melhor.id
    end
    local im = id and IM.POR_ID[id]
    if im and im.interior == interior and (interior ~= 0 or dist2d(px, py, im.ix, im.iy) < 40) and IM.acesso(c(), id) then
      ctx.imovelDentro = { id = id, acesso = IM.acesso(c(), id) }
      decorar(im)
    end
  end

  local function lento()
    local px, py = getCharCoordinates(PLAYER_PED)
    local interior = getActiveInterior()
    recuperarDentro(px, py, interior)
    gerenciarNativos(px, py, interior)
    pcall(atualizarMeusBlips)
    if mapaGrande and not isPauseMenuActive() and getGameTimer() - tEscMapa > 600 then mapaGrande = false end
    pcall(atualizarAnuncios, px, py, interior)
    local agora = getGameTimer()
    if agora - ultimaVarredura > 8000 then
      ultimaVarredura = agora
      pcall(varrerBlips)
    end
    -- visitas: aviso de início/fim; se a visita acabou com você lá dentro, o corretor te leva para fora
    for _, ev in ipairs(IM.tickVisitas(c())) do
      avisar('Visita', ev.texto)
      if ev.tipo == 'fim' and ctx.imovelDentro and ctx.imovelDentro.id == ev.id and ctx.imovelDentro.acesso == 'visita' then
        obj.sairPendente = 'A visita terminou: o corretor te acompanhou até a porta.'
      end
    end
    local d = ctx.imovelDentro
    if d and not IM.acesso(c(), d.id) and not obj.sairPendente then obj.sairPendente = IM.emObra(c(), d.id) and 'A obra começou: o imóvel foi fechado.' or 'Você não tem mais acesso a este imóvel.' end
  end

  function obj.quadro()
    local agora = getGameTimer()
    if isKeyJustPressed(0x1B) then      -- ESC: a pausa congela o script, então os ícones do mapa grande são criados já agora
      mapaGrande, tEscMapa = true, agora
      local px, py = getCharCoordinates(PLAYER_PED)
      pcall(atualizarAnuncios, px, py, getActiveInterior())
    end
    if agora - ultimo >= 1000 then
      ultimo = agora
      lento()
    end
    if obj.sairPendente and not ctx.emAcao then
      local motivo = obj.sairPendente
      obj.sairPendente = nil
      if ctx.imovelDentro then sair(motivo) end
    end
  end

  -- A pé, livre, sem menus: portas, marcador e prompts.
  function obj.interagir()
    if not isCharOnFoot(PLAYER_PED) then return end
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local interior = getActiveInterior()
    local d = ctx.imovelDentro
    if not d and interior ~= 0 then
      -- num interior sem imóvel reconhecido: segurar Y por 2 s leva você para a porta da sua moradia
      if isKeyDown(0x59) then
        obj.segurandoY = obj.segurandoY or getGameTimer()
        if getGameTimer() - obj.segurandoY > 2000 then
          obj.segurandoY = nil
          local mo = IM.moradia(c())
          if mo and mo.sx and mo.interior == interior then teleportar(0, mo.sx, mo.sy, mo.sz, mo.sa) end
        else printStringNow('Saindo...', 100) end
      else obj.segurandoY = nil end
    end
    if d then
      local im = IM.POR_ID[d.id]
      if im and interior == im.interior then
        local okD, errD = pcall(decor.quadro)
        if not okD and not obj.erroDecor then obj.erroDecor = true; log('editor: ' .. tostring(errD)) end
        if decor.ativo then return end
        local dd = getDistanceBetweenCoords3d(px, py, pz, im.px, im.py, im.pz)
        if dd < 12 then drawSphere(im.px, im.py, im.pz - 1.0, 0.6) end
        if dd < 1.6 then
          local podeSalvar = d.acesso ~= 'visita'
          printStringNow(podeSalvar and 'Aperte ~y~Y~w~ para sair  -  ~y~H~w~ para salvar o jogo' or 'Aperte ~y~Y~w~ para sair', 100)
          if isKeyJustPressed(0x59) then sair(nil)
          elseif podeSalvar and isKeyJustPressed(0x48) then
            pcall(function() if ctx.salvar then ctx.salvar() end end)
            local okS = pcall(function()
              activateSaveMenu()
            end)
            if not okS then printStringNow('~r~Nao foi possivel abrir o menu de salvar', 3000) end
          end
        else
          -- saída de emergência (móvel travando a porta): segurar Y por 2 s em qualquer ponto da casa
          if isKeyDown(0x59) then
            obj.segurandoY = obj.segurandoY or getGameTimer()
            local resta = 2000 - (getGameTimer() - obj.segurandoY)
            if resta <= 0 then obj.segurandoY = nil; sair(nil)
            else printStringNow('Saindo...', 100) end
          else obj.segurandoY = nil end
        end
      end
      return
    end
    if interior ~= 0 then return end
    local cc = c()
    for id, a in pairs(listados) do      -- placa luminosa na frente das casas anunciadas (vermelha = venda, verde = só aluguel)
      local im = a.im
      if math.abs(im.ex - px) < 60 and math.abs(im.ey - py) < 60 then
        if a.venda then drawCorona(im.ex, im.ey, im.ez + 1.6, 0.45, 0, 0, 255, 50, 50)
        else drawCorona(im.ex, im.ey, im.ez + 1.6, 0.45, 0, 0, 50, 220, 90) end
      end
    end
    local melhor, md
    for _, im in ipairs(IM.CATALOGO) do
      if math.abs(im.ex - px) < 40 and math.abs(im.ey - py) < 40 then
        local dd = getDistanceBetweenCoords3d(px, py, pz, im.ex, im.ey, im.ez)
        if dd < 40 and (not md or dd < md) then melhor, md = im, dd end
      end
    end
    if not melhor then return end
    local im = melhor
    local acesso = IM.acesso(cc, im.id)
    if acesso then
      if md < 15 then drawSphere(im.ex, im.ey, im.ez - 1.0, 0.6) end
      if md < 1.8 then
        printStringNow('Aperte ~y~Y~w~ para entrar: ' .. ascii(im.nome), 100)
        if isKeyJustPressed(0x59) then entrar(im, acesso) end
      end
    elseif md < 2.5 then
      local a = IM.anuncio(cc, im.id)
      if IM.emObra(cc, im.id) then
        printStringNow('Imovel em obra', 100)
      elseif a then
        local partes = {}
        if a.venda then partes[#partes + 1] = 'venda $' .. ctx.U.dinheiro(a.preco) end
        if a.aluguel then partes[#partes + 1] = 'aluguel $' .. ctx.U.dinheiro(a.aluguelMes) end
        printStringNow(ascii('Casa anunciada: ' .. table.concat(partes, ' / ') .. '. Veja no app Imoveis'), 100)
      else
        printStringNow('Propriedade particular', 100)
      end
    end
  end

  -- desfaz tudo ao descarregar o script
  function obj.limpar()
    limparAnuncios()
    pcall(decor.limpar)
    for _, h in pairs(blips) do pcall(removeBlip, h) end
    blips = {}
    for nome in pairs(nativos) do pcall(switchEntryExit, nome, true) end
  end

  return obj
end

return M
