-- vidareal/app_imoveis.lua - Imóveis: anúncios de aluguel/compra, financiamento, IPTU, venda e rescisão.

local D = require 'vidareal.desenho'
local Imo = require 'devremoto.imoveis'
local B = require 'devremoto.banco'
local U = require 'devremoto.util'
local G5 = require 'vidareal.imoveis_g5'
local SAVE = require 'vidareal.save'
local T = D.tema

local M = {}
local function din(v) return '$' .. U.dinheiro(v or 0) end

local function marcar(m, def)
  m.gta5 = m.gta5 or { bairro = def and def.bairro or '', tipo = def and def.rotulo or '' }
  SAVE.sujo = true
end

local function gps(def)
  if def and def.x then HUD.SET_NEW_WAYPOINT(def.x, def.y) return true end
  return false
end

local function anuncio(H, cel, t, inp, c, l, id)
  cel.titulo, cel.voltarRot = 'Anúncio', 'Imóveis'
  local a = Imo.anuncio(c, id)
  if not a then H.ir(cel, nil, nil) return end
  local im = a.im
  l:bloco(t.h * 0.15, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 70, 170, 255 }, { 30, 70, 150 } })
    D.texto(D.corta(im.nome, 22), x + w * 0.06, y + h * 0.10, 0.28, H.BRANCO)
    D.texto(D.corta(im.bairro, 30), x + w * 0.06, y + h * 0.36, 0.21, H.alfa(H.BRANCO, 220))
    D.texto(string.format('%s  |  %d quartos  |  %d m²', im.rotulo, im.quartos, im.area), x + w * 0.06, y + h * 0.58, 0.2, H.alfa(H.BRANCO, 210))
    D.texto(a.destaque, x + w * 0.06, y + h * 0.80, 0.19, H.alfa(H.BRANCO, 180))
  end)
  local function res(ok, msg, m)
    H.avisar(cel, msg, ok)
    if ok and m then marcar(m, im) H.ir(cel, nil, nil) end
  end
  l:linha(cel, inp, { titulo = 'Marcar no GPS', cor = T.azul, acao = function() gps(im) H.avisar(cel, 'Local marcado no GPS.', true) end })
  if a.aluguel then
    H.secao(l, 'ALUGAR')
    H.cartaoLinhas(l, { { 'Aluguel/mês', din(a.aluguelMes + a.condominio) }, { 'Caução (2 aluguéis)', din(a.aluguelMes * Imo.CAUCAO_MESES) } })
    l:linha(cel, inp, { titulo = 'Fechar contrato', dir = din(a.aluguelMes * 3), acao = function() res(Imo.alugar(c, id, 0)) end })
  end
  if a.venda then
    H.secao(l, 'COMPRAR')
    H.cartaoLinhas(l, { { 'Preço', din(a.preco) }, { 'IPTU/ano', din(a.iptuAno) }, { 'Anunciante', a.anunciante } })
    l:linha(cel, inp, { titulo = 'À vista (Pix)', dir = din(a.preco), cor = T.verde, acao = function() res(Imo.comprar(c, id, 'pix', nil, 0)) end })
    for _, n in ipairs(Imo.PRAZOS) do
      local p = Imo.simularFinanciamento(c, a.preco, a.preco * Imo.ENTRADA_MIN, n)
      l:linha(cel, inp, { titulo = string.format('Financiar %d meses', n), sub = 'entrada ' .. din(a.preco * Imo.ENTRADA_MIN), dir = din(p),
        h = t.h * 0.085, acao = function() res(Imo.comprar(c, id, 'financiado', { parcelas = n }, 0)) end })
    end
  end
end

local function meu(H, cel, t, inp, c, l, m)
  cel.titulo, cel.voltarRot = 'Meu imóvel', 'Imóveis'
  local def = Imo.POR_ID[m.id]
  local dono = m.modo == 'dono'
  l:bloco(t.h * 0.12, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 245, 150, 60 }, { 150, 70, 22 } })
    D.texto(D.corta(m.nome, 22), x + w * 0.06, y + h * 0.14, 0.28, H.BRANCO)
    D.texto(dono and 'Própria' or 'Alugada', x + w * 0.06, y + h * 0.50, 0.22, H.alfa(H.BRANCO, 220))
    if dono then D.texto('Valor de mercado ' .. din(Imo.valorAtual(c, m)), x + w * 0.06, y + h * 0.74, 0.2, H.alfa(H.BRANCO, 200)) end
  end)
  local id = m.id
  local function msg(ok, txt) H.avisar(cel, txt, ok) end
  local linhas = {}
  if dono then
    local ok = Imo.iptuEmDia(c, m)
    linhas[#linhas + 1] = { 'IPTU', ok and 'em dia' or 'VENCIDO', ok and T.verde or T.vermelho }
    if m.financ then
      linhas[#linhas + 1] = { 'Financiamento', string.format('%dx %s', m.financ.restantes, din(m.financ.parcela)), T.amarelo }
      linhas[#linhas + 1] = { 'Saldo devedor', din(Imo.saldoDevedor(m)) }
    else
      linhas[#linhas + 1] = { 'Financiamento', 'quitado', T.verde }
    end
  else
    linhas[#linhas + 1] = { 'Aluguel', din(m.aluguel) .. '/mês' }
    linhas[#linhas + 1] = { 'Caução', din(m.caucao) }
  end
  H.cartaoLinhas(l, linhas)
  if def and def.nativo then
    local gravado = (c.gta5 and c.gta5.interiores and c.gta5.interiores[id]) or def.int
    H.cartaoLinhas(l, { { 'Interior', gravado and 'pronto (E na porta)' or 'gravar com Ctrl+F9 dentro', gravado and T.verde or T.amarelo } })
  elseif def then
    H.cartaoLinhas(l, { { 'Interior', 'ainda sem acesso', T.suave } })
  end
  if def then l:linha(cel, inp, { titulo = 'Marcar no GPS', cor = T.azul, acao = function() if gps(def) then msg(true, 'Local marcado no GPS.') else msg(false, 'Sem localização.') end end }) end
  if dono then
    local v = Imo.iptuValor(c, m)
    l:linha(cel, inp, { titulo = 'Pagar IPTU', dir = din(v), acao = function() msg(Imo.pagarIptu(c, id, 0, 'debito')) end })
    if m.financ then
      l:linha(cel, inp, { titulo = 'Quitar financiamento', dir = din(Imo.saldoDevedor(m)), acao = function() msg(Imo.quitar(c, id, 0)) end })
      local op = Imo.opcaoNegociar(c, m)
      if op then l:linha(cel, inp, { titulo = 'Renegociar dívida', sub = string.format('%dx de %s', op.parcelas, din(op.parcela)),
        acao = function() msg(Imo.negociar(c, id, 0)) end }) end
    end
    local oferta = math.floor(Imo.valorAtual(c, m) * Imo.REVENDA)
    if cel.conf ~= 'vender' then
      l:linha(cel, inp, { titulo = 'Vender imóvel', dir = din(oferta), cor = T.vermelho, acao = function() cel.conf = 'vender' end })
    else
      l:linha(cel, inp, { titulo = 'CONFIRMAR venda por ' .. din(oferta), cor = T.vermelho, corTitulo = T.vermelho, max = 26, acao = function()
        local ok, txt = Imo.vender(c, id) msg(ok, txt) if ok then SAVE.sujo = true H.ir(cel, nil, nil) end end })
    end
  else
    if cel.conf ~= 'rescindir' then
      l:linha(cel, inp, { titulo = 'Encerrar contrato', cor = T.vermelho, acao = function() cel.conf = 'rescindir' end })
    else
      l:linha(cel, inp, { titulo = 'CONFIRMAR encerramento', cor = T.vermelho, corTitulo = T.vermelho, acao = function()
        local ok, txt = Imo.rescindir(c, id) msg(ok, txt) if ok then SAVE.sujo = true H.ir(cel, nil, nil) end end })
    end
  end
end

local function lista(H, cel, t, inp, c, l, oferta)
  cel.titulo, cel.voltarRot = oferta == 'aluguel' and 'Para alugar' or 'À venda', 'Imóveis'
  local n = 0
  for _, a in ipairs(G5.anuncios(c, oferta)) do
    n = n + 1
    local id = a.id
    l:linha(cel, inp, { titulo = a.im.rotulo, max = 22, sub = a.im.bairro, maxSub = 30, h = t.h * 0.085,
      dir = oferta == 'aluguel' and (din(a.aluguelMes + a.condominio) .. '/mês') or din(a.preco), acao = function() H.ir(cel, nil, id) end })
  end
  if n == 0 then H.cartaoLinhas(l, { { 'Nenhum anúncio agora' } }) end
end

function M.desenhar(H, cel, t, inp, c, l)
  cel.titulo = 'Imóveis'
  Imo.garantir(c)
  if cel.det then
    local m = Imo.achar(c, cel.det)
    if m then return meu(H, cel, t, inp, c, l, m) end
    return anuncio(H, cel, t, inp, c, l, cel.det)
  end
  if cel.sub == 'venda' or cel.sub == 'aluguel' then return lista(H, cel, t, inp, c, l, cel.sub) end
  H.secao(l, 'MEUS IMÓVEIS')
  local n = 0
  for _, m in ipairs(Imo.meus(c)) do
    if m.gta5 then
      n = n + 1
      local id = m.id
      l:linha(cel, inp, { titulo = m.nome, max = 22, sub = m.modo == 'dono' and 'Própria' or 'Alugada', dir = '>', h = t.h * 0.085,
        acao = function() H.ir(cel, nil, id) cel.conf = nil end })
    end
  end
  if n == 0 then H.cartaoLinhas(l, { { 'Você não tem imóveis' } }) end
  H.secao(l, 'ANÚNCIOS')
  l:linha(cel, inp, { titulo = 'Para alugar', dir = '>', acao = function() H.ir(cel, 'aluguel') end })
  l:linha(cel, inp, { titulo = 'À venda', dir = '>', acao = function() H.ir(cel, 'venda') end })
end

return M
