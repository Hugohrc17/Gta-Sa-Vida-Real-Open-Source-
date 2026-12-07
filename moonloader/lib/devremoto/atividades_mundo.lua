-- devremoto/atividades_mundo.lua - Lazer no mundo do jogo: gente na praia (mais no fim de semana e de dia), ambulante, menu do rolê (tecla Y)
-- e o sono em casa. Tudo só perto de você; qualquer falha apaga as peds criadas e o jogo segue normal.

local imgui = require 'mimgui'
local LAZ = require 'devremoto.atividades'
local NEC = require 'devremoto.necessidades'
local T = require 'devremoto.ui.tema'
local K = LAZ.K

local M = {}
local V2 = imgui.ImVec2

M.MODELOS = { 18, 45, 154, 138, 139, 140, 251 }     -- BMYBE, HMYBE, WMYBE, WFYBE, BFYBE, HFYBE, WFYLG (peds de praia do jogo)
M.FEMININOS = { [138] = true, [139] = true, [140] = true, [251] = true, [12] = true, [91] = true, [93] = true }
M.MODELO_AMBULANTE = 154
M.MAX_PEDS = 26
M.SOBE_POR_SEG = 2                                  -- peds criadas por segundo, no máximo
local NOMES_EF = { fome = 'fome', sono = 'sono', higiene = 'higiene', diversao = 'diversão', social = 'social', energia = 'energia' }
local ORDEM = { 'fome', 'sono', 'higiene', 'diversao', 'social', 'energia' }

function M.criar(ctx)
  local o = {}
  local peds, vendedor = {}, nil           -- peds = { handle, ... }; vendedor = { h, x, y, z, blip }
  local zonaId = nil
  local pendente = nil                     -- atividade (id) ou 'dormir', executada na thread principal
  local menu = imgui.new.bool(false)
  local ultimo = 0

  local function c() return ctx.c() end
  local function toast(titulo, texto, cor)
    table.insert(ctx.hud.toasts, { titulo = titulo, texto = texto, cor = cor or T.cor.destaque2, ate = getGameTimer() + 7000 })
    while #ctx.hud.toasts > 6 do table.remove(ctx.hud.toasts, 1) end
  end

  local function carregar(modelo)
    local ok = pcall(function()
      requestModel(modelo)
      local t = 0
      while not hasModelLoaded(modelo) and t < 60 do wait(0); t = t + 1 end
    end)
    return ok and hasModelLoaded(modelo)
  end

  local function apagar(h)
    if h and doesCharExist(h) then pcall(deleteChar, h) end
  end

  function o.limpar()
    for _, h in ipairs(peds) do apagar(h) end
    peds = {}
    if vendedor then
      if vendedor.blip then pcall(removeBlip, vendedor.blip) end
      apagar(vendedor.h)
      vendedor = nil
    end
    menu[0] = false
  end

  local function zonaPerto(px, py)
    for id, z in pairs(K.zonas) do
      if (px - z.x) ^ 2 + (py - z.y) ^ 2 <= z.raio ^ 2 then return id, z end
    end
  end

  -- ponto de areia em volta do jogador (sem água, longe de rua), dentro da zona
  local function pontoLivre(z, px, py, pz)
    for _ = 1, 8 do
      local ang, d = math.random() * 6.2832, 18 + math.random() * 42
      local x, y = px + math.cos(ang) * d, py + math.sin(ang) * d
      if (x - z.x) ^ 2 + (y - z.y) ^ 2 <= z.raio ^ 2 then
        local a, b = getGroundZFor3dCoord(x, y, z.areia and 60.0 or (pz or 20.0) + 5)
        local gz = type(a) == 'number' and a or b
        if z.areia then          -- praia: só areia (nem água nem rua)
          if type(gz) == 'number' and gz > 1.3 and gz < 8 then
            local okN, nx, ny = pcall(getClosestCarNode, x, y, gz)
            if not (okN and nx and (nx - x) ^ 2 + (ny - y) ^ 2 < 64) then return x, y, gz end
          end
        elseif type(gz) == 'number' and gz > 0.5 and math.abs(gz - (pz or gz)) < 6 then
          local okN, nx, ny = pcall(getClosestCarNode, x, y, gz)
          if not (okN and nx and (nx - x) ^ 2 + (ny - y) ^ 2 < 16) then return x, y, gz end
        end
      end
    end
  end

  local function criarPed(modelo, x, y, z)
    if not carregar(modelo) then return nil end
    local ok, h = pcall(createChar, M.FEMININOS[modelo] and 5 or 4, modelo, x, y, z + 0.5)
    pcall(markModelAsNoLongerNeeded, modelo)
    if ok and h and doesCharExist(h) then
      pcall(setCharHeading, h, math.random() * 360)
      return h
    end
  end

  local function manterVendedor(z, px, py, pz, hora)
    local quer = z.ambulante ~= nil and hora >= z.ambulante[1] and hora < z.ambulante[2]
    if vendedor and (not quer or not doesCharExist(vendedor.h)) then
      if vendedor.blip then pcall(removeBlip, vendedor.blip) end
      apagar(vendedor.h)
      vendedor = nil
    end
    if quer and not vendedor then
      local x, y, gz = pontoLivre(z, px, py, pz)
      if x then
        local h = criarPed(M.MODELO_AMBULANTE, x, y, gz)
        if h then
          pcall(taskStandStill, h, -1)
          pcall(setCharCanBeKnockedOffBike, h, false)
          local okB, b = pcall(addBlipForChar, h)
          vendedor = { h = h, x = x, y = y, z = gz, blip = okB and b or nil }
        end
      end
    end
  end

  -- chamado 1x por segundo
  local function lento()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local id, z = zonaPerto(px, py)
    if getActiveInterior() ~= 0 then id, z = nil, nil end
    if id ~= zonaId then
      if not id then o.limpar() end
      zonaId = id
    end
    if not id then return end
    local dia, hora = ctx.U.relogio(c().agora)
    local alvo = math.min(M.MAX_PEDS, LAZ.lotacao(id, dia, hora))
    -- some quem ficou longe ou morreu
    for i = #peds, 1, -1 do
      local h = peds[i]
      if not doesCharExist(h) then table.remove(peds, i)
      else
        local x, y = getCharCoordinates(h)
        if (x - px) ^ 2 + (y - py) ^ 2 > 95 ^ 2 or isCharDead(h) then apagar(h); table.remove(peds, i) end
      end
    end
    while #peds > alvo do apagar(table.remove(peds)) end
    local novos = 0
    while #peds < alvo and novos < M.SOBE_POR_SEG do
      local x, y, gz = pontoLivre(z, px, py, pz)
      if not x then break end
      local lista = z.modelos or M.MODELOS
      local h = criarPed(lista[math.random(#lista)], x, y, gz)
      if not h then break end
      pcall(taskWanderStandard, h)
      peds[#peds + 1] = h
      novos = novos + 1
    end
    manterVendedor(z, px, py, pz, hora)
  end

  local function pertoDoVendedor()
    if not (vendedor and doesCharExist(vendedor.h)) then return false end
    local px, py = getCharCoordinates(PLAYER_PED)
    return (vendedor.x - px) ^ 2 + (vendedor.y - py) ^ 2 < 25
  end

  -- executa o que foi pedido (precisa de wait: roda na thread principal)
  local function executar()
    local id = pendente
    pendente = nil
    if not id then return end
    local cc = c()
    if id == 'dormir' then
      local d = ctx.imovelDentro
      if not d or d.acesso == 'visita' then toast('Dormir', 'Só dá para dormir na sua casa.', T.cor.amarelo) return end
      local _, hora = ctx.U.relogio(cc.agora)
      local minutos
      if hora >= 22 or hora < 7 then minutos = ((7 - hora) % 24) * 60 - cc.agora % 60 else minutos = 120 end
      if minutos < 60 then minutos = 60 end
      ctx.dormindo = true
      doFade(false, 800); wait(900)
      ctx.avancarMinutos(minutos)
      wait(300)
      doFade(true, 800)
      local txt = NEC.aplicar(cc, { energia = minutos >= 300 and 60 or 20, higiene = -4 })
      toast(minutos >= 300 and 'Boa noite' or 'Soneca', string.format('Você dormiu %dh%02d. (%s)', math.floor(minutos / 60), minutos % 60, txt), T.cor.verde)
    else
      local ok, msg, minutos = LAZ.executar(cc, id, ctx.carteira())
      if not ok then toast('Rolê', msg, T.cor.vermelho) return end
      doFade(false, 600); wait(700)
      ctx.avancarMinutos(minutos)
      wait(300)
      doFade(true, 600)
      toast('Rolê', msg, T.cor.verde)
    end
    if ctx.salvar then pcall(ctx.salvar) end
  end

  function o.dormir() pendente = 'dormir' end

  function o.estaAberto() return menu[0] end

  -- por quadro, só a pé e livre
  function o.quadro()
    local agora = getGameTimer()
    if agora - ultimo >= 1000 then
      ultimo = agora
      local ok, err = pcall(lento)
      if not ok and not o.erroVisto then o.erroVisto = true; print('[dev_remoto] ERRO no lazer (segue): ' .. tostring(err)); o.limpar() end
    end
    if pendente then executar() return end
    local z_ambulante = zonaId and K.zonas[zonaId] and K.zonas[zonaId].ambulante
    if not zonaId or menu[0] or ctx.emAcao or not isCharOnFoot(PLAYER_PED) or ctx.imovelDentro then return end
    if z_ambulante and pertoDoVendedor() then printStringNow('~y~Y~w~ para falar com o ambulante / ver o role', 100)
    else printStringNow('~y~Y~w~ para ver o role aqui', 100) end
    if isKeyJustPressed(0x59) then menu[0] = true end
  end

  imgui.OnFrame(function() return menu[0] and not isPauseMenuActive() end, function()
    local ok = T.protegido('role aqui', function()
      local cc = c()
      local z = K.zonas[zonaId or '']
      if not z then menu[0] = false return end
      local rx, ry = getScreenResolution()
      imgui.SetNextWindowPos(V2(rx / 2, ry / 2), imgui.Cond.Always, V2(0.5, 0.5))
      imgui.SetNextWindowSize(V2(math.min(520, rx * 0.9), math.min(560, ry * 0.9)), imgui.Cond.Always)
      if imgui.Begin('Role##role', nil, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings + imgui.WindowFlags.NoTitleBar) then
        T.titulo(z.nome, 1.2)
        local dia, hora = ctx.U.relogio(cc.agora)
        T.suave(string.format('%02d:%02d • %s • %d pessoas por perto', hora, cc.agora % 60, ctx.U.fimDeSemana(dia) and 'fim de semana' or 'dia de semana', #peds))
        imgui.Separator()
        for _, a in ipairs(LAZ.daZona(zonaId)) do
          local disp, motivo = LAZ.disponivel(cc, a)
          local longe = a.ambulante and not pertoDoVendedor()
          imgui.PushIDStr(a.id)
          T.cor_txt(disp and T.cor.texto or T.cor.suave, a.nome .. (a.custo > 0 and ('  -  $' .. a.custo) or '  -  gratis'))
          local l = {}
          for _, k in ipairs(ORDEM) do
            local v = a.efeitos[k]
            if v and v ~= 0 then l[#l + 1] = string.format('%s%d %s', v > 0 and '+' or '', v, NOMES_EF[k]) end
          end
          T.suave(a.desc .. '  (' .. table.concat(l, ', ') .. ')')
          if not disp then T.cor_txt(T.cor.amarelo, motivo)
          elseif longe then T.cor_txt(T.cor.amarelo, 'Chegue perto do ambulante (marcado no mapa).')
          elseif T.botaoPrimario('Fazer') then pendente = a.id; menu[0] = false end
          imgui.PopID()
          imgui.Spacing()
        end
        if T.botaoVermelho('Fechar') then menu[0] = false end
      end
      imgui.End()
    end)
    if not ok then menu[0] = false end
  end).LockPlayer = true

  return o
end

return M
