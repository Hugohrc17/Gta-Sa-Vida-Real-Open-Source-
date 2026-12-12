-- vidareal/app_email.lua - Caixa de entrada: lê mensagens e responde propostas, testes, entrevistas e golpes.

local D = require 'vidareal.desenho'
local Em = require 'devremoto.email'
local P = require 'devremoto.processo'
local B = require 'devremoto.banco'
local C = require 'devremoto.carreira'
local PR = require 'vidareal.app_processo'
local T = D.tema

local M = {}

local ROTULO = { proposta = 'Proposta', oferta = 'Oferta', triagem = 'Triagem', entrevista = 'Entrevista', golpe = 'Oferta',
  candidatura = 'Vaga', resultado = 'Resultado', avaliacao = 'Avaliação', demissao = 'RH', pagamento = 'Pagamento' }

local function nomeRemetente(de) return (tostring(de or ''):match('^([^@]+)') or '?') end

local function acoes(H, cel, t, inp, c, l, m)
  local d = m.dados or {}
  local expirou = Em.expirado(c, m)
  local function msg(txt, ok) H.avisar(cel, txt, ok) end
  -- proposta de emprego (do processo seletivo ou de recrutador)
  if d.proposta and not m.resolvido and not expirou then
    H.secao(l, 'RESPONDER')
    l:linha(cel, inp, { titulo = 'Aceitar a proposta', cor = T.verde, acao = function()
      local ok, txt = P.aceitarProposta(c, m) msg(txt, ok) end })
    if not d.negociado then
      l:linha(cel, inp, { titulo = 'Negociar +10% de salário', acao = function()
        local ok, _, txt = P.negociar(c, m, 10) msg(txt, ok) end })
      l:linha(cel, inp, { titulo = 'Negociar +20% de salário', acao = function()
        local ok, _, txt = P.negociar(c, m, 20) msg(txt, ok) end })
    end
    l:linha(cel, inp, { titulo = 'Recusar', cor = T.vermelho, acao = function()
      local _, txt = P.recusarProposta(c, m) msg(txt, true) H.ir(cel, nil, nil) end })
  end
  -- teste técnico / entrevista
  if d.cand and not m.resolvido and not expirou then
    local cand = P.buscarCand(c, d.cand)
    if cand and cand.etapa == 'teste' and m.tipo == 'triagem' then
      H.secao(l, 'PRÓXIMA ETAPA')
      l:linha(cel, inp, { titulo = 'Fazer o teste técnico', cor = T.azul, acao = function()
        local ok, txt = PR.iniciarTeste(cel, c, d.cand) if not ok then msg(txt, false) end end })
    elseif cand and cand.etapa == 'entrevista' and m.tipo == 'entrevista' then
      H.secao(l, 'PRÓXIMA ETAPA')
      l:linha(cel, inp, { titulo = 'Fazer a entrevista', cor = T.azul, acao = function()
        local ok, txt = PR.iniciarEntrevista(cel, c, d.cand) if not ok then msg(txt, false) end end })
    end
  end
  -- golpe
  if m.tipo == 'golpe' and not m.resolvido then
    H.secao(l, 'ESTA OFERTA PARECE BOA DEMAIS?')
    l:linha(cel, inp, { titulo = 'Pagar a taxa de cadastro ($' .. tostring(d.taxa or 0) .. ')', cor = T.amarelo, acao = function()
      local v = P.pagarGolpe(c, m)
      if v > 0 then B.pagar(c, v, 'Taxa de cadastro', 0, 'debito') end
      msg('Taxa paga... confira seu e-mail mais tarde.', false) end })
    l:linha(cel, inp, { titulo = 'Ignorar', acao = function() m.resolvido = true msg('Ignorado.', true) end })
  end
  l:linha(cel, inp, { titulo = 'Apagar mensagem', cor = T.vermelho, acao = function()
    Em.remover(c, m.id) H.ir(cel, nil, nil) end })
end

local function detalhe(H, cel, t, inp, c, l)
  local m = Em.buscar(c, cel.det)
  if not m then H.ir(cel, nil, nil) return end
  m.lido = true
  cel.titulo, cel.voltarRot = 'Mensagem', 'Caixa de entrada'
  l:bloco(t.h * 0.09, function(x, y, w, h)
    D.cartao(x, y, w, h, t.h * 0.02, T.cartao, T.fundo)
    D.texto(D.corta(m.assunto or '', 26), x + w * 0.05, y + h * 0.12, 0.26, T.texto)
    D.texto(D.corta(nomeRemetente(m.de), 22), x + w * 0.05, y + h * 0.58, 0.21, T.suave)
  end)
  if m.roleta then
    local r = m.roleta
    r.visto = true
    H.cartaoLinhas(l, { { 'Chance', string.format('%d%%', math.floor(r.chance * 100)) },
      { 'Resultado', r.aprovado and 'Aprovado' or 'Não foi dessa vez', r.aprovado and T.verde or T.vermelho } })
  end
  l:paragrafo(m.corpo or '', 0.22, T.suave)
  if m.expira and not m.resolvido then
    l:bloco(t.h * 0.03, function(x, y)
      local falta = m.expira - c.agora
      D.texto(falta > 0 and string.format('Responder em até %dh%02d', math.floor(falta / 60), falta % 60) or 'Prazo encerrado', x + l.w * 0.02, y, 0.21, falta > 0 and T.amarelo or T.vermelho)
    end)
  end
  acoes(H, cel, t, inp, c, l, m)
end

function M.desenhar(H, cel, t, inp, c, l)
  if cel.det then return detalhe(H, cel, t, inp, c, l) end
  local msgs = c.email.mensagens
  cel.titulo = 'Caixa de entrada'
  if #msgs == 0 then H.cartaoLinhas(l, { { 'Nenhuma mensagem' } }) return end
  for _, m in ipairs(msgs) do
    local id = m.id
    local aberto = not m.lido
    l:linha(cel, inp, { titulo = (aberto and '* ' or '') .. (m.assunto or ''), max = 24, sub = nomeRemetente(m.de), h = t.h * 0.085,
      dir = (m.expira and not m.resolvido and not Em.expirado(c, m)) and 'responder' or ROTULO[m.tipo], corDir = T.amarelo,
      corTitulo = aberto and T.texto or T.suave, acao = function() H.ir(cel, nil, id) end })
  end
end

return M
