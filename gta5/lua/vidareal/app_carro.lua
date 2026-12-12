-- vidareal/app_carro.lua - Meu Carro: garagem, seguro, oficina, financiamento, documentos, concessionária e venda.

local D = require 'vidareal.desenho'
local CR = require 'devremoto.carros'
local B = require 'devremoto.banco'
local Doc = require 'devremoto.documentos'
local U = require 'devremoto.util'
local GAR = require 'vidareal.garagem'
local COMPRA = require 'vidareal.compra_carro'
local MOD = require 'vidareal.modelos'
local T = D.tema

local M = {}
local function din(v) return '$' .. U.dinheiro(v or 0) end

local function custoConserto(car) return math.max(150, math.ceil(car.preco * 0.0005 * (100 - (car.estado or 100)))) end

------------------------------------------------------------------------
-- concessionária
------------------------------------------------------------------------
local function compra(H, cel, t, inp, c, l, def)
  cel.titulo, cel.voltarRot = def.nome, 'Concessionária'
  l:bloco(t.h * 0.13, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 235, 80, 70 }, { 120, 30, 36 } })
    D.texto(D.corta(def.nome, 22), x + w * 0.06, y + h * 0.12, 0.30, H.BRANCO)
    D.texto(din(def.preco), x + w * 0.06, y + h * 0.42, 0.5, H.BRANCO)
    D.texto(def.cat .. (def.addon and '  |  Add-on' or ''), x + w * 0.06, y + h * 0.78, 0.2, H.alfa(H.BRANCO, 200))
  end)
  H.cartaoLinhas(l, {
    def.tanque > 0 and { 'Tanque', def.tanque .. ' L' } or { 'Tipo', def.reboque and 'Carreta (engate e carga)' or 'Náutico' },
    def.tanque > 0 and { 'Consumo', string.format('%.1f L/100 km', def.consumo) } or { 'Combustível', 'não cobra' },
    { 'Seguro', din(def.preco * CR.seguro_taxa) .. '/mês' },
  })
  cel.seguro = cel.seguro or false
  l:linha(cel, inp, { titulo = 'Contratar seguro', dir = cel.seguro and 'SIM' or 'NÃO', corDir = cel.seguro and T.verde or T.suave,
    acao = function() cel.seguro = not cel.seguro end })
  H.secao(l, 'PAGAMENTO')
  local function comprar(pag, op)
    op = op or {}
    op.seguro = cel.seguro
    local ok, msg = COMPRA.comprar(c, def, pag, op)
    H.avisar(cel, msg, ok)
    if ok then H.ir(cel, nil, nil) end
  end
  l:linha(cel, inp, { titulo = 'À vista (Pix)', dir = din(def.preco), cor = T.verde, acao = function() comprar('pix') end })
  l:linha(cel, inp, { titulo = 'Cartão de crédito', dir = '12x', acao = function() comprar('credito', { parcelas = 12 }) end })
  for _, n in ipairs({ 36, 60 }) do
    local parcela = CR.simularFinanciamento(c, def.preco, def.preco * CR.entrada_minima, n)
    l:linha(cel, inp, { titulo = string.format('Financiar %dx (entrada 20%%)', n), dir = din(parcela), maxSub = 30,
      acao = function() comprar('financiado', { parcelas = n }) end })
  end
end

local function concessionaria(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Concessionária', 'Meu Carro'
  if cel.det then
    for _, d in ipairs(MOD.LISTA) do if d.spawn == cel.det then return compra(H, cel, t, inp, c, l, d) end end
    H.ir(cel, 'conc', nil) return
  end
  local cat
  local ordem = {}
  for _, d in ipairs(MOD.LISTA) do ordem[#ordem + 1] = d end
  table.sort(ordem, function(a, b) if a.cat ~= b.cat then return a.cat < b.cat end return a.preco < b.preco end)
  for _, d in ipairs(ordem) do
    if d.cat ~= cat then cat = d.cat H.secao(l, cat:upper()) end
    local sp = d.spawn
    l:linha(cel, inp, { titulo = d.nome, max = 22, dir = din(d.preco), corDir = c.banco.saldo >= d.preco and T.verde or T.suave,
      acao = function() H.ir(cel, 'conc', sp) cel.seguro = false end })
  end
end

------------------------------------------------------------------------
-- documentos e multas
------------------------------------------------------------------------
local function documentos(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Documentos', 'Meu Carro'
  Doc.garantir(c)
  local cnh = c.docs.cnh
  if cnh then
    local ok, motivo = Doc.cnhValida(c)
    H.cartaoLinhas(l, {
      { 'CNH', ok and 'válida' or (Doc.motivoCnh(motivo) or motivo), ok and T.verde or T.vermelho },
      { 'Categoria', tostring(cnh.categoria) },
      { 'Vence no dia', tostring(cnh.validade) },
      { 'Pontos', tostring(Doc.pontos(c)) .. ' / ' .. Doc.PONTOS_LIMITE },
    })
    l:linha(cel, inp, { titulo = 'Renovar CNH', dir = din(Doc.custoRenovacao()), acao = function()
      local ok2, msg = Doc.renovarCnh(c, 0, 'debito') H.avisar(cel, msg, ok2) end })
  else
    H.cartaoLinhas(l, { { 'CNH', 'não tem', T.vermelho } })
  end
  H.secao(l, 'MULTAS EM ABERTO')
  local abertas = Doc.multasAbertas(c)
  if #abertas == 0 then H.cartaoLinhas(l, { { 'Nenhuma multa', '', T.verde } }) end
  for _, m in ipairs(abertas) do
    local id = m.id
    local v, desc = Doc.valorMulta(c, m)
    l:linha(cel, inp, { titulo = m.desc, max = 22, sub = 'vence dia ' .. m.vence, dir = din(v), corDir = desc and T.verde or T.amarelo,
      h = t.h * 0.085, acao = function() local ok, msg = Doc.pagarMulta(c, id, 0, 'debito') H.avisar(cel, msg, ok) end })
  end
end

------------------------------------------------------------------------
-- detalhe do carro
------------------------------------------------------------------------
local function detalhe(H, cel, t, inp, c, l, car)
  cel.titulo, cel.voltarRot = 'Meu Carro', 'Meus carros'
  local est, cb = car.estado or 100, car.combustivel or 0
  l:bloco(t.h * 0.14, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 235, 80, 70 }, { 120, 30, 36 } })
    D.texto(D.corta(car.nome, 22), x + w * 0.06, y + h * 0.10, 0.32, H.BRANCO)
    D.texto(string.format('Placa %s  |  %.0f km', car.placa or '', car.km or 0), x + w * 0.06, y + h * 0.40, 0.22, H.alfa(H.BRANCO, 220))
    D.texto('Valor de mercado ' .. din(CR.valorAtual(c, car)), x + w * 0.06, y + h * 0.66, 0.21, H.alfa(H.BRANCO, 200))
  end)
  H.barraRotulada(l, 'Estado', string.format('%d%%', math.floor(est)), est / 100, est > 40 and T.verde or T.vermelho)
  local ficha = car.gta5 and MOD.ficha(car.gta5.modelo)
  if not (ficha and ficha.sem_combustivel) then
  H.barraRotulada(l, 'Combustível', string.format('%d%%', math.floor(cb)), cb / 100, cb > 15 and T.azul or T.vermelho)
  end
  local fin = car.financ
  local linhas = { { 'Seguro', car.seguro and 'ativo' or 'sem seguro', car.seguro and T.verde or T.amarelo } }
  if fin then
    linhas[#linhas + 1] = { 'Financiamento', string.format('%dx %s', fin.restantes, din(fin.parcela)), T.amarelo }
    linhas[#linhas + 1] = { 'Saldo devedor', din(CR.saldoDevedor(car)) }
  else
    linhas[#linhas + 1] = { 'Financiamento', 'quitado', T.verde }
  end
  Doc.garantirCarro(c, car)
  linhas[#linhas + 1] = { 'IPVA', Doc.ipvaEmDia(c, car) and 'em dia' or 'VENCIDO', Doc.ipvaEmDia(c, car) and T.verde or T.vermelho }
  linhas[#linhas + 1] = { 'Licenciamento', Doc.licEmDia(c, car) and 'em dia' or 'VENCIDO', Doc.licEmDia(c, car) and T.verde or T.vermelho }
  H.cartaoLinhas(l, linhas)
  local id = car.id
  local function msg(ok, txt) H.avisar(cel, txt, ok) end
  l:linha(cel, inp, { titulo = 'Marcar no GPS', cor = T.azul, acao = function()
    local ok = GAR.localizar(car) msg(ok, ok and 'Carro marcado no GPS.' or 'Não sei onde ele está.') end })
  l:linha(cel, inp, { titulo = car.seguro and 'Cancelar seguro' or 'Contratar seguro', dir = din(car.preco * CR.seguro_taxa) .. '/mês',
    acao = function() msg(CR.alternarSeguro(c, id)) end })
  if est < 100 then
    local custo = custoConserto(car)
    l:linha(cel, inp, { titulo = 'Consertar na oficina', dir = din(custo), acao = function()
      local ok, m = B.pagar(c, custo, 'Oficina: ' .. car.nome, 0, 'debito')
      if ok then GAR.consertar(car) m = 'Carro consertado!' end
      msg(ok, m) end })
  end
  if fin then
    l:linha(cel, inp, { titulo = 'Quitar financiamento', dir = din(CR.saldoDevedor(car)), acao = function() msg(CR.quitar(c, id)) end })
    local op = CR.opcaoNegociar(c, car)
    if op then
      l:linha(cel, inp, { titulo = 'Renegociar dívida', sub = string.format('%dx de %s', op.parcelas, din(op.parcela)),
        acao = function() msg(CR.negociar(c, id, 0)) end })
    end
  end
  local ipva = Doc.ipvaValor(c, car, CR.valorAtual(c, car))
  l:linha(cel, inp, { titulo = 'Pagar IPVA', dir = din(ipva), acao = function()
    msg(Doc.pagarIpva(c, car, CR.valorAtual(c, car), 0, 'debito')) end })
  l:linha(cel, inp, { titulo = 'Pagar licenciamento', dir = din(Doc.LICENCIAMENTO), acao = function()
    msg(Doc.pagarLicenciamento(c, car, 0, 'debito')) end })
  local oferta = math.floor(CR.valorAtual(c, car) * CR.revenda)
  if cel.conf ~= 'vender' then
    l:linha(cel, inp, { titulo = 'Vender o carro', dir = din(oferta), cor = T.vermelho, acao = function() cel.conf = 'vender' end })
  else
    l:linha(cel, inp, { titulo = 'CONFIRMAR venda por ' .. din(oferta), cor = T.vermelho, corTitulo = T.vermelho, max = 26, acao = function()
      local ok, m, vendido = CR.vender(c, id)
      if ok and vendido then GAR.removerMundo(vendido) H.ir(cel, nil, nil) end
      msg(ok, m) end })
  end
end

------------------------------------------------------------------------
function M.desenhar(H, cel, t, inp, c, l)
  cel.titulo = 'Meu Carro'
  if cel.sub == 'conc' then return concessionaria(H, cel, t, inp, c, l) end
  if cel.sub == 'docs' then return documentos(H, cel, t, inp, c, l) end
  if cel.det then
    local car = CR.achar(c, cel.det)
    if not car or car.perdido then H.ir(cel, nil, nil) return end
    return detalhe(H, cel, t, inp, c, l, car)
  end
  -- registrar o carro em que estou
  local v = GAR.carroAtual()
  local jaMeu = v and GAR.registrado(c, v)
  local function registrar()
    if jaMeu then return H.avisar(cel, 'Este carro já está no seu nome.', false) end
    local ok, msg = GAR.registrar(c)
    H.avisar(cel, msg, ok)
  end
  l:bloco(t.h * 0.095, function(x, y, w, h)
    D.cartao(x, y, w, h, t.h * 0.022, v and not jaMeu and { 34, 52, 110 } or T.cartao, T.fundo)
    local p = w * 0.06
    D.texto(v and not jaMeu and 'Registrar este carro' or 'Registrar carro', x + p, y + h * 0.15, 0.28, T.texto)
    local sub
    if not v then sub = 'Entre no carro para registrar'
    elseif jaMeu then sub = jaMeu.nome .. ' já é seu'
    else sub = string.format('Aperte R - emplacamento $%d', CR.taxa_emplacamento) end
    D.texto(D.corta(sub, 30), x + p, y + h * 0.55, 0.21, v and not jaMeu and T.azul or T.suave)
    if inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, h) then registrar() end
  end)
  if wasKeyPressed(0x52) then registrar() end
  local lista = {}
  for _, car in ipairs(c.garagem.lista) do if not car.perdido then lista[#lista + 1] = car end end
  H.secao(l, #lista .. ' VEÍCULO(S)')
  for _, car in ipairs(lista) do
    local id = car.id
    local est = car.estado or 100
    l:linha(cel, inp, { titulo = car.nome, max = 20, h = t.h * 0.085,
      sub = string.format('%s  |  %s', car.placa or '', car.financ and 'financiado' or 'quitado'),
      dir = string.format('%d%%', math.floor(est)), corDir = est > 40 and T.verde or T.vermelho, acao = function() H.ir(cel, nil, id) end })
  end
  H.secao(l, 'SERVIÇOS')
  l:linha(cel, inp, { titulo = 'Concessionária', dir = '>', acao = function() H.ir(cel, 'conc') end })
  l:linha(cel, inp, { titulo = 'Documentos e multas', dir = '>', acao = function() H.ir(cel, 'docs') end })
end

return M
