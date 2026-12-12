-- vidareal/app_loja.lua - DevShop: melhorias do setup (monitor, cadeira, cafeteira...), café, energéticos e assinaturas.
-- No GTA 5 a entrega é automática: quando o pedido chega "na porta", o item é recebido (vidareal/expediente.lua).

local D = require 'vidareal.desenho'
local LV = require 'devremoto.loja_virtual'
local U = require 'devremoto.util'
local T = D.tema

local M = {}
local function din(v) return '$' .. U.dinheiro(v or 0) end

local function produto(H, cel, t, inp, c, l, p)
  cel.titulo, cel.voltarRot = 'Produto', 'DevShop'
  l:bloco(t.h * 0.13, function(x, y, w, h)
    H.destaque(x, y, w, h, { { 235, 95, 140 }, { 120, 40, 80 } })
    D.texto(D.corta(p.nome, 24), x + w * 0.06, y + h * 0.12, 0.28, H.BRANCO)
    D.texto(p.preco > 0 and din(p.preco) or 'Grátis', x + w * 0.06, y + h * 0.42, 0.5, H.BRANCO)
    D.texto(LV.parcelaTexto(p), x + w * 0.06, y + h * 0.78, 0.2, H.alfa(H.BRANCO, 200))
  end)
  l:paragrafo(p.desc or '', 0.22, T.suave)
  local tem = LV.jaTem(c, p)
  local est = LV.estoque(c, p.id)
  if tem then H.cartaoLinhas(l, { { 'Você já tem este item', '', T.verde } }) return end
  if est <= 0 then H.cartaoLinhas(l, { { 'Sem estoque hoje', 'volte amanhã', T.amarelo } }) return end
  H.secao(l, 'COMPRAR')
  local function comprar(pag, parc)
    local ok, msg = LV.comprar(c, p.id, pag, parc, 0)
    H.avisar(cel, msg, ok)
    if ok then H.ir(cel, nil, nil) end
  end
  l:linha(cel, inp, { titulo = 'Pix (débito na conta)', dir = din(p.preco), cor = T.verde, acao = function() comprar('pix') end })
  if p.preco > 0 then
    l:linha(cel, inp, { titulo = 'Cartão de crédito', dir = '1x', acao = function() comprar('credito') end })
    if p.parcelas > 1 then
      l:linha(cel, inp, { titulo = 'Parcelado sem juros', dir = p.parcelas .. 'x ' .. din(p.preco / p.parcelas), acao = function() comprar('parcelado', p.parcelas) end })
    end
  end
end

local function pedidos(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Meus pedidos', 'DevShop'
  local lista = c.loja and c.loja.pedidos or {}
  if #lista == 0 then H.cartaoLinhas(l, { { 'Nenhum pedido' } }) return end
  for _, pd in ipairs(lista) do
    l:bloco(t.h * 0.075, function(x, y, w, h)
      D.cartao(x, y, w, h, t.h * 0.02, T.cartao, T.fundo)
      D.texto(D.corta(pd.nome, 24), x + w * 0.05, y + h * 0.12, 0.24, T.texto)
      D.texto(LV.nomeStatus(pd.status), x + w * 0.05, y + h * 0.56, 0.2, pd.status == 'retirado' and T.verde or T.amarelo)
    end, t.h * 0.008)
  end
end

local function inventario(H, cel, t, inp, c, l)
  cel.titulo, cel.voltarRot = 'Inventário', 'DevShop'
  local n = 0
  for id, qtd in pairs(c.loja and c.loja.inventario or {}) do
    local p = LV.PROD[id]
    if p then
      n = n + 1
      local pid = id
      l:linha(cel, inp, { titulo = p.nome, max = 22, dir = 'x' .. qtd, sub = 'Enter para usar', acao = function()
        local ok, msg = LV.usar(c, pid) H.avisar(cel, msg, ok) end })
    end
  end
  local cafe = c.inventario and c.inventario.cafe or 0
  H.cartaoLinhas(l, { { 'Café (use com C no expediente)', 'x' .. cafe } })
  if n == 0 then H.cartaoLinhas(l, { { 'Nenhum item usável' } }) end
end

function M.desenhar(H, cel, t, inp, c, l)
  cel.titulo = 'DevShop'
  LV.garantirEstoque(c)
  if cel.det then
    local p = LV.PROD[cel.det]
    if not p then H.ir(cel, nil, nil) return end
    return produto(H, cel, t, inp, c, l, p)
  end
  if cel.sub == 'pedidos' then return pedidos(H, cel, t, inp, c, l) end
  if cel.sub == 'inventario' then return inventario(H, cel, t, inp, c, l) end
  l:linha(cel, inp, { titulo = 'Meus pedidos', acao = function() H.ir(cel, 'pedidos') end })
  l:linha(cel, inp, { titulo = 'Inventário', acao = function() H.ir(cel, 'inventario') end })
  local cat
  for _, p in ipairs(LV.catalogo) do
    if p.cat ~= cat then cat = p.cat H.secao(l, p.cat:upper()) end
    local id = p.id
    local tem = LV.jaTem(c, p)
    l:linha(cel, inp, { titulo = p.nome, max = 22, sub = tem and 'Você já tem' or (LV.estoque(c, id) <= 0 and 'Sem estoque' or p.desc), maxSub = 30,
      dir = p.preco > 0 and din(p.preco) or 'Grátis', corDir = tem and T.verde or T.texto, h = t.h * 0.085,
      acao = function() H.ir(cel, nil, id) end })
  end
end

return M
