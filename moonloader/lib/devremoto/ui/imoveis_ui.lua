-- devremoto/ui/imoveis_ui.lua - App "Imóveis" (celular) e página do PC: vitrine de venda e aluguel estilo OLX, visitas,
-- compra à vista/financiada, meus imóveis (IPTU, parcelas, negociação, venda). ctx.IM = devremoto.imoveis.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local function u32(c) return T.u32(c) end

local ABAS = { { 'comprar', 'Comprar' }, { 'alugar', 'Alugar' }, { 'meus', 'Meus imóveis' }, { 'visitas', 'Visitas' } }
local TIPOS = { { '', 'Todos' }, { 'casa', 'Casa' }, { 'apto', 'Apto' }, { 'mansao', 'Mansão' }, { 'fazenda', 'Fazenda' } }
local ORDENS = { { 'preco', 'Menor preço' }, { 'preco_desc', 'Maior preço' }, { 'area', 'Maior área' } }
local COR_TIPO = { casa = { 0.30, 0.55, 0.85 }, apto = { 0.55, 0.40, 0.80 }, mansao = { 0.85, 0.62, 0.20 }, fazenda = { 0.40, 0.65, 0.30 } }

local din = T.din

local function botoes(opcoes, atual, sufixo, fn)
  for i, o in ipairs(opcoes) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = atual == o[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(o[2] .. '##' .. sufixo .. tostring(o[1])) then fn(o[1]) end
    if sel then imgui.PopStyleColor(1) end
  end
end

local function agir(ctx, fn)
  ctx.agir(function()
    local ok, msg = fn(ctx.c(), ctx.carteira())
    return { msg = msg or '', tipo = ok and 'ok' or 'erro' }
  end)
end

local function quando(ctx, abs)
  local dia, h, m = ctx.U.relogio(abs)
  local hoje = math.floor(ctx.c().agora / 1440)
  local d = dia == hoje and 'hoje' or dia == hoje + 1 and 'amanhã' or ('dia ' .. dia)
  return string.format('%s às %02d:%02d', d, h, m)
end

-- Miniatura do imóvel (silhueta colorida pelo tipo).
local function miniatura(im, tam)
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local k = COR_TIPO[im.tipo] or COR_TIPO.casa
  local a, b = p, V2(p.x + tam, p.y + tam * 0.8)
  dl:AddRectFilled(a, b, u32(V4(k[1] * 0.35, k[2] * 0.35, k[3] * 0.35, 1)), 8, 15)
  local cx, base = p.x + tam / 2, p.y + tam * 0.66
  local w = tam * (im.tipo == 'mansao' and 0.78 or 0.56)
  local h = tam * (im.tipo == 'apto' and 0.50 or 0.26)
  dl:AddRectFilled(V2(cx - w / 2, base - h), V2(cx + w / 2, base), u32(V4(k[1], k[2], k[3], 1)), 2, 15)
  if im.tipo == 'apto' then
    for i = 0, 2 do for j = 0, 1 do
      dl:AddRectFilled(V2(cx - w / 2 + 5 + j * (w / 2 - 2), base - h + 5 + i * (h / 3)), V2(cx - w / 2 + 5 + j * (w / 2 - 2) + w / 4, base - h + 5 + i * (h / 3) + h / 6), u32(V4(1, 1, 0.8, 0.85)), 1, 15)
    end end
  else
    dl:AddTriangleFilled(V2(cx - w / 2 - 4, base - h), V2(cx + w / 2 + 4, base - h), V2(cx, base - h - tam * 0.22), u32(V4(k[1] * 0.7, k[2] * 0.7, k[3] * 0.7, 1)))
    dl:AddRectFilled(V2(cx - 4, base - h * 0.55), V2(cx + 4, base), u32(V4(0.12, 0.10, 0.10, 1)), 1, 15)
  end
  dl:AddRectFilled(V2(p.x, base), V2(p.x + tam, p.y + tam * 0.8), u32(V4(0.20, 0.45, 0.25, 0.55)), 8, 12)
  imgui.Dummy(V2(tam, tam * 0.8))
end

local function fichaCurta(im)
  return string.format('%s  •  %d quarto%s  •  %d m²', im.rotulo, im.quartos, im.quartos > 1 and 's' or '', im.area)
end

------------------------------------------------------------------------
-- Vitrine
------------------------------------------------------------------------
local function filtros(ctx, st, oferta)
  local IM = ctx.IM
  T.suave('Cidade:')
  local cidades = { { '', 'Todas' } }
  for _, ci in ipairs(IM.CIDADES) do cidades[#cidades + 1] = { ci, ci } end
  botoes(cidades, st.cidade, 'cid', function(v) st.cidade = v end)
  T.suave('Tipo:')
  botoes(TIPOS, st.tipo, 'tip', function(v) st.tipo = v end)
  T.suave('Ordem:')
  botoes(ORDENS, st.ordem, 'ord', function(v) st.ordem = v end)
  imgui.Spacing()
end

local function cartaoAnuncio(ctx, st, a, oferta)
  local im = a.im
  imgui.PushIDStr(im.id .. '_' .. oferta)   -- o id inteiro (o número sozinho repetia entre 'im02' e 'fz02' e embaralhava os cartões)
  T.cartao('anuncio', 118, function()
    miniatura(im, 78)
    imgui.SameLine(0, 10)
    imgui.BeginGroup()
    T.cor_txt(T.cor.texto, im.nome)
    T.suave(fichaCurta(im))
    if oferta == 'aluguel' then
      T.cor_txt(T.cor.verde, din(ctx, a.aluguelMes) .. ' / mês' .. (a.condominio > 0 and ('  + cond. ' .. din(ctx, a.condominio)) or ''))
    else
      T.cor_txt(T.cor.verde, din(ctx, a.preco))
    end
    T.suave(im.bairro .. ', ' .. im.cidade)
    imgui.EndGroup()
    if a.urgente then T.cor_txt(T.cor.amarelo, 'Oportunidade') imgui.SameLine(0, 8) end
    T.suave(a.anunciante)
    if T.botaoPrimario('Ver anúncio') then st.sel = a.id; st.oferta = oferta end
  end)
  imgui.PopID()
end

local function detalhe(ctx, st, c)
  local IM = ctx.IM
  local a = IM.anuncio(c, st.sel)
  if not a then st.sel = nil return end
  local im = a.im
  local venda = st.oferta ~= 'aluguel'
  if T.botao('< Voltar aos anúncios') then st.sel = nil return end
  miniatura(im, 150)
  T.titulo(im.nome, 1.15)
  T.suave(fichaCurta(im))
  T.suave(im.bairro .. ', ' .. im.cidade)
  T.wrap(a.destaque .. '.')
  T.suave('Anunciante: ' .. a.anunciante)
  imgui.Separator()
  T.suave(string.format('Conta %s  •  score %d', din(ctx, ctx.saldo()), c.banco.score))
  if venda and a.venda then
    T.titulo(din(ctx, a.preco), 1.3)
    T.suave(string.format('IPTU estimado: %s por ano  •  valoriza com o tempo%s', din(ctx, a.iptuAno),
      a.condominio > 0 and ('  •  condomínio ' .. din(ctx, a.condominio) .. '/mês') or ''))
    st.pag = st.pag or 'pix'
    botoes({ { 'pix', 'À vista (Pix)' }, { 'financiado', 'Financiar' } }, st.pag, 'pg', function(v) st.pag = v end)
    local opcoes = {}
    if st.pag == 'financiado' then
      st.entradaPct = st.entradaPct or 20
      st.prazo = st.prazo or 240
      T.suave('Entrada (mínimo 20%):')
      local ents = {}
      for _, p in ipairs({ 20, 30, 40, 50 }) do ents[#ents + 1] = { p, p .. '%' } end
      botoes(ents, st.entradaPct, 'ent', function(v) st.entradaPct = v end)
      T.suave('Prazo (1 parcela por mês de jogo = 5 dias):')
      local prz = {}
      for _, n in ipairs(IM.PRAZOS) do prz[#prz + 1] = { n, n .. 'x' } end
      botoes(prz, st.prazo, 'pz', function(v) st.prazo = v end)
      local entrada = math.ceil(a.preco * st.entradaPct / 100)
      local parcela, total, tm = IM.simularFinanciamento(c, a.preco, entrada, st.prazo)
      opcoes.entrada, opcoes.parcelas = entrada, st.prazo
      T.cartao('simim', 66, function()
        T.txt(string.format('Entrada %s + %dx de %s', din(ctx, entrada), st.prazo, din(ctx, parcela)))
        T.suave(string.format('Juros %.2f%% ao mês  •  total pago %s', tm * 100, din(ctx, total)))
      end)
    end
    if T.botaoVerde(st.pag == 'pix' and 'Comprar agora' or 'Fechar financiamento', V2(-1, 34)) then
      local id, pag, op = a.id, st.pag, opcoes
      agir(ctx, function(cc, cart) return IM.comprar(cc, id, pag, op, cart) end)
      st.sel = nil
    end
  end
  if not venda and a.aluguel then
    T.titulo(din(ctx, a.aluguelMes) .. ' / mês', 1.3)
    local caucao = a.aluguelMes * IM.CAUCAO_MESES
    T.suave(string.format('Caução de %d aluguéis (%s) devolvida ao sair + 1º aluguel. Condomínio: %s/mês.', IM.CAUCAO_MESES, din(ctx, caucao), din(ctx, a.condominio)))
    T.suave(string.format('Sair antes de %d meses custa 1 aluguel de multa. IPTU é do proprietário.', IM.MULTA_RESCISAO_MESES))
    if T.botaoVerde(string.format('Alugar (paga %s agora)', din(ctx, caucao + a.aluguelMes)), V2(-1, 34)) then
      local id = a.id
      agir(ctx, function(cc, cart) return IM.alugar(cc, id, cart) end)
      st.sel = nil
    end
  end
  imgui.Spacing()
  T.titulo('Agendar visita', 1.05)
  local v = IM.visitaDe(c, a.id)
  if v then
    T.cor_txt(T.cor.amarelo, 'Visita marcada: ' .. quando(ctx, v.inicio) .. ' (dura 2 horas)')
    if T.botao('Cancelar visita') then local id = a.id; agir(ctx, function(cc) return IM.cancelarVisita(cc, id) end) end
  else
    T.suave('O corretor te encontra na porta. Dentro do horário, aperte Y na porta do imóvel.')
    for _, h in ipairs(IM.horariosVisita(c)) do
      if T.botao(h.rotulo .. '##vis' .. h.inicio) then
        local id, ini = a.id, h.inicio
        agir(ctx, function(cc) return IM.agendarVisita(cc, id, ini) end)
      end
      imgui.SameLine(0, 4)
    end
    imgui.NewLine()
  end
  imgui.Spacing()
  if T.botao('Marcar a porta no GPS', V2(-1, 30)) then ctx.gps(im.ex, im.ey, im.ez) end
end

local function vitrine(ctx, st, oferta)
  local c = ctx.c()
  if st.sel then detalhe(ctx, st, c) return end
  T.titulo(oferta == 'aluguel' and 'Imóveis para alugar' or 'Imóveis à venda', 1.2)
  T.suave('A vitrine muda a cada 2 meses de jogo.')
  filtros(ctx, st, oferta)
  local lista = ctx.IM.anuncios(c, { oferta = oferta, cidade = st.cidade, tipo = st.tipo, ordem = st.ordem })
  T.suave(string.format('%d anúncios', #lista))
  imgui.Separator()
  for _, a in ipairs(lista) do cartaoAnuncio(ctx, st, a, oferta) end
end

------------------------------------------------------------------------
-- Meus imóveis
------------------------------------------------------------------------
local function meus(ctx, st, c)
  local IM = ctx.IM
  local lista = IM.meus(c)
  local n, valor, divida = IM.resumo(c)
  T.suave(string.format('%d imóvel(is) alugado/comprado  •  patrimônio %s  •  dívida %s', n, din(ctx, valor), din(ctx, divida)))
  local d = IM.dill(c)
  T.cartao('dill', d.modo == 'vendida' and 56 or 112, function()
    if d.modo == 'vendida' then
      T.cor_txt(T.cor.texto, 'Casa em Dillimore (vendida)')
      T.suave('Você vendeu a casa da família.')
      return
    end
    T.cor_txt(T.cor.texto, d.modo == 'alugada' and 'Casa em Dillimore (alugada)' or 'Casa em Dillimore (moradia atual)')
    T.suave(d.modo == 'alugada' and string.format('Inquilino paga %s/mês.', din(ctx, IM.dillAluguel()))
      or 'Cedida pela família: sem IPTU nem aluguel. Seu PC de trabalho fica aqui.')
    if d.modo == 'morando' then
      if T.botao('Alugar por ' .. din(ctx, IM.dillAluguel()) .. '/mês') then agir(ctx, function(cc) return IM.dillAlugar(cc) end) end
    else
      if T.botao('Retomar a casa') then agir(ctx, function(cc) return IM.dillRetomar(cc) end) end
    end
    if T.botaoVermelho('Vender por ' .. din(ctx, IM.dillVenda())) then agir(ctx, function(cc) return IM.dillVender(cc) end) end
  end)
  T.suave(string.format('Próximas contas em %d dia(s) de jogo  •  vencem %s', ctx.C.diasParaConta(c), din(ctx, IM.devidoNoMes(c))))
  if #lista == 0 then
    imgui.Spacing()
    T.wrap('Você ainda não tem outros imóveis. Veja as abas Comprar e Alugar, agende uma visita e conheça por dentro.')
    return
  end
  for i, m in ipairs(lista) do
    local im = IM.POR_ID[m.id]
    imgui.PushIDInt(i)
    T.cartao('meuim', m.modo == 'dono' and 350 or 215, function()
      miniatura(im, 70)
      imgui.SameLine(0, 10)
      imgui.BeginGroup()
      T.cor_txt(T.cor.texto, m.nome)
      T.suave(fichaCurta(im))
      T.badges({ { m.modo == 'dono' and 'Proprietário' or 'Inquilino', m.modo == 'dono' and T.cor.verde or T.cor.amarelo } })
      imgui.EndGroup()
      if m.modo == 'dono' then
        T.suave(string.format('Valor de mercado %s  •  comprado por %s', din(ctx, IM.valorAtual(c, m)), din(ctx, m.preco)))
        if m.financ then
          T.cor_txt(T.cor.amarelo, string.format('Financiado: %dx de %s  •  deve %s', m.financ.restantes, din(ctx, m.financ.parcela), din(ctx, IM.saldoDevedor(m))))
        else
          T.cor_txt(T.cor.verde, 'Quitado')
        end
        local val, txt = IM.iptuValor(c, m)
        local dias = m.iptu_ate - c.dia
        local emDia = c.dia <= m.iptu_ate
        T.cor_txt(emDia and T.cor.texto or T.cor.vermelho,
          emDia and string.format('IPTU: vence em %d dia(s) de jogo  •  %s (%s)', dias, din(ctx, val), txt)
            or string.format('IPTU VENCIDO: %s (%s)', din(ctx, val), txt))
        if (m.condominio or 0) > 0 then T.suave('Condomínio: ' .. din(ctx, m.condominio) .. '/mês') end
        local r = m.reforma
        if m.estilo then T.cor_txt(T.cor.verde, 'Reformado: estilo ' .. IM.ARQ.estilos[m.estilo]) end
        if r and r.etapa == 'obra' then
          T.cor_txt(T.cor.amarelo, string.format('Em obra: termina em %s (imóvel fechado)', ctx.U.textoPrazo(r.fim - c.agora)))
        elseif r and r.etapa == 'cobrar' then
          T.cor_txt(T.cor.amarelo, 'Obra pronta! Pagar a arquiteta: ' .. din(ctx, r.orcamento))
          if T.botaoVerde('Pagar arquiteta') then local id = m.id; agir(ctx, function(cc, cart) return IM.pagarArquiteto(cc, id, cart) end) end
        elseif r and (r.etapa == 'estilo' or r.etapa == 'escopo' or r.etapa == 'orcamento') then
          T.cor_txt(T.cor.amarelo, 'Reforma: responda a arquiteta no Zap')
        elseif not IM.reformaAtiva(c) then
          if T.botao('Contratar arquiteto') then local id = m.id; agir(ctx, function(cc) return IM.contratarArquiteto(cc, id) end) end
        end
      else
        T.suave(string.format('Aluguel %s/mês  •  condomínio %s  •  caução %s', din(ctx, m.aluguel), din(ctx, m.condominio or 0), din(ctx, m.caucao or 0)))
        if (m.atrasos or 0) > 0 then T.cor_txt(T.cor.vermelho, string.format('Aluguel atrasado (%d/%d)', m.atrasos, IM.ATRASOS_MAX)) end
      end
      if T.botaoPrimario('Localizar') then ctx.gps(im.ex, im.ey, im.ez) end
      if m.modo == 'dono' then
        imgui.SameLine()
        if T.botao('Pagar IPTU') then local id = m.id; agir(ctx, function(cc, cart) return IM.pagarIptu(cc, id, cart) end) end
        if m.financ then
          imgui.SameLine()
          if T.botao('Quitar') then local id = m.id; agir(ctx, function(cc, cart) return IM.quitar(cc, id, cart) end) end
          imgui.SameLine()
          if T.botao('Negociar') then st.negId = (st.negId ~= m.id) and m.id or nil end
        end
        imgui.SameLine()
        if T.botaoVermelho('Vender') then local id = m.id; agir(ctx, function(cc) return IM.vender(cc, id) end) end
      else
        imgui.SameLine()
        if T.botaoVermelho('Encerrar contrato') then local id = m.id; agir(ctx, function(cc) return IM.rescindir(cc, id) end) end
      end
    end)
    if st.negId == m.id and m.financ then
      local op, motivo = IM.opcaoNegociar(c, m)
      T.cartao('negim', 150, function()
        if not op then T.suave(motivo or 'Sem proposta.') return end
        T.cor_txt(T.cor.texto, 'Proposta do Ipê Bank')
        T.suave(string.format('Hoje: %dx de %s (deve %s)', m.financ.restantes, din(ctx, m.financ.parcela), din(ctx, IM.saldoDevedor(m))))
        T.cor_txt(T.cor.amarelo, string.format('Acordo: %dx de %s  (juros %.2f%% ao mês)', op.parcelas, din(ctx, op.parcela), op.juros * 100))
        T.suave(string.format('Entrada do acordo: 1 parcela (%s). Zera os atrasos; score -20; só 1 vez.', din(ctx, op.entrada)))
        if T.botaoPrimario('Fechar acordo') then
          local id = m.id
          agir(ctx, function(cc, cart) return IM.negociar(cc, id, cart) end)
          st.negId = nil
        end
      end)
    end
    imgui.PopID()
  end
end

------------------------------------------------------------------------
-- Visitas
------------------------------------------------------------------------
local function visitas(ctx, st, c)
  local IM = ctx.IM
  local lista = IM.visitas(c)
  T.suave(string.format('%d de %d visitas marcadas. Para visitar, esteja na porta do imóvel no horário e aperte Y.', #lista, IM.MAX_VISITAS))
  if #lista == 0 then
    T.wrap('Nenhuma visita. Abra um anúncio e escolha um horário.')
    return
  end
  for i, v in ipairs(lista) do
    local im = IM.POR_ID[v.id]
    imgui.PushIDInt(i)
    T.cartao('visim', 112, function()
      miniatura(im, 56)
      imgui.SameLine(0, 10)
      imgui.BeginGroup()
      T.cor_txt(T.cor.texto, im.nome)
      T.suave(im.bairro .. ', ' .. im.cidade)
      local agora = c.agora
      if agora >= v.inicio then
        T.cor_txt(T.cor.verde, 'Em andamento: o corretor te espera!')
      else
        T.cor_txt(T.cor.amarelo, 'Marcada para ' .. quando(ctx, v.inicio))
      end
      imgui.EndGroup()
      if T.botaoPrimario('Marcar no GPS') then ctx.gps(im.ex, im.ey, im.ez) end
      imgui.SameLine()
      if T.botao('Cancelar') then local id = v.id; agir(ctx, function(cc) return IM.cancelarVisita(cc, id) end) end
    end)
    imgui.PopID()
  end
end

function M.desenhar(ctx, ui)
  local c = ctx.c()
  ui.im = ui.im or { aba = 'comprar', cidade = '', tipo = '', ordem = 'preco' }
  local st = ui.im
  for i, a in ipairs(ABAS) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = st.aba == a[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(a[2] .. '##imab' .. a[1]) then st.aba = a[1]; st.sel = nil end
    if sel then imgui.PopStyleColor(1) end
  end
  imgui.Spacing()
  if st.aba == 'comprar' then vitrine(ctx, st, 'venda')
  elseif st.aba == 'alugar' then vitrine(ctx, st, 'aluguel')
  elseif st.aba == 'meus' then meus(ctx, st, c)
  else visitas(ctx, st, c) end
end

return M
