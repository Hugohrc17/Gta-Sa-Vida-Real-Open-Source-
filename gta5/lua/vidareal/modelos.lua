-- vidareal/modelos.lua - Ficha dos modelos de carro do GTA 5: nome, tanque (L) e consumo (L/100 km).
-- Vem do catálogo da concessionária (catalogo_carros.lua). Carros fora dele usam o padrão do combustivel.lua do SA.

local M = { LISTA = require 'vidareal.catalogo_carros' }

local cache
local function u32(h) return h and (h % 4294967296) end

-- ficha pelo hash do modelo (GET_ENTITY_MODEL); nil se não estiver no catálogo
function M.ficha(hash)
  if not cache then
    cache = {}
    for _, f in ipairs(M.LISTA) do cache[u32(MISC.GET_HASH_KEY(f.spawn))] = f end
  end
  return cache[u32(hash)]
end

return M
