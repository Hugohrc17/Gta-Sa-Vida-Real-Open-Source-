-- vidareal/app_vagas.lua - Vagas do dia, meus processos seletivos e freelas (para quem está sem emprego).

local D = require 'vidareal.desenho'
local P = require 'devremoto.processo'
local C = require 'devremoto.carreira'
local U = require 'devremoto.util'
local PR = require 'vidareal.app_processo'
local T = D.tema

local M = {}

local function din(v) return '$' .. U.dinheiro(v or 0) end

local function vaga(H, cel, t, inp, c, l, v)
  cel.titulo, cel.voltarRot = 'Vaga', 'Vagas'
  l:bloco(t.h * 0.13, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 150, 90, 230 }, { 70, 40, 140 } })
    D.texto(D.corta(v.empresa, 22), x + w * 0.06, y + h * 0.13, 0.36, H.BRANCO)
    D.texto('Dev ' .. tostring(v.area) .. ' ' .. C.nomeNivel(v.nivel), x + w * 0.06, y + h * 0.52, 0.24, H.alfa(H.BRANCO, 220))
    D.texto(v.contrato .. '  |  ' .. v.jornada .. 'h/dia', x + w * 0.06, y + h * 0.74, 0.21, H.alfa(H.BRANCO, 190))
  end)
  local pode, motivo, chance = P.avaliarVaga(c, v)
  H.cartaoLinhas(l, {
    { 'Salário', (C.textoSalario(v):gsub('R%$', '$')) },
    { 'Experiência exigida', v.requisito_meses .. ' meses' },
    { 'Chance na triagem', string.format('%d%%', math.floor(chance * 100)), chance >= 0.5 and T.verde or T.amarelo },
  })
  l:paragrafo(C.textoBeneficios(v), 0.21, T.suave)
  if pode then
    l:linha(cel, inp, { titulo = 'Candidatar-me', cor = T.verde, acao = function()
      local ok, msg = P.candidatar(c, v) H.avisar(cel, msg, ok) if ok then H.ir(cel, nil, nil) end end })
  else
    l:bloco(t.h * 0.06, function(x, y, w, h)
      D.cartao(x, y, w, h, t.h * 0.02, T.cartao, T.fundo)
      D.texto(D.corta(motivo or '', 30), x + w * 0.05, y + h * 0.3, 0.22, T.amarelo)
    end)
  end
end

local function processos(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Meus processos', 'Vagas'
  if #c.candidaturas == 0 then H.cartaoLinhas(l, { { 'Nenhum processo em andamento' } }) return end
  for _, cd in ipairs(c.candidaturas) do
    local id, etapa = cd.id, cd.etapa
    local resta = cd.prazo - c.agora
    l:linha(cel, inp, { titulo = cd.vaga.empresa, sub = P.nomeEtapa(etapa), h = t.h * 0.085,
      dir = (etapa == 'teste' or etapa == 'entrevista' or etapa == 'proposta') and 'sua vez' or (resta > 0 and string.format('%dh', math.ceil(resta / 60)) or ''),
      corDir = T.amarelo, acao = function()
        if etapa == 'teste' then local ok, m = PR.iniciarTeste(cel, c, id) if not ok then H.avisar(cel, m, false) end
        elseif etapa == 'entrevista' then local ok, m = PR.iniciarEntrevista(cel, c, id) if not ok then H.avisar(cel, m, false) end
        else H.avisar(cel, 'Aguarde a resposta por e-mail.', true) end
      end })
  end
end

local function freelas(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Freelas', 'Vagas'
  if c.emprego then H.cartaoLinhas(l, { { 'Freelas são para quem está sem emprego' } }) return end
  if c.freela then
    H.barraRotulada(l, 'Freela ativo: ' .. D.corta(c.freela.titulo, 18), string.format('%d%%', math.floor(c.freela.feitos / c.freela.total * 100)),
      c.freela.feitos / c.freela.total, T.verde)
    l:paragrafo('Trabalhe nele no PC, na tela Expediente.', 0.21, T.suave)
  end
  for _, f in ipairs(c.freelas or {}) do
    l:linha(cel, inp, { titulo = f.titulo, sub = tostring(f.area) .. '  |  ' .. f.horas .. 'h', dir = din(f.valor), corDir = T.verde,
      h = t.h * 0.085, acao = function() local ok, msg = P.aceitarFreela(c, f) H.avisar(cel, msg, ok) end })
  end
end

function M.desenhar(H, cel, t, inp, c, l)
  cel.titulo = 'Vagas'
  if cel.det then
    local v
    for _, x in ipairs(c.vagas) do if x.id == cel.det then v = x end end
    if not v then H.ir(cel, nil, nil) return end
    return vaga(H, cel, t, inp, c, l, v)
  end
  if cel.sub == 'processos' then return processos(H, cel, t, inp, c, l) end
  if cel.sub == 'freelas' then return freelas(H, cel, t, inp, c, l) end
  l:linha(cel, inp, { titulo = 'Meus processos', dir = tostring(#c.candidaturas), acao = function() H.ir(cel, 'processos') end })
  l:linha(cel, inp, { titulo = 'Freelas', dir = c.emprego and '' or tostring(#(c.freelas or {})), acao = function() H.ir(cel, 'freelas') end })
  H.secao(l, 'VAGAS DE HOJE')
  for _, v in ipairs(c.vagas or {}) do
    local id = v.id
    local pode = P.avaliarVaga(c, v)
    l:linha(cel, inp, { titulo = v.empresa, sub = C.nomeNivel(v.nivel) .. ' ' .. tostring(v.area) .. '  ' .. v.contrato,
      dir = v.candidatado and 'enviada' or (pode and '' or 'bloqueada'), corDir = v.candidatado and T.verde or T.suave,
      h = t.h * 0.085, acao = function() H.ir(cel, nil, id) end })
  end
end

return M
