-- vidareal/app_zap.lua - Zap: conversas (chefe, contatos, golpistas). Respostas prontas, como no SA.

local D = require 'vidareal.desenho'
local CL = require 'devremoto.celular_logica'
local B = require 'devremoto.banco'
local U = require 'devremoto.util'
local T = D.tema

local M = {}

local function achar(c, contato)
  for _, t in ipairs(c.celular.zap) do if t.contato == contato then return t end end
end

local function conversa(H, cel, t, inp, c, l, th)
  cel.titulo, cel.voltarRot = D.corta(th.contato, 20), 'Zap'
  th.nao_lidas = 0
  local ini = math.max(1, #th.msgs - 9)
  local esc = 0.22
  local max = math.max(10, math.floor(l.w * 0.80 / (D.ANCHO_CHAR * esc)))
  for i = ini, #th.msgs do
    local m = th.msgs[i]
    local minha = m.de == 'eu'
    local linhas, lin = {}, ''
    for p in tostring(m.texto):gmatch('[^ \n]+') do
      if #lin + #p + 1 > max and lin ~= '' then linhas[#linhas + 1] = lin lin = p else lin = lin == '' and p or (lin .. ' ' .. p) end
    end
    linhas[#linhas + 1] = lin
    local h = 0.018 + #linhas * 0.022
    l:bloco(h, function(x, y, w, hh)
      local bw = w * 0.86
      local bx = minha and (x + w - bw) or x
      D.cartao(bx, y, bw, hh, t.h * 0.02, minha and { 40, 90, 200 } or T.cartao, T.fundo)
      for k, s in ipairs(linhas) do D.texto(s, bx + bw * 0.05, y + 0.006 + (k - 1) * 0.022, esc, T.texto) end
    end, t.h * 0.008)
  end
  if th.respostas then
    H.secao(l, 'RESPONDER')
    for i, r in ipairs(th.respostas) do
      local idx = i
      l:linha(cel, inp, { titulo = r[1], quebra = true, acao = function()
        local msg, valor = CL.responderZap(c, th.contato, idx)
        if valor then
          local ok, m2 = B.pagar(c, valor, 'Pix: ' .. th.contato, 0, 'debito')
          if not ok then msg = m2 end
        end
        if msg then H.avisar(cel, msg, true) end
      end })
    end
  end
end

function M.desenhar(H, cel, t, inp, c, l)
  cel.titulo = 'Zap'
  CL.garantir(c)
  if cel.det then
    local th = achar(c, cel.det)
    if not th then H.ir(cel, nil, nil) return end
    return conversa(H, cel, t, inp, c, l, th)
  end
  local lista = c.celular.zap
  if #lista == 0 then H.cartaoLinhas(l, { { 'Nenhuma conversa ainda' } }) return end
  for _, th in ipairs(lista) do
    local ult = th.msgs[#th.msgs]
    local nome = th.contato
    l:linha(cel, inp, { titulo = nome, max = 22, sub = ult and ult.texto or '', maxSub = 32, h = t.h * 0.085,
      dir = th.nao_lidas > 0 and tostring(th.nao_lidas) or nil, corDir = T.verde,
      acao = function() H.ir(cel, nil, nome) end })
  end
end

return M
