-- vidareal/imoveis_g5.lua - Imóveis à venda/aluguel no mapa do GTA 5 (anúncios do app Imóveis).
-- São anexados ao catálogo do SA só em memória; os anúncios do SA nunca aparecem no GTA 5 (filtro g5).
-- nativo = tem interior do jogo (casa de protagonista): vidareal/moradia.lua faz a entrada; int = ponto de chegada dentro da casa
-- (se faltar, o jogador grava com Ctrl+F9 lá dentro). Os apartamentos sem 'nativo' esperam os mods de interior (MLO).
-- Entradas: x,y,z = fachada/portão (usado para marcar o GPS). Preço em $ do jogo.

local K = require 'devremoto.imoveis_catalogo'
local Imo = require 'devremoto.imoveis'

local M = {}

M.LISTA = {
  { id = 'g501', nome = 'Apartamento em Eclipse Towers', rotulo = 'Apartamento de luxo', bairro = 'Eclipse Towers, Rockford Hills', cidade = 'Los Santos', tipo = 'apto', quartos = 3, area = 180, preco = 1650000, x = -773.1, y = 311.2, z = 85.7 },
  { id = 'g502', nome = 'Apartamento em Integrity Way', rotulo = 'Apartamento', bairro = 'Integrity Way, Downtown', cidade = 'Los Santos', tipo = 'apto', quartos = 2, area = 95, preco = 520000, x = -47.2, y = -585.9, z = 37.9 },
  { id = 'g503', nome = 'Apartamento em Del Perro Heights', rotulo = 'Apartamento', bairro = 'Del Perro Heights', cidade = 'Los Santos', tipo = 'apto', quartos = 2, area = 110, preco = 720000, x = -1447.1, y = -537.4, z = 34.7 },
  { id = 'g504', nome = 'Apartamento em Richard Majestic', rotulo = 'Apartamento', bairro = 'Richards Majestic', cidade = 'Los Santos', tipo = 'apto', quartos = 2, area = 100, preco = 640000, x = -935.0, y = -378.2, z = 38.9 },
  { id = 'g505', nativo = true, nome = 'Casa em Strawberry', rotulo = 'Casa de bairro', bairro = 'Strawberry', cidade = 'Los Santos', tipo = 'casa', quartos = 2, area = 85, preco = 380000, x = -14.2, y = -1441.2, z = 31.1 },
  { id = 'g506', nativo = true, nome = 'Mansão em Vinewood Hills', rotulo = 'Mansão', bairro = 'Vinewood Hills', cidade = 'Los Santos', tipo = 'casa', quartos = 5, area = 520, preco = 4200000, x = 7.9, y = 548.2, z = 176.0 },
  { id = 'g507', nativo = true, h = 30.0, int = { x = -802.3, y = 175.1, z = 72.8, h = 110.0 }, nome = 'Casa em Rockford Hills', rotulo = 'Casa de alto padrão', bairro = 'Rockford Hills', cidade = 'Los Santos', tipo = 'casa', quartos = 4, area = 300, preco = 2400000, x = -813.9, y = 179.4, z = 72.2 },
  { id = 'g508', nativo = true, nome = 'Casa em Sandy Shores', rotulo = 'Casa de campo', bairro = 'Sandy Shores', cidade = 'Blaine County', tipo = 'casa', quartos = 1, area = 55, preco = 140000, x = 1975.0, y = 3817.0, z = 33.4 },
}

for _, d in ipairs(M.LISTA) do
  d.g5, d.sempre = true, true
  if not Imo.POR_ID[d.id] then table.insert(K, d) Imo.POR_ID[d.id] = d end
end

-- anúncios só do GTA 5 e só de imóveis com interior (nativo, ou mlo = mod de interior instalado e ligado ao imóvel)
function M.anuncios(c, oferta)
  local r = {}
  for _, a in ipairs(Imo.anuncios(c, { oferta = oferta, ordem = 'preco' })) do if a.im.g5 and (a.im.nativo or a.im.mlo) then r[#r + 1] = a end end
  return r
end

return M
