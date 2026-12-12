-- vidareal/posto.lua - Gasolina dos carros registrados no GTA 5 (mesma regra do combustivel.lua do SA).
--  * Dirigindo um carro seu, o tanque esvazia conforme a distância e o jeito de dirigir; vazio, o motor morre.
--  * Parado ao lado de uma bomba de qualquer posto do GTA 5: E abre a bomba (tipo e valor); paga na conta (débito).
--  * Indicador do tanque acima do minimapa enquanto dirige um carro seu.

local F = require 'devremoto.combustivel'
local GAR = require 'vidareal.garagem'
local MOD = require 'vidareal.modelos'
local D = require 'vidareal.desenho'
local T = D.tema

local P = { prox = 0, proxBusca = 0, bomba = false, aberto = false, tipo = 1, valor = 4, sujo = false, ult = nil, ultV = 0 }

-- o mapa do GTA 5 é ~2x o do SA: a autonomia cresce na mesma proporção (Ranger ~43 km, HR-V ~70 km)
F.K_AUTONOMIA, F.AUT_MIN, F.AUT_MAX = 520, 30, 110

local BOMBAS = { 'prop_gas_pump_1a', 'prop_gas_pump_1b', 'prop_gas_pump_1c', 'prop_gas_pump_1d',
  'prop_gas_pump_old2', 'prop_gas_pump_old3', 'prop_vintage_pump' }
local VALORES = { { '$50', 50 }, { '$100', 100 }, { '$200', 200 }, { 'Encher', 'cheio' } }
local CURTO = { gasolina = 'Comum', aditivada = 'Aditivada', etanol = 'Etanol' }

local hashBomba
local function ficha(car) return car.gta5 and MOD.ficha(car.gta5.modelo) end
local function dist2(a, b) return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 end

-- postos do GTA 5 (centro das bombas). Garantia caso o objeto da bomba não seja achado.
local POSTOS = {
  { 49.42, 2778.79, 58.04 }, { 263.89, 2606.46, 44.98 }, { 1039.96, 2671.13, 39.55 }, { 1207.26, 2660.18, 37.90 },
  { 2539.69, 2594.19, 37.94 }, { 2679.86, 3263.95, 55.24 }, { 2005.06, 3773.89, 32.40 }, { 1687.16, 4929.39, 42.08 },
  { 1701.31, 6416.03, 32.76 }, { 179.86, 6602.84, 31.87 }, { -94.46, 6419.59, 31.49 }, { -2555.00, 2334.40, 33.08 },
  { -1800.38, 803.66, 138.65 }, { -1437.62, -276.75, 46.21 }, { -2096.24, -320.29, 13.17 }, { -724.62, -935.16, 19.21 },
  { -526.02, -1211.00, 18.18 }, { -70.21, -1761.79, 29.53 }, { 265.65, -1261.31, 29.29 }, { 819.65, -1028.85, 26.40 },
  { 1208.95, -1402.57, 35.22 }, { 1181.38, -330.85, 69.32 }, { 620.84, 269.10, 103.09 }, { 2581.32, 362.04, 108.47 },
  { 176.63, -1562.03, 29.26 }, { -319.29, -1471.72, 30.55 }, { 1784.32, 3330.55, 41.25 },
}
local RAIO_BOMBA, RAIO_POSTO = 6.0, 16.0

-- bomba perto do carro? 1) objeto de bomba do mapa (GET_CLOSEST_OBJECT_OF_TYPE acha props do mapa; a lista de
-- objetos do mundo não tem); 2) se não achar, estar dentro de um posto conhecido.
local function pertoDeBomba(v)
  if not hashBomba then
    hashBomba = {}
    for _, n in ipairs(BOMBAS) do hashBomba[#hashBomba + 1] = MISC.GET_HASH_KEY(n) end
  end
  local p = ENTITY.GET_ENTITY_COORDS(v, true)
  for _, hsh in ipairs(hashBomba) do
    local ok, obj = pcall(OBJECT.GET_CLOSEST_OBJECT_OF_TYPE, p.x, p.y, p.z, RAIO_BOMBA, hsh, false, false, false)
    if ok and obj and obj ~= 0 then return true, 'bomba' end
  end
  for _, k in ipairs(POSTOS) do
    if (p.x - k[1]) ^ 2 + (p.y - k[2]) ^ 2 < RAIO_POSTO * RAIO_POSTO and math.abs(p.z - k[3]) < 8 then return true, 'posto' end
  end
  return false
end

------------------------------------------------------------------------
-- desenho
------------------------------------------------------------------------
local function indicador(car)
  local def = ficha(car)
  local pct = car.combustivel or 0
  local x, y, w, h = 0.0155, 0.762, 0.141, 0.034
  D.painel(x, y, w, h, 0.008, T.fundo)
  local cor = pct <= F.AVISO_PCT and T.vermelho or T.texto
  D.texto('Combustível', x + 0.006, y + 0.003, 0.22, T.suave)
  D.texto(string.format('%d%%  -  %.0f km', math.floor(pct), F.autonomia(car, def)), x + w - 0.006, y + 0.003, 0.22, cor, 'd')
  D.barra(x + 0.006, y + h - 0.0095, w - 0.012, 0.0045, pct / 100, pct <= F.AVISO_PCT and T.vermelho or T.verde)
end

local function pilula(x, y, w, h, sel, txt, sub, inp)
  D.painel(x, y, w, h, h * 0.3, sel and T.azul or T.cartao2)
  D.texto(txt, x + w / 2, y + h * (sub and 0.12 or 0.25), 0.27, T.texto, 'c')
  if sub then D.texto(sub, x + w / 2, y + h * 0.55, 0.21, sel and T.texto or T.suave, 'c') end
  return inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, h)
end

local function painel(c, car, inp)
  local def = ficha(car)
  local x, y, w, h = 0.35, 0.56, 0.30, 0.36
  D.painel(x, y, w, h, 0.02, T.fundo)
  local p = 0.016
  D.texto('Posto', x + p, y + 0.014, 0.50, T.texto)
  D.texto(car.nome, x + w - p, y + 0.026, 0.24, T.suave, 'd')
  -- escolhas
  local comb = F.COMBUSTIVEIS[P.tipo]
  local modo = VALORES[P.valor][2]
  local litros = F.litrosPara(car, def, comb.id, modo)
  local custo = F.custo(comb.id, litros)
  local depois = math.min(100, (car.combustivel or 0) + litros / (def and def.tanque or F.TANQUE_PADRAO) * 100)
  -- tanque: agora e depois
  local ty = y + 0.075
  D.texto('Tanque', x + p, ty, 0.24, T.suave)
  D.texto(string.format('%d%%  >  %d%%', math.floor(car.combustivel or 0), math.floor(depois)), x + w - p, ty, 0.24, T.texto, 'd')
  D.barra(x + p, ty + 0.03, w - 2 * p, 0.007, depois / 100, { 60, 110, 210 })
  D.barra(x + p, ty + 0.03, w - 2 * p, 0.007, (car.combustivel or 0) / 100, T.verde, { 0, 0, 0, 0 })
  -- combustível
  local cy, cw, gap = y + 0.13, (w - 2 * p - 0.012) / 3, 0.006
  for i, f in ipairs(F.COMBUSTIVEIS) do
    if pilula(x + p + (i - 1) * (cw + gap), cy, cw, 0.056, P.tipo == i, CURTO[f.id] or f.nome, string.format('$%.2f/L', f.preco), inp) then P.tipo = i end
  end
  -- valor
  local vy, vw = y + 0.20, (w - 2 * p - 0.018) / 4
  for i, v in ipairs(VALORES) do
    if pilula(x + p + (i - 1) * (vw + gap), vy, vw, 0.04, P.valor == i, v[1], nil, inp) then P.valor = i end
  end
  -- total e pagar
  local ry = y + 0.265
  D.texto(string.format('%.1f L', litros), x + p, ry, 0.30, T.suave)
  D.texto('$' .. tostring(custo), x + p, ry + 0.03, 0.52, T.texto)
  local bx, bw, bh = x + w - p - 0.10, 0.10, 0.05
  local pagar = pilula(bx, ry + 0.01, bw, bh, true, 'Pagar', nil, inp)
  D.texto('Setas: escolher   Enter: pagar   Backspace: sair', x + w / 2, y + h - 0.026, 0.2, T.suave, 'c')
  return pagar, comb, modo
end

------------------------------------------------------------------------
-- quadro (chamado todo quadro pelo fase0)
------------------------------------------------------------------------
function P.quadro(c, log, ocupado)
  local v = GAR.carroAtual()
  local car = v and GAR.registrado(c, v)
  if not car then P.aberto, P.ult, P.bomba = false, nil, false return end
  local def = ficha(car)
  if def and def.sem_combustivel then P.aberto, P.ult, P.bomba = false, nil, false return end   -- jet ski, lancha: sem tanque no mod
  local ped = PLAYER.PLAYER_PED_ID()
  local agora = MISC.GET_GAME_TIMER()
  local vel = ENTITY.GET_ENTITY_SPEED(v)
  -- consumo
  if agora >= P.prox then
    P.prox = agora + 250
    local p = ENTITY.GET_ENTITY_COORDS(v, true)
    if P.ult and VEHICLE.GET_PED_IN_VEHICLE_SEAT(v, -1, false) == ped then
      local km = math.sqrt(dist2(p, P.ult)) / 1000
      if km < 0.3 then                                 -- teleporte não conta
        local antes = car.combustivel or 0
        F.consumir(car, def, km, vel, math.abs(vel - P.ultV) / 0.25)
        if math.floor(antes) ~= math.floor(car.combustivel) then P.sujo = true end
        if antes > F.AVISO_PCT and car.combustivel <= F.AVISO_PCT then D.notificar('Combustível na reserva. Procure um posto.') end
        if antes > 0.01 and F.vazio(car, def) then D.notificar('Acabou a gasolina! O motor desligou.') end
      end
    end
    P.ult, P.ultV = p, vel
    if F.vazio(car, def) then VEHICLE.SET_VEHICLE_ENGINE_ON(v, false, true, true) end
  end
  if F.vazio(car, def) then PAD.DISABLE_CONTROL_ACTION(0, 71, true) end   -- sem acelerar
  -- bomba por perto?
  if agora >= P.proxBusca then
    P.proxBusca = agora + 1000
    P.bomba = vel < 1.5 and pertoDeBomba(v)
  end
  if not P.bomba then P.aberto = false end
  if ocupado then return end
  if not P.aberto then indicador(car) end
  if P.bomba and not P.aberto then
    D.ajuda('Pressione E para abastecer')
    PAD.DISABLE_CONTROL_ACTION(0, 86, true)            -- E é a buzina dentro do carro
    if wasKeyPressed(0x45) then P.aberto = true end
  end
  if P.aberto then
    for _, k in ipairs({ 1, 2, 24, 25, 71, 72, 86 }) do PAD.DISABLE_CONTROL_ACTION(0, k, true) end
    HUD.SET_MOUSE_CURSOR_THIS_FRAME()
    local inp = {
      mx = PAD.GET_DISABLED_CONTROL_NORMAL(0, 239), my = PAD.GET_DISABLED_CONTROL_NORMAL(0, 240),
      clicou = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 24),
    }
    if wasKeyPressed(0x25) then P.tipo = (P.tipo - 2) % #F.COMBUSTIVEIS + 1 end
    if wasKeyPressed(0x27) then P.tipo = P.tipo % #F.COMBUSTIVEIS + 1 end
    if wasKeyPressed(0x26) then P.valor = (P.valor - 2) % #VALORES + 1 end
    if wasKeyPressed(0x28) then P.valor = P.valor % #VALORES + 1 end
    local pagar, comb, modo = painel(c, car, inp)
    if wasKeyPressed(0x08) then P.aberto = false return end
    if pagar or wasKeyPressed(0x0D) then
      local ok, msg = F.abastecer(c, car, def, comb.id, modo, 0, 'debito')
      D.notificar(msg)
      log('posto:', msg)
      if ok then
        P.sujo, P.aberto = true, false
        AUDIO.PLAY_SOUND_FRONTEND(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
      end
    end
  end
end

return P
