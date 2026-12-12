-- vidareal/apps.lua - Telas do celular: início e apps Ipê Bank, Trabalho e Meu Carro.
-- Mesmo conteúdo dos apps do SA (DevOS), com visual escuro, moderno e limpo.
-- A.desenhar(cel, t, inp, c) desenha a tela atual dentro do retângulo t da tela do celular e trata a navegação.
-- Devolve 'fechar' quando o jogador pede para guardar o celular.

local D = require 'vidareal.desenho'
local U = require 'devremoto.util'
local B = require 'devremoto.banco'
local C = require 'devremoto.carreira'
local CR = require 'devremoto.carros'
local GAR = require 'vidareal.garagem'

local A = {}
local T = D.tema
local BRANCO = { 255, 255, 255 }

local function din(v) return '$' .. U.dinheiro(v or 0) end
local function alfa(cor, a) return { cor[1], cor[2], cor[3], a } end

A.APPS = {
  { id = 'banco',    nome = 'Ipê Bank',  icone = 'ic_banco',    cor = { 30, 170, 100 } },
  { id = 'trabalho', nome = 'Trabalho',  icone = 'ic_trabalho', cor = { 70, 110, 235 } },
  { id = 'carro',    nome = 'Meu Carro', icone = 'ic_carro',    cor = { 235, 80, 70 } },
  { id = 'casa',     nome = 'Casa',      icone = 'ic_casa',     cor = { 240, 140, 45 } },
  { id = 'email',    nome = 'E-mail',    icone = 'ic_email',    cor = { 60, 140, 245 } },
  { id = 'vagas',    nome = 'Vagas',     icone = 'ic_vagas',    cor = { 150, 90, 230 } },
  { id = 'loja',     nome = 'DevShop',   icone = 'ic_loja',     cor = { 235, 95, 140 } },
  { id = 'imoveis',  nome = 'Imóveis',   icone = 'ic_imoveis',  cor = { 40, 170, 175 } },
  { id = 'zap',      nome = 'Zap',       icone = 'ic_zap',      cor = { 45, 190, 90 } },
}

local NIVEL_COR = {
  basica   = { { 58, 125, 230 }, { 24, 58, 140 } },
  gold     = { { 222, 178, 70 }, { 135, 98, 26 } },
  platinum = { { 190, 196, 208 }, { 98, 106, 124 } },
  black    = { { 64, 64, 74 }, { 22, 22, 28 } },
  infinite = { { 120, 60, 225 }, { 14, 110, 175 } },
}

------------------------------------------------------------------------
-- layout com rolagem: blocos empilhados; bloco que não cabe inteiro na área visível não é desenhado
------------------------------------------------------------------------
local Lay = {}
Lay.__index = Lay

local function layout(t, scroll, topo)
  local l = setmetatable({}, Lay)
  l.t, l.x, l.w = t, t.x + t.w * 0.055, t.w * 0.89
  l.topo, l.base = t.y + t.h * (topo or 0.16), t.y + t.h * 0.955
  l.y0, l.y, l.scroll, l.gap = l.topo, l.topo, scroll or 0, t.h * 0.018
  return l
end

function Lay:bloco(h, fn, gap)
  local y = self.y - self.scroll
  if y >= self.topo - 1e-4 and y + h <= self.base + 1e-4 then fn(self.x, y, self.w, h) end
  self.y = self.y + h + (gap or self.gap)
end
local function quebrar(txt, max)
  local linhas, linha = {}, ''
  for palavra in tostring(txt):gmatch('[^ \n]+') do
    if #linha + #palavra + 1 > max and linha ~= '' then linhas[#linhas + 1] = linha linha = palavra
    else linha = linha == '' and palavra or (linha .. ' ' .. palavra) end
  end
  if linha ~= '' then linhas[#linhas + 1] = linha end
  return linhas
end

-- linha selecionável (setas/Enter/clique). o = { titulo, sub, dir, corDir, corTitulo, cor, h, acao }
function Lay:linha(cel, inp, o)
  local t = self.t
  cel.n = (cel.n or 0) + 1
  local i = cel.n
  local h = o.h or t.h * 0.072
  local linhas
  if o.quebra then
    linhas = quebrar(o.titulo, math.max(10, math.floor(self.w * 0.82 / (D.ANCHO_CHAR * 0.24))))
    h = t.h * (0.03 + 0.027 * #linhas)
  end
  local sel = cel.cur == i
  if sel and cel.seguir then
    local y = self.y - self.scroll
    if y < self.topo or y + h > self.base then cel.scroll = math.max(0, (self.y - self.y0) - (self.base - self.topo) * 0.4) end
    cel.seguir = false
  end
  local clicou = false
  self:bloco(h, function(x, y, w, hh)
    D.cartao(x, y, w, hh, t.h * 0.02, sel and T.cartao2 or T.cartao, T.fundo)
    if sel then D.ret(x, y + hh * 0.22, w * 0.012, hh * 0.56, o.cor or T.azul) end
    local p = w * 0.06
    local ty = o.sub and (y + hh * 0.12) or (y + (hh - D.alturaTexto(0.26)) / 2)
    if linhas then
      for k, ln in ipairs(linhas) do D.texto(ln, x + p, y + t.h * (0.012 + 0.027 * (k - 1)), 0.24, o.corTitulo or T.texto) end
    else
      D.texto(D.corta(o.titulo, o.max or 20), x + p, ty, 0.26, o.corTitulo or T.texto)
    end
    if o.sub then D.texto(D.corta(o.sub, o.maxSub or 30), x + p, y + hh * 0.55, 0.20, T.suave) end
    if o.dir then D.texto(o.dir, x + w - p, ty, 0.24, o.corDir or T.suave, 'd') end
    if inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, hh) then cel.cur, clicou = i, true end
  end, o.gap or t.h * 0.01)
  if o.acao and ((sel and inp.enter) or clicou) then o.acao() end
end

-- parágrafo com quebra de linha (aproximada pelo número de caracteres que cabem)
function Lay:paragrafo(txt, esc, cor)
  esc = esc or 0.22
  local max = math.max(10, math.floor(self.w * 0.92 / (D.ANCHO_CHAR * esc)))
  local lh = esc * 0.085
  for par in (tostring(txt) .. '\n'):gmatch('(.-)\n') do
    local linha = ''
    for palavra in par:gmatch('[^ \n]+') do
      if #linha + #palavra + 1 > max and linha ~= '' then
        local l1 = linha
        self:bloco(lh, function(x, y) D.texto(l1, x + self.w * 0.02, y, esc, cor or T.suave) end, 0)
        linha = palavra
      else
        linha = linha == '' and palavra or (linha .. ' ' .. palavra)
      end
    end
    local l2 = linha
    self:bloco(lh, function(x, y) D.texto(l2, x + self.w * 0.02, y, esc, cor or T.suave) end, 0)
  end
  self.y = self.y + self.gap * 0.5
end

function Lay:excesso() return math.max(0, (self.y - self.y0) - (self.base - self.topo)) end

------------------------------------------------------------------------
-- peças comuns
------------------------------------------------------------------------
local function barraStatus(t, cor)
  local h, m = CLOCK.GET_CLOCK_HOURS(), CLOCK.GET_CLOCK_MINUTES()
  D.texto(string.format('%d:%02d', h, m), t.x + t.w * 0.17, t.y + t.h * 0.018, 0.29, cor, 'c')
  D.ret(t.x + t.w * 0.78, t.y + t.h * 0.031, t.w * 0.085, t.h * 0.015, cor, 230)
  D.ret(t.x + t.w * 0.867, t.y + t.h * 0.035, t.w * 0.01, t.h * 0.007, cor, 230)
end

local function indicadorHome(t, cor)
  D.ret(t.x + t.w * 0.33, t.y + t.h * 0.977, t.w * 0.34, t.h * 0.0055, cor, 220)
end

-- cabeçalho fixo dos apps: "< Voltar" e título grande
local function cabecalho(t, titulo, voltar, inp)
  D.texto('< ' .. voltar, t.x + t.w * 0.055, t.y + t.h * 0.058, 0.26, T.azul)
  D.texto(titulo, t.x + t.w * 0.055, t.y + t.h * 0.085, 0.50, T.texto)
  return inp.clicou and D.dentro(inp.mx, inp.my, t.x, t.y + t.h * 0.05, t.w * 0.5, t.h * 0.04)
end

-- linha rótulo / valor
local function linha(x, y, w, h, rot, val, corVal)
  local ty = y + (h - D.alturaTexto(0.26)) / 2
  D.texto(rot, x + w * 0.05, ty, 0.26, T.texto)
  D.texto(val or '', x + w * 0.95, ty, 0.26, corVal or T.suave, 'd')
end

-- cartão com várias linhas separadas por filetes
local function cartaoLinhas(l, linhas)
  local hl = l.t.h * 0.052
  l:bloco(hl * #linhas, function(x, y, w, h)
    D.cartao(x, y, w, h, l.t.h * 0.022, T.cartao, T.fundo)
    for i, li in ipairs(linhas) do
      local yy = y + (i - 1) * hl
      if i > 1 then D.ret(x + w * 0.05, yy, w * 0.95, 0.0012, T.linha) end
      linha(x, yy, w, hl, li[1], li[2], li[3])
    end
  end)
end

local function secao(l, txt)
  l:bloco(l.t.h * 0.028, function(x, y) D.texto(txt, x + l.w * 0.03, y + l.t.h * 0.004, 0.22, T.suave) end, l.t.h * 0.004)
end

local function barraRotulada(l, rot, val, frac, cor)
  l:bloco(l.t.h * 0.048, function(x, y, w, h)
    D.texto(rot, x, y, 0.24, T.suave)
    D.texto(val, x + w, y, 0.24, T.texto, 'd')
    D.barra(x, y + h * 0.66, w, h * 0.16, frac, cor)
  end, l.t.h * 0.01)
end

-- cartão de destaque com degradê (cabeçalho dos apps)
local function destaque(x, y, w, h, cores)
  D.degrade(x, y, w, h, cores[1], cores[2], 12)
  D.cantos(x, y, w, h, h * 0.13, T.fundo)
end

------------------------------------------------------------------------
-- tela inicial
------------------------------------------------------------------------
local function inicio(cel, t, inp)
  D.degrade(t.x, t.y, t.w, t.h, { 22, 24, 58 }, { 70, 30, 80 }, 16)
  barraStatus(t, BRANCO)
  local n = #A.APPS
  if inp.esq then cel.sel = (cel.sel - 2) % n + 1 end
  if inp.dir then cel.sel = cel.sel % n + 1 end
  if inp.enter then cel.app = A.APPS[cel.sel].id end
  local lado, passo = t.w * 0.19, t.w / 4
  for i, app in ipairs(A.APPS) do
    local col, lin = (i - 1) % 4, math.floor((i - 1) / 4)
    local cx = t.x + passo * (col + 0.5)
    local y = t.y + t.h * 0.09 + lin * t.h * 0.13
    local l = cel.sel == i and lado * 1.08 or lado
    local x, hl = cx - l / 2, l * D.aspecto
    D.tex('squircle', 5, x, y, l, hl, app.cor)
    D.tex(app.icone, 6, x + l * 0.18, y + hl * 0.18, l * 0.64, hl * 0.64)
    D.texto(app.nome, cx, y + hl + t.h * 0.006, 0.24, BRANCO, 'c')
    if inp.clicou and D.dentro(inp.mx, inp.my, x, y, l, hl) then cel.sel, cel.app = i, app.id end
  end
  indicadorHome(t, BRANCO)
  if inp.voltar then return 'fechar' end
end

------------------------------------------------------------------------
-- Ipê Bank
------------------------------------------------------------------------
local ACOES = {
  { 'extrato', 'Extrato', 'g_lista' }, { 'cartao', 'Cartão', 'g_cartao' },
  { 'investir', 'Investir', 'g_grafico' }, { 'nivel', 'Nível', 'g_estrela' },
}

local function cartaoCredito(c, x, y, w, h)
  local cores = NIVEL_COR[c.banco.nivel] or NIVEL_COR.basica
  destaque(x, y, w, h, cores)
  local p = w * 0.07
  D.texto('IPÊ', x + p, y + h * 0.08, 0.42, BRANCO)
  D.texto(B.nivelDef(c).nome:upper(), x + w - p, y + h * 0.10, 0.24, alfa(BRANCO, 220), 'd')
  D.ret(x + p, y + h * 0.42, w * 0.13, h * 0.17, { 222, 196, 120 })
  D.ret(x + p, y + h * 0.50, w * 0.13, h * 0.012, { 160, 130, 60 })
  D.texto('****  ****  ****  4821', x + p, y + h * 0.64, 0.26, alfa(BRANCO, 230))
  D.texto('FRANKLIN CLINTON', x + p, y + h * 0.82, 0.22, alfa(BRANCO, 200))
end

local function bancoInicio(cel, t, inp, c, l)
  local cb = c.banco
  local cores = NIVEL_COR[cb.nivel] or NIVEL_COR.basica
  l:bloco(t.h * 0.19, function(x, y, w, h)
    destaque(x, y, w, h, cores)
    local p = w * 0.07
    D.texto('Olá, Franklin', x + p, y + h * 0.10, 0.28, BRANCO)
    D.texto('Conta ' .. B.nivelDef(c).nome, x + w - p, y + h * 0.12, 0.22, alfa(BRANCO, 210), 'd')
    D.texto('Saldo em conta', x + p, y + h * 0.36, 0.22, alfa(BRANCO, 190))
    D.texto(cb.ocultar_saldo and '$ ******' or din(math.floor(cb.saldo)), x + p, y + h * 0.47, 0.58, BRANCO)
    D.texto('Mesmo dinheiro do Franklin', x + p, y + h * 0.80, 0.20, alfa(BRANCO, 160))
  end)
  -- ações redondas
  if inp.esq then cel.acao = (cel.acao - 2) % #ACOES + 1 end
  if inp.dir then cel.acao = cel.acao % #ACOES + 1 end
  if inp.enter then cel.sub = ACOES[cel.acao][1] end
  local dW = l.w * 0.17
  local dH = dW * D.aspecto
  l:bloco(dH + t.h * 0.035, function(x, y, w, h)
    for i, a in ipairs(ACOES) do
      local cx = x + w * (i - 0.5) / #ACOES
      local sel = cel.acao == i
      D.tex('circulo', 3, cx - dW / 2, y, dW, dH, sel and cores[1] or T.cartao2)
      D.tex(a[3], 4, cx - dW * 0.29, y + dH * 0.21, dW * 0.58, dH * 0.58, BRANCO)
      D.texto(a[2], cx, y + dH + t.h * 0.006, 0.21, sel and T.texto or T.suave, 'c')
      if inp.clicou and D.dentro(inp.mx, inp.my, cx - dW / 2, y, dW, dH) then cel.acao, cel.sub = i, a[1] end
    end
  end)
  local hc = l.w * D.aspecto / 1.586
  l:bloco(hc, function(x, y, w, h) cartaoCredito(c, x, y, w, h) end)
  local lim, livre = B.limiteCartao(c), B.limiteDisponivel(c)
  barraRotulada(l, 'Limite livre', din(livre) .. ' de ' .. din(lim), livre / math.max(1, lim), T.verde)
  local pat = B.patrimonio(c, 0)
  cartaoLinhas(l, {
    { 'Fatura atual', din(cb.cartao.aberta + cb.cartao.fechada) },
    { 'Score', tostring(cb.score) .. ' / 1000', cb.score >= 600 and T.verde or cb.score >= 300 and T.amarelo or T.suave },
    { 'Patrimônio', din(pat), T.texto },
  })
end

local function bancoExtrato(cel, t, inp, c, l)
  local ex = c.banco.extrato or {}
  if #ex == 0 then cartaoLinhas(l, { { 'Nenhuma movimentação' } }) return end
  for _, e in ipairs(ex) do
    l:bloco(t.h * 0.062, function(x, y, w, h)
      D.cartao(x, y, w, h, t.h * 0.018, T.cartao, T.fundo)
      D.texto(D.corta(e.desc, 19), x + w * 0.05, y + h * 0.14, 0.25, T.texto)
      D.texto('Dia ' .. tostring(e.dia), x + w * 0.05, y + h * 0.56, 0.20, T.suave)
      local v = e.valor or 0
      D.texto((v >= 0 and '+' or '-') .. din(math.abs(v)), x + w * 0.95, y + h * 0.30, 0.26, v >= 0 and T.verde or T.texto, 'd')
    end, t.h * 0.008)
  end
end

local function bancoCartao(cel, t, inp, c, l)
  local ct = c.banco.cartao
  l:bloco(l.w * D.aspecto / 1.586, function(x, y, w, h) cartaoCredito(c, x, y, w, h) end)
  local lim, livre = B.limiteCartao(c), B.limiteDisponivel(c)
  barraRotulada(l, 'Limite livre', din(livre) .. ' de ' .. din(lim), livre / math.max(1, lim), T.verde)
  cartaoLinhas(l, {
    { 'Fatura aberta', din(ct.aberta) },
    { 'Fatura fechada', din(ct.fechada), ct.atraso > 0 and T.vermelho or nil },
    { 'Fecha no dia', ct.fecha > 0 and tostring(ct.fecha) or '-' },
    { 'Vence no dia', ct.vence > 0 and tostring(ct.vence) or '-' },
  })
  if ct.compras and #ct.compras > 0 then
    secao(l, 'ÚLTIMAS COMPRAS')
    local ls = {}
    for i = 1, math.min(6, #ct.compras) do
      local k = ct.compras[i]
      ls[#ls + 1] = { D.corta(k.desc, 17), din(k.valor) }
    end
    cartaoLinhas(l, ls)
  end
end

local function bancoInvestir(cel, t, inp, c, l)
  local rf, rv, cx = B.valorRendaFixa(c), B.valorRV(c), B.valorCaixinhas(c)
  l:bloco(t.h * 0.11, function(x, y, w, h)
    D.cartao(x, y, w, h, t.h * 0.022, T.cartao, T.fundo)
    D.texto('Total investido', x + w * 0.06, y + h * 0.16, 0.22, T.suave)
    D.texto(din(rf + rv + cx), x + w * 0.06, y + h * 0.42, 0.46, T.texto)
  end)
  cartaoLinhas(l, {
    { 'Renda fixa', din(rf) },
    { 'Ações e FIIs', din(rv) },
    { 'Caixinhas', din(cx) },
  })
  local cxs = c.banco.caixinhas or {}
  if #cxs > 0 then
    secao(l, 'CAIXINHAS')
    for _, k in ipairs(cxs) do
      barraRotulada(l, D.corta(k.nome, 14), din(k.valor) .. (k.meta and k.meta > 0 and (' de ' .. din(k.meta)) or ''),
        k.meta and k.meta > 0 and k.valor / k.meta or 1, T.roxo)
    end
  end
end

local function bancoNivel(cel, t, inp, c, l)
  local def = B.nivelDef(c)
  local cores = NIVEL_COR[c.banco.nivel] or NIVEL_COR.basica
  l:bloco(t.h * 0.12, function(x, y, w, h)
    destaque(x, y, w, h, cores)
    D.texto('Seu nível', x + w * 0.07, y + h * 0.16, 0.22, alfa(BRANCO, 200))
    D.texto(def.nome, x + w * 0.07, y + h * 0.40, 0.50, BRANCO)
  end)
  local prox, frac = B.proximoNivel(c, 0)
  if prox then
    barraRotulada(l, 'Até ' .. prox.nome, string.format('%d%%', math.floor(frac * 100)), frac, cores[1])
    cartaoLinhas(l, {
      { 'Patrimônio', din(B.patrimonio(c, 0)), T.texto },
      { 'Precisa de', din(prox.patrimonio) },
    })
  else
    cartaoLinhas(l, { { 'Nível máximo', 'Parabéns!', T.verde } })
  end
  secao(l, 'BENEFÍCIOS')
  cartaoLinhas(l, {
    { 'Limite do cartão', din(def.limite) },
    { 'Cashback', string.format('%.1f%%', def.cashback * 100) },
    { 'Desconto', string.format('%d%%', math.floor(def.desconto * 100)) },
  })
end

local SUB_BANCO = { extrato = bancoExtrato, cartao = bancoCartao, investir = bancoInvestir, nivel = bancoNivel }
local NOME_SUB = { extrato = 'Extrato', cartao = 'Cartão', investir = 'Investimentos', nivel = 'Nível' }

------------------------------------------------------------------------
-- Trabalho
------------------------------------------------------------------------
local function trabalho(cel, t, inp, c, l)
  local e = c.emprego
  if not e then cartaoLinhas(l, { { 'Desempregado', 'procure vagas' } }) return end
  l:bloco(t.h * 0.15, function(x, y, w, h)
    destaque(x, y, w, h, { { 78, 120, 245 }, { 34, 52, 150 } })
    local p = w * 0.07
    D.texto(D.corta(e.empresa, 18), x + p, y + h * 0.13, 0.40, BRANCO)
    D.texto(C.nomeNivel(e.nivel) .. ' - ' .. tostring(e.area), x + p, y + h * 0.48, 0.24, alfa(BRANCO, 220))
    D.texto(tostring(e.contrato), x + p, y + h * 0.72, 0.21, alfa(BRANCO, 180))
  end)
  -- dois cartões lado a lado
  l:bloco(t.h * 0.10, function(x, y, w, h)
    local g = w * 0.04
    local wm = (w - g) / 2
    local cards = {
      { 'Líquido/mês', din(C.liquidoMensal(e)), T.verde },
      { 'Pagamento em', tostring(C.diasParaConta(c)) .. ' dia(s)', T.texto },
    }
    for i, k in ipairs(cards) do
      local xx = x + (i - 1) * (wm + g)
      D.cartao(xx, y, wm, h, t.h * 0.02, T.cartao, T.fundo)
      D.texto(k[1], xx + wm * 0.1, y + h * 0.18, 0.21, T.suave)
      D.texto(k[2], xx + wm * 0.1, y + h * 0.48, 0.30, k[3])
    end
  end)
  local jornada = (e.jornada or 8) * 60
  local feitos = c.minutos_hoje or 0
  barraRotulada(l, 'Horas hoje', string.format('%d de %dh', math.floor(feitos / 60), e.jornada or 8), feitos / math.max(1, jornada), T.azul)
  local s = e.satisfacao or 0
  barraRotulada(l, 'Satisfação da empresa', string.format('%d%%', s), s / 100, s >= 70 and T.verde or s >= 40 and T.amarelo or T.vermelho)
  cartaoLinhas(l, {
    { 'Salário bruto', din(C.brutoJogo(e)) },
    { 'Acumulado no mês', din(c.salario_mes or 0), T.verde },
    { 'Na empresa desde', 'dia ' .. tostring(e.desde_dia or '-') },
    { 'Avaliação em', tostring(e.prox_avaliacao or '-') .. ' dia(s)' },
    { 'Advertências', tostring(e.advertencias or 0), (e.advertencias or 0) > 0 and T.vermelho or nil },
  })
end

------------------------------------------------------------------------
-- Meu Carro
------------------------------------------------------------------------
-- aviso rápido no rodapé do app (some sozinho)
local function avisar(cel, txt, ok)
  cel.aviso = { txt = txt, ok = ok, ate = MISC.GET_GAME_TIMER() + 5000 }
end

local function desenharAviso(cel, t)
  local a = cel.aviso
  if not a then return end
  if MISC.GET_GAME_TIMER() > a.ate then cel.aviso = nil return end
  local x, w, h = t.x + t.w * 0.04, t.w * 0.92, t.h * 0.085
  local y = t.y + t.h * 0.955 - h
  D.cartao(x, y, w, h, t.h * 0.02, a.ok and { 22, 70, 46 } or { 92, 30, 34 }, T.fundo)
  D.texto(a.txt, x + w * 0.05, y + h * 0.12, 0.22, T.texto, 'e', 0, x + w * 0.95)
end

------------------------------------------------------------------------
-- Casa (aluguel) e PC
------------------------------------------------------------------------
local function casa(cel, t, inp, c, l)
  local m
  for _, x in ipairs((c.imoveis and c.imoveis.lista) or {}) do if x.gta5 then m = x end end
  if not m then
    cartaoLinhas(l, { { 'Sem casa no GTA 5' } })
  else
    l:bloco(t.h * 0.15, function(x, y, w, h)
      destaque(x, y, w, h, { { 245, 150, 60 }, { 150, 70, 22 } })
      local p = w * 0.07
      D.texto(D.corta(m.nome, 22), x + p, y + h * 0.13, 0.34, BRANCO)
      D.texto(D.corta(m.gta5.bairro or '', 28), x + p, y + h * 0.45, 0.22, alfa(BRANCO, 220))
      D.texto(m.modo == 'alugado' and 'Alugada' or 'Própria', x + p, y + h * 0.70, 0.21, alfa(BRANCO, 190))
    end)
    cartaoLinhas(l, {
      { 'Aluguel', din(m.aluguel) .. '/mês', T.texto },
      { 'Caução paga', din(m.caucao) },
      { 'Próximo aluguel', 'em ' .. tostring(C.diasParaConta(c)) .. ' dia(s)' },
      { 'Contrato desde', 'dia ' .. tostring(m.comprado) },
    })
  end
  secao(l, 'PC DE TRABALHO')
  local pc = c.gta5 and c.gta5.pc
  local function marcar()
    require('vidareal.pc').marcar(c)
    require('vidareal.save').sujo = true
    avisar(cel, 'PC marcado aqui. Perto dele, aperte E para usar.', true)
  end
  if inp.enter then marcar() end
  l:bloco(t.h * 0.095, function(x, y, w, h)
    D.cartao(x, y, w, h, t.h * 0.022, pc and T.cartao or { 34, 52, 110 }, T.fundo)
    local p = w * 0.06
    D.texto(pc and 'PC marcado' or 'Marcar o PC aqui', x + p, y + h * 0.15, 0.28, T.texto)
    D.texto(pc and 'Enter de novo para mudar de lugar' or 'Fique em frente ao PC e aperte Enter', x + p, y + h * 0.55, 0.21,
      pc and T.suave or T.azul)
    if inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, h) then marcar() end
  end)
end

local APP_FN = { banco = bancoInicio, trabalho = trabalho, casa = casa }
-- apps com módulo próprio (carregados na hora de usar)
local APP_MOD = { carro = 'vidareal.app_carro', email = 'vidareal.app_email', vagas = 'vidareal.app_vagas',
  loja = 'vidareal.app_loja', imoveis = 'vidareal.app_imoveis', zap = 'vidareal.app_zap' }

-- ferramentas para os módulos dos apps
A.H = { din = din, alfa = alfa, BRANCO = BRANCO, secao = secao, cartaoLinhas = cartaoLinhas, barraRotulada = barraRotulada,
  destaque = destaque, avisar = avisar, NIVEL_COR = NIVEL_COR }
function A.H.ir(cel, sub, det) cel.sub, cel.det, cel.cur, cel.scroll, cel.conf = sub, det, 1, 0, nil end

-- modo: 'pc' = sem barra de status nem indicador de início (o PC tem a própria moldura)
function A.desenhar(cel, t, inp, c, modo)
  if not cel.app then return inicio(cel, t, inp) end
  local app
  for _, a in ipairs(A.APPS) do if a.id == cel.app then app = a end end
  D.ret(t.x, t.y, t.w, t.h, T.fundo)
  if modo ~= 'pc' then barraStatus(t, T.texto) end
  local titulo = cel.titulo or (cel.sub and NOME_SUB[cel.sub]) or app.nome
  local voltou = cabecalho(t, titulo, (cel.sub or cel.det or cel.fluxo) and (cel.voltarRot or app.nome) or (modo == 'pc' and 'Desligar' or 'Início'), inp)
  if inp.voltar or voltou then
    if cel.fluxo then cel.fluxo = nil
    elseif cel.det then cel.det, cel.cur, cel.conf = nil, 1, nil
    elseif cel.sub then cel.sub, cel.cur, cel.conf = nil, 1, nil
    else cel.app = nil end
    cel.scroll, cel.titulo, cel.voltarRot = 0, nil, nil
    return
  end
  -- setas: com linhas selecionáveis na tela movem o cursor; sem elas, rolam
  local passo = t.h * 0.07
  local temLinhas = (cel.nPrev or 0) > 0
  cel.cur = cel.cur or 1
  if temLinhas then
    if inp.cima then cel.cur, cel.seguir = math.max(1, cel.cur - 1), true end
    if inp.baixo then cel.cur, cel.seguir = math.min(cel.nPrev, cel.cur + 1), true end
  else
    if inp.cima then cel.scroll = (cel.scroll or 0) - passo end
    if inp.baixo then cel.scroll = (cel.scroll or 0) + passo end
  end
  if inp.rodaCima then cel.scroll = (cel.scroll or 0) - passo end
  if inp.rodaBaixo then cel.scroll = (cel.scroll or 0) + passo end
  cel.scroll = math.max(0, cel.scroll or 0)
  cel.n = 0
  local l = layout(t, cel.scroll)
  if not c then
    cartaoLinhas(l, { { 'Sem dados', 'save não carregou' } })
  elseif cel.fluxo then
    require('vidareal.app_processo').desenhar(A.H, cel, t, inp, c, l)
  elseif cel.sub and cel.app == 'banco' then
    SUB_BANCO[cel.sub](cel, t, inp, c, l)
  elseif APP_MOD[cel.app] then
    cel.titulo = nil
    require(APP_MOD[cel.app]).desenhar(A.H, cel, t, inp, c, l)
  else
    APP_FN[cel.app](cel, t, inp, c, l)
  end
  cel.nPrev = cel.n
  if cel.nPrev > 0 then cel.cur = math.max(1, math.min(cel.cur, cel.nPrev)) end
  cel.scroll = math.min(cel.scroll, l:excesso())
  desenharAviso(cel, t)
  if modo ~= 'pc' then indicadorHome(t, T.texto) end
end

return A
