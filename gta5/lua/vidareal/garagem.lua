-- vidareal/garagem.lua - Carros do Franklin no GTA 5: registro, persistência, bolinha no mapa e localizar.
-- O registro usa a regra do SA (devremoto.carros.registrar: emplacamento pago na conta, placa nova).
-- O mod guarda modelo, cores, peças da oficina, placa e onde o carro foi estacionado (c.garagem.lista[i].gta5),
-- e recria o carro quando o jogador chega perto. Não depende de garagem de casa nem do save do jogo.
-- Se o carro já existir no mundo (ex.: o jogo restaurou o carro em que você salvou), ele é adotado, não duplicado.
--
-- Garagens nativas (casas do Franklin): o jogo guarda o carro e o tira do mundo. Para não duplicar:
--  * dirigindo, o mod SOLTA o carro (a garagem do jogo pode pegá-lo); ao descer fora de interior, o mod pega de volta;
--  * se o carro some com o jogador PERTO (< 60 m) -> foi guardado pelo jogo: car.gta5.no_jogo = true e o mod NÃO recria;
--  * se some com o jogador LONGE -> o jogo descartou (ex.: casa add-on sem garagem que salva): o mod recria onde ficou;
--  * quando o jogo tirar o carro da garagem, ele é reconhecido pela placa e volta a ser acompanhado.

local CR = require 'devremoto.carros'
local D = require 'vidareal.desenho'
local MOD = require 'vidareal.modelos'
local G = { h = {}, blip = {}, prox = 0, sujo = false, dentroDe = nil, ultPos = nil }

local DIST_CRIAR = 120          -- metros: recria o carro quando o jogador chega a essa distância
local log = function() end

local function depois(ok, ...) if ok then return ... end end
local function q(f, ...) return depois(pcall(f, ...)) end   -- chama um native sem derrubar o script se algo der errado

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

local function meus(c)
  local r = {}
  for _, car in ipairs((c.garagem and c.garagem.lista) or {}) do
    if car.gta5 and not car.perdido then r[#r + 1] = car end
  end
  return r
end
G.meus = meus

local function existe(h) return h and h ~= 0 and q(ENTITY.DOES_ENTITY_EXIST, h) end

------------------------------------------------------------------------
-- nome do modelo
------------------------------------------------------------------------
local function rotulo(lbl)
  if not lbl or lbl == '' or lbl == 'CARNOTFOUND' then return nil end
  local t = q(HUD.GET_FILENAME_FOR_AUDIO_CONVERSATION, lbl)
  if t and t ~= '' and t ~= 'NULL' then return t end
  return nil
end

function G.nomeModelo(hash)
  local f = MOD.ficha(hash)
  if f then return f.nome end
  local disp = q(VEHICLE.GET_DISPLAY_NAME_FROM_VEHICLE_MODEL, hash) or ''
  local nome = rotulo(disp) or (disp ~= '' and disp ~= 'CARNOTFOUND' and disp) or 'Veículo'
  local marca = rotulo(q(VEHICLE.GET_MAKE_NAME_FROM_VEHICLE_MODEL, hash))
  if marca and not nome:find(marca, 1, true) then nome = marca .. ' ' .. nome end
  return nome
end

------------------------------------------------------------------------
-- visual (cores e peças da oficina)
------------------------------------------------------------------------
local TOGGLES = { 18, 20, 22 }   -- turbo, fumaça dos pneus, xenon

function G.capturar(v)
  local s = { mods = {}, toggles = {}, neon = {} }
  s.cor1, s.cor2 = q(VEHICLE.GET_VEHICLE_COLOURS, v, 0, 0)
  s.perola, s.corRoda = q(VEHICLE.GET_VEHICLE_EXTRA_COLOURS, v, 0, 0)
  if q(VEHICLE.GET_IS_VEHICLE_PRIMARY_COLOUR_CUSTOM, v) then s.rgb1 = { q(VEHICLE.GET_VEHICLE_CUSTOM_PRIMARY_COLOUR, v, 0, 0, 0) } end
  if q(VEHICLE.GET_IS_VEHICLE_SECONDARY_COLOUR_CUSTOM, v) then s.rgb2 = { q(VEHICLE.GET_VEHICLE_CUSTOM_SECONDARY_COLOUR, v, 0, 0, 0) } end
  s.tipoRoda = q(VEHICLE.GET_VEHICLE_WHEEL_TYPE, v)
  s.vidro = q(VEHICLE.GET_VEHICLE_WINDOW_TINT, v)
  s.placaTipo = q(VEHICLE.GET_VEHICLE_NUMBER_PLATE_TEXT_INDEX, v)
  s.livery = q(VEHICLE.GET_VEHICLE_LIVERY, v)
  for i = 0, 49 do
    local m = q(VEHICLE.GET_VEHICLE_MOD, v, i)
    if m and m >= 0 then s.mods[tostring(i)] = m end
  end
  s.rodaCustom = q(VEHICLE.GET_VEHICLE_MOD_VARIATION, v, 23) and true or false
  for _, i in ipairs(TOGGLES) do
    if q(VEHICLE.IS_TOGGLE_MOD_ON, v, i) then s.toggles[#s.toggles + 1] = i end
  end
  s.fumaca = { q(VEHICLE.GET_VEHICLE_TYRE_SMOKE_COLOR, v, 0, 0, 0) }
  for i = 0, 3 do s.neon[i + 1] = q(VEHICLE.GET_VEHICLE_NEON_ENABLED, v, i) and true or false end
  s.neonCor = { q(VEHICLE.GET_VEHICLE_NEON_COLOUR, v, 0, 0, 0) }
  s.xenon = q(VEHICLE.GET_VEHICLE_XENON_LIGHT_COLOR_INDEX, v)
  return s
end

function G.aplicar(v, s, placa)
  if not s then return end
  q(VEHICLE.SET_VEHICLE_MOD_KIT, v, 0)
  if s.tipoRoda then q(VEHICLE.SET_VEHICLE_WHEEL_TYPE, v, s.tipoRoda) end
  for k, m in pairs(s.mods or {}) do q(VEHICLE.SET_VEHICLE_MOD, v, tonumber(k), m, s.rodaCustom or false) end
  for _, i in ipairs(s.toggles or {}) do q(VEHICLE.TOGGLE_VEHICLE_MOD, v, i, true) end
  if s.cor1 then q(VEHICLE.SET_VEHICLE_COLOURS, v, s.cor1, s.cor2 or s.cor1) end
  if s.perola then q(VEHICLE.SET_VEHICLE_EXTRA_COLOURS, v, s.perola, s.corRoda or 0) end
  if s.rgb1 and s.rgb1[1] then q(VEHICLE.SET_VEHICLE_CUSTOM_PRIMARY_COLOUR, v, s.rgb1[1], s.rgb1[2], s.rgb1[3]) end
  if s.rgb2 and s.rgb2[1] then q(VEHICLE.SET_VEHICLE_CUSTOM_SECONDARY_COLOUR, v, s.rgb2[1], s.rgb2[2], s.rgb2[3]) end
  if s.vidro then q(VEHICLE.SET_VEHICLE_WINDOW_TINT, v, s.vidro) end
  if s.placaTipo then q(VEHICLE.SET_VEHICLE_NUMBER_PLATE_TEXT_INDEX, v, s.placaTipo) end
  if s.livery and s.livery >= 0 then q(VEHICLE.SET_VEHICLE_LIVERY, v, s.livery) end
  if s.fumaca and s.fumaca[1] then q(VEHICLE.SET_VEHICLE_TYRE_SMOKE_COLOR, v, s.fumaca[1], s.fumaca[2], s.fumaca[3]) end
  for i, on in ipairs(s.neon or {}) do q(VEHICLE.SET_VEHICLE_NEON_ENABLED, v, i - 1, on) end
  if s.neonCor and s.neonCor[1] then q(VEHICLE.SET_VEHICLE_NEON_COLOUR, v, s.neonCor[1], s.neonCor[2], s.neonCor[3]) end
  if s.xenon then q(VEHICLE.SET_VEHICLE_XENON_LIGHT_COLOR_INDEX, v, s.xenon) end
  if placa then q(VEHICLE.SET_VEHICLE_NUMBER_PLATE_TEXT, v, placa) end
end

------------------------------------------------------------------------
-- bolinhas no mapa
------------------------------------------------------------------------
local function tirarBlip(id)
  local b = G.blip[id]
  if b then q(HUD.REMOVE_BLIP, b.id) end
  G.blip[id] = nil
end

local function nomearBlip(b, nome)
  q(HUD.SET_BLIP_SPRITE, b, 225)            -- carro pessoal
  q(HUD.SET_BLIP_COLOUR, b, 3)              -- azul
  q(HUD.SET_BLIP_AS_SHORT_RANGE, b, false)
  q(HUD.BEGIN_TEXT_COMMAND_SET_BLIP_NAME, 'STRING')
  q(HUD.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME, nome)
  q(HUD.END_TEXT_COMMAND_SET_BLIP_NAME, b)
end

local function garantirBlip(car)
  local h = G.h[car.id]
  local tipo = existe(h) and 'carro' or (car.gta5.no_jogo and 'garagem' or 'lugar')
  local b = G.blip[car.id]
  if b and b.tipo == tipo and q(HUD.DOES_BLIP_EXIST, b.id) then return end
  tirarBlip(car.id)
  local id
  if tipo == 'carro' then id = q(HUD.ADD_BLIP_FOR_ENTITY, h)
  elseif car.pos then id = q(HUD.ADD_BLIP_FOR_COORD, car.pos.x, car.pos.y, car.pos.z) end
  if id and id ~= 0 then
    nomearBlip(id, car.gta5.no_jogo and (car.nome .. ' (garagem)') or car.nome)
    G.blip[car.id] = { id = id, tipo = tipo }
  end
end

------------------------------------------------------------------------
-- adotar ou criar o carro no mundo
------------------------------------------------------------------------
local function distancia2(a, b) return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 end

G.dono = {}          -- [id] = true quando o mod segura o carro (mission entity)
G.visto = {}         -- [id] = última posição em que o carro existia

local function tomarPosse(car, v)
  G.h[car.id] = v
  q(VEHICLE.SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER, v, true)
  -- dentro de interior (garagem) quem cuida é o jogo
  if (q(INTERIOR.GET_INTERIOR_FROM_ENTITY, v) or 0) ~= 0 then G.dono[car.id] = nil return end
  q(ENTITY.SET_ENTITY_AS_MISSION_ENTITY, v, true, true)   -- o jogo não some com ele
  G.dono[car.id] = true
end

local function soltar(car, v)
  if G.dono[car.id] then q(ENTITY.SET_ENTITY_AS_NO_LONGER_NEEDED, v) end
  G.dono[car.id] = nil
end

-- procura no mundo o carro (mesma placa, ou mesmo modelo parado onde ele foi deixado)
local function adotar(car)
  local ok, lista = pcall(worldGetAllVehicles)
  if not ok or type(lista) ~= 'table' then return nil end
  local perto
  for _, v in ipairs(lista) do
    v = tonumber(v)
    if v and ((q(ENTITY.GET_ENTITY_MODEL, v) or 0) % 4294967296) == (car.gta5.modelo % 4294967296) and not q(ENTITY.IS_ENTITY_DEAD, v, false) then
      if trim(q(VEHICLE.GET_VEHICLE_NUMBER_PLATE_TEXT, v)) == car.placa then return v end
      local p = q(ENTITY.GET_ENTITY_COORDS, v, true)
      if p and car.pos and distancia2(p, car.pos) < 15 * 15 then perto = v end
    end
  end
  return perto
end

local function criar(car)
  local m = car.gta5.modelo
  STREAMING.REQUEST_MODEL(m)
  q(STREAMING.REQUEST_COLLISION_AT_COORD, car.pos.x, car.pos.y, car.pos.z)
  local n = 0
  while not STREAMING.HAS_MODEL_LOADED(m) and n < 300 do coroutine.yield() n = n + 1 end
  if not STREAMING.HAS_MODEL_LOADED(m) then log('modelo não carregou', car.nome, m) return nil end
  local v = VEHICLE.CREATE_VEHICLE(m, car.pos.x, car.pos.y, car.pos.z + 0.3, car.pos.h or 0.0, false, false, false)
  STREAMING.SET_MODEL_AS_NO_LONGER_NEEDED(m)
  if not v or v == 0 then log('falha ao criar', car.nome) return nil end
  -- espera o chão em volta carregar (congelado) antes de assentar: sem colisão pronta o veículo afunda no terreno
  q(ENTITY.FREEZE_ENTITY_POSITION, v, true)
  local w = 0
  while not q(ENTITY.HAS_COLLISION_LOADED_AROUND_ENTITY, v) and w < 120 do
    q(STREAMING.REQUEST_COLLISION_AT_COORD, car.pos.x, car.pos.y, car.pos.z)
    coroutine.yield() w = w + 1
  end
  q(VEHICLE.SET_VEHICLE_ON_GROUND_PROPERLY, v, 5.0)
  q(ENTITY.FREEZE_ENTITY_POSITION, v, false)
  G.aplicar(v, car.gta5.visual, car.placa)
  local est = car.estado or 100
  if est < 100 then
    q(VEHICLE.SET_VEHICLE_BODY_HEALTH, v, est * 10.0)
    q(VEHICLE.SET_VEHICLE_ENGINE_HEALTH, v, math.max(300.0, est * 10.0))
  end
  log('carro recriado:', car.nome, car.placa)
  return v
end

------------------------------------------------------------------------
-- registro (botão do app Meu Carro)
------------------------------------------------------------------------
function G.carroAtual()
  local ped = PLAYER.PLAYER_PED_ID()
  if not PED.IS_PED_IN_ANY_VEHICLE(ped, false) then return nil end
  local v = PED.GET_VEHICLE_PED_IS_IN(ped, false)
  if v and v ~= 0 then return v end
end

function G.registrado(c, v)
  local placa = trim(q(VEHICLE.GET_VEHICLE_NUMBER_PLATE_TEXT, v))
  for _, car in ipairs(meus(c)) do
    if G.h[car.id] == v or car.placa == placa then return car end
  end
end

-- placa que nenhum outro carro da garagem usa
function G.placaUnica(c, car)
  local usadas = {}
  for _, x in ipairs((c.garagem and c.garagem.lista) or {}) do if x ~= car then usadas[x.placa] = true end end
  local p = car.placa
  local n = 0
  while (not p or usadas[p]) and n < 50 do p = CR.placaNova() n = n + 1 end
  return p
end

function G.registrar(c)
  local v = G.carroAtual()
  if not v then return false, 'Entre no carro que quer registrar e toque de novo.' end
  if G.registrado(c, v) then return false, 'Este carro já está no seu nome.' end
  local modelo = ENTITY.GET_ENTITY_MODEL(v)
  local p = ENTITY.GET_ENTITY_COORDS(v, true)
  local pos = { x = p.x, y = p.y, z = p.z, h = ENTITY.GET_ENTITY_HEADING(v) }
  local estado = math.floor((q(VEHICLE.GET_VEHICLE_BODY_HEALTH, v) or 1000) / 10)
  local ok, msg, car = CR.registrar(c, modelo, math.max(0, math.min(100, estado)), nil, nil, pos, 0)
  if not ok then return false, msg end
  car.nome = G.nomeModelo(modelo)
  car.placa = G.placaUnica(c, car)
  car.combustivel = car.combustivel or 60                 -- tanque pela metade, como no registro do SA
  car.gta5 = { modelo = modelo, visual = G.capturar(v) }
  q(VEHICLE.SET_VEHICLE_NUMBER_PLATE_TEXT, v, car.placa)
  tomarPosse(car, v)
  garantirBlip(car)
  G.sujo = true
  log('registrado:', car.nome, car.placa, 'modelo', modelo)
  return true, string.format('%s registrado no seu nome! Placa %s. Emplacamento de $%d pago na conta.',
    car.nome, car.placa, CR.taxa_emplacamento)
end

function G.localizar(car)
  local h = G.h[car.id]
  local p = existe(h) and ENTITY.GET_ENTITY_COORDS(h, true) or car.pos
  if not p then return false end
  q(HUD.SET_NEW_WAYPOINT, p.x, p.y)
  return true
end

------------------------------------------------------------------------
-- laço: manter os carros no mundo e guardar onde foram deixados
------------------------------------------------------------------------
function G.tick(c, fnLog)
  log = fnLog or log
  local agora = MISC.GET_GAME_TIMER()
  if agora < G.prox then return end
  G.prox = agora + 500
  local ped = PLAYER.PLAYER_PED_ID()
  local eu = ENTITY.GET_ENTITY_COORDS(ped, true)
  local atual = G.carroAtual()
  for _, car in ipairs(meus(c)) do
    local h = G.h[car.id]
    if h and existe(h) and q(ENTITY.IS_ENTITY_DEAD, h, false) then
      soltar(car, h)                                            -- destruído: o jogo limpa o que sobrou
      G.h[car.id], h = nil, nil
      local texto = CR.perdaTotal(c, car.id)                    -- seguro paga (ou não); financiamento continua
      log('perda total:', car.nome, texto)
      if texto then D.notificar(texto) end
      G.sujo = true
      tirarBlip(car.id)
      goto proximo
    elseif h and not existe(h) then
      local visto = G.visto[car.id]
      if visto and distancia2(eu, visto) < 60 * 60 then
        car.gta5.no_jogo = true                                 -- a garagem do jogo guardou: não recriar
        car.pos = { x = visto.x, y = visto.y, z = visto.z, h = car.pos and car.pos.h or 0 }
        log('carro guardado pelo jogo (garagem nativa):', car.nome)
      else
        log('carro descartado pelo jogo longe do jogador; será recriado:', car.nome)
      end
      G.h[car.id], G.dono[car.id], h = nil, nil, nil
      if G.dentroDe == car.id then G.dentroDe, G.ultPos = nil, nil end
      G.sujo = true
    end
    if car.gta5.entrega then
      -- carro novo: chega na frente do jogador quando ele está a pé, do lado de fora
      local dentro = (q(INTERIOR.GET_INTERIOR_FROM_ENTITY, ped) or 0) ~= 0
      if atual or dentro then goto proximo end
      local hd = math.rad(ENTITY.GET_ENTITY_HEADING(ped))
      car.pos = { x = eu.x - math.sin(hd) * 6.0, y = eu.y + math.cos(hd) * 6.0, z = eu.z, h = ENTITY.GET_ENTITY_HEADING(ped) + 90.0 }
      car.gta5.entrega = nil
      G.sujo = true
      D.notificar('Seu ' .. car.nome .. ' chegou!')
    end
    if not h and car.pos and distancia2(eu, car.pos) < DIST_CRIAR * DIST_CRIAR then
      local v = adotar(car)
      if v then
        log('carro encontrado no mundo:', car.nome)
        q(VEHICLE.SET_VEHICLE_NUMBER_PLATE_TEXT, v, car.placa)
        if car.gta5.no_jogo then car.gta5.no_jogo = nil G.sujo = true end
      elseif not car.gta5.no_jogo then
        v = criar(car)
      else
        -- a garagem do jogo "guardou" o carro, mas ele pode não voltar (outro save, garagem do add-on que não persiste):
        -- se depois de 8 s por perto nada apareceu, o mod recria o carro
        G.espera = G.espera or {}
        G.espera[car.id] = G.espera[car.id] or agora
        if agora - G.espera[car.id] > 8000 then
          log('carro não voltou da garagem do jogo; recriando:', car.nome)
          car.gta5.no_jogo = nil
          G.sujo = true
          v = criar(car)
        end
      end
      if v and G.espera then G.espera[car.id] = nil end
      if v then tomarPosse(car, v) h = v end
    end
    if h then
      local p = ENTITY.GET_ENTITY_COORDS(h, true)
      G.visto[car.id] = p
      if atual == h then
        -- dirigindo: o mod solta o carro (a garagem do jogo pode guardá-lo) e conta km
        if G.dono[car.id] then soltar(car, h) end
        if G.ultPos then car.km = (car.km or 0) + math.sqrt(distancia2(p, G.ultPos)) / 1000 end
        G.ultPos, G.dentroDe = p, car.id
      else
        if G.dentroDe == car.id then
          -- acabou de sair: guarda as peças (pode ter passado na oficina) e o estado, e pega o carro de volta
          car.gta5.visual = G.capturar(h)
          car.estado = math.max(0, math.min(100, math.floor((q(VEHICLE.GET_VEHICLE_BODY_HEALTH, h) or 1000) / 10)))
          G.dentroDe, G.ultPos, G.sujo = nil, nil, true
          tomarPosse(car, h)
        end
        if (q(ENTITY.GET_ENTITY_SPEED, h) or 0) < 0.5 and (not car.pos or distancia2(p, car.pos) > 4) then
          car.pos = { x = p.x, y = p.y, z = p.z, h = ENTITY.GET_ENTITY_HEADING(h) }
          G.sujo = true
        end
      end
    end
    garantirBlip(car)
    ::proximo::
  end
end

-- venda: tira o carro do mundo e do mapa
function G.removerMundo(car)
  local h = G.h[car.id]
  if existe(h) then
    q(ENTITY.SET_ENTITY_AS_MISSION_ENTITY, h, true, true)
    q(ENTITY.DELETE_ENTITY, h)
  end
  tirarBlip(car.id)
  G.h[car.id], G.dono[car.id], G.visto[car.id] = nil, nil, nil
end

-- oficina: conserta a lataria e o motor (se o carro está no mundo, na hora)
function G.consertar(car)
  car.estado = 100
  local h = G.h[car.id]
  if existe(h) then
    q(VEHICLE.SET_VEHICLE_FIXED, h)
    q(VEHICLE.SET_VEHICLE_DEFORMATION_FIXED, h)
    q(VEHICLE.SET_VEHICLE_BODY_HEALTH, h, 1000.0)
    q(VEHICLE.SET_VEHICLE_ENGINE_HEALTH, h, 1000.0)
  end
  G.sujo = true
end

function G.descarregar()
  for id in pairs(G.blip) do tirarBlip(id) end
  -- solta os carros: nenhum fica preso a um script que deixou de existir (ex.: ao carregar outro save)
  for id, h in pairs(G.h) do
    if G.dono[id] and existe(h) then q(ENTITY.SET_ENTITY_AS_NO_LONGER_NEEDED, h) end
  end
  G.h, G.dono = {}, {}
  -- os carros ficam no mundo: ao recarregar o script eles são adotados de novo (pela placa)
end

return G
