-- vidareal/app_processo.lua - Etapas do processo seletivo feitas pelo jogador: teste técnico (letras) e entrevista (perguntas).
-- cel.fluxo = { tipo = 'teste'|'entrevista', cand = id, ... }. Chamado por A.desenhar enquanto cel.fluxo existe.

local D = require 'vidareal.desenho'
local P = require 'devremoto.processo'
local C = require 'devremoto.carreira'
local T = D.tema
local DADOS = C.dados

local M = {}

local function letra()
  for k = 0x41, 0x5A do if wasKeyPressed(k) then return string.char(k) end end
end

function M.iniciarTeste(cel, c, candId)
  local cand = P.buscarCand(c, candId)
  if not cand or cand.etapa ~= 'teste' then return false, 'Este teste não está mais disponível.' end
  cel.fluxo = { tipo = 'teste', cand = candId, rodadas = P.gerarTeste(c, cand), r = 1, pos = 1, acertos = 0,
    inicio = MISC.GET_GAME_TIMER(), tempo = DADOS.tarefa_tempo_ms + 4000, fim = nil }
  cel.scroll = 0
  return true
end

function M.iniciarEntrevista(cel, c, candId)
  local cand = P.buscarCand(c, candId)
  if not cand or cand.etapa ~= 'entrevista' then return false, 'Esta entrevista não está mais disponível.' end
  local idx = cand.perguntas or P.gerarPerguntas(c, cand)
  cel.fluxo = { tipo = 'entrevista', cand = candId, perguntas = idx, q = 1, soma = 0, sel = 1, fim = nil }
  cel.scroll = 0
  return true
end

local function textoResultado(ok, chance)
  return string.format('%s (chance de %d%%)', ok and 'Aprovado!' or 'Reprovado.', math.floor((chance or 0) * 100))
end

------------------------------------------------------------------------
local function teste(H, cel, t, inp, c, l, f)
  local cand = P.buscarCand(c, f.cand)
  cel.titulo = 'Teste técnico'
  if f.fim then
    l:bloco(t.h * 0.2, function(x, y, w, h)
      H.destaque(x, y, w, h, f.fim.ok and { { 40, 170, 100 }, { 20, 90, 60 } } or { { 200, 70, 80 }, { 100, 30, 40 } })
      D.texto(f.fim.ok and 'Passou no teste!' or 'Não passou', x + w * 0.06, y + h * 0.18, 0.38, H.BRANCO)
      D.texto(string.format('Acertos: %d de %d', f.acertos, #f.rodadas), x + w * 0.06, y + h * 0.50, 0.26, H.alfa(H.BRANCO, 220))
      D.texto(textoResultado(f.fim.ok, f.fim.chance), x + w * 0.06, y + h * 0.70, 0.22, H.alfa(H.BRANCO, 190))
    end)
    l:linha(cel, inp, { titulo = 'Concluir', acao = function() cel.fluxo = nil end })
    return
  end
  if not cand or cand.etapa ~= 'teste' then cel.fluxo = nil return end
  local seq = f.rodadas[f.r]
  local frac = 1 - (MISC.GET_GAME_TIMER() - f.inicio) / f.tempo
  local feito = false
  if frac <= 0 then feito = true
  else
    local lt = letra()
    if lt then
      if lt == seq:sub(f.pos, f.pos) then
        f.pos = f.pos + 1
        if f.pos > #seq then f.acertos = f.acertos + 1 feito = true end
      else f.inicio = f.inicio - 600 end
    end
  end
  l:bloco(t.h * 0.34, function(x, y, w, h)
    D.cartao(x, y, w, h, t.h * 0.022, T.cartao, T.fundo)
    D.texto(string.format('Rodada %d de %d', f.r, #f.rodadas), x + w * 0.06, y + h * 0.07, 0.24, T.suave)
    D.texto(D.corta(cand.vaga.empresa, 22), x + w - w * 0.06, y + h * 0.07, 0.22, T.suave, 'd')
    local n = #seq
    local passo = math.min(w * 0.14, (w * 0.9) / n)
    local x0 = x + w / 2 - passo * n / 2
    for i = 1, n do
      local cor = i < f.pos and T.verde or (i == f.pos and T.texto or T.suave)
      D.texto(seq:sub(i, i), x0 + passo * (i - 0.5), y + h * 0.32, 0.9, cor, 'c')
    end
    D.barra(x + w * 0.06, y + h * 0.85, w * 0.88, h * 0.03, math.max(0, frac), frac > 0.3 and T.azul or T.vermelho)
    D.texto('Digite as letras na ordem', x + w / 2, y + h * 0.68, 0.22, T.suave, 'c')
  end)
  if feito then
    if f.r >= #f.rodadas then
      local ok, chance = P.concluirTeste(c, f.cand, f.acertos / #f.rodadas)
      f.fim = { ok = ok, chance = chance }
    else
      f.r, f.pos, f.inicio = f.r + 1, 1, MISC.GET_GAME_TIMER()
    end
  end
end

------------------------------------------------------------------------
local function entrevista(H, cel, t, inp, c, l, f)
  local cand = P.buscarCand(c, f.cand)
  cel.titulo = 'Entrevista'
  if f.fim then
    l:bloco(t.h * 0.17, function(x, y, w, h)
      H.destaque(x, y, w, h, { { 78, 120, 245 }, { 34, 52, 150 } })
      D.texto('Entrevista concluída', x + w * 0.06, y + h * 0.2, 0.34, H.BRANCO)
      D.texto('O resultado chega por e-mail.', x + w * 0.06, y + h * 0.58, 0.23, H.alfa(H.BRANCO, 210))
    end)
    l:linha(cel, inp, { titulo = 'Concluir', acao = function() cel.fluxo = nil end })
    return
  end
  if not cand or cand.etapa ~= 'entrevista' then cel.fluxo = nil return end
  local banco = DADOS.perguntas[C.idiomaDe(cand.vaga) or cand.vaga.mercado]
  local perg = banco[f.perguntas[f.q]]
  l:bloco(t.h * 0.02, function(x, y) D.texto(string.format('Pergunta %d de %d', f.q, #f.perguntas), x + l.w * 0.02, y, 0.21, T.suave) end, 0)
  l:paragrafo(perg.p, 0.27, T.texto)
  for i, r in ipairs(perg.r) do
    l:linha(cel, inp, { titulo = r[1], quebra = true, acao = function()
      f.soma = f.soma + r[2]
      if f.q >= #f.perguntas then
        P.concluirEntrevista(c, f.cand, f.soma / #f.perguntas)
        f.fim = true
      else f.q = f.q + 1 cel.cur = 1 end
    end })
  end
end

function M.desenhar(H, cel, t, inp, c, l)
  local f = cel.fluxo
  if f.tipo == 'teste' then teste(H, cel, t, inp, c, l, f) else entrevista(H, cel, t, inp, c, l, f) end
end

return M
