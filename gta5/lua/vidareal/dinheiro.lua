-- vidareal/dinheiro.lua - O dinheiro do Franklin no GTA 5 É o saldo da conta do Ipê Bank (cartão de débito).
--  * Gastou no jogo (Los Santos Customs, lojas, Ammu-Nation, hospital...) -> sai da conta, com lançamento no extrato.
--  * Ganhou no jogo (missões, assaltos...) -> entra na conta.
--  * O mod mexeu na conta (salário, contas) -> o dinheiro do jogo é ajustado.
-- Só vale jogando com o Franklin (Michael e Trevor têm dinheiro próprio e não são tocados).
-- Na primeira vez o dinheiro original do Franklin é guardado em c.gta5.dinheiro_original e trocado pelo saldo da conta.

local B = require 'devremoto.banco'
local M = { ultimo = nil, prox = 0, sujo = false, ultLanc = 0 }

local function hash(s) return MISC.GET_HASH_KEY(s) end

function M.ehFranklin()
  return ENTITY.GET_ENTITY_MODEL(PLAYER.PLAYER_PED_ID()) == hash('player_one')
end

-- no LuaV, parâmetros ponteiro voltam no retorno: STAT_GET_INT -> ok, valor
function M.ler()
  local ok, v = STATS.STAT_GET_INT(hash('SP1_TOTAL_CASH'), 0, -1)
  if ok == false then return nil end
  if type(v) == 'number' then return math.floor(v) end
  if type(ok) == 'number' then return math.floor(ok) end
  return nil
end

-- save = false: o valor vai para o save do jogo quando o jogo salvar; não força gravação no meio de um carregamento
function M.gravar(v) STATS.STAT_SET_INT(hash('SP1_TOTAL_CASH'), math.floor(v), false) end

local function alvo(c) return math.max(0, math.floor(c.banco.saldo)) end

-- compras seguidas (ex.: várias peças na oficina) viram um lançamento só
local function lancar(c, d)
  local desc = d < 0 and 'Compra no débito' or 'Entrada de dinheiro'
  local topo = c.banco.extrato[1]
  local agora = MISC.GET_GAME_TIMER()
  if topo and topo.desc == desc and topo.dia == c.dia and agora - M.ultLanc < 30000 then
    topo.valor = math.floor((topo.valor + d) * 100 + 0.5) / 100
  else
    B.extrato(c, d, desc, d < 0 and 'compra' or 'entrada')
  end
  M.ultLanc = agora
end

function M.tick(c, log)
  local agora = MISC.GET_GAME_TIMER()
  if agora < M.prox then return end
  M.prox = agora + 250
  if not c or not c.banco then return end
  local okL, carregando = pcall(function() return DLC.GET_IS_LOADING_SCREEN_ACTIVE() end)
  if (okL and carregando) or not PLAYER.IS_PLAYER_PLAYING(PLAYER.PLAYER_ID()) or not M.ehFranklin() then
    M.ultimo = nil          -- ao voltar para o Franklin, a conta manda
    return
  end
  local n = M.ler()
  if not n then return end
  c.gta5 = c.gta5 or {}
  if c.gta5.dinheiro_original == nil then
    c.gta5.dinheiro_original = n
    log('dinheiro original do Franklin', n, '-> trocado pelo saldo da conta', alvo(c))
    M.gravar(alvo(c))
    M.ultimo, M.sujo = alvo(c), true
    return
  end
  if M.ultimo == nil then
    if n ~= alvo(c) then
      log('dinheiro do jogo', n, 'diferente da conta', alvo(c), '-> ajustado para a conta')
      M.gravar(alvo(c))
    end
    M.ultimo = alvo(c)
    return
  end
  if n ~= M.ultimo then
    local d = n - M.ultimo
    c.banco.saldo = c.banco.saldo + d
    lancar(c, d)
    M.ultimo, M.sujo = n, true
  elseif n ~= alvo(c) then
    M.gravar(alvo(c))
    M.ultimo = alvo(c)
  end
end

return M
