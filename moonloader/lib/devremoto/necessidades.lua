-- devremoto/necessidades.lua - Necessidades do personagem (fome, sono, higiene, diversão, social) e humor. Lógica pura.
--
-- c.necess = { fome, sono, higiene, diversao, social = 0..100 (100 = ótimo), aviso = { [id] = true } }
-- Cada barra cai com o tempo (por minuto de jogo). O humor é a média ponderada das barras e muda o desempenho:
-- afeta o apelo no Tinder e o cansaço (fome/sono no fundo gastam energia).

local U = require 'devremoto.util'
local C = require 'devremoto.carreira'

local M = {}

local function arred(v) return v >= 0 and math.floor(v + 0.5) or math.ceil(v - 0.5) end

M.BARRAS = {
  { id = 'fome',     nome = 'Fome',     peso = 0.25, queda = 0.20, aviso = 'Você está com fome. Peça algo no Rango ou coma num lugar.' },
  { id = 'sono',     nome = 'Sono',     peso = 0.25, queda = 0.07, aviso = 'Você está morrendo de sono. Descanse em casa.' },
  { id = 'higiene',  nome = 'Higiene',  peso = 0.15, queda = 0.06, aviso = 'Está na hora de um banho.' },
  { id = 'diversao', nome = 'Diversão', peso = 0.20, queda = 0.06, aviso = 'Você anda entediado. Que tal um rolê?' },
  { id = 'social',   nome = 'Social',   peso = 0.15, queda = 0.05, aviso = 'Faz tempo que você não vê ninguém. Saia com alguém.' },
}
local POR_ID = {}
for _, b in ipairs(M.BARRAS) do POR_ID[b.id] = b end
M.POR_ID = POR_ID

-- Interruptor geral: desligado por enquanto (as barras gastavam energia e atrapalhavam o pulo de expediente).
-- Desligado: nada cai com o tempo, não há avisos nem cansaço, o humor é neutro e o Saúde/Dormir some do celular.
M.ATIVO = false

M.INICIAL = { fome = 80, sono = 85, higiene = 90, diversao = 70, social = 70 }
M.LIMITE_AVISO, M.LIMITE_CRITICO, M.LIMITE_REARMAR = 25, 10, 45
M.CANSACO_CRITICO = 0.15     -- energia perdida por minuto com fome ou sono críticos

function M.garantir(c)
  c.necess = c.necess or {}
  local n = c.necess
  for id, v in pairs(M.INICIAL) do
    if type(n[id]) ~= 'number' then n[id] = v end
  end
  n.aviso = n.aviso or {}
  return n
end

function M.valor(c, id) return M.garantir(c)[id] end

-- Humor 0..100: média ponderada; cada barra crítica tira 10 pontos.
function M.humor(c)
  if not M.ATIVO then return 50 end
  local n = M.garantir(c)
  local soma, pen = 0, 0
  for _, b in ipairs(M.BARRAS) do
    soma = soma + n[b.id] * b.peso
    if n[b.id] < 15 then pen = pen + 10 end
  end
  return U.clamp(soma - pen, 0, 100)
end

function M.rotuloHumor(v)
  if v >= 75 then return 'Ótimo' elseif v >= 55 then return 'Bom' elseif v >= 35 then return 'Normal'
  elseif v >= 20 then return 'Ruim' end
  return 'Péssimo'
end

-- fator de desempenho/charme: 0,85 (péssimo) a 1,10 (ótimo)
function M.fator(c)
  if not M.ATIVO then return 1.0 end
  return 0.85 + M.humor(c) / 100 * 0.25 end

-- Aplica efeitos { fome = +30, ..., energia = +10 }. Devolve o texto "+30 fome • -10 energia".
function M.aplicar(c, efeitos, mult)
  mult = mult or 1
  local n = M.garantir(c)
  local partes = {}
  for _, b in ipairs(M.BARRAS) do
    local d = efeitos and efeitos[b.id]
    if d and d ~= 0 then
      d = d * mult
      n[b.id] = U.clamp(n[b.id] + d, 0, 100)
      partes[#partes + 1] = string.format('%s%d %s', d > 0 and '+' or '', arred(d), b.nome:lower())
    end
  end
  if efeitos and efeitos.energia and efeitos.energia ~= 0 then
    local e = efeitos.energia * mult
    C.ajustarEnergia(c, e)
    partes[#partes + 1] = string.format('%s%d energia', e > 0 and '+' or '', arred(e))
  end
  return table.concat(partes, '  •  ')
end

-- Chamado a cada minuto de jogo. info.dormindo = true: sono sobe em vez de cair.
-- Devolve uma lista de avisos (textos) para virarem notificação.
function M.tickMinuto(c, info)
  if not M.ATIVO then return {} end
  local n = M.garantir(c)
  info = info or {}
  local avisos = {}
  for _, b in ipairs(M.BARRAS) do
    if info.dormindo and b.id == 'sono' then
      n.sono = U.clamp(n.sono + 0.9, 0, 100)
    else
      n[b.id] = U.clamp(n[b.id] - b.queda, 0, 100)
    end
    if n[b.id] <= M.LIMITE_AVISO and not n.aviso[b.id] then
      n.aviso[b.id] = true
      avisos[#avisos + 1] = b.aviso
    elseif n[b.id] >= M.LIMITE_REARMAR then
      n.aviso[b.id] = nil
    end
  end
  if n.fome <= M.LIMITE_CRITICO or n.sono <= M.LIMITE_CRITICO then
    C.ajustarEnergia(c, -M.CANSACO_CRITICO)
  end
  return avisos
end

return M
