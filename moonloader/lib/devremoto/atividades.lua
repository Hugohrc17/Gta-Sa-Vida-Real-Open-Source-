-- devremoto/atividades.lua - Atividades de lazer: disponibilidade (horário/dia), custo e efeitos nas necessidades. Lógica pura.
-- c.lazer = { ultimo = { [atividadeId] = minuto absoluto da última vez } }

local K = require 'devremoto.atividades_catalogo'
local N = require 'devremoto.necessidades'
local B = require 'devremoto.banco'
local U = require 'devremoto.util'

local M = {}
M.K = K
M.REPETIR_MIN = 180        -- repetir a mesma atividade antes disso rende metade
M.REPETIDA = 0.5

local POR_ID = {}
for _, a in ipairs(K.atividades) do POR_ID[a.id] = a end
M.POR_ID = POR_ID

function M.garantir(c)
  c.lazer = c.lazer or {}
  c.lazer.ultimo = c.lazer.ultimo or {}
  return c.lazer
end

function M.horaOk(a, hora)
  if a.h0 <= a.h1 then return hora >= a.h0 and hora < a.h1 end
  return hora >= a.h0 or hora < a.h1
end

function M.diaOk(a, dia)
  if not a.dias then return true end
  local fds = U.fimDeSemana(dia)
  return (a.dias == 'fds') == fds
end

-- atividades da zona (por id) ou do tipo da zona
function M.daZona(zonaId)
  local z = K.zonas[zonaId]
  local r = {}
  if not z then return r end
  for _, a in ipairs(K.atividades) do
    if a.zona == zonaId or a.zona == z.tipo then r[#r + 1] = a end
  end
  return r
end

-- Quantas pessoas devem aparecer na zona agora (dia da semana, horário, "sol").
function M.lotacao(zonaId, dia, hora)
  local z = K.zonas[zonaId]
  if not z then return 0 end
  local g = z.gente or { base = 4, fds = 4, sol = 0 }
  local n = g.base
  if U.fimDeSemana(dia) then n = n + g.fds end
  if hora >= 10 and hora < 17 then n = n + g.sol
  elseif hora >= 7 and hora < 19 then n = n + math.floor(g.sol / 2)
  elseif hora >= 22 or hora < 6 then n = math.floor(n * 0.2) end
  return math.max(0, n)
end

function M.disponivel(c, a)
  local dia, hora = U.relogio(c.agora)
  if not M.horaOk(a, hora) then return false, string.format('Só das %02dh às %02dh.', a.h0, a.h1) end
  if not M.diaOk(a, dia) then return false, a.dias == 'fds' and 'Só no fim de semana.' or 'Só em dias úteis.' end
  return true
end

-- Faz a atividade. Devolve ok, mensagem, minutos de duração.
function M.executar(c, id, carteira)
  local a = POR_ID[id]
  if not a then return false, 'Atividade inválida.', 0 end
  local ok, motivo = M.disponivel(c, a)
  if not ok then return false, motivo, 0 end
  if (a.custo or 0) > 0 then
    local pago, msg = B.pagar(c, a.custo, 'Lazer: ' .. a.nome, carteira or 0, 'debito')
    if not pago then return false, msg, 0 end
  end
  local lz = M.garantir(c)
  local ult = lz.ultimo[id]
  local mult = (ult and c.agora - ult < M.REPETIR_MIN) and M.REPETIDA or 1
  lz.ultimo[id] = c.agora
  local ef = N.aplicar(c, a.efeitos, mult)
  local txt = a.texto or a.nome
  if ef ~= '' then txt = txt .. ' (' .. ef .. ')' end
  if mult < 1 then txt = txt .. ' Já fez isso há pouco: rendeu menos.' end
  return true, txt, a.minutos or 30
end

return M
