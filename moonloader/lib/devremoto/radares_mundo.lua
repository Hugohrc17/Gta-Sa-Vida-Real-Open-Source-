-- devremoto/radares_mundo.lua - Radares fixos no mundo: um poste (semáforo) com luz vermelha piscando em cada ponto e um ícone amarelo
-- no mapa. A multa de radar só vale para quem passa por um deles acima do limite (Doc.RADARES).
local Doc = require 'devremoto.documentos'

local M = {}
local MODELO = 1315         -- trafficlight1 (poste com semáforo): fica na pista, sem colisão

function M.criar(ctx)
  local o = {}
  local spots = {}          -- { x, y, z, obj, blip, ok }
  for i, p in ipairs(Doc.RADARES) do spots[i] = { x = p[1], y = p[2], z = 0, ajustado = false } end

  local function ajustar(s)
    s.ajustado = true
    local ok, x, y, z = pcall(getClosestCarNode, s.x, s.y, 30.0)
    if ok and x and (x ~= 0 or y ~= 0) and (x - s.x) ^ 2 + (y - s.y) ^ 2 < 120 ^ 2 then s.x, s.y, s.z, s.ok = x, y, z, true end
  end

  local function criarBlip(s)
    if s.blip or not s.ok then return end
    local ok, b = pcall(addBlipForCoord, s.x, s.y, s.z)
    if ok and b then
      pcall(changeBlipColour, b, 4)       -- amarelo
      pcall(setBlipAsShortRange, b, true)
      s.blip = b
    end
  end

  local function tirarObjeto(s)
    if s.obj then pcall(deleteObject, s.obj); s.obj = nil end
  end

  local ultimo = 0
  function o.quadro()
    if not isPlayerPlaying(PLAYER_HANDLE) then return end
    local agora = getGameTimer()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local interior = getActiveInterior() ~= 0
    if not interior and isCharInAnyCar(PLAYER_PED) then o.avisar(px, py) end
    if agora - ultimo > 1000 then
      ultimo = agora
      for _, s in ipairs(spots) do
        local d2 = (px - s.x) ^ 2 + (py - s.y) ^ 2
        if not s.ajustado and d2 < 200 ^ 2 and not interior then ajustar(s) end
        if s.ok then
          criarBlip(s)
          if d2 < 220 ^ 2 and not interior then
            if not s.obj and requestModel then
              local okm = pcall(function() requestModel(MODELO); local t = 0; while not hasModelLoaded(MODELO) and t < 30 do wait(0); t = t + 1 end end)
              if okm and hasModelLoaded(MODELO) then
                local ok, obj = pcall(createObject, MODELO, s.x, s.y, s.z + 0.2)
                if ok and obj then
                  s.obj = obj
                  pcall(setObjectCollision, obj, false)
                  pcall(freezeObjectPosition, obj, true)
                  pcall(markModelAsNoLongerNeeded, MODELO)
                end
              end
            end
          elseif s.obj then tirarObjeto(s) end
        end
      end
    end
    -- luz vermelha piscante no topo do poste
    if math.floor(agora / 400) % 2 == 0 then
      for _, s in ipairs(spots) do
        if s.obj and (px - s.x) ^ 2 + (py - s.y) ^ 2 < 150 ^ 2 then
          pcall(drawCorona, s.x, s.y, s.z + 5.6, 1.6, 0, 0, 255, 40, 40)
        end
      end
    end
  end

  -- aviso de radar à frente (mostra o limite que você precisa respeitar)
  local avisoAte = 0
  function o.avisar(px, py)
    local agora = getGameTimer()
    if agora < avisoAte then return end
    for _, s in ipairs(spots) do
      local d = math.sqrt((px - s.x) ^ 2 + (py - s.y) ^ 2)
      if d < 230 and d > 8 then
        avisoAte = agora + 900
        pcall(printStringNow, string.format('~y~RADAR A %d M  ~w~LIMITE %d KM/H', math.floor(d / 10) * 10, Doc.LIMITE_KMH), 1100)
        return
      end
    end
  end

  -- true se o jogador está dentro do raio de algum radar (usado na fiscalização)
  function o.perto(px, py)
    for _, s in ipairs(spots) do
      local x, y = s.x, s.y
      if (px - x) ^ 2 + (py - y) ^ 2 < Doc.RAIO_RADAR ^ 2 then return true end
    end
    return false
  end

  function o.limpar()
    for _, s in ipairs(spots) do
      tirarObjeto(s)
      if s.blip then pcall(removeBlip, s.blip); s.blip = nil end
    end
  end

  return o
end

return M
