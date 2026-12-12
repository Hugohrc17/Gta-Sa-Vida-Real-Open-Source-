-- vidareal/chamadas.lua - Ligações no celular (recrutador, chefe): cartão de chamada no topo da tela.
-- Y atende, N recusa; depois 1/2/3 escolhem a resposta; Enter encerra.
-- A lógica (roteiro, aumento, falta) é a do SA (devremoto.celular_logica).

local D = require 'vidareal.desenho'
local CL = require 'devremoto.celular_logica'
local C = require 'devremoto.carreira'
local T = D.tema

local M = {}
local TOQUE_MS = 18000

function M.chegar(c, ch)
  if not ch then return end
  ch.inicio = MISC.GET_GAME_TIMER()
  D.notificar('~g~Ligação~s~~n~' .. (ch.nome or 'Número desconhecido'))
  AUDIO.PLAY_SOUND_FRONTEND(-1, 'Remote_Ring', 'Phone_SoundSet_Default', true)
end

local function encerrar(c, txt)
  CL.registrarRecente(c, c._chamada.nome, c._chamada.atendida and 'atendida' or 'perdida')
  c._chamada = nil
  if txt then D.notificar('~b~Ligação~s~~n~' .. txt) end
end

local function acao(c, ch, a)
  if a == 'abrir_email' then return 'O recrutador mandou os detalhes por e-mail.' end
  if a == 'recusar' then return 'Você recusou a vaga educadamente.' end
  if a == 'chefe_melhorar' then C.ajustarSatisfacao(c, 4) return 'O chefe gostou da sua postura. Satisfação +4.' end
  if a == 'chefe_ajuda' then C.ajustarSatisfacao(c, 2) return 'O chefe vai redistribuir algumas tarefas. Satisfação +2.' end
  if a == 'chefe_desligar' then C.ajustarSatisfacao(c, -6) return 'O chefe não gostou nada disso. Satisfação -6.' end
  if a == 'aumento' then local _, _, msg = CL.pedirAumento(c) return msg end
  if a == 'avisar_falta' then c.falta_avisada = c.dia return 'Falta avisada: hoje não conta como falta.' end
  return nil
end

function M.quadro(c)
  local ch = c._chamada
  if not ch then return end
  local agora = MISC.GET_GAME_TIMER()
  ch.inicio = ch.inicio or agora
  local x, w, y = 0.35, 0.30, 0.04
  if not ch.atendida then
    if agora - ch.inicio > TOQUE_MS then encerrar(c, 'Chamada perdida: ' .. (ch.nome or '')) return end
    D.cartao(x, y, w, 0.085, 0.015, { 22, 70, 46 }, T.fundo)
    D.texto(D.corta(ch.nome or 'Desconhecido', 28), x + 0.012, y + 0.010, 0.32, T.texto)
    D.texto('Y atender   |   N recusar', x + 0.012, y + 0.050, 0.24, T.suave)
    if wasKeyPressed(0x59) then
      ch.atendida = true
      ch.roteiro = CL.roteiro(c, ch)
    elseif wasKeyPressed(0x4E) then
      encerrar(c, 'Chamada recusada.')
    end
    return
  end
  local r = ch.roteiro
  local linhas = {}
  local texto = ch.resultado or r.fala
  local max = math.floor(w * 0.92 / (D.ANCHO_CHAR * 0.22))
  local lin = ''
  for p in texto:gmatch('[^ \n]+') do
    if #lin + #p + 1 > max and lin ~= '' then linhas[#linhas + 1] = lin lin = p else lin = lin == '' and p or (lin .. ' ' .. p) end
  end
  linhas[#linhas + 1] = lin
  local nOp = ch.resultado and 1 or #r.opcoes
  local h = 0.05 + #linhas * 0.022 + nOp * 0.028 + 0.012
  D.cartao(x, y, w, h, 0.015, T.cartao2, T.fundo)
  D.texto(D.corta(ch.nome or '', 28), x + 0.012, y + 0.008, 0.28, T.verde)
  for i, l in ipairs(linhas) do D.texto(l, x + 0.012, y + 0.036 + (i - 1) * 0.022, 0.22, T.texto) end
  local oy = y + 0.044 + #linhas * 0.022
  if ch.resultado then
    D.texto('Enter: encerrar', x + 0.012, oy, 0.22, T.azul)
    if wasKeyPressed(0x0D) or wasKeyPressed(0x08) then encerrar(c) end
    return
  end
  for i, o in ipairs(r.opcoes) do
    D.texto(i .. '  ' .. D.corta(o[1], 38), x + 0.012, oy + (i - 1) * 0.028, 0.22, T.azul)
    if wasKeyPressed(0x30 + i) then
      local txt = acao(c, ch, o[2])
      if o[2] == 'fim' or not txt then encerrar(c) else ch.resultado = txt end
      return
    end
  end
end

return M
