-- devremoto/ui/devshop.lua - Página/app DevShop: vitrine, checkout, pedidos, inventário e cursos.
-- ctx.LV (loja_virtual), ctx.colocarNotebook(), ctx.guardarNotebook(). Text* sempre com '%s'.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'

local M = {}
local V2 = imgui.ImVec2

local din = T.din

local function agir(ctx, fn)
  ctx.agir(function()
    local ok, msg = fn()
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end)
end

-- Desenha a "foto" do produto à esquerda e reserva o espaço.
local function foto(p, tam)
  local dl = imgui.GetWindowDrawList()
  local pos = imgui.GetCursorScreenPos()
  I.produto(dl, p.ilus, V2(pos.x + tam / 2, pos.y + tam / 2), tam, p.foto)
  imgui.Dummy(V2(tam, tam))
end

local function vitrine(ctx, ui, c)
  local LV, U = ctx.LV, ctx.U
  ui.lojaCat = ui.lojaCat or 'Todos'
  local cats = { 'Todos' }
  for _, cat in ipairs(LV.categorias) do cats[#cats + 1] = cat end
  for i, cat in ipairs(cats) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = ui.lojaCat == cat
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(cat .. '##cat') then ui.lojaCat = cat end
    if sel then imgui.PopStyleColor(1) end
  end
  T.suave('Saldo: ' .. din(ctx, ctx.saldo()) .. '  •  limite do cartão: ' .. din(ctx, ctx.B.limiteDisponivel(c)))
  local tam = ui.compacto and 64 or 78
  for i, p in ipairs(LV.catalogo) do
    if ui.lojaCat == 'Todos' or ui.lojaCat == p.cat then
      imgui.PushIDInt(i)
      T.cartao('prod', tam + 18, function()
        foto(p, tam)
        imgui.SameLine(0, 12)
        imgui.BeginGroup()
        T.cor_txt(T.cor.texto, p.nome)
        imgui.SetWindowFontScale(1.25 * T.base)
        T.cor_txt(T.cor.verde, p.preco > 0 and din(ctx, p.preco) or 'R$ 99/mês')
        imgui.SetWindowFontScale(T.base)
        T.suave(LV.parcelaTexto(p))
        local est = LV.estoque(c, p.id)
        if LV.jaTem(c, p) then
          T.cor_txt(T.cor.verde, 'Você já tem')
        elseif est <= 0 then
          T.cor_txt(T.cor.vermelho, 'Esgotado hoje')
        else
          if T.botaoPrimario('Comprar') then ui.checkout = p.id end
          if est < 99 then imgui.SameLine(); T.suave(string.format('%d em estoque', est)) end
        end
        imgui.EndGroup()
      end)
      imgui.PopID()
    end
  end
end

local function checkout(ctx, ui, c)
  local LV = ctx.LV
  local p = LV.PROD[ui.checkout]
  if not p then ui.checkout = nil return end
  T.titulo('Finalizar compra', 1.15)
  T.cartao('ck', 110, function()
    foto(p, 84)
    imgui.SameLine(0, 12)
    imgui.BeginGroup()
    T.cor_txt(T.cor.texto, p.nome)
    T.wrap(p.desc)
    T.cor_txt(T.cor.verde, p.preco > 0 and din(ctx, p.preco) or 'Instalação grátis • R$ 99/mês')
    T.suave('Entrega por ' .. (p.veiculo == 'van' and 'van' or 'moto') .. ' na sua porta')
    imgui.EndGroup()
  end)
  local id = p.id
  local function comprar(pag, n)
    agir(ctx, function()
      local ok, msg = LV.comprar(c, id, pag, n, ctx.carteira())
      if ok then ui.checkout = nil; ui.lojaAba = 'pedidos' end
      return ok, msg
    end)
  end
  imgui.Spacing()
  if p.preco <= 0 then
    if T.botaoVerde('Contratar', V2(-1, 34)) then comprar('pix') end
  else
    if T.botaoVerde('Pagar com Pix (conta)  •  ' .. din(ctx, p.preco), V2(-1, 34)) then comprar('pix') end
    if T.botao('Crédito à vista', V2(-1, 30)) then comprar('credito') end
    if p.parcelas > 1 then
      T.suave('Parcelar no cartão (sem juros, 1 parcela por dia de jogo):')
      local opcoes = {}
      for _, n in ipairs({ 2, 3, 6, 10, 12 }) do if n <= p.parcelas then opcoes[#opcoes + 1] = n end end
      for k, n in ipairs(opcoes) do
        if k > 1 then imgui.SameLine(0, 4) end
        if T.botao(string.format('%dx $%s##p%d', n, ctx.U.dinheiro(p.preco / n), n)) then comprar('parcelado', n) end
      end
    end
  end
  imgui.Spacing()
  if T.botaoVermelho('Cancelar') then ui.checkout = nil end
end

local function setup(ctx, ui, c)
  local LV = ctx.LV
  local atual = LV.setupAtual(c)
  T.wrap('Escolha o computador da sua mesa. Só um fica de cada vez: ao trocar, o anterior sai da mesa.')
  T.suave('Quer trabalhar fora de casa? Monte o MacBook no chão na aba Inventário.')
  T.cartao('estacao_mover', 78, function()
    T.cor_txt(T.cor.texto, 'Estação de trabalho (mesa, cadeira e computador)')
    if ctx.temEstacao and ctx.temEstacao() then
      if T.botaoPrimario('Mover para onde estou') then ctx.moverEstacao() end
      imgui.SameLine()
      if T.botao('Recolher') then ctx.recolherEstacao() end
    else
      T.suave('Não há estação montada.')
      if T.botaoPrimario('Montar aqui') then ctx.moverEstacao() end
    end
  end)
  for i, id in ipairs(LV.ordem_setups) do
    local s = LV.setups[id]
    imgui.PushIDInt(i)
    T.cartao('setup', 92, function()
      foto({ ilus = s.ilus, foto = s.foto }, 60)
      imgui.SameLine(0, 12)
      imgui.BeginGroup()
      T.cor_txt(T.cor.texto, s.nome)
      T.suave(s.desc)
      if id == atual then
        T.cor_txt(T.cor.verde, 'Na mesa agora')
      else
        local ok, motivo = true, nil
        if s.req then ok, motivo = s.req(c) end
        if ok then
          if T.botaoPrimario('Usar na mesa') then ctx.trocarSetup(id) end
        else
          T.cor_txt(T.cor.suave, motivo)
        end
      end
      T.badge(s.so == 'mac' and 'macOS' or 'Windows', s.so == 'mac' and T.cor.roxo or T.cor.destaque)
      imgui.EndGroup()
    end)
    imgui.PopID()
  end
end

local function pedidos(ctx, ui, c)
  local LV, U = ctx.LV, ctx.U
  local lista = c.loja.pedidos
  if #lista == 0 then T.suave('Nenhum pedido ainda.') return end
  for _, pd in ipairs(lista) do
    imgui.PushIDInt(pd.id)
    local idx = 1
    for i, s in ipairs(LV.ordemStatus) do if s == pd.status then idx = i end end
    T.cartao('ped', 78, function()
      T.cor_txt(T.cor.texto, string.format('#%d  %s', pd.id, pd.nome))
      local info
      if pd.status == 'separando' or pd.status == 'aprovado' then info = 'previsão ' .. U.textoPrazo(pd.saida - c.agora)
      elseif pd.status == 'a_caminho' then info = 'entregador a caminho'
      elseif pd.status == 'na_porta' then info = 'pegue na porta!'
      else info = 'concluído' end
      T.barra(LV.nomeStatus(pd.status), idx / #LV.ordemStatus,
        pd.status == 'na_porta' and T.cor.amarelo or (pd.status == 'retirado' and T.cor.verde or T.cor.destaque), info)
    end)
    imgui.PopID()
  end
end

local function inventario(ctx, ui, c)
  local LV = ctx.LV
  local l = c.loja
  local vazio = true
  if l.notebook then
    vazio = false
    T.cartao('nbm', 92, function()
      T.cor_txt(T.cor.texto, 'MacBook montado no mundo')
      T.suave((ctx.ondeNotebook and ctx.ondeNotebook() or '') .. '  •  perto dele, aperte Y para usar.')
      if T.botaoPrimario('Trazer para onde estou') then ctx.trazerNotebook() end
      imgui.SameLine()
      if T.botao('Guardar no inventário') then ctx.guardarNotebook() end
    end)
  end
  for i, p in ipairs(LV.catalogo) do
    local qtd = l.inventario[p.id]
    if qtd and qtd > 0 then
      vazio = false
      imgui.PushIDInt(i)
      T.cartao('inv', 70, function()
        foto(p, 50)
        imgui.SameLine(0, 10)
        imgui.BeginGroup()
        T.cor_txt(T.cor.texto, p.nome)
        T.suave(p.efeito.tipo == 'consumivel' and string.format('%d uso(s)', qtd) or string.format('%d unidade(s)', qtd))
        if p.id == 'notebook' then
          if T.botaoPrimario('Colocar aqui') then ctx.colocarNotebook() end
        elseif p.efeito.tipo == 'consumivel' then
          if T.botaoPrimario('Usar') then local id = p.id; agir(ctx, function() return LV.usar(c, id) end) end
        else
          T.suave('Decoração: vai para a sua casa quando tivermos imóveis.')
        end
        if T.botaoVermelho('Vender ' .. '$' .. ctx.U.dinheiro(LV.valorRevenda(p))) then
          local id = p.id; agir(ctx, function() return LV.venderItem(c, id) end)
        end
        imgui.EndGroup()
      end)
      imgui.PopID()
    end
  end
  local ups = {}
  for _, u in ipairs(ctx.D.upgrades) do if c.upgrades[u.id] then ups[#ups + 1] = u.nome end end
  if #ups > 0 then T.suave('Instalados no setup: ' .. table.concat(ups, ', ')); vazio = false end
  local net = l.assinaturas.internet
  if net and net.ativa then T.cor_txt(T.cor.verde, string.format('Internet fibra ativa • $%d/mês', net.mensal)); vazio = false end
  if vazio then T.suave('Inventário vazio. Compre na Vitrine.') end
end

function M.desenhar(ctx, ui, Pg)
  local c = ctx.c()
  ctx.LV.garantirEstoque(c)
  if ui.checkout then checkout(ctx, ui, c) return end
  ui.lojaAba = ui.lojaAba or 'vitrine'
  local abas = { { 'vitrine', 'Vitrine' }, { 'pedidos', 'Pedidos' }, { 'inventario', 'Inventário' }, { 'setup', 'Setup' }, { 'cursos', 'Cursos' } }
  for i, a in ipairs(abas) do
    if i > 1 then imgui.SameLine(0, 4) end
    local rot = a[2]
    if a[1] == 'pedidos' then
      local n = #ctx.LV.pedidosNaPorta(c)
      if n > 0 then rot = rot .. ' (' .. n .. ')' end
    end
    local sel = ui.lojaAba == a[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(rot .. '##aba') then ui.lojaAba = a[1] end
    if sel then imgui.PopStyleColor(1) end
  end
  imgui.Separator()
  T.beginChild('devshop_conteudo', V2(0, 0), false, 0)
  if ui.lojaAba == 'vitrine' then vitrine(ctx, ui, c)
  elseif ui.lojaAba == 'pedidos' then pedidos(ctx, ui, c)
  elseif ui.lojaAba == 'inventario' then inventario(ctx, ui, c)
  elseif ui.lojaAba == 'setup' then setup(ctx, ui, c)
  else Pg.cursos(ctx, ui) end
  imgui.EndChild()
end

return M
