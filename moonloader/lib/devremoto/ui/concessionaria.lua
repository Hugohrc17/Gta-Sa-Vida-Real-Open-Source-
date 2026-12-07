-- devremoto/ui/concessionaria.lua - Janela da concessionária: vitrine, detalhes e pagamento (Pix, crédito, financiamento).
-- ctx.CR (carros), ctx.comprarCarro(tipoId, lojaId, pagamento, opcoes). Text* sempre com '%s'.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'

local M = {}
local V2 = imgui.ImVec2

-- Seletor de cor: bolinhas da paleta do jogo. sel = índice escolhido (nil = sorteio). Retorna a nova escolha.
function M.seletorCor(ctx, sel, pref, comSorteio)
  local dl = imgui.GetWindowDrawList()
  local nova = sel
  local larg = imgui.GetContentRegionAvail().x
  local porLinha = math.max(3, math.floor((larg + 5) / 31))
  for i, p in ipairs(ctx.CR.catalogo.paleta) do
    if i > 1 and (i - 1) % porLinha ~= 0 then imgui.SameLine(0, 5) end
    imgui.PushIDStr(pref .. p[1])
    -- o SameLine do tema fica pendente até o próximo widget: a posição só vale depois do botão
    if imgui.InvisibleButton('##cor', V2(26, 26)) then nova = p[1] end
    local pos = imgui.GetItemRectMin() or imgui.GetCursorScreenPos()
    dl:AddCircleFilled(V2(pos.x + 13, pos.y + 13), 11, T.u32(imgui.ImVec4(p[3], p[4], p[5], 1)), 20)
    dl:AddCircle(V2(pos.x + 13, pos.y + 13), 11, T.u32(imgui.ImVec4(1, 1, 1, 0.35)), 20, 1.2)
    if sel == p[1] then dl:AddCircle(V2(pos.x + 13, pos.y + 13), 14, T.u32(imgui.ImVec4(0.30, 0.65, 1.0, 1)), 24, 2.5) end
    if imgui.IsItemHovered() then imgui.SetTooltip(p[2]) end
    imgui.PopID()
  end
  if comSorteio then
    if imgui.Button((sel == nil and '[x] ' or '[ ] ') .. 'Cor aleatória##' .. pref) then nova = nil end
  end
  return nova
end

local din = T.din

local function cartaoCarro(ctx, ui, car, c)
  imgui.PushIDStr(car.id)
  T.cartao('car', 84, function()
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetCursorScreenPos()
    I.carro(dl, V2(p.x + 34, p.y + 34), 68, (car.modelo or 0), car.cat)
    imgui.Dummy(V2(68, 68))
    imgui.SameLine(0, 12)
    imgui.BeginGroup()
    T.cor_txt(T.cor.texto, car.nome)
    T.badge(car.cat, T.cor.destaque)
    imgui.SameLine(0, 8)
    T.cor_txt(T.cor.verde, din(ctx, car.preco))
    if T.botaoPrimario('Ver / comprar') then ui.sel = car.id; ui.cor = nil; ui.pag = 'pix'; ui.seguro = false; ui.entradaPct = 30; ui.parcelas = 36 end
    imgui.EndGroup()
  end)
  imgui.PopID()
end

local function detalhes(ctx, ui, c)
  local CR = ctx.CR
  local car = CR.POR_ID[ui.sel]
  if not car then ui.sel = nil return end
  T.titulo(car.nome, 1.3)
  T.badges({ { car.cat, T.cor.destaque }, { string.format('%.1f L/100 km', car.consumo), T.cor.suave },
    { string.format('tanque %d L', car.tanque), T.cor.suave } })
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  I.carro(dl, V2(p.x + 90, p.y + 60), 120, car.modelo, car.cat)
  imgui.Dummy(V2(200, 124))
  imgui.SetWindowFontScale(1.3 * T.base)
  T.cor_txt(T.cor.verde, din(ctx, car.preco))
  imgui.SetWindowFontScale(T.base)
  T.suave(string.format('Conta: %s  •  limite do cartão: %s  •  score %d', din(ctx, ctx.saldo()),
    din(ctx, ctx.B.limiteDisponivel(c)), c.banco.score))
  imgui.Spacing()
  for i, a in ipairs({ { 'pix', 'Pix (à vista)' }, { 'credito', 'Cartão' }, { 'financiado', 'Financiar' } }) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = ui.pag == a[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(a[2] .. '##pag') then ui.pag = a[1] end
    if sel then imgui.PopStyleColor(1) end
  end
  imgui.Spacing()
  T.suave('Cor do carro:')
  ui.cor = M.seletorCor(ctx, ui.cor, 'cc', true)
  imgui.Spacing()
  local opcoes = { seguro = ui.seguro, cor1 = ui.cor }
  if ui.pag == 'financiado' then
    T.suave('Entrada (mínimo 20%):')
    for i, pct in ipairs({ 20, 30, 40, 50 }) do
      if i > 1 then imgui.SameLine(0, 4) end
      local sel = ui.entradaPct == pct
      if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
      if imgui.Button(pct .. '%##ent') then ui.entradaPct = pct end
      if sel then imgui.PopStyleColor(1) end
    end
    T.suave('Parcelas (1 por dia de jogo):')
    for i, n in ipairs(CR.parcelas_opcoes) do
      if i > 1 then imgui.SameLine(0, 4) end
      local sel = ui.parcelas == n
      if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
      if imgui.Button(n .. 'x##par') then ui.parcelas = n end
      if sel then imgui.PopStyleColor(1) end
    end
    local entrada = math.ceil(car.preco * ui.entradaPct / 100)
    local parcela, total, tm = CR.simularFinanciamento(c, car.preco, entrada, ui.parcelas)
    opcoes.entrada, opcoes.parcelas = entrada, ui.parcelas
    T.cartao('sim', 70, function()
      T.txt(string.format('Entrada %s + %dx de %s', din(ctx, entrada), ui.parcelas, din(ctx, parcela)))
      T.suave(string.format('Juros %.1f%% ao mês (depende do seu score)  •  total pago %s', tm * 100, din(ctx, total)))
    end)
  elseif ui.pag == 'credito' then
    opcoes.parcelas = 12
    T.suave('No cartão em até 12x sem juros (precisa de limite). Cashback do seu nível.')
  else
    T.suave('Pagamento imediato pela sua conta.')
  end
  imgui.Spacing()
  local custoSeguro = car.preco * CR.seguro_taxa
  if T.botao((ui.seguro and '[x] ' or '[ ] ') .. string.format('Seguro (%s/mês: cobre roubo e perda total)', din(ctx, custoSeguro))) then
    ui.seguro = not ui.seguro
  end
  imgui.Spacing()
  local rotulo = 'Comprar agora'
  if ui.online then
    ui.modo = ui.modo or 'retirada'
    ui.destino = ui.destino or 'aqui'
    T.suave('Entrega:')
    if car.soRetirada then ui.modo = 'retirada' end
    local opcoesEntrega = { { 'retirada', 'Retirar na loja (grátis)' } }
    if not car.soRetirada then opcoesEntrega[2] = { 'frete', string.format('Frete cegonha (%s)', din(ctx, ctx.CR.FRETE)) } end
    for i, a in ipairs(opcoesEntrega) do
      if i > 1 then imgui.SameLine(0, 4) end
      local sel = ui.modo == a[1]
      if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
      if imgui.Button(a[2] .. '##ent') then ui.modo = a[1] end
      if sel then imgui.PopStyleColor(1) end
    end
    if ui.modo == 'frete' then
      T.suave('Chega em 1 dia de jogo, de caminhão. Entregar em:')
      for i, a in ipairs({ { 'aqui', 'Onde estou agora' }, { 'estacao', 'Minha estação de trabalho' } }) do
        if i > 1 then imgui.SameLine(0, 4) end
        local sel = ui.destino == a[1]
        if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
        if imgui.Button(a[2] .. '##dst') then ui.destino = a[1] end
        if sel then imgui.PopStyleColor(1) end
      end
      T.suave('Quando o caminhão chegar, vá até ele e aperte H para descarregar.')
    else
      T.suave('O carro fica pronto na frente da loja, marcado em vermelho no mapa.')
    end
    rotulo = ui.modo == 'frete' and 'Comprar e enviar por frete' or 'Comprar e retirar na loja'
  end
  if T.botaoVerde(rotulo, V2(-1, 36)) then
    local id, loja, pag = car.id, ui.loja, ui.pag
    local op = opcoes
    if ui.online then ctx.comprarCarroOnline(id, loja, pag, op, ui.modo, ui.destino)
    else ctx.comprarCarro(id, loja, pag, op) end
  end
  if T.botao('Voltar ao catálogo', V2(-1, 28)) then ui.sel = nil end
end

-- Compra online (aba no app Meu Carro e página no PC): uma vitrine por concessionária; st = tabela de estado da aba.
function M.online(ctx, st, c)
  local CR = ctx.CR
  st.online = true
  st.pag, st.entradaPct, st.parcelas = st.pag or 'pix', st.entradaPct or 30, st.parcelas or 36
  st.loja = st.loja or 'ottos'
  local ordem = { 'ottos', 'wang', 'vegas' }
  for i, id in ipairs(ordem) do
    local l = CR.catalogo.concessionarias[id]
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = st.loja == id
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(l.nome .. '##lojaon' .. id) then st.loja = id; st.sel = nil end
    if sel then imgui.PopStyleColor(1) end
  end
  local l = CR.catalogo.concessionarias[st.loja]
  T.suave(l.cidade .. '  •  ' .. l.desc)
  imgui.Separator()
  if st.sel then
    detalhes(ctx, st, c)
    if T.botao('Voltar ao catálogo', V2(-1, 28)) then st.sel = nil end
    return
  end
  local cats = { 'Todos' }
  for _, ct in ipairs(CR.catalogo.categorias) do cats[#cats + 1] = ct end
  st.cat = st.cat or 'Todos'
  for i, ct in ipairs(cats) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = st.cat == ct
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(ct .. '##caton') then st.cat = ct end
    if sel then imgui.PopStyleColor(1) end
  end
  local n = 0
  for _, car in ipairs(CR.carrosDaLoja(st.loja)) do
    if st.cat == 'Todos' or st.cat == car.cat then cartaoCarro(ctx, st, car, c); n = n + 1 end
  end
  if n == 0 then T.suave('Nenhum carro nesta categoria nesta loja.') end
end

local function desenhar(ctx, ui)
  local c = ctx.c()
  local CR = ctx.CR
  local loja = CR.catalogo.concessionarias[ui.loja]
  if not loja then ui.aberto[0] = false return end
  local resX, resY = getScreenResolution()
  imgui.SetNextWindowPos(V2(resX / 2, resY / 2), imgui.Cond.Always, V2(0.5, 0.5))
  imgui.SetNextWindowSize(V2(math.min(820, resX * 0.9), math.min(580, resY * 0.85)), imgui.Cond.Always)
  if imgui.Begin('Concessionária##conc', nil, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings) then
    T.titulo(loja.nome .. '  •  ' .. loja.cidade, 1.25)
    T.suave(loja.desc)
    local msg, tipo = ctx.mensagem()
    if msg then T.cor_txt(tipo == 'ok' and T.cor.verde or tipo == 'erro' and T.cor.vermelho or T.cor.amarelo, msg) end
    imgui.Separator()
    if ui.sel then
      T.beginChild('conc_det', V2(0, -36), false, 0)
      detalhes(ctx, ui, c)
      imgui.EndChild()
    else
      local cats = { 'Todos' }
      for _, ct in ipairs(CR.catalogo.categorias) do cats[#cats + 1] = ct end
      ui.cat = ui.cat or 'Todos'
      for i, ct in ipairs(cats) do
        if i > 1 then imgui.SameLine(0, 4) end
        local sel = ui.cat == ct
        if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
        if imgui.Button(ct .. '##cat') then ui.cat = ct end
        if sel then imgui.PopStyleColor(1) end
      end
      T.beginChild('conc_lista', V2(0, -36), false, 0)
      local n = 0
      for _, car in ipairs(CR.carrosDaLoja(ui.loja)) do
        if ui.cat == 'Todos' or ui.cat == car.cat then cartaoCarro(ctx, ui, car, c); n = n + 1 end
      end
      if n == 0 then T.suave('Nenhum carro nesta categoria.') end
      imgui.EndChild()
    end
    if T.botaoVermelho('Sair da concessionária', V2(-1, 30)) then ui.aberto[0] = false end
  end
  imgui.End()
end

function M.criar(ctx)
  local ui = { aberto = imgui.new.bool(false), loja = nil, sel = nil, cat = 'Todos', pag = 'pix', seguro = false,
    entradaPct = 30, parcelas = 36 }
  function ui.abrir(loja) ui.loja, ui.sel = loja, nil; ui.aberto[0] = true end
  function ui.fechar() ui.aberto[0] = false end
  function ui.estaAberto() return ui.aberto[0] end
  local sub = imgui.OnFrame(function() return ui.aberto[0] and not isPauseMenuActive() end, function()
    if not T.protegido('concessionária', desenhar, ctx, ui) then ui.aberto[0] = false end
  end)
  sub.LockPlayer = true
  return ui
end

return M
