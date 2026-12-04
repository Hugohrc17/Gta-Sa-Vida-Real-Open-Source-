-- devremoto/ui/documentos_ui.lua - Abas do app Meu Carro: CNH (cartão e autoescola), Multas e Impostos (IPVA/licenciamento/pátio).
-- ctx.DOC (devremoto.documentos), ctx.CR, ctx.agir(fn). O visual segue o que cada tela representa:
-- a CNH é um cartão de habilitação; as multas são autos de infração; os impostos são guias com vencimento.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local function u32(c) return T.u32(c) end

local ABAS = { { 'carros', 'Carros' }, { 'cnh', 'CNH' }, { 'multas', 'Multas' }, { 'impostos', 'Impostos' }, { 'comprar', 'Loja' } }

local din = T.din

function M.abas(ctx, ui, c)
  ui.garAba = ui.garAba or 'carros'
  local abertas = #ctx.DOC.multasAbertas(c)
  for i, a in ipairs(ABAS) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = ui.garAba == a[1]
    local rot = a[2]
    if a[1] == 'multas' and abertas > 0 then rot = rot .. ' (' .. abertas .. ')' end
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(rot .. '##gab' .. a[1]) then ui.garAba = a[1]; ui.prova = nil end
    if sel then imgui.PopStyleColor(1) end
  end
  imgui.Spacing()
end

local function meioPagamento(ui)
  ui.meioDoc = ui.meioDoc or 'debito'
  T.suave('Pagar com:')
  imgui.SameLine(0, 6)
  for i, m in ipairs({ { 'debito', 'Conta / dinheiro' }, { 'credito', 'Cartão' } }) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = ui.meioDoc == m[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(m[2] .. '##meio' .. m[1]) then ui.meioDoc = m[1] end
    if sel then imgui.PopStyleColor(1) end
  end
end

-- Chama uma função de ctx.DOC na fila de ações com o meio de pagamento escolhido.
local function agir(ctx, ui, fn, ...)
  local args = { ... }
  local n = select('#', ...)
  ctx.agir(function()
    local c = ctx.c()
    local todos = { c }
    for i = 1, n do todos[#todos + 1] = args[i] end
    todos[#todos + 1] = ctx.carteira()
    todos[#todos + 1] = ui.meioDoc or 'debito'
    local ok, msg = fn((unpack or table.unpack)(todos))
    return { msg = msg or '', tipo = ok and 'ok' or 'erro' }
  end)
end

------------------------------------------------------------------------
-- Cartão da CNH
------------------------------------------------------------------------
local function cartaoCnh(ctx, c, largura)
  local D = ctx.DOC
  local d = c.docs
  local h = d.cnh
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local alt = largura * 0.62
  local a, b = p, V2(p.x + largura, p.y + alt)
  local ok, motivo = D.cnhValida(c)
  local base = ok and V4(0.16, 0.50, 0.40, 1) or V4(0.45, 0.20, 0.20, 1)
  dl:AddRectFilled(a, b, u32(base), 12, 15)
  dl:AddRectFilledMultiColor(a, V2(b.x, a.y + alt * 0.42), u32(V4(1, 1, 1, 0.18)), u32(V4(1, 1, 1, 0.04)), u32(V4(1, 1, 1, 0.0)), u32(V4(1, 1, 1, 0.0)))
  dl:AddRect(a, b, u32(V4(1, 1, 1, 0.25)), 12, 15, 1)
  local f = largura * 0.045
  I.texto(dl, 'CARTEIRA NACIONAL DE HABILITAÇÃO', a.x + f, a.y + f * 0.7, largura * 0.052, u32(V4(1, 1, 1, 0.95)))
  I.texto(dl, 'SAN ANDREAS  •  DETRAN', a.x + f, a.y + f * 1.5 + largura * 0.04, largura * 0.038, u32(V4(1, 1, 1, 0.7)))
  -- foto
  local fx, fy, fw, fh = a.x + f, a.y + alt * 0.28, largura * 0.24, alt * 0.50
  dl:AddRectFilled(V2(fx, fy), V2(fx + fw, fy + fh), u32(V4(0.85, 0.88, 0.90, 1)), 6, 15)
  dl:AddCircleFilled(V2(fx + fw / 2, fy + fh * 0.36), fw * 0.22, u32(V4(0.45, 0.50, 0.55, 1)), 20)
  dl:AddRectFilled(V2(fx + fw * 0.18, fy + fh * 0.62), V2(fx + fw * 0.82, fy + fh), u32(V4(0.45, 0.50, 0.55, 1)), fw * 0.2, 3)
  -- dados
  local tx = fx + fw + f
  local lin = alt * 0.105
  I.texto(dl, 'NOME', tx, fy - 2, largura * 0.030, u32(V4(1, 1, 1, 0.6)))
  I.texto(dl, d.nome:upper(), tx, fy + lin * 0.55, largura * 0.050, u32(V4(1, 1, 1, 1)))
  I.texto(dl, 'REGISTRO', tx, fy + lin * 1.85, largura * 0.030, u32(V4(1, 1, 1, 0.6)))
  I.texto(dl, h.numero, tx, fy + lin * 2.4, largura * 0.046, u32(V4(1, 1, 1, 1)))
  I.texto(dl, 'CAT.', tx, fy + lin * 3.7, largura * 0.030, u32(V4(1, 1, 1, 0.6)))
  I.texto(dl, h.categoria, tx, fy + lin * 4.2, largura * 0.060, u32(V4(1, 0.86, 0.35, 1)))
  I.texto(dl, 'VALIDADE', tx + largura * 0.20, fy + lin * 3.7, largura * 0.030, u32(V4(1, 1, 1, 0.6)))
  I.texto(dl, 'dia ' .. h.validade, tx + largura * 0.20, fy + lin * 4.2, largura * 0.046, u32(V4(1, 1, 1, 1)))
  if not ok then
    dl:AddRectFilled(V2(a.x + largura * 0.12, a.y + alt * 0.42), V2(b.x - largura * 0.12, a.y + alt * 0.62), u32(V4(0.75, 0.12, 0.12, 0.92)), 6, 15)
    I.texto(dl, motivo == 'suspensa' and 'SUSPENSA' or 'VENCIDA', a.x + largura / 2, a.y + alt * 0.52, largura * 0.080, u32(V4(1, 1, 1, 1)), true)
  end
  imgui.Dummy(V2(largura, alt))
end

local function barraPontos(ctx, c)
  local D = ctx.DOC
  local pts = D.pontos(c)
  local frac = math.min(1, pts / D.PONTOS_LIMITE)
  local cor = pts >= 15 and T.cor.vermelho or pts >= 8 and T.cor.amarelo or T.cor.verde
  T.barra('Pontos na carteira', frac, cor, string.format('%d de %d', pts, D.PONTOS_LIMITE))
end

------------------------------------------------------------------------
-- Prova teórica
------------------------------------------------------------------------
local function provaTeorica(ctx, ui, c)
  local D = ctx.DOC
  local pv = ui.prova
  local total = #pv.idx
  if pv.pos > total then
    local nota = pv.acertos
    local txt = string.format('Você acertou %d de %d.', nota, total)
    T.titulo(nota >= D.PROVA.minimo and 'Aprovado!' or 'Reprovado', 1.3)
    T.wrap(txt)
    if T.botaoPrimario('Concluir', V2(-1, 34)) then
      local acertos = nota
      ui.prova = nil
      ctx.agir(function()
        local ok, msg = D.resultadoTeorica(ctx.c(), acertos, total)
        return { msg = msg, tipo = ok and 'ok' or 'erro' }
      end)
    end
    return
  end
  local q = D.QUESTOES[pv.idx[pv.pos]]
  T.suave(string.format('Questão %d de %d  •  acertos: %d', pv.pos, total, pv.acertos))
  imgui.Spacing()
  T.wrap(q[1])
  imgui.Spacing()
  for i, op in ipairs(q[2]) do
    imgui.PushIDInt(i)
    imgui.PushStyleVarVec2(imgui.StyleVar.ButtonTextAlign, V2(0, 0.5))
    if imgui.Button(op .. '##op', V2(-1, 44 * T.base)) then
      if i == q[3] then pv.acertos = pv.acertos + 1 end
      pv.pos = pv.pos + 1
    end
    imgui.PopStyleVar(1)
    imgui.PopID()
  end
end

------------------------------------------------------------------------
-- Aba CNH
------------------------------------------------------------------------
function M.cnh(ctx, ui)
  local c = ctx.c()
  local D, U = ctx.DOC, ctx.U
  D.garantir(c)
  local d = c.docs
  if ui.prova then provaTeorica(ctx, ui, c) return end
  local largura = imgui.GetContentRegionAvail().x
  meioPagamento(ui)
  imgui.Spacing()
  if d.cnh then
    cartaoCnh(ctx, c, largura)
    imgui.Spacing()
    barraPontos(ctx, c)
    local ok, motivo = D.cnhValida(c)
    if not ok then T.cor_txt(T.cor.vermelho, D.motivoCnh(motivo) .. ' Dirigir assim dá multa e apreensão.') end
    if d.cnh.status == 'suspensa' then T.wrap(string.format('Suspensa: volta sozinha em %d dia(s) de jogo (%s). Não dirija até lá: dirigir suspenso gera multa de $880 e o carro é apreendido.', math.max(0, (d.cnh.suspensa_ate or c.dia) - c.dia), ctx.U.data(d.cnh.suspensa_ate or c.dia))) end
    imgui.Spacing()
    if d.cnh.status ~= 'suspensa' and c.dia >= d.cnh.validade - 2 then
      if T.botaoPrimario(string.format('Renovar CNH (%s)', din(ctx, D.custoRenovacao())), V2(-1, 36)) then
        agir(ctx, ui, D.renovarCnh)
      end
    else
      T.suave('A renovação abre 2 meses (dias) antes de vencer.')
    end
    return
  end
  local pr = d.processo
  if not pr then
    T.titulo('Tirar a CNH', 1.25)
    T.wrap('Dirigir sem habilitação dá multa gravíssima ($880) e o carro vai para o pátio. Matricule-se na autoescola.')
    imgui.Spacing()
    T.cartao('cnh_custos', 112, function()
      T.txt(string.format('Matrícula na autoescola  %s', din(ctx, D.CNH.matricula)))
      T.txt(string.format('Exames médico e psicológico  %s', din(ctx, D.CNH.exames)))
      T.txt(string.format('Taxas do Detran  %s', din(ctx, D.CNH.taxas)))
      T.cor_txt(T.cor.verde, string.format('Total  %s', din(ctx, D.custoMatricula())))
    end)
    if T.botaoVerde('Matricular na autoescola', V2(-1, 38)) then agir(ctx, ui, D.matricular) end
    return
  end
  T.titulo('Processo da CNH', 1.25)
  local etapas = { { 'teorica', '1  Prova teórica' }, { 'pratica', '2  Aulas e prova prática' } }
  for _, e in ipairs(etapas) do
    local atual = pr.etapa == e[1]
    local feita = (e[1] == 'teorica' and pr.etapa == 'pratica')
    T.cor_txt(feita and T.cor.verde or atual and T.cor.amarelo or T.cor.suave, (feita and '[ok] ' or atual and '[>>] ' or '[  ] ') .. e[2])
  end
  imgui.Spacing()
  if pr.etapa == 'teorica' then
    if c.dia < pr.liberada then
      T.wrap(string.format('Aulas teóricas em andamento. A prova abre em %s (hoje é %s).', ctx.U.data(pr.liberada), ctx.U.data(c.dia)))
    else
      T.wrap(string.format('Prova com %d questões; mínimo %d acertos.%s', D.PROVA.questoes, D.PROVA.minimo,
        pr.tent_teorica >= 1 and (' Reaplicação: ' .. din(ctx, D.CNH.reteorica) .. '.') or ' A primeira está incluída na matrícula.'))
      if T.botaoVerde('Fazer a prova teórica', V2(-1, 38)) then
        ctx.agir(function()
          local ok, msg = D.iniciarTeorica(ctx.c(), ctx.carteira(), ui.meioDoc or 'debito')
          if ok then ui.prova = { idx = D.sortearProva(math.random, D.PROVA.questoes), pos = 1, acertos = 0 } end
          return { msg = ok and 'Boa prova!' or msg, tipo = ok and 'ok' or 'erro' }
        end)
      end
    end
    return
  end
  -- prática
  T.barra('Aulas práticas', pr.aulas / D.CNH.max_aulas, T.cor.destaque, string.format('%d de %d', pr.aulas, D.CNH.max_aulas))
  T.suave(string.format('Chance de aprovação na prova: %d%%  (cada aula soma 3,5%%)', math.floor(D.chancePratica(c) * 100 + 0.5)))
  imgui.Spacing()
  for _, n in ipairs({ 1, 5 }) do
    if T.botao(string.format('+%d aula(s)  %s##aula%d', n, din(ctx, n * D.CNH.aula), n), V2(-1, 32)) then agir(ctx, ui, D.comprarAulas, n) end
  end
  imgui.Spacing()
  T.suave(pr.tent_pratica >= 1 and ('Reaplicação da prova: ' .. din(ctx, D.CNH.repratica)) or 'A primeira prova está incluída. Mínimo 2 aulas.')
  if T.botaoVerde('Fazer a prova prática', V2(-1, 38)) then
    ctx.agir(function()
      local ok, msg = D.fazerPratica(ctx.c(), ctx.carteira(), ui.meioDoc or 'debito')
      return { msg = msg, tipo = ok and 'ok' or 'erro' }
    end)
  end
end

------------------------------------------------------------------------
-- Aba Multas
------------------------------------------------------------------------
function M.multas(ctx, ui)
  local c = ctx.c()
  local D = ctx.DOC
  D.garantir(c)
  meioPagamento(ui)
  imgui.Spacing()
  local lista = c.docs.multas
  if #lista == 0 then
    T.wrap('Nenhuma multa. Respeite o limite de ' .. D.LIMITE_KMH .. ' km/h e mantenha os documentos em dia.')
    return
  end
  barraPontos(ctx, c)
  imgui.Spacing()
  for _, m in ipairs(lista) do
    imgui.PushIDInt(m.id)
    local tp = D.temPontos(c, m)
    local altura = (m.paga and 78 or 138) + (tp and 34 or 0)
    T.cartao('multa', altura, function()
      local dl = imgui.GetWindowDrawList()
      local p = imgui.GetCursorScreenPos()
      dl:AddRectFilled(V2(p.x - 12, p.y - 10), V2(p.x - 7, p.y + altura), u32(m.paga and T.cor.verde or T.cor.vermelho), 2, 15)
      T.cor_txt(T.cor.texto, m.desc)
      T.suave(string.format('%s  •  placa %s  •  %s', m.carro_nome or '-', m.placa or '-', ctx.U.data(m.dia)))
      if m.paga then
        T.cor_txt(T.cor.verde, m.anulada and 'ANULADA' or 'PAGA')
        if tp and T.botao(string.format('Tirar %d pontos (%s)##tp', m.pts, din(ctx, D.custoTirarPontos(m)))) then agir(ctx, ui, D.tirarPontos, m.id) end
      else
        local v, desc = D.valorMulta(c, m)
        T.cor_txt(T.cor.vermelho, string.format('%s%s  •  %d pontos', din(ctx, v), desc and '  (-40%)' or '', m.pts))
        T.suave(string.format('Vence em %s%s', ctx.U.data(m.vence), c.dia > m.vence and '  — VENCIDA' or ''))
        if T.botaoPrimario('Pagar##mp') then agir(ctx, ui, D.pagarMulta, m.id) end
        imgui.SameLine()
        if tp and T.botao(string.format('Pagar e tirar pontos (+%s)##mpp', din(ctx, D.custoTirarPontos(m)))) then agir(ctx, ui, D.pagarETirarPontos, m.id) end
        if not m.recorreu and T.botao('Recorrer##mr') then
          local id = m.id
          ctx.agir(function() local ok, msg = D.recorrer(ctx.c(), id) return { msg = msg, tipo = ok and 'ok' or 'erro' } end)
        end
      end
    end)
    imgui.PopID()
  end
end

------------------------------------------------------------------------
-- Aba Impostos
------------------------------------------------------------------------
function M.impostos(ctx, ui)
  local c = ctx.c()
  local D, CR = ctx.DOC, ctx.CR
  D.garantir(c)
  meioPagamento(ui)
  imgui.Spacing()
  local lista = CR.ativos(c)
  if #lista == 0 then T.wrap('Você ainda não tem carros.') return end
  if D.multasVencidas(c) > 0 then T.cor_txt(T.cor.vermelho, 'Multas vencidas bloqueiam o licenciamento.') end
  for _, car in ipairs(lista) do
    imgui.PushIDInt(car.id)
    local altura = car.apreendido and 130 or 190
    T.cartao('imp', altura, function()
      T.cor_txt(T.cor.texto, car.nome)
      T.suave('Placa ' .. car.placa)
      if car.apreendido then
        T.cor_txt(T.cor.vermelho, 'APREENDIDO NO PÁTIO')
        T.suave(string.format('Para liberar: %s (reboque + diárias)', din(ctx, D.custoPatio(c, car))))
        if T.botaoVerde('Liberar o carro##lib') then
          local id = car.id
          ctx.liberarCarro(id, ui.meioDoc or 'debito')
        end
        return
      end
      local valorCarro = CR.valorAtual(c, car)
      local dc = D.garantirCarro(c, car)
      local ipvaOk, licOk = D.ipvaEmDia(c, car), D.licEmDia(c, car)
      local v, nota = D.ipvaValor(c, car, valorCarro)
      T.cor_txt(ipvaOk and T.cor.verde or T.cor.vermelho, string.format('IPVA: %s  •  válido até %s', ipvaOk and 'em dia' or 'ATRASADO', ctx.U.data(dc.ipva_ate)))
      T.suave(string.format('%s  (%s)', din(ctx, v), nota))
      if dc.ipva_ate - c.dia <= 2 then
        if T.botaoPrimario('Pagar IPVA##ip') then agir(ctx, ui, D.pagarIpva, car, valorCarro) end
      else
        T.suave('Abre 2 meses antes de vencer.')
      end
      T.cor_txt(licOk and T.cor.verde or T.cor.vermelho, string.format('Licenciamento: %s  •  até %s', licOk and 'em dia' or 'ATRASADO', ctx.U.data(dc.lic_ate)))
      T.suave(string.format('%s', din(ctx, D.LICENCIAMENTO)))
      if dc.lic_ate - c.dia <= 2 then
        if T.botaoPrimario('Pagar licenciamento##lc') then agir(ctx, ui, D.pagarLicenciamento, car) end
      end
    end)
    imgui.PopID()
  end
end

return M
