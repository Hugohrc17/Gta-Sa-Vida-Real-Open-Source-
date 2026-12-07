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
    if ok and x1 then return x2 - x1, y2 - y1, z2 - z1, z1, z2 end
    return 1.8, 4.2, 1.5, -0.8, 0.7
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
    local _, cl = dims(getCarModel(car))
    local _, tl = dims(getCarModel(t))
    local px, py, pz = getOffsetFromCarInWorldCoords(car, 0, -(cl / 2 + tl / 2 + 0.3), 0)
    local tx, ty = getCarCoordinates(t)
    local carregada = cargas[t] and #cargas[t] > 0
    -- se já está colada atrás do carro, só engata (mexer nela de novo a jogava para o lado); com carga em cima também não a teletransporta
    if not carregada and (tx - px) ^ 2 + (ty - py) ^ 2 > 2.5 ^ 2 then
      setCarCoordinates(t, px, py, pz)
      setCarHeading(t, getCarHeading(car))
    end
    attachTrailerToCab(t, car)
    wait(150)
    -- se a física a jogou longe, recoloca e engata de novo
    if existe(t) then
      local ax, ay, az = getCarCoordinates(t)
      local bx, by, bz = getCarCoordinates(car)
      if (ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2 > (cl / 2 + tl / 2 + 5) ^ 2 then
        setCarCoordinates(t, px, py, pz + 0.3)
        setCarHeading(t, getCarHeading(car))
        attachTrailerToCab(t, car)
      end
    end
    aviso('Reboque ~g~engatado~w~.')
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

  function o.limpar() cargas = {} end

  -- por quadro
  -- A PÉ (o jet ski não deixa o personagem subir em terra): DELETE carrega o veículo mais próximo na carreta mais próxima;
  -- INSERT solta o veículo carregado que estiver perto.
  local function quadroAPe()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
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
    if not melhor then return end
    local t, lista, i = achar_carga(melhor)
    if t then
      printStringNow('~y~INSERT~w~ soltar da carreta', 100)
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
    if not plat then return end
    printStringNow('~y~DELETE~w~ carregar este veiculo na carreta', 100)
    if isKeyJustPressed(TECLA_CARGA) then carregar(melhor, plat) end
  end

  function o.quadro()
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
