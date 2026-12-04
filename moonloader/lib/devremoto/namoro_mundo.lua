-- devremoto/namoro_mundo.lua - Namoro no mundo do jogo: na hora marcada você busca ela em casa, dirige até o lugar, faz as escolhas da
-- cena (teclas 1, 2, 3), paga a conta e leva ela de volta. Tudo protegido: qualquer falha limpa a ped e devolve o jogo ao normal.
--
-- Fases: espera (ela está na porta) -> viagem (indo ao lugar) -> cena (2 escolhas) -> volta (levando para casa) -> fim

local imgui = require 'mimgui'
local N = require 'devremoto.namoro'
local T = require 'devremoto.ui.tema'
local K = N.K

local M = {}
local V2 = imgui.ImVec2
local TEMPO_MAX_MS = 25 * 60 * 1000       -- uma tentativa de encontro dura no máximo 25 min reais

function M.criar(ctx)
  local o = {}
  local est = nil            -- encontro em andamento
  local blip = nil
  local avisados = {}        -- encontros já avisados nesta sessão { [id] = true }
  local zerou = false

  local function c() return ctx.c() end
  local function toast(titulo, texto, cor)
    table.insert(ctx.hud.toasts, { titulo = titulo, texto = texto, cor = cor or T.cor.destaque2, ate = getGameTimer() + 7000 })
    while #ctx.hud.toasts > 6 do table.remove(ctx.hud.toasts, 1) end
  end
  local function tirarBlip()
    if blip then pcall(removeBlip, blip); blip = nil end
  end
  local function marcar(x, y, z)
    tirarBlip()
    local ok, b = pcall(addBlipForCoord, x, y, z)
    if ok and b then pcall(changeBlipColour, b, 5); blip = b end   -- roxo
    if not ctx.semBlips then pcall(removeWaypoint); pcall(placeWaypoint, x, y, z or 0) end
  end

  local function distJog(x, y)
    local px, py = getCharCoordinates(PLAYER_PED)
    return math.sqrt((px - x) ^ 2 + (py - y) ^ 2)
  end

  local function noCarro()
    if not isCharInAnyCar(PLAYER_PED) then return nil end
    local car = getCarCharIsUsing(PLAYER_PED)
    if car and car ~= 0 and doesVehicleExist(car) then return car end
  end

  local function limparPed()
    if est and est.ped then
      if doesCharExist(est.ped) then pcall(deleteChar, est.ped) end
      est.ped = nil
    end
  end

  local function encerrar(motivo, penalizar)
    if not est then return end
    local cc = c()
    local e = nil
    for _, x in ipairs(cc.namoro.encontros) do if x.id == est.encId then e = x end end
    limparPed()
    tirarBlip()
    pcall(removeWaypoint)
    if e and e.estado == 'marcado' then
      e.ativo = nil
      if penalizar then N.faltou(cc, e) else e.estado = 'cancelado' end
    end
    if motivo then toast('Encontro', motivo, T.cor.vermelho) end
    est = nil
    if ctx.salvar then pcall(ctx.salvar) end
  end

  local function pedCarregar(modelo)
    local okm = pcall(function()
      requestModel(modelo)
      local t = 0
      while not hasModelLoaded(modelo) and t < 60 do wait(0); t = t + 1 end
    end)
    return okm and hasModelLoaded(modelo)
  end

  local function noNo(x, y, z)
    local ok, nx, ny, nz = pcall(getClosestCarNode, x, y, z or 30.0)
    if ok and nx and (nx ~= 0 or ny ~= 0) then return nx, ny, nz end
    return x, y, z or 10.0
  end

  -- Chega na casa dela com o carro: ela aparece na calçada
  local function iniciar(e, p, im, car)
    local cc = c()
    if not pedCarregar(p.modelo) then return end
    local ok, ped = pcall(createChar, 5, p.modelo, im.sx, im.sy, im.sz)   -- 5 = civil feminino
    if not ok or not ped then return end
    pcall(setCharHeading, ped, im.sa or 0)
    pcall(setCharProofs, ped, true, true, true, true, true)
    pcall(setCharCanBeKnockedOffBike, ped, false)
    pcall(markModelAsNoLongerNeeded, p.modelo)
    e.ativo = true
    est = { encId = e.id, pessoa = p.id, fase = 'espera', ped = ped, t0 = getGameTimer(), carro = car,
            atraso = math.max(0, cc.agora - e.inicio), cenas = {}, cena = 0, im = im, lugar = N.lugar(e.lugar) }
    tirarBlip()
    toast('Encontro com ' .. p.nome, 'Ela está te esperando na porta. Encoste o carro perto dela.', T.cor.verde)
  end

  local function mandarEntrar()
    pcall(taskEnterCarAsPassenger, est.ped, est.carro, 8000, 0)
    est.entrando = getGameTimer()
  end

  local function tick()
    local cc = c()
    if not est then
      local e = N.encontroAberto(cc)
      if not e then
        tirarBlip()
        return
      end
      local p = N.pessoa(cc, e.pessoa)
      local im = p and N.casa(p)
      if not p or not im or getActiveInterior() ~= 0 then return end
      if not blip then
        marcar(im.sx, im.sy, im.sz)
        if not avisados[e.id] then
          avisados[e.id] = true
          toast('Encontro com ' .. p.nome, 'Hora de buscar ela! Veja o ícone roxo no mapa.', T.cor.verde)
        end
      end
      local car = noCarro()
      if car and distJog(im.sx, im.sy) < 30 and getCarSpeed(car) < 6 then
        iniciar(e, p, im, car)
      end
      return
    end

    -- encontro em andamento: segurança
    local agora = getGameTimer()
    if agora - est.t0 > TEMPO_MAX_MS then encerrar('O encontro acabou (demorou demais).', true) return end
    if est.ped == nil or not doesCharExist(est.ped) or isCharDead(est.ped) then encerrar('Algo deu errado com o encontro.', false) return end
    if getActiveInterior() ~= 0 then return end
    local car = est.carro
    if not doesVehicleExist(car) then encerrar('Seu carro foi destruído. O encontro foi cancelado.', true) return end
    local px, py = getCharCoordinates(PLAYER_PED)

    if est.fase == 'espera' then
      local dentro = isCharInCar(est.ped, car)
      if dentro then
        local lug = est.lugar
        est.dx, est.dy, est.dz = noNo(lug.x, lug.y, 30.0)
        marcar(est.dx, est.dy, est.dz)
        est.fase = 'viagem'
        toast('A caminho', 'Leve ela até: ' .. lug.nome .. '.', T.cor.verde)
        return
      end
      if noCarro() == car and getCarSpeed(car) < 4 and not est.entrando then
        local cx, cy = getCarCoordinates(car)
        local ex, ey = getCharCoordinates(est.ped)
        if math.sqrt((cx - ex) ^ 2 + (cy - ey) ^ 2) < 14 then mandarEntrar() end
      end
      if est.entrando and agora - est.entrando > 9000 and not dentro then est.entrando = nil end
      if distJog(est.im.sx, est.im.sy) > 120 and agora - est.t0 > 20000 then encerrar('Você foi embora e deixou ela esperando...', true) end
      return
    end

    if est.fase == 'viagem' then
      if not isCharInCar(est.ped, car) then
        if distJog(est.im.sx, est.im.sy) > 150 then encerrar('Ela não está mais no carro. Encontro cancelado.', true) end
        return
      end
      local cx, cy = getCarCoordinates(car)
      if math.sqrt((cx - est.dx) ^ 2 + (cy - est.dy) ^ 2) < 35 and getCarSpeed(car) < 5 and noCarro() == car then
        est.fase, est.cena = 'cena', 1
        tirarBlip()
        pcall(removeWaypoint)
      end
      return
    end

    if est.fase == 'cena' then
      local cenas = K.cenas[est.lugar.tipo]
      local indice = est.cena
      local tom
      if isKeyJustPressed(0x31) then tom = 'romantico' elseif isKeyJustPressed(0x32) then tom = 'descontraido' elseif isKeyJustPressed(0x33) then tom = 'direto' end
      if tom and cenas[indice] then
        est.cenas[#est.cenas + 1] = tom
        local p = N.pessoa(cc, est.pessoa)
        local sc = N.scoreTom(p, tom)
        toast(p.nome, sc >= 2 and 'Ela adorou!' or (sc == 1 and 'Ela sorriu.' or 'Ela ficou meio sem graça...'), sc >= 2 and T.cor.verde or T.cor.amarelo)
        est.cena = indice + 1
        if est.cena > #cenas then
          local e
          for _, x in ipairs(cc.namoro.encontros) do if x.id == est.encId then e = x end end
          local ok, msg = N.cobrar(cc, e, ctx.carteira())
          toast('A conta', msg, ok and T.cor.verde or T.cor.vermelho)
          est.fase = 'volta'
          local im = est.im
          est.dx, est.dy, est.dz = im.sx, im.sy, im.sz
          marcar(est.dx, est.dy, est.dz)
          toast('Hora de ir embora', 'Leve ela de volta para casa.', T.cor.verde)
        end
      end
      return
    end

    if est.fase == 'volta' then
      if not isCharInCar(est.ped, car) then return end
      local cx, cy = getCarCoordinates(car)
      if math.sqrt((cx - est.dx) ^ 2 + (cy - est.dy) ^ 2) < 25 and getCarSpeed(car) < 5 then
        pcall(taskLeaveCar, est.ped, car)
        est.fase, est.saindo = 'fim', agora
        tirarBlip()
        pcall(removeWaypoint)
      end
      return
    end

    if est.fase == 'fim' then
      local fora = not isCharInCar(est.ped, car)
      if fora and not est.andando then
        est.andando = agora
        pcall(taskGoStraightToCoord, est.ped, est.im.ex, est.im.ey, est.im.ez, 2, 6000)
      end
      if (est.andando and agora - est.andando > 5000) or agora - est.saindo > 12000 then
        local e
        for _, x in ipairs(cc.namoro.encontros) do if x.id == est.encId then e = x end end
        local d, det, p = N.finalizar(cc, est.encId, { cenas = est.cenas, atraso = est.atraso, voltou = true })
        limparPed()
        if d then
          toast(p.nome, string.format('Encontro %s (%s%d). %s', d >= 8 and 'ótimo' or (d >= 0 and 'ok' or 'ruim'), d >= 0 and '+' or '', d, det or ''),
            d >= 8 and T.cor.verde or (d >= 0 and T.cor.amarelo or T.cor.vermelho))
        end
        est = nil
        if ctx.salvar then pcall(ctx.salvar) end
      end
    end
  end

  function o.quadro()
    if not isPlayerPlaying(PLAYER_HANDLE) then return end
    if not zerou then
      zerou = true
      for _, e in ipairs(c().namoro and c().namoro.encontros or {}) do e.ativo = nil end
    end
    if isPauseMenuActive() then return end
    tick()
  end

  -- painel das cenas (teclas 1, 2, 3)
  local sub = imgui.OnFrame(function()
    return est ~= nil and (est.fase == 'cena' or est.fase == 'espera') and not isPauseMenuActive()
  end, function()
    local resX, resY = getScreenResolution()
    imgui.SetNextWindowPos(V2(resX / 2, resY - 170), imgui.Cond.Always, V2(0.5, 1))
    imgui.SetNextWindowBgAlpha(0.9)
    local f = imgui.WindowFlags
    if imgui.Begin('##namoro_cena', nil, f.NoDecoration + f.AlwaysAutoResize + f.NoInputs + f.NoFocusOnAppearing + f.NoSavedSettings + f.NoMove) then
      if est and est.fase == 'cena' then
        local cena = K.cenas[est.lugar.tipo][est.cena]
        if cena then
          T.cor_txt(T.cor.destaque2, est.lugar.nome)
          imgui.PushTextWrapPos(imgui.GetCursorPosX() + 420)
          T.cor_txt(T.cor.texto, cena.t)
          imgui.PopTextWrapPos()
          imgui.Spacing()
          local i = 1
          for _, tom in ipairs(K.tons_ordem) do
            T.cor_txt(T.cor.amarelo, string.format('[%d] %s: %s', i, K.tons[tom], cena[tom]))
            i = i + 1
          end
        end
      elseif est then
        T.cor_txt(T.cor.texto, 'Encoste perto dela para ela entrar no carro.')
      end
    end
    imgui.End()
  end)
  sub.HideCursor = true

  function o.limpar()
    limparPed()
    tirarBlip()
    est = nil
  end

  return o
end

return M
