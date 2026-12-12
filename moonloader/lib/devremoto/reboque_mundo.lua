-- devremoto/reboque_mundo.lua - Reboque no mundo: engatar a carreta em QUALQUER carro e carregar carro, moto, jet ski, Bug etc.
-- Dentro de um veículo, perto de uma carreta de plataforma: DELETE carrega o veículo nela (de longe, é só chegar perto).
-- INSERT dentro de um veículo:
--   * carregado na carreta  -> desce
--   * em cima da carreta    -> prende
--   * perto de uma carreta  -> engata / desengata (qualquer carro serve)
-- Cheat DEVREBOQUE cria a carretinha (a do jet ski, se o Mod Jetski estiver instalado) e DEVCARRETA a plataforma grande, engatadas no seu carro. Qualquer falha é ignorada e o jogo segue.

local R = require 'devremoto.reboque'

local M = {}
local TECLA = 0x2D            -- INSERT
local TECLA_CARGA = 0x2E      -- DELETE: carrega o veículo na carreta de longe (sem precisar subir)

function M.criar(ctx)
  local o = {}
  local cargas = {}           -- cargas[carreta] = { { car, un, lado }, ... }
  local ultimo = 0

  local function existe(v) return v and doesVehicleExist(v) end

  local function dims(modelo)
    local ok, x1, y1, z1, x2, y2, z2 = pcall(getModelDimensions, modelo)
    if ok and x1 then return x2 - x1, y2 - y1, z2 - z1, z1, z2, y1, y2 end
    return 1.8, 4.2, 1.5, -0.8, 0.7, -2.1, 2.1
  end

  local function limpar_cargas()
    for t, l in pairs(cargas) do
      if not existe(t) then cargas[t] = nil
      else
        for i = #l, 1, -1 do if not existe(l[i].car) then table.remove(l, i) end end
      end
    end
  end

  local function achar_carga(car)
    for t, l in pairs(cargas) do
      for i, c in ipairs(l) do if c.car == car then return t, l, i end end
    end
  end

  local function carretaPerto(x, y, z, raio, so_plataforma, ignorar)
    local melhor, md = nil, raio * raio
    for _, v in ipairs(getAllVehicles()) do
      if v ~= ignorar and existe(v) then
        local m = getCarModel(v)
        if (so_plataforma and R.PLATAFORMAS[m]) or (not so_plataforma and R.REBOQUES[m]) then
          local vx, vy, vz = getCarCoordinates(v)
          local d = (vx - x) ^ 2 + (vy - y) ^ 2 + (vz - z) ^ 2
          if d < md then melhor, md = v, d end
        end
      end
    end
    return melhor
  end

  local function aviso(txt) printStringNow(txt, 2500) end

  -- engata/desengata a carreta mais próxima atrás do carro (qualquer carro)
  local function engatar(car)
    local x, y, z = getCarCoordinates(car)
    local t = carretaPerto(x, y, z, 12, false, car)
    if not t then return false end
    if isTrailerAttachedToCab(t, car) then
      detachTrailerFromCab(t, car)
      aviso('Reboque ~y~solto~w~.')
      return true
    end
    -- Alinha o ponto de engate: a ponta da carreta (fim da caixa de colisão, y máximo) encosta na traseira do carro (y mínimo).
    -- Antes o centro da carreta ia para um ponto estimado e o jogo a puxava de lado ao engatar.
    local _, _, _, _, _, cy1 = dims(getCarModel(car))
    local _, _, _, _, _, _, ty2 = dims(getCarModel(t))
    local oy = cy1 - ty2
    local function posicionar()
      local px, py, pz = getOffsetFromCarInWorldCoords(car, 0, oy, 0)
      setCarCoordinates(t, px, py, pz + 0.1)
      setCarHeading(t, getCarHeading(car))
      pcall(setCarForwardSpeed, t, 0.0)
    end
    local ok = false
    for _ = 1, 8 do
      posicionar()
      attachTrailerToCab(t, car)
      wait(120)
      if existe(t) and isTrailerAttachedToCab(t, car) then
        -- confirma que ficou atrás do carro e não foi arremessada
        local ax, ay, az = getCarCoordinates(t)
        local px, py, pz = getOffsetFromCarInWorldCoords(car, 0, oy, 0)
        if (ax - px) ^ 2 + (ay - py) ^ 2 < 4.0 ^ 2 then ok = true break end
      end
    end
    if ok then aviso('Reboque ~g~engatado~w~.') else aviso('~r~Nao engatou: deixe o carro parado, de frente para a carreta, e tente de novo.') end
    return true
  end

  local function carregar(car, t)
    local lista = cargas[t] or {}
    cargas[t] = lista
    local larg, _, alt, minz = dims(getCarModel(car))
    local un = R.unidades(larg)
    local tm0 = getCarModel(t)
    local so = R.SO_MODELOS[tm0]
    if so and not so[getCarModel(car)] then aviso('~r~Esta carreta so leva jet ski.') return end
    local lado, motivo = R.alocar(lista, un, R.CAPACIDADE_DE[tm0])
    if not lado then aviso('~r~' .. motivo) return end
    local tm = getCarModel(t)
    local _, _, _, _, topo = dims(tm)
    local piso = R.PISO[tm]
    if piso then topo = piso.z end
    local cx, cy, cz = getCarCoordinates(car)
    local tx, ty, tz = getCarCoordinates(t)
    -- alinha com a carreta (0 = frente para o engate, 180 = de ré): a direção em que o veículo estava ao carregar o deixava torto e de lado
    local rz = (getCarHeading(car) - getCarHeading(t) + 180) % 360 - 180
    rz = math.abs(rz) <= 90 and 0.0 or 180.0
    local oz = topo - minz + 0.03
    attachCarToCar(car, t, R.offsetLado(lado) + (piso and piso.x or 0.0), piso and piso.y or 0.0, oz, 0.0, 0.0, rz)
    lista[#lista + 1] = { car = car, un = un, lado = lado }
    aviso('Veículo ~g~preso~w~ na carreta. ~y~INSERT~w~ para soltar.')
  end

  local function descarregar(car, t, lista, i)
    local _, tl = dims(getCarModel(t))
    local _, cl = dims(getCarModel(car))
    local x, y, z = getOffsetFromCarInWorldCoords(t, 0, -(tl / 2 + cl / 2 + 1.0), 0.6)
    detachCar(car, x, y, z, true)
    setCarHeading(car, getCarHeading(t))
    table.remove(lista, i)
    aviso('Veículo ~y~solto~w~.')
  end

  -- cria uma carreta de plataforma engatada atrás do carro do jogador
  function o.criar(modelo)
    modelo = modelo or 611
    if not isCharInAnyCar(PLAYER_PED) then aviso('Entre num veículo para chamar a carreta.') return end
    local car = storeCarCharIsInNoSave(PLAYER_PED)
    requestModel(modelo)
    local n = 0
    while not hasModelLoaded(modelo) and n < 80 do wait(0); n = n + 1 end
    if not hasModelLoaded(modelo) then aviso('Não deu para carregar a carreta.') return end
    local x, y, z = getCarCoordinates(car)
    local t = createCar(modelo, x, y, z)
    markModelAsNoLongerNeeded(modelo)
    engatar(car)
    -- não marca como "não mais necessário": o jogo apagava a carreta quando um carro era carregado em cima dela
  end

  function o.limpar() cargas = {}; mao = nil end

  -- por quadro
  -- Reboque na água: o jogo o destruía ao encostar (perda total). Carreta não toma dano de água: a vida fica no máximo.
  local ultimaAgua = 0
  local function protegerAgua()
    local agora = getGameTimer()
    if agora - ultimaAgua < 150 then return end
    ultimaAgua = agora
    for _, v in ipairs(getAllVehicles()) do
      if existe(v) and R.REBOQUES[getCarModel(v)] then
        local ok, na = pcall(isCarInWater, v)
        if ok and na then
          setCarHealth(v, 1000)
          pcall(setCarProofs, v, true, true, true, true, true)
        end
      end
    end
  end

  -- Carreta na mão (HOME): a pé, perto de uma carreta, segura e arrasta/empurra até o lugar certo; HOME de novo solta.
  -- Se você está na ponta do engate, ela vem atrás de você (puxar); se está na traseira, ela vai à sua frente (empurrar).
  local TECLA_MAO = 0x24      -- HOME
  local mao = nil             -- { t, modo = 'puxar'|'empurrar', ty1, ty2 }

  local function carretaMaisPerto(px, py, pz)
    local melhor, md = nil, 6.5 * 6.5
    for _, v in ipairs(getAllVehicles()) do
      if existe(v) and R.REBOQUES[getCarModel(v)] then
        local x, y, z = getCarCoordinates(v)
        local d = (x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2
        if d < md then melhor, md = v, d end
      end
    end
    return melhor
  end

  local function pegarNaMao(t)
    for _, v in ipairs(getAllVehicles()) do   -- se estiver engatada em algum carro, solta antes
      if existe(v) and not R.REBOQUES[getCarModel(v)] and isTrailerAttachedToCab(t, v) then detachTrailerFromCab(t, v) end
    end
    local px, py = getCharCoordinates(PLAYER_PED)
    local lx, ly = R.paraLocal(getCarHeading(t), px - select(1, getCarCoordinates(t)), py - select(2, getCarCoordinates(t)))
    local _, _, _, _, _, y1, y2 = dims(getCarModel(t))
    mao = { t = t, modo = ly > 0 and 'puxar' or 'empurrar', y1 = y1, y2 = y2 }
    aviso(mao.modo == 'puxar' and 'Carreta na mao: ~y~ande~w~ para puxar. ~y~HOME~w~ solta.' or 'Carreta na mao: ~y~ande~w~ para empurrar. ~y~HOME~w~ solta.')
  end

  local function moverNaMao()
    if not mao or not existe(mao.t) or isCharInAnyCar(PLAYER_PED) then mao = nil return false end
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local h = getCharHeading(PLAYER_PED)
    local r = math.rad(h)
    local fx, fy = -math.sin(r), math.cos(r)               -- frente do jogador
    local d = (mao.modo == 'puxar') and -(mao.y2 + 0.9) or (-mao.y1 + 0.9)   -- origem da carreta em relação ao jogador (ao longo da frente)
    setCarCoordinates(mao.t, px + fx * d, py + fy * d, pz - 0.55)
    setCarHeading(mao.t, h)
    pcall(setCarForwardSpeed, mao.t, 0.0)
    return true
  end

  -- A PÉ (o jet ski não deixa o personagem subir em terra): DELETE carrega o veículo mais próximo na carreta mais próxima;
  -- INSERT solta o veículo carregado que estiver perto.
  local function quadroAPe()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    if mao then
      if moverNaMao() then
        printStringNow('~y~HOME~w~ soltar a carreta', 100)
        if isKeyJustPressed(TECLA_MAO) then mao = nil aviso('Carreta ~y~solta~w~.') end
        return
      end
    end
    local tr = carretaMaisPerto(px, py, pz)
    local dica = tr and '   ~y~HOME~w~ pegar a carreta na mao' or ''
    if tr and isKeyJustPressed(TECLA_MAO) then pegarNaMao(tr) return end
    local agora = getGameTimer()
    if agora - ultimo > 2000 then ultimo = agora; limpar_cargas() end
    local melhor, md = nil, 6.5 * 6.5
    for _, v in ipairs(getAllVehicles()) do
      if existe(v) and not R.REBOQUES[getCarModel(v)] then
        local x, y, z = getCarCoordinates(v)
        local d = (x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2
        if d < md then melhor, md = v, d end
      end
    end
    if not melhor then
      if tr then printStringNow(dica, 100) end
      return
    end
    local t, lista, i = achar_carga(melhor)
    if t then
      printStringNow('~y~INSERT~w~ soltar da carreta' .. dica, 100)
      if isKeyJustPressed(TECLA) then descarregar(melhor, t, lista, i) end
      return
    end
    local x, y, z = getCarCoordinates(melhor)
    local m = getCarModel(melhor)
    local plat, pd = nil, 12 * 12
    for _, v in ipairs(getAllVehicles()) do
      if existe(v) and R.PLATAFORMAS[getCarModel(v)] and not isTrailerAttachedToCab(v, melhor) then
        local so = R.SO_MODELOS[getCarModel(v)]
        if not so or so[m] then
          local vx, vy, vz = getCarCoordinates(v)
          local d = (vx - x) ^ 2 + (vy - y) ^ 2 + (vz - z) ^ 2
          if d < pd then plat, pd = v, d end
        end
      end
    end
    if not plat then
      if tr then printStringNow(dica, 100) end
      return
    end
    printStringNow('~y~DELETE~w~ carregar este veiculo na carreta' .. dica, 100)
    if isKeyJustPressed(TECLA_CARGA) then carregar(melhor, plat) end
  end

  function o.quadro()
    pcall(protegerAgua)
    if isCharInAnyCar(PLAYER_PED) then mao = nil end
    if ctx.emAcao then return end
    if not isCharInAnyCar(PLAYER_PED) then quadroAPe() return end
    local car = storeCarCharIsInNoSave(PLAYER_PED)
    local agora = getGameTimer()
    if agora - ultimo > 2000 then ultimo = agora; limpar_cargas() end
    local x, y, z = getCarCoordinates(car)

    local t, lista, i = achar_carga(car)
    if t then
      printStringNow('~y~INSERT~w~ para soltar da carreta', 100)
      if isKeyJustPressed(TECLA) then descarregar(car, t, lista, i) end
      return
    end

    if getCarSpeed(car) > 3.0 then return end
    local plat = not R.PROPRIOS[getCarModel(car)] and carretaPerto(x, y, z, 10, true, car)
    if plat and not isTrailerAttachedToCab(plat, car) then
      printStringNow('~y~DELETE~w~ carregar na carreta   ~y~INSERT~w~ engatar', 100)
      if isKeyJustPressed(TECLA_CARGA) then carregar(car, plat) return end
    end
    if plat then
      local tx, ty, tz = getCarCoordinates(plat)
      local lx, ly = R.paraLocal(getCarHeading(plat), x - tx, y - ty)
      local larg, comp, _, _, _ = dims(getCarModel(plat))
      if R.sobrePlataforma(lx, ly, z - tz, larg / 2, comp / 2) then
        printStringNow('~y~INSERT~w~ para prender na carreta', 100)
        if isKeyJustPressed(TECLA) then carregar(car, plat) end
        return
      end
    end
    if carretaPerto(x, y, z, 12, false, car) then
      printStringNow('~y~INSERT~w~ para engatar / soltar o reboque', 100)
      if isKeyJustPressed(TECLA) then engatar(car) end
    end
  end

  return o
end

return M
