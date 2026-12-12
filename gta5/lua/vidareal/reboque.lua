-- vidareal/reboque.lua - Reboque no GTA 5: engatar carreta em qualquer carro e carregar carro, moto, jet ski e lancha.
-- Dentro de um veículo, perto de uma carreta (boattrailer, tr2, trflat):
--   INSERT  veículo carregado na carreta -> desce atrás dela
--           veículo com carreta engatada  -> desengata
--           perto de uma carreta          -> engata (a carreta vem para trás do carro)
--   (gancho físico) PageUp/PageDown = altura do engate na carreta, Home/End = posição dele, numpad 8/2 = altura da bola no carro
--   DELETE  carrega o veículo em que você está na carreta mais próxima (o piso vem de CARGA; ajuste fino abaixo)
-- Ajuste fino da altura/posição da carga (guardado no save por modelo de carreta): PageUp/PageDown = altura, Home/End = frente/trás.
-- Qualquer falha é ignorada e o jogo segue. A carga não é guardada no save: ao reaparecer, a carreta volta vazia.

local D = require 'vidareal.desenho'

local M = {}
local log = function() end

-- carretas que o mod reconhece; z = altura do piso (em relação ao centro da carreta), y = deslocamento para frente
local CARGA = {
  boattrailer = { z = 0.55, y = 0.0 },
  tr2 = { z = 1.05, y = 0.0 },
  trflat = { z = 1.05, y = 0.0 },
  trailersmall = { z = 0.55, y = 0.0 },
  cartrailer = { z = 0.75, y = -0.9 },
  baletrailer = { z = 0.75, y = 0.0 },
}
local RAIO = 12.0
local TECLA_INSERT, TECLA_DELETE = 0x2D, 0x2E
local PGUP, PGDN, HOME, END = 0x21, 0x22, 0x24, 0x23

local hashes
local function porHash(h)
  if not hashes then
    hashes = {}
    for nome in pairs(CARGA) do hashes[MISC.GET_HASH_KEY(nome) % 4294967296] = nome end
  end
  return hashes[(h or 0) % 4294967296]
end

local function q(f, ...) local ok, a, b, c = pcall(f, ...) if ok then return a, b, c end end
local function existe(h) return h and h ~= 0 and q(ENTITY.DOES_ENTITY_EXIST, h) end
local function dist2(a, b) return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 end
local function aviso(txt) D.notificar(txt) end

local function carretaMaisPerto(v)
  local ok, lista = pcall(worldGetAllVehicles)
  if not ok or type(lista) ~= 'table' then return nil end
  local p = ENTITY.GET_ENTITY_COORDS(v, true)
  local melhor, md = nil, RAIO * RAIO
  for _, t in ipairs(lista) do
    t = tonumber(t)
    if t and t ~= v and porHash(q(ENTITY.GET_ENTITY_MODEL, t)) then
      local d = dist2(p, ENTITY.GET_ENTITY_COORDS(t, true))
      if d < md then melhor, md = t, d end
    end
  end
  return melhor
end

-- tamanho do modelo (comprimento, altura abaixo do centro); valores padrão se o native falhar
-- comprimentos conhecidos (m), usados quando o native de medidas não devolve nada
local COMPRIMENTO = { ['23rngr'] = 5.4, hrv2024 = 4.35, boattrailer = 5.0, tr2 = 8.5, trflat = 8.0, trailersmall = 3.2, cartrailer = 6.2, baletrailer = 6.0, seashark = 3.0, dinghy = 4.2,
  sanchez = 2.1, bati = 2.1, panto = 3.2, blista = 3.9, issi2 = 3.8, granger = 5.2, bison = 5.4, sandking = 5.4 }
local porNome
local function comprimentoConhecido(modelo)
  if not porNome then
    porNome = {}
    for nome, len in pairs(COMPRIMENTO) do porNome[MISC.GET_HASH_KEY(nome) % 4294967296] = len end
  end
  return porNome[(modelo or 0) % 4294967296]
end

local medidaLogada = false
local function empacotar(...) return { n = select('#', ...), ... } end

-- medidas do modelo: o LuaV pode devolver (mínimo, máximo) como dois vetores ou como 6 números; aceita os dois e registra o formato
local function medidas(modelo)
  local tentativas = {
    function() return empacotar(MISC.GET_MODEL_DIMENSIONS(modelo)) end,
    function() return empacotar(MISC.GET_MODEL_DIMENSIONS(modelo, 0, 0)) end,
    function() return empacotar(MISC.GET_MODEL_DIMENSIONS(modelo, { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 })) end,
  }
  for idx, f in ipairs(tentativas) do
    local ok, r = pcall(f)
    if ok and r then
      if not medidaLogada then
        local tipos = {}
        for n = 1, r.n do tipos[#tipos + 1] = type(r[n]) end
        log('reboque: GET_MODEL_DIMENSIONS tentativa ' .. idx .. ' devolveu ' .. r.n .. ' valores (' .. table.concat(tipos, ',') .. ')')
      end
      local nums = {}
      for n = 1, r.n do if type(r[n]) == 'number' then nums[#nums + 1] = r[n] end end
      local tabs = {}
      for n = 1, r.n do if type(r[n]) == 'table' and r[n].y then tabs[#tabs + 1] = r[n] end end
      if #tabs >= 2 and tabs[2].y - tabs[1].y > 0.5 then return tabs[1], tabs[2] end
      if #nums >= 6 and nums[5] - nums[2] > 0.5 then
        return { x = nums[1], y = nums[2], z = nums[3] }, { x = nums[4], y = nums[5], z = nums[6] }
      end
      if #nums >= 7 and nums[6] - nums[3] > 0.5 then      -- o primeiro número é um retorno de sucesso
        return { x = nums[2], y = nums[3], z = nums[4] }, { x = nums[5], y = nums[6], z = nums[7] }
      end
    end
  end
end

local function dims(modelo)
  local a, b = medidas(modelo)
  if a then
    medidaLogada = true
    return b.y - a.y, a.z, b.y, a.y
  end
  local len = comprimentoConhecido(modelo)
  if not medidaLogada then medidaLogada = true log('reboque: GET_MODEL_DIMENSIONS nao devolveu medidas utilizaveis; usando a tabela de comprimentos') end
  return len or 4.8, -0.8, (len or 4.8) / 2, -(len or 4.8) / 2
end

local function ajuste(c, nome)
  c.gta5 = c.gta5 or {}
  c.gta5.reboque = c.gta5.reboque or {}
  local a = c.gta5.reboque[nome]
  if not a then a = { z = CARGA[nome].z, y = CARGA[nome].y, v2 = true } c.gta5.reboque[nome] = a end
  if nome == 'cartrailer' and not a.v2 then a.y, a.v2 = a.y - 0.9, true end     -- 2026-12-08: a caixa da frente empurrava a carga
  return a
end

M.carga = {}      -- carga[carreta] = veículo

local function carregado(v)
  for t, cv in pairs(M.carga) do if cv == v then return t end end
end

local function aplicarCarga(c, t, v)
  local nome = porHash(ENTITY.GET_ENTITY_MODEL(t))
  local aj = ajuste(c, nome)
  local _, minz = dims(ENTITY.GET_ENTITY_MODEL(v))
  ENTITY.ATTACH_ENTITY_TO_ENTITY(v, t, 0, 0.0, aj.y, aj.z - minz, 0.0, 0.0, 0.0, false, false, true, false, 2, true, 1)
end

local function carregar(c, v)
  local t = carretaMaisPerto(v)
  if not t then aviso('Nenhuma carreta por perto (até ' .. math.floor(RAIO) .. ' m).') return end
  if M.carga[t] and existe(M.carga[t]) then aviso('Esta carreta já está carregada.') return end
  local ped = PLAYER.PLAYER_PED_ID()
  if VEHICLE.IS_VEHICLE_ATTACHED_TO_TRAILER(v) then VEHICLE.DETACH_VEHICLE_FROM_TRAILER(v) end
  -- põe o veículo em cima da carreta (mesma direção) e prende
  local p = ENTITY.GET_ENTITY_COORDS(t, true)
  ENTITY.SET_ENTITY_COORDS_NO_OFFSET(v, p.x, p.y, p.z + 2.0, false, false, false)
  ENTITY.SET_ENTITY_HEADING(v, ENTITY.GET_ENTITY_HEADING(t))
  aplicarCarga(c, t, v)
  M.carga[t] = v
  aviso('Veículo carregado. INSERT desce; PageUp/PageDown ajusta a altura.')
  log('reboque: carregou', v, 'em', t)
end

local function descer(c, v)
  local t = carregado(v)
  ENTITY.DETACH_ENTITY(v, true, true)
  if t and existe(t) then
    local p = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(t, 0.0, -(select(1, dims(ENTITY.GET_ENTITY_MODEL(t))) / 2 + 3.5), 0.4)
    ENTITY.SET_ENTITY_COORDS_NO_OFFSET(v, p.x, p.y, p.z, false, false, false)
    ENTITY.SET_ENTITY_HEADING(v, ENTITY.GET_ENTITY_HEADING(t))
    q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, v, 5.0)
    M.carga[t] = nil
  end
  aviso('Veículo descido da carreta.')
end

-- engate: tenta o gancho nativo; se o carro não tem gancho (add-ons como a Ranger), prende a carreta de forma rígida atrás dele
M.rigido = {}      -- rigido[carreta] = veículo que puxa (engate físico; o nome ficou do início)
M.rigidoDist = {}  -- distância de cada engate

-- ajuste fino do gancho físico por modelo de carreta (c.gta5.reboque_gancho):
--   z = altura do ponto de engate na carreta, y = deslocamento dele ao longo da carreta, zc = altura da bola no carro
local function ajusteEngate(c, nome)
  c.gta5 = c.gta5 or {}
  c.gta5.reboque_gancho = c.gta5.reboque_gancho or {}
  local a = c.gta5.reboque_gancho[nome]
  if not a then a = { z = 0.0, y = 0.4, zc = -0.25, v2 = true } c.gta5.reboque_gancho[nome] = a end
  if not a.v2 then a.y, a.v2 = a.y + 0.4, true end
  if nome == 'cartrailer' and not a.v3 then a.y, a.v3 = 0.0, true end     -- 2026-12-08: engate pelos ossos do modelo        -- 2026-12-08: ponta da carreta um pouco mais para trás (estava dentro do carro)
  return a
end

-- posição (relativa ao veículo) do primeiro osso existente da lista; nil se nenhum existir
local function osso(ent, nomes, sinalY)
  for _, nome in ipairs(nomes) do
    local idx = q(ENTITY.GET_ENTITY_BONE_INDEX_BY_NAME, ent, nome)
    if idx and idx ~= -1 then
      local w = q(ENTITY.GET_WORLD_POSITION_OF_ENTITY_BONE, ent, idx)
      if type(w) == 'table' then
        local l = q(ENTITY.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS, ent, w.x, w.y, w.z)
        if type(l) == 'table' and l.y and l.y * sinalY > 0.3 then return l, nome end
      end
    end
  end
end

-- junta física: a carreta fica presa por um ponto e gira livre (acompanha as curvas, balança com o terreno)
local function aplicarEngate(c, t, v)
  local aj = ajusteEngate(c, porHash(ENTITY.GET_ENTITY_MODEL(t)) or 'x')
  local compT, _, frenteT = dims(ENTITY.GET_ENTITY_MODEL(t))
  local comp, _, _, tras = dims(ENTITY.GET_ENTITY_MODEL(v))
  -- pontos reais do engate pelos ossos do modelo (a medida de comprimento é só um chute); se não houver osso, usa o chute
  local bt, nt = osso(t, { 'attach_female', 'hitch', 'tow_arm', 'misc_a' }, 1)
  local bc, nc = osso(v, { 'attach_male', 'bumper_r', 'boot', 'misc_b' }, -1)
  local yt = (M.frente[t] or (bt and bt.y) or frenteT) + aj.y
  local zt = (bt and bt.z or 0.0) + aj.z
  local yc = bc and bc.y or tras
  local zc = bc and (bc.z + aj.zc + 0.25) or aj.zc
  if not M.logOsso then M.logOsso = true log('reboque: ossos do engate carreta=' .. tostring(nt) .. ' carro=' .. tostring(nc)) end
  ENTITY.DETACH_ENTITY(t, true, true)
  -- no jogo o primeiro trio de coordenadas vale para o veículo e o segundo para a carreta (testado: na ordem inversa a traseira da
  -- carreta grudava na frente do carro)
  ENTITY.ATTACH_ENTITY_TO_ENTITY_PHYSICALLY(t, v, 0, 0, 0.0, yc, zc, 0.0, yt, zt, 0.0, 0.0, 0.0,
    100000.0, false, true, false, true, 2)
end

M.frente = {}      -- frente da carreta (y local), medida em jogo por raio de teste

local function lerResultadoRaio(h)
  local tentativas = {
    function() return empacotar(SHAPETEST.GET_SHAPE_TEST_RESULT(h, 0, 0, 0, 0)) end,
    function() return empacotar(SHAPETEST.GET_SHAPE_TEST_RESULT(h, false, { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }, 0)) end,
  }
  for idx, f in ipairs(tentativas) do
    local ok, r = pcall(f)
    if ok and r and r.n > 0 then
      local nums, bools, tab = {}, 0, nil
      for n = 1, r.n do
        if type(r[n]) == 'number' then nums[#nums + 1] = r[n]
        elseif type(r[n]) == 'boolean' then bools = bools + 1
        elseif type(r[n]) == 'table' and r[n].x and not tab then tab = r[n] end
      end
      if not M.logRaio then
        local tipos = {}
        for n = 1, r.n do tipos[#tipos + 1] = type(r[n]) .. (type(r[n]) ~= 'table' and (':' .. tostring(r[n])) or '') end
        log('reboque: raio de teste (tentativa ' .. idx .. ') devolveu ' .. r.n .. ' valores (' .. table.concat(tipos, ',') .. ')')
      end
      if tab then return tab end
      local k = bools > 0 and 2 or 3
      if #nums >= k + 2 then return { x = nums[k], y = nums[k + 1], z = nums[k + 2] } end
    end
  end
end

-- frente da carreta: dispara raios ao longo do eixo dela, de 12 m à frente até o centro; o primeiro ponto atingido é a ponta (cabeçalho)
local function medirFrente(v, t)
  local melhor
  for _, z in ipairs({ 0.4, 0.8, 1.2 }) do
    local a = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(t, 0.0, 12.0, z)
    local b = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(t, 0.0, 0.0, z)
    local ok, h = pcall(SHAPETEST.START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE, a.x, a.y, a.z, b.x, b.y, b.z, 2, v, 7)
    if ok and h then
      local hit = lerResultadoRaio(h)
      if hit then
        local l = q(ENTITY.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS, t, hit.x, hit.y, hit.z)
        if type(l) == 'table' and l.y and l.y > 0.5 and l.y < 11.5 and math.abs(l.x) < 3.0 then
          if not melhor or l.y > melhor then melhor = l.y end
        end
      end
    end
  end
  M.logRaio = true
  if melhor then return melhor, 'raio' end
  -- plano B: o osso mais à frente do modelo
  local n = q(ENTITY.GET_ENTITY_BONE_COUNT, t)
  if type(n) == 'number' and n > 0 then
    local maxY
    for i = 0, n - 1 do
      local w = q(ENTITY.GET_WORLD_POSITION_OF_ENTITY_BONE, t, i)
      if type(w) == 'table' then
        local l = q(ENTITY.GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS, t, w.x, w.y, w.z)
        if type(l) == 'table' and l.y and l.y < 11 and (not maxY or l.y > maxY) then maxY = l.y end
      end
    end
    if maxY and maxY > 0.5 then return maxY, 'ossos' end
  end
  local _, _, frenteT = dims(ENTITY.GET_ENTITY_MODEL(t))
  return frenteT, 'estimativa'
end

local function puxando(v)
  for t, cv in pairs(M.rigido) do if cv == v then return t end end
end

local function engatar(v)
  local t = carretaMaisPerto(v)
  if not t then aviso('Nenhuma carreta por perto (até ' .. math.floor(RAIO) .. ' m).') return end
  -- fase 1: afasta a carreta (com espaço livre atrás do carro) para medir a ponta dela com raios de teste
  local comp = dims(ENTITY.GET_ENTITY_MODEL(v))
  local p = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(v, 0.0, -(comp / 2 + 16.0), 0.0)
  ENTITY.SET_ENTITY_COORDS_NO_OFFSET(t, p.x, p.y, p.z, false, false, false)
  ENTITY.SET_ENTITY_HEADING(t, ENTITY.GET_ENTITY_HEADING(v))
  q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, t, 5.0)
  M.engatando = { v = v, t = t, fase = 'medir', ate = MISC.GET_GAME_TIMER() + 700 }
end

local function desengatar(v)
  local t = puxando(v)
  if t then
    ENTITY.DETACH_ENTITY(t, true, true)
    M.rigido[t] = nil
    q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, t, 5.0)
  end
  if VEHICLE.IS_VEHICLE_ATTACHED_TO_TRAILER(v) then VEHICLE.DETACH_VEHICLE_FROM_TRAILER(v) end
  aviso('Carreta desengatada.')
end

local function ajustar(c, v)
  local t = carregado(v)
  if not t or not existe(t) then return end
  local nome = porHash(ENTITY.GET_ENTITY_MODEL(t))
  local aj = ajuste(c, nome)
  local mudou = false
  if wasKeyPressed(PGUP) then aj.z, mudou = aj.z + 0.05, true end
  if wasKeyPressed(PGDN) then aj.z, mudou = aj.z - 0.05, true end
  if wasKeyPressed(HOME) then aj.y, mudou = aj.y + 0.1, true end
  if wasKeyPressed(END) then aj.y, mudou = aj.y - 0.1, true end
  if mudou then
    aplicarCarga(c, t, v)
    require('vidareal.save').sujo = true
    D.ajuda(string.format('Carga: altura %.2f, posição %.1f', aj.z, aj.y))
  end
end

function M.quadro(c, fnLog)
  log = fnLog or log
  local ped = PLAYER.PLAYER_PED_ID()
  -- engate em fases: 'medir' (acha a ponta da carreta e a encosta no carro) e 'nativo' (confere se o gancho nativo pegou)
  local e = M.engatando
  if e and MISC.GET_GAME_TIMER() > e.ate then
    if not (existe(e.v) and existe(e.t)) then M.engatando = nil
    elseif e.fase == 'medir' then
      local frente, como = medirFrente(e.v, e.t)
      M.frente[e.t] = frente
      local bc = osso(e.v, { 'attach_male', 'bumper_r', 'boot', 'misc_b' }, -1)
      local comp, _, _, tras = dims(ENTITY.GET_ENTITY_MODEL(e.v))
      local yc = bc and bc.y or tras
      e.dist = frente - yc                 -- centro da carreta atrás do carro: a ponta fica na bola do engate
      log(string.format('reboque: frente da carreta %.2f (%s), traseira do carro %.2f, distancia %.2f', frente, como, yc, e.dist))
      local p = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(e.v, 0.0, -e.dist, 0.0)
      ENTITY.SET_ENTITY_COORDS_NO_OFFSET(e.t, p.x, p.y, p.z, false, false, false)
      ENTITY.SET_ENTITY_HEADING(e.t, ENTITY.GET_ENTITY_HEADING(e.v))
      q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, e.t, 5.0)
      VEHICLE.ATTACH_VEHICLE_TO_TRAILER(e.v, e.t, 6.0)
      e.fase, e.ate = 'nativo', MISC.GET_GAME_TIMER() + 1200
    else
      M.engatando = nil
      if VEHICLE.IS_VEHICLE_ATTACHED_TO_TRAILER(e.v) then aviso('Carreta engatada.')
      else
        q(VEHICLE.DETACH_VEHICLE_FROM_TRAILER, e.v)      -- solta o engate nativo que não pegou
        local p = ENTITY.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(e.v, 0.0, -e.dist, 0.0)
        ENTITY.SET_ENTITY_COORDS_NO_OFFSET(e.t, p.x, p.y, p.z, false, false, false)
        ENTITY.SET_ENTITY_HEADING(e.t, ENTITY.GET_ENTITY_HEADING(e.v))
        q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, e.t, 5.0)
        M.rigido[e.t], M.rigidoDist[e.t] = e.v, e.dist
        aplicarEngate(c, e.t, e.v)
        aviso('Carreta engatada. PageUp/PageDown, Home/End e numpad 8/2 ajustam o gancho.')
        log('reboque: engate nativo falhou; junta fisica')
      end
    end
  end
  for t, cv in pairs(M.rigido) do if not existe(t) or not existe(cv) then M.rigido[t] = nil end end
  for t, cv in pairs(M.carga) do if not existe(t) or not existe(cv) then M.carga[t] = nil end end
  if not PED.IS_PED_IN_ANY_VEHICLE(ped, false) then return end
  local v = PED.GET_VEHICLE_PED_IS_IN(ped, false)
  if not v or v == 0 then return end
  if carregado(v) then ajustar(c, v) end
  local tp = puxando(v)
  if tp and existe(tp) then
    local aj = ajusteEngate(c, porHash(ENTITY.GET_ENTITY_MODEL(tp)) or 'x')
    local mudou = false
    if wasKeyPressed(PGUP) then aj.z, mudou = aj.z + 0.05, true end
    if wasKeyPressed(PGDN) then aj.z, mudou = aj.z - 0.05, true end
    if wasKeyPressed(HOME) then aj.y, mudou = aj.y + 0.1, true end
    if wasKeyPressed(END) then aj.y, mudou = aj.y - 0.1, true end
    if wasKeyPressed(0x68) then aj.zc, mudou = aj.zc + 0.05, true end     -- numpad 8
    if wasKeyPressed(0x62) then aj.zc, mudou = aj.zc - 0.05, true end     -- numpad 2
    if mudou then
      aplicarEngate(c, tp, v)
      require('vidareal.save').sujo = true
      D.ajuda(string.format('Gancho: carreta z %.2f y %+.1f | carro z %.2f', aj.z, aj.y, aj.zc))
    end
  end
  if M.engatando then return end
  if wasKeyPressed(TECLA_INSERT) then
    if carregado(v) then descer(c, v)
    elseif puxando(v) or VEHICLE.IS_VEHICLE_ATTACHED_TO_TRAILER(v) then desengatar(v)
    else engatar(v) end
  elseif wasKeyPressed(TECLA_DELETE) then
    if carregado(v) then descer(c, v) else carregar(c, v) end
  end
end

M.CARGA = CARGA
return M
