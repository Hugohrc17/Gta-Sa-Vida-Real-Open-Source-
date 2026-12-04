-- devremoto/ui/banco_ui.lua - App do Ipê Bank (celular e página Banco do PC).
-- ctx.B (banco), ctx.carteira() (dinheiro do GTA). Ações sempre por ctx.agir (executam no loop principal).

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local u32 = T.u32

M.cor_nivel = {
  basica   = { V4(0.20, 0.45, 0.85, 1), V4(0.10, 0.25, 0.55, 1) },
  gold     = { V4(0.85, 0.68, 0.25, 1), V4(0.55, 0.40, 0.10, 1) },
  platinum = { V4(0.72, 0.75, 0.80, 1), V4(0.40, 0.43, 0.50, 1) },
  black    = { V4(0.18, 0.18, 0.20, 1), V4(0.03, 0.03, 0.04, 1) },
  infinite = { V4(0.45, 0.20, 0.85, 1), V4(0.05, 0.45, 0.70, 1) },
}

local din = T.din

local function agir(ctx, fn)
  ctx.agir(function()
    local ok, msg = fn()
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end)
end

-- Botões de valor rápidos. valores = { {rotulo, valor|fn} }
local function chips(ctx, id, valores, acao)
  for i, v in ipairs(valores) do
    if i > 1 then imgui.SameLine(0, 5) end
    if T.botao(v[1] .. '##' .. id .. i) then
      local valor = type(v[2]) == 'function' and v[2]() or v[2]
      acao(valor)
    end
  end
end

-- Cartão de crédito desenhado.
local function cartao(ctx, c, largura)
  local B = ctx.B
  local cb = c.banco
  local cores = M.cor_nivel[cb.nivel] or M.cor_nivel.basica
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local h = largura * 0.60
  local a, b = p, V2(p.x + largura, p.y + h)
  dl:AddRectFilled(a, b, u32(cores[2]), 14, 15)
  dl:AddRectFilled(a, V2(b.x, a.y + h * 0.55), u32(V4(cores[1].x, cores[1].y, cores[1].z, 0.75)), 14, 3)
  dl:AddRect(a, b, u32(V4(1, 1, 1, 0.15)), 14, 15, 1)
  -- cantos arredondados "falsos": cobre com a cor de fundo da área
  local f = 0.06 * largura
  I.texto(dl, 'IPÊ', a.x + f, a.y + f * 0.8, largura * 0.10, u32(V4(1, 1, 1, 0.95)))
  I.texto(dl, B.nivelDef(c).nome:upper(), b.x - f - largura * 0.30, a.y + f, largura * 0.06, u32(V4(1, 1, 1, 0.85)))
  -- chip
  local cx, cy = a.x + f, a.y + h * 0.42
  dl:AddRectFilled(V2(cx, cy), V2(cx + largura * 0.13, cy + largura * 0.10), u32(V4(0.85, 0.75, 0.45, 1)), 4, 15)
  dl:AddLine(V2(cx, cy + largura * 0.05), V2(cx + largura * 0.13, cy + largura * 0.05), u32(V4(0.6, 0.5, 0.25, 1)), 1)
  -- contactless
  for k = 1, 3 do
    dl:PathArcTo(V2(cx + largura * 0.22, cy + largura * 0.05), k * largura * 0.022, -0.6, 0.6, 10)
    dl:PathStroke(u32(V4(1, 1, 1, 0.8)), false, 1.5)
  end
  I.texto(dl, '••••  ••••  ••••  4821', a.x + f, a.y + h * 0.70, largura * 0.065, u32(V4(1, 1, 1, 0.9)))
  I.texto(dl, 'CARL JOHNSON', a.x + f, b.y - f * 1.2, largura * 0.05, u32(V4(1, 1, 1, 0.8)))
  imgui.Dummy(V2(largura, h + 4))
end

local function sparkline(hist, largura, altura, cor)
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local n = #hist
  if n >= 2 then
    local mn, mx = math.huge, -math.huge
    for _, v in ipairs(hist) do mn = math.min(mn, v); mx = math.max(mx, v) end
    if mx - mn < 1e-9 then mx = mn + 1 end
    local function pt(i) return V2(p.x + (i - 1) / (n - 1) * largura, p.y + altura - (hist[i] - mn) / (mx - mn) * altura) end
    for i = 1, n - 1 do dl:AddLine(pt(i), pt(i + 1), u32(cor), 1.6) end
  end
  imgui.Dummy(V2(largura, altura))
end

------------------------------------------------------------------------
-- Cartão de saldo no topo (cor do nível) com conta digital e dinheiro vivo.
local function cabecalhoSaldo(ctx, ui, c)
  local B = ctx.B
  local cb = c.banco
  local cores = M.cor_nivel[cb.nivel] or M.cor_nivel.basica
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local larg = imgui.GetContentRegionAvail().x
  local alt = 132
  dl:AddRectFilled(p, V2(p.x + larg, p.y + alt), u32(cores[2]), 18, 15)
  dl:AddRectFilled(p, V2(p.x + larg, p.y + alt * 0.55), u32(V4(cores[1].x, cores[1].y, cores[1].z, 0.55)), 18, 3)
  dl:AddCircleFilled(V2(p.x + larg - 40, p.y + 42), 38, u32(V4(1, 1, 1, 0.06)), 40)
  I.texto(dl, 'Olá, CJ', p.x + 16, p.y + 12, 16, u32(V4(1, 1, 1, 0.95)))
  I.texto(dl, 'Conta ' .. B.nivelDef(c).nome, p.x + larg - 16 - imgui.CalcTextSize('Conta ' .. B.nivelDef(c).nome).x * 0.9,
    p.y + 14, 13, u32(V4(1, 1, 1, 0.8)))
  I.texto(dl, 'Conta digital', p.x + 16, p.y + 42, 12, u32(V4(1, 1, 1, 0.7)))
  local saldo = cb.ocultar_saldo and '$ ••••••' or din(ctx, cb.saldo)
  I.texto(dl, saldo, p.x + 16, p.y + 58, 30, u32(V4(1, 1, 1, 1)))
  I.texto(dl, 'Dinheiro vivo (no bolso do CJ): ' .. din(ctx, ctx.carteira()), p.x + 16, p.y + 100, 12, u32(V4(1, 1, 1, 0.75)))
  -- botão de olho
  imgui.SetCursorScreenPos(V2(p.x + larg - 44, p.y + 52))
  if imgui.InvisibleButton('olho', V2(34, 30)) then cb.ocultar_saldo = not cb.ocultar_saldo end
  local ox, oy = p.x + larg - 27, p.y + 67
  dl:PathArcTo(V2(ox, oy + 6), 12, -math.pi * 0.85, -math.pi * 0.15, 14)
  dl:PathStroke(u32(V4(1, 1, 1, 0.9)), false, 2)
  dl:PathArcTo(V2(ox, oy - 6), 12, math.pi * 0.15, math.pi * 0.85, 14)
  dl:PathStroke(u32(V4(1, 1, 1, 0.9)), false, 2)
  dl:AddCircleFilled(V2(ox, oy), 3.5, u32(V4(1, 1, 1, 0.9)), 12)
  if cb.ocultar_saldo then dl:AddLine(V2(ox - 12, oy - 9), V2(ox + 12, oy + 9), u32(V4(1, 1, 1, 0.9)), 2) end
  imgui.SetCursorScreenPos(V2(p.x, p.y + alt + 8))
end

-- Grade de ações redondas com ícones.
local ACOES = {
  { 'mover_dep', 'Depositar', 'seta_baixo' }, { 'mover_saq', 'Sacar', 'seta_cima' }, { 'cartao', 'Cartão', 'banco' },
  { 'investir', 'Investir', 'bolsa' }, { 'emprestimo', 'Empréstimo', 'cifrao' }, { 'caixinhas', 'Caixinhas', 'cofre' },
  { 'extrato', 'Extrato', 'lista' }, { 'nivel', 'Nível', 'estrela' },
}

local function gradeAcoes(ctx, ui, c, colunas)
  local cores = M.cor_nivel[c.banco.nivel] or M.cor_nivel.basica
  local dl = imgui.GetWindowDrawList()
  local larg = imgui.GetContentRegionAvail().x
  local cel = larg / colunas
  local p0 = imgui.GetCursorScreenPos()
  for i, a in ipairs(ACOES) do
    local col, lin = (i - 1) % colunas, math.floor((i - 1) / colunas)
    local cx, cy = p0.x + col * cel + cel / 2, p0.y + lin * 84 + 28
    imgui.SetCursorScreenPos(V2(cx - 30, cy - 28))
    if imgui.InvisibleButton('acao_' .. a[1], V2(60, 76)) then ui.bancoAba = a[1] end
    local hover = imgui.IsItemHovered()
    dl:AddCircleFilled(V2(cx, cy), hover and 27 or 25, u32(hover and cores[1] or T.cor.cartao), 32)
    I.glifo(dl, a[3], V2(cx, cy), 34, u32(V4(1, 1, 1, 1)), u32(hover and cores[1] or T.cor.cartao))
    I.texto(dl, a[2], cx, cy + 40, 12, u32(T.cor.texto), true)
  end
  local linhas = math.ceil(#ACOES / colunas)
  imgui.SetCursorScreenPos(V2(p0.x, p0.y + linhas * 84 + 4))
end

local function abaInicio(ctx, ui, c)
  local B = ctx.B
  local cb = c.banco
  cabecalhoSaldo(ctx, ui, c)
  gradeAcoes(ctx, ui, c, ui.compacto and 4 or 8)
  local largura = math.min(imgui.GetContentRegionAvail().x, ui.compacto and 300 or 340)
  cartao(ctx, c, largura)
  T.barra('Limite do cartão', B.limiteDisponivel(c) / math.max(1, B.limiteCartao(c)), T.cor.verde,
    string.format('%s livre de %s', din(ctx, B.limiteDisponivel(c)), din(ctx, B.limiteCartao(c))))
  local fatura = cb.cartao.aberta + cb.cartao.fechada
  T.suave(string.format('Fatura atual: %s  •  Score: %d', din(ctx, fatura), cb.score))
  T.suave(string.format('Patrimônio total: %s', din(ctx, B.patrimonio(c, ctx.carteira()))))
  T.suave('Salário cai: ' .. (cb.salario_na_conta and 'na conta digital' or 'no dinheiro vivo'))
  imgui.SameLine()
  if T.botao('Trocar##sal') then cb.salario_na_conta = not cb.salario_na_conta end
end

-- Depositar (vivo -> conta) e sacar (conta -> vivo).
local function abaMover(ctx, ui, c, deposito)
  local B = ctx.B
  local cb = c.banco
  T.titulo(deposito and 'Depositar' or 'Sacar', 1.2)
  T.wrap(deposito and 'Leva o dinheiro vivo do CJ para a conta digital. Na conta ele fica protegido: não se perde se o CJ morrer ou for preso, e pode render e ser investido.'
    or 'Tira dinheiro da conta digital e coloca no bolso do CJ, para gastar nas lojas do jogo.')
  imgui.Spacing()
  T.cartao('mov', 64, function()
    T.stat('Dinheiro vivo', din(ctx, ctx.carteira()), T.cor.amarelo)
    imgui.SameLine(0, 30)
    T.stat('Conta digital', din(ctx, cb.saldo), T.cor.verde)
  end)
  imgui.Spacing()
  if deposito then
    chips(ctx, 'dep', { { '100', 100 }, { '1 mil', 1000 }, { '10 mil', 10000 }, { 'Tudo', function() return ctx.carteira() end } },
      function(v) agir(ctx, function() return B.depositar(c, math.min(v, ctx.carteira()), ctx.carteira()) end) end)
  else
    chips(ctx, 'saq', { { '100', 100 }, { '1 mil', 1000 }, { '10 mil', 10000 }, { 'Tudo', function() return math.floor(cb.saldo) end } },
      function(v) agir(ctx, function() return B.sacar(c, math.min(v, math.floor(cb.saldo))) end) end)
  end
end

local function abaCartao(ctx, ui, c)
  local B = ctx.B
  local cb, ct = c.banco, c.banco.cartao
  T.barra('Limite', B.limiteDisponivel(c) / math.max(1, B.limiteCartao(c)), T.cor.verde,
    string.format('%s livre de %s', din(ctx, B.limiteDisponivel(c)), din(ctx, B.limiteCartao(c))))
  T.cartao('fat', 96, function()
    T.txt('Fatura aberta: ' .. din(ctx, ct.aberta))
    if ct.fechada > 0 then
      T.cor_txt(ct.atraso > 0 and T.cor.vermelho or T.cor.amarelo, string.format('Fatura fechada: %s  •  vence %s%s',
        din(ctx, ct.fechada), ctx.U.data(ct.vence), ct.atraso > 0 and '  •  ATRASADA' or ''))
    else
      T.suave(ct.fecha > 0 and ('Fecha no dia ' .. ct.fecha) or 'Sem compras no ciclo.')
    end
    if T.botaoVerde('Pagar fatura total') then agir(ctx, function() return B.pagarFatura(c, ct.aberta + ct.fechada) end) end
  end)
  T.txt('Usar crédito nas compras do DevOS/celular: ' .. (cb.usar_credito and 'SIM' or 'NÃO'))
  imgui.SameLine(); if T.botao('Trocar##cred') then cb.usar_credito = not cb.usar_credito end
  T.txt('Débito automático da fatura: ' .. (cb.debito_automatico and 'SIM' or 'NÃO'))
  imgui.SameLine(); if T.botao('Trocar##deb') then cb.debito_automatico = not cb.debito_automatico end
  T.suave(string.format('Cashback do seu nível: %.1f%%  •  Juros do rotativo: %d%%', B.nivelDef(c).cashback * 100,
    B.juros_rotativo * 100))
  imgui.Separator()
  T.txt('Compras recentes')
  if #ct.compras == 0 then T.suave('Nenhuma.') end
  for i = 1, math.min(12, #ct.compras) do
    local cp = ct.compras[i]
    T.suave(string.format('%s  %s  %s', ctx.U.data(cp.dia), din(ctx, cp.valor), cp.desc))
  end
end

local function abaInvestir(ctx, ui, c)
  local B, U = ctx.B, ctx.U
  local cb = c.banco
  local rf, rv = B.valorRendaFixa(c), B.valorRV(c)
  T.cartao('resumo_inv', 60, function()
    T.stat('Total investido', din(ctx, rf + rv + B.valorCaixinhas(c)), T.cor.verde)
    imgui.SameLine(0, 30)
    T.stat('Saldo disponível', din(ctx, cb.saldo))
  end)
  if imgui.BeginTabBar('inv_abas', 0) then
    if imgui.BeginTabItem('Renda fixa', nil, 0) then
      for i, p in ipairs(B.renda_fixa) do
        imgui.PushIDInt(i)
        local liberado = B.liberado(c, p.nivel)
        T.cartao('rf', 84, function()
          T.cor_txt(T.cor.texto, p.nome)
          imgui.SameLine()
          T.badge(string.format('%.2f%%/dia', p.taxa * 100), T.cor.verde)
          T.suave(p.desc)
          if liberado then
            chips(ctx, 'rf' .. i, { { '+100', 100 }, { '+1 mil', 1000 }, { '+10 mil', 10000 }, { 'Tudo', function() return math.floor(cb.saldo) end } },
              function(v) agir(ctx, function() return B.aplicarRF(c, p.id, math.min(v, math.floor(cb.saldo))) end) end)
          else
            T.cor_txt(T.cor.amarelo, 'Disponível a partir da conta ' .. B.niveis[B.indiceNivel(p.nivel)].nome)
          end
        end)
        imgui.PopID()
      end
      if #cb.renda_fixa > 0 then T.txt('Suas aplicações') end
      for _, pos in ipairs(cb.renda_fixa) do
        imgui.PushIDInt(pos.id)
        local p = B.produtoRF(pos.produto)
        local lucro = pos.valor - pos.aplicado
        T.txt(string.format('%s: %s', p.nome, din(ctx, pos.valor)))
        imgui.SameLine()
        T.cor_txt(lucro >= 0 and T.cor.verde or T.cor.vermelho, string.format('(%s%s)', lucro >= 0 and '+' or '-', din(ctx, math.abs(lucro))))
        imgui.SameLine()
        if T.botao('Resgatar') then agir(ctx, function() return B.resgatarRF(c, pos.id) end) end
        imgui.PopID()
      end
      imgui.EndTabItem()
    end
    for _, tipo in ipairs({ { 'acao', 'Ações' }, { 'cripto', 'Cripto' } }) do
      if imgui.BeginTabItem(tipo[2], nil, 0) then
        for i, a in ipairs(B.ativos) do
          if a.tipo == tipo[1] then
            imgui.PushIDInt(i)
            local m = cb.mercado[a.id]
            local var = B.variacaoDia(c, a.id)
            local pos = cb.carteira_rv[a.id]
            local liberado = B.liberado(c, a.nivel)
            T.cartao('rv', pos and 132 or 112, function()
              T.cor_txt(T.cor.texto, a.id)
              imgui.SameLine(); T.suave(a.nome)
              imgui.SameLine()
              T.cor_txt(var >= 0 and T.cor.verde or T.cor.vermelho, string.format('$%.2f  %s%.2f%%', m.preco, var >= 0 and '+' or '', var * 100))
              sparkline(m.hist, math.min(imgui.GetContentRegionAvail().x, 260), 26, var >= 0 and T.cor.verde or T.cor.vermelho)
              if pos then
                local valor = pos.qtd * m.preco
                local lucro = valor - pos.custo
                T.txt(string.format('Você tem: %.4f  =  %s', pos.qtd, din(ctx, valor)))
                imgui.SameLine()
                T.cor_txt(lucro >= 0 and T.cor.verde or T.cor.vermelho, string.format('%s%s (%s%.1f%%)', lucro >= 0 and '+' or '-',
                  din(ctx, math.abs(lucro)), lucro >= 0 and '+' or '', pos.custo > 0 and lucro / pos.custo * 100 or 0))
              end
              if liberado then
                chips(ctx, 'c' .. i, { { 'Comprar 100', 100 }, { '1 mil', 1000 }, { '10 mil', 10000 } },
                  function(v) agir(ctx, function() return B.comprarRV(c, a.id, math.min(v, math.floor(cb.saldo))) end) end)
                if pos then
                  imgui.SameLine(0, 12)
                  chips(ctx, 'v' .. i, { { 'Vender 50%', 0.5 }, { 'Vender tudo', 1 } },
                    function(f) agir(ctx, function() local ok, msg = B.venderRV(c, a.id, f) return ok, msg end) end)
                end
              else
                T.cor_txt(T.cor.amarelo, 'Disponível a partir da conta ' .. B.niveis[B.indiceNivel(a.nivel)].nome)
              end
            end)
            imgui.PopID()
          end
        end
        imgui.EndTabItem()
      end
    end
    if imgui.BeginTabItem('Notícias', nil, 0) then
      if #cb.noticias == 0 then T.suave('Sem notícias do mercado ainda.') end
      for _, n in ipairs(cb.noticias) do
        T.cor_txt(n.boa and T.cor.verde or T.cor.vermelho, string.format('%s  %s', ctx.U.data(n.dia), n.texto))
      end
      T.suave('Ações oscilam a cada hora de jogo. Cripto oscila MUITO. Você pode ganhar ou perder dinheiro.')
      imgui.EndTabItem()
    end
    imgui.EndTabBar()
  end
end

local function abaEmprestimo(ctx, ui, c)
  local B = ctx.B
  local cb = c.banco
  local e = cb.emprestimo
  if e then
    T.cartao('emp', 100, function()
      T.txt(string.format('Empréstimo de %s  •  total %s', din(ctx, e.valor), din(ctx, e.total)))
      T.barra('Pago', 1 - e.restante / e.total, T.cor.verde, string.format('falta %s', din(ctx, e.restante)))
      T.suave(string.format('Parcela diária: %s  •  pagas %d  •  atrasadas %d', din(ctx, e.parcela), e.pagas, e.atrasadas))
      if T.botaoVerde('Quitar agora (5% de desconto)') then agir(ctx, function() return B.quitarEmprestimo(c) end) end
    end)
    return
  end
  local lim, taxa = B.limiteEmprestimo(c), B.taxaEmprestimo(c)
  T.txt(string.format('Limite pré-aprovado: %s', din(ctx, lim)))
  T.txt(string.format('Juros total: %d%% (depende do seu score: %d)', math.floor(taxa * 100 + 0.5), cb.score))
  T.suave(string.format('Pagamento em %d parcelas mensais, debitadas da conta. Atrasar derruba o score.', B.emprestimo_parcelas))
  imgui.Spacing()
  for _, v in ipairs({ 1000, 5000, 20000, lim }) do
    if v > 0 and v <= lim then
      imgui.PushIDInt(v)
      if T.botaoPrimario(string.format('Pegar %s (paga %s)', din(ctx, v), din(ctx, math.floor(v * (1 + taxa))))) then
        agir(ctx, function() return B.contratarEmprestimo(c, v) end)
      end
      imgui.PopID()
    end
  end
end

local METAS = { ['Reserva de emergência'] = 20000, ['Casa própria'] = 150000, ['Carro novo'] = 60000, ['Viagem'] = 15000,
  ['Setup dos sonhos'] = 10000, ['Fazenda'] = 300000 }

local function abaCaixinhas(ctx, ui, c)
  local B = ctx.B
  local cb = c.banco
  T.suave(string.format('Caixinhas rendem %.2f%% ao dia. Separe dinheiro para seus objetivos.', B.caixinha_taxa * 100))
  for i, cx in ipairs(cb.caixinhas) do
    imgui.PushIDInt(i)
    T.cartao('cx', 92, function()
      T.cor_txt(T.cor.texto, cx.nome)
      T.barra('Meta ' .. din(ctx, cx.meta), cx.meta > 0 and cx.valor / cx.meta or 0, T.cor.roxo, din(ctx, cx.valor))
      chips(ctx, 'cx' .. i, { { 'Guardar 100', 100 }, { '1 mil', 1000 }, { '10 mil', 10000 } },
        function(v) agir(ctx, function() return B.moverCaixinha(c, i, math.min(v, math.floor(cb.saldo))) end) end)
      imgui.SameLine(0, 10)
      if T.botao('Resgatar tudo') then agir(ctx, function() return B.moverCaixinha(c, i, -math.floor(cx.valor)) end) end
      imgui.SameLine()
      if T.botaoVermelho('Encerrar') then agir(ctx, function() return B.removerCaixinha(c, i) end) end
    end)
    imgui.PopID()
  end
  imgui.Spacing()
  T.txt('Criar caixinha:')
  for i, nome in ipairs(B.caixinhas_modelo) do
    local existe = false
    for _, cx in ipairs(cb.caixinhas) do if cx.nome == nome then existe = true end end
    if not existe then
      if (i - 1) % 3 ~= 0 then imgui.SameLine() end
      if T.botao(nome .. '##novo') then agir(ctx, function() return B.criarCaixinha(c, nome, METAS[nome]) end) end
    end
  end
end

local function abaExtrato(ctx, ui, c)
  local ext = c.banco.extrato
  if #ext == 0 then T.suave('Sem movimentações.') end
  for _, l in ipairs(ext) do
    T.cor_txt(l.valor >= 0 and T.cor.verde or T.cor.vermelho,
      string.format('%s%s', l.valor >= 0 and '+' or '-', din(ctx, math.abs(l.valor))))
    imgui.SameLine(ui.compacto and 95 or 130)
    T.suave(string.format('%s  %s', ctx.U.data(l.dia), l.desc))
  end
end

local function abaNivel(ctx, ui, c)
  local B = ctx.B
  local cb = c.banco
  local carteira = ctx.carteira()
  local atual = B.nivelDef(c)
  T.titulo('Conta ' .. atual.nome)
  local prox, frac = B.proximoNivel(c, carteira)
  if prox then
    T.barra('Próximo: ' .. prox.nome, frac, T.cor.amarelo,
      string.format('%s de %s', din(ctx, B.patrimonio(c, carteira)), din(ctx, prox.patrimonio)))
  else
    T.cor_txt(T.cor.verde, 'Você está no nível máximo!')
  end
  T.barra('Score de crédito', cb.score / 1000, cb.score >= 700 and T.cor.verde or cb.score >= 400 and T.cor.amarelo or T.cor.vermelho,
    tostring(cb.score) .. '/1000')
  T.suave('Patrimônio = conta + carteira + investimentos + caixinhas - dívidas.')
  imgui.Separator()
  for _, n in ipairs(B.niveis) do
    local cor = n.id == cb.nivel and T.cor.amarelo or T.cor.texto
    T.cor_txt(cor, string.format('%s%s (a partir de %s)', n.id == cb.nivel and '> ' or '  ', n.nome, din(ctx, n.patrimonio)))
    T.suave(string.format('     limite base %s • cashback %.1f%% • conta rende %.2f%%/dia • desconto em corridas/delivery %d%%',
      din(ctx, n.limite), n.cashback * 100, n.rende_conta * 100, math.floor(n.desconto * 100)))
  end
  T.suave('Gold libera Tesouro e ações. Platinum libera cripto. Black libera o Fundo Black.')
end

local FUNCOES = { inicio = abaInicio, cartao = abaCartao, investir = abaInvestir, emprestimo = abaEmprestimo,
  caixinhas = abaCaixinhas, extrato = abaExtrato, nivel = abaNivel,
  mover_dep = function(ctx, ui, c) abaMover(ctx, ui, c, true) end,
  mover_saq = function(ctx, ui, c) abaMover(ctx, ui, c, false) end }

local TITULOS = { cartao = 'Cartão de crédito', investir = 'Investimentos', emprestimo = 'Empréstimo', caixinhas = 'Caixinhas',
  extrato = 'Extrato', nivel = 'Nível da conta', mover_dep = 'Depositar', mover_saq = 'Sacar' }

function M.desenhar(ctx, ui, abaFixa)
  local c = ctx.c()
  ui.bancoAba = abaFixa or ui.bancoAba or 'inicio'
  if not FUNCOES[ui.bancoAba] then ui.bancoAba = 'inicio' end
  if not abaFixa and ui.bancoAba ~= 'inicio' then
    if T.botao('<  Ipê Bank##bv') then ui.bancoAba = 'inicio' end
    imgui.SameLine()
    T.titulo(TITULOS[ui.bancoAba] or '', 1.15)
    imgui.Separator()
  end
  T.beginChild('banco_conteudo', V2(0, 0), false, 0)
  FUNCOES[ui.bancoAba](ctx, ui, c)
  imgui.EndChild()
end

return M
