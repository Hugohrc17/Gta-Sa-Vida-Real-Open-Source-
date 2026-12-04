-- devremoto/combustivel.lua - Consumo de combustível e abastecimento nos postos. Lógica pura.
--
-- car.combustivel = % do tanque (0-100). O consumo vem do catálogo (L/100 km) e do tipo de combustível.
-- O mapa do jogo é bem menor que o real (uns 5 km de ponta a ponta), então a autonomia NÃO segue o consumo real:
-- ela é definida por carro (autonomiaAlvo): carros econômicos rodam mais, pesados/fortes (picapes, SUVs, esportivos)
-- rodam bem menos. Ex.: Ranger ~30 km, Onix ~42 km, esportivos ~15-22 km. Dirigir agressivo gasta mais.

local B = require 'devremoto.banco'

local M = {}

M.K_AUTONOMIA = 285      -- autonomia (km) = K / consumo (L/100 km), limitada abaixo
M.AUT_MIN, M.AUT_MAX = 15, 60
M.AVISO_PCT = 15           -- aviso de reserva
M.RAIO_POSTO = 22          -- metros do centro do posto
M.VELOCIDADE_MAX = 4.0     -- m/s: só abastece com o carro quase parado
M.TANQUE_PADRAO, M.CONSUMO_PADRAO = 50, 10.0    -- carros fora do catálogo

M.COMBUSTIVEIS = {
  { id = 'gasolina',  nome = 'Gasolina comum',      preco = 6.29, fator = 1.00 },
  { id = 'aditivada', nome = 'Gasolina aditivada',  preco = 6.79, fator = 0.95 },
  { id = 'etanol',    nome = 'Etanol',              preco = 4.39, fator = 1.30 },
}
local POR_ID = {}
for _, f in ipairs(M.COMBUSTIVEIS) do POR_ID[f.id] = f end
M.POR_ID = POR_ID

-- Postos do jogo. Os 9 primeiros foram extraídos das bombas dos mapas (tools/postos_do_mapa.py); os de
-- Los Santos e San Fierro são as posições conhecidas dos postos da cidade.
M.postos = {
  { id = 'idlewood', nome = 'Posto Idlewood',        x = 1941.6,  y = -1778.4, z = 13.6 },
  { id = 'market',   nome = 'Posto Market',          x = 1004.0,  y = -937.0,  z = 42.3 },
  { id = 'dillimore', nome = 'Posto Dillimore',      x = 655.7,   y = -565.1,  z = 15.4 },
  { id = 'flint', nome = 'Posto Flint County',      x = -91.1,   y = -1169.3, z = 2.8 },
  { id = 'montgomery', nome = 'Posto Montgomery',    x = 1382.0,  y = 459.7,   z = 19.3 },
  { id = 'sfocean',  nome = 'Posto San Fierro Ocean', x = -1676.3, y = 414.0,   z = 6.9 },
  { id = 'juniper',  nome = 'Posto Juniper Hollow',  x = -2410.8, y = 976.0,   z = 45.0 },
  { id = 'angelpine', nome = 'Posto Angel Pine',  x = -2244.2, y = -2561.0, z = 31.1 },
  { id = 'tierra1', nome = 'Posto Tierra Robada Sul', x = -1471.5, y = 1864.0,  z = 31.8 },
  { id = 'bayside',  nome = 'Posto Bayside',         x = -1328.2, y = 2677.4,  z = 49.5 },
  { id = 'backobeyond', nome = 'Posto Back o Beyond',   x = -1605.6, y = -2714.4, z = 47.9 },
  { id = 'lvaeroporto', nome = 'Posto Las Venturas Aeroporto', x = 1596.2, y = 2199.1, z = 11.3 },
  { id = 'lvstrip',  nome = 'Posto Las Venturas Strip', x = 2114.9, y = 920.1,  z = 11.3 },
  { id = 'lvnorte',  nome = 'Posto Las Venturas Norte', x = 2147.5, y = 2747.9, z = 11.3 },
  { id = 'lvcentro', nome = 'Posto Las Venturas Centro', x = 2202.3, y = 2475.1, z = 11.3 },
  { id = 'lvleste',  nome = 'Posto Las Venturas Leste', x = 2639.9, y = 1106.4, z = 11.2 },
  { id = 'bonecounty', nome = 'Posto Bone County',      x = 613.7,   y = 1692.4,  z = 6.2 },
}

function M.postoPerto(x, y)
  local melhor, dmin
  for _, p in ipairs(M.postos) do
    if not p.oculto then
      local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
      if d <= M.RAIO_POSTO ^ 2 and (not dmin or d < dmin) then melhor, dmin = p, d end
    end
  end
  return melhor
end

-- posto mais próximo (até `maximo` metros); devolve posto, distância
function M.postoMaisProximo(x, y, maximo)
  local melhor, dmin
  for _, p in ipairs(M.postos) do
    local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
    if not dmin or d < dmin then melhor, dmin = p, d end
  end
  if melhor and (not maximo or dmin <= maximo ^ 2) then return melhor, math.sqrt(dmin) end
  return nil
end

local function tanque(def) return (def and def.tanque) or M.TANQUE_PADRAO end
local function consumoBase(def) return def and def.consumo or M.CONSUMO_PADRAO end

function M.eletrico(def) return def ~= nil and (def.eletrico == true or def.consumo == 0) end

function M.litros(car, def) return (car.combustivel or 0) / 100 * tanque(def) end

-- consumo efetivo do carro em L/100 km (com a escala do mapa e o combustível usado por último)
-- autonomia (km) de um tanque cheio de gasolina comum, rodando tranquilo
function M.autonomiaAlvo(def)
  local c = consumoBase(def)
  if c <= 0 then c = M.CONSUMO_PADRAO end
  return math.max(M.AUT_MIN, math.min(M.AUT_MAX, M.K_AUTONOMIA / c))
end

function M.consumoEfetivo(car, def)
  local f = POR_ID[car.tipo_comb or 'gasolina']
  return tanque(def) / M.autonomiaAlvo(def) * 100 * (f and f.fator or 1.0)
end

-- multiplicador pelo jeito de dirigir: velocidade alta e acelerada forte gastam mais (motor forte gasta ainda mais)
function M.fatorEstilo(def, v, a)
  local f = 1.0
  v, a = v or 0, a or 0
  if v > 20 then f = f + math.min(1.0, (v - 20) / 25) * 0.9 end
  if a > 2.5 then f = f + math.min(a - 2.5, 5) / 5 * (0.5 + 0.5 * consumoBase(def) / 8) end
  return f
end

function M.autonomia(car, def)
  if M.eletrico(def) then return math.huge end
  return M.litros(car, def) / (M.consumoEfetivo(car, def) / 100)
end

-- desconta o consumo de `km` rodados; devolve o novo percentual
function M.consumir(car, def, km, v, a)
  if M.eletrico(def) or not km or km <= 0 then return car.combustivel or 0 end
  local gasto = km * M.consumoEfetivo(car, def) / 100 * M.fatorEstilo(def, v, a)          -- litros
  car.combustivel = math.max(0, (car.combustivel or 0) - gasto / tanque(def) * 100)
  return car.combustivel
end

function M.vazio(car, def) return not M.eletrico(def) and (car.combustivel or 0) <= 0.01 end

-- custo em $ de `litros` do combustível `tipo`
function M.custo(tipo, litros)
  local f = POR_ID[tipo]
  if not f then return 0 end
  return math.ceil(f.preco * litros - 1e-9)
end

-- litros que cabem no tanque agora
function M.espaco(car, def) return tanque(def) - M.litros(car, def) end

-- litros para um valor em $ (modo 'cheio' = completar o tanque)
function M.litrosPara(car, def, tipo, modo)
  local cabe = M.espaco(car, def)
  if modo == 'cheio' then return cabe end
  local f = POR_ID[tipo]
  if not f then return 0 end
  return math.min(cabe, (tonumber(modo) or 0) / f.preco)
end

-- meio: 'debito' (conta, depois dinheiro) | 'credito'. Retorna ok, mensagem
function M.abastecer(c, car, def, tipo, modo, carteira, meio)
  if M.eletrico(def) then return false, 'Este carro é elétrico: não usa combustível.' end
  if not POR_ID[tipo] then return false, 'Combustível inválido.' end
  local litros = M.litrosPara(car, def, tipo, modo)
  if litros < 0.5 then return false, 'O tanque já está cheio.' end
  local custo = M.custo(tipo, litros)
  local ok, msg = B.pagar(c, custo, 'Posto: ' .. POR_ID[tipo].nome .. string.format(' (%.1f L)', litros), carteira, meio or 'debito')
  if not ok then return false, msg end
  car.combustivel = math.min(100, (car.combustivel or 0) + litros / tanque(def) * 100)
  car.tipo_comb = tipo
  car.gasto_comb = (car.gasto_comb or 0) + custo
  return true, string.format('Abastecido: %.1f L de %s por $%d.', litros, POR_ID[tipo].nome:lower(), custo)
end

return M
