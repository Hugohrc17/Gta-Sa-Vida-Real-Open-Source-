-- devremoto/ui/apps.lua - Apps do DevPhone. Cada app: function(ctx, ui).
-- Funções do jogo chegam por ctx (posicao, estacao, gps, destinoMapa, distancia, procurado, vida, colete...).

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local Pg = require 'devremoto.ui.paginas'
local BancoUI = require 'devremoto.ui.banco_ui'
local I = require 'devremoto.ui.icones'

local A = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4

local function agirMsg(ctx, fn)
  ctx.agir(function()
    local ok, msg = fn()
    return { msg = msg, tipo = ok and 'ok' or 'erro' }
  end)
end

------------------------------------------------------------------------
A.telefone = function(ctx, ui)
  local c = ctx.c()
  T.titulo('Contatos', 1.1)
  local contatos = { { 'Mãe', 'mae' } }
  if c.emprego then contatos[#contatos + 1] = { 'Chefe - ' .. c.emprego.empresa, 'chefe_saida' } end
  for i, ct in ipairs(contatos) do
    imgui.PushIDInt(i)
    T.cartao('ct', 44, function()
      T.cor_txt(T.cor.texto, ct[1])
      imgui.SameLine(imgui.GetContentRegionAvail().x - 60)
      if T.botaoVerde('Ligar') then ctx.ligar(ct[2], ct[1]) end
    end)
    imgui.PopID()
  end
  imgui.Spacing()
  T.titulo('Recentes', 1.1)
  local rec = c.celular.recentes
  if #rec == 0 then T.suave('Nenhuma ligação.') end
  for _, r in ipairs(rec) do
    local cor = r.tipo == 'perdida' and T.cor.vermelho or T.cor.texto
    local _, h, m = ctx.U.relogio(r.quando)
    T.cor_txt(cor, r.nome)
    T.suave(string.format('   %s  •  %02d:%02d', r.tipo, h, m))
  end
end

------------------------------------------------------------------------
A.zap = function(ctx, ui)
  local c = ctx.c()
  local CL = ctx.CL
  local zap = c.celular.zap
  if ui.zapContato then
    local t
    for _, x in ipairs(zap) do if x.contato == ui.zapContato then t = x end end
    if not t then ui.zapContato = nil return end
    t.nao_lidas = 0
    if T.botao('< Conversas') then ui.zapContato = nil return end
    imgui.SameLine(); T.cor_txt(T.cor.texto, t.contato)
    imgui.Separator()
    local alturaResp = t.respostas and (#t.respostas * 34 + 8) or 0
    T.beginChild('conversa', V2(0, -alturaResp), false, 0)
    local largura = imgui.GetContentRegionAvail().x
    local dl = imgui.GetWindowDrawList()
    for _, m in ipairs(t.msgs) do
      local eu = m.de == 'eu'
      local maxw = largura * 0.78
      local tam = imgui.CalcTextSize(m.texto, nil, false, maxw - 16)
      local w, h = math.min(maxw, tam.x + 16), tam.y + 12
      local x0 = eu and (largura - w) or 0
      imgui.SetCursorPosX(x0)
      local p = imgui.GetCursorScreenPos()
      dl:AddRectFilled(p, V2(p.x + w, p.y + h), T.u32(eu and V4(0.10, 0.45, 0.30, 1) or V4(0.20, 0.22, 0.27, 1)), 10, 15)
      imgui.SetCursorPosX(x0 + 8)
      imgui.SetCursorPosY(imgui.GetCursorPosY() + 6)
      imgui.PushTextWrapPos(imgui.GetCursorPosX() + w - 16)
      T.wrap(m.texto)
      imgui.PopTextWrapPos()
      imgui.Dummy(V2(0, 6))
    end
    imgui.EndChild()
    if t.respostas then
      for i, r in ipairs(t.respostas) do
        imgui.PushIDInt(i)
        if T.botaoPrimario(r[1], V2(-1, 30)) then
          local contato = t.contato
          ctx.agir(function()
            local msg, custo = CL.responderZap(c, contato, i)
            if custo and custo > 0 then ctx.debitar(custo, 'Pix para ' .. contato) end
            return msg and { msg = msg, tipo = 'info' } or nil
          end)
        end
        imgui.PopID()
      end
    end
    return
  end
  if #zap == 0 then T.suave('Nenhuma conversa.') end
  for i, t in ipairs(zap) do
    imgui.PushIDInt(i)
    local ultima = t.msgs[#t.msgs]
    local rot = t.contato .. (t.nao_lidas > 0 and string.format('  (%d)', t.nao_lidas) or '')
    if imgui.Selectable(rot .. '##zap', false, 0, V2(0, 0)) then ui.zapContato = t.contato end
    if ultima then
      local prev = ultima.texto
      if #prev > 42 then prev = prev:sub(1, 40) .. '...' end
      T.suave('   ' .. prev)
    end
    imgui.Separator()
    imgui.PopID()
  end
end

------------------------------------------------------------------------
local function listaDestinos(ctx)
  local c = ctx.c()
  local d = {}
  local est = ctx.estacao()
  if est then d[#d + 1] = { nome = 'Minha estação de trabalho', x = est.x, y = est.y, z = est.z, interior = est.interior, exato = true } end
  for i, l in ipairs(c.celular.locais) do
    d[#d + 1] = { nome = l.nome, x = l.x, y = l.y, z = l.z, interior = l.interior, exato = true, idx = i }
  end
  return d
end

A.mapa = function(ctx, ui)
  local c = ctx.c()
  local CL = ctx.CL
  T.titulo('Mapa', 1.1)
  local x, y, z, int = ctx.posicao()
  T.suave(string.format('Você está em %.0f, %.0f%s', x, y, int ~= 0 and ('  (interior ' .. int .. ')') or ''))
  if T.botaoPrimario('Salvar onde estou') then
    agirMsg(ctx, function() local px, py, pz, pi = ctx.posicao() return CL.salvarLocal(c, px, py, pz, pi) end)
  end
  imgui.Separator()
  for i, d in ipairs(listaDestinos(ctx)) do
    imgui.PushIDInt(i)
    T.cartao('loc', 66, function()
      T.cor_txt(T.cor.texto, d.nome)
      T.suave(string.format('%.0f m daqui', ctx.distancia(d.x, d.y, d.z)))
      if T.botao('Marcar no GPS') then ctx.gps(d.x, d.y, d.z) end
      imgui.SameLine()
      if T.botao('Chamar corrida') then ui.pagina = 'corrida' end
      if d.idx then
        imgui.SameLine()
        if T.botaoVermelho('Apagar') then local idx = d.idx; ctx.agir(function() CL.removerLocal(c, idx) end) end
      end
    end)
    imgui.PopID()
  end
  T.suave('Dica: marque um ponto no mapa do jogo (ESC > Mapa) e chame uma corrida até ele pelo app Corrida.')
end

------------------------------------------------------------------------
A.corrida = function(ctx, ui)
  local c = ctx.c()
  local CL = ctx.CL
  local desconto = ctx.B.nivelDef(c).desconto
  T.titulo('Corrida', 1.1)
  local cor = c.celular.corrida
  if cor then
    T.cartao('corr', 90, function()
      T.cor_txt(T.cor.verde, 'Motorista a caminho!')
      T.txt('Destino: ' .. cor.destino.nome)
      T.suave(string.format('Chega em %d min  •  $%d', math.max(0, cor.chega - c.agora), cor.preco))
      if T.botaoVermelho('Cancelar (sem reembolso)') then ctx.agir(function() CL.cancelarCorrida(c) end) end
    end)
    return
  end
  if desconto > 0 then T.cor_txt(T.cor.amarelo, string.format('Desconto Ipê Bank %s: %d%%', ctx.B.nivelDef(c).nome, math.floor(desconto * 100))) end
  if ctx.procurado() then T.cor_txt(T.cor.vermelho, 'Nenhum motorista aceita corridas de quem está sendo procurado pela polícia.') return end
  local destinos = listaDestinos(ctx)
  local ok, mx, my = ctx.destinoMapa()
  if ok then table.insert(destinos, 1, { nome = 'Ponto marcado no mapa', x = mx, y = my, z = nil, interior = 0 }) end
  if #destinos == 0 then T.suave('Salve locais no app Mapa ou marque um ponto no mapa do jogo.') end
  for i, d in ipairs(destinos) do
    imgui.PushIDInt(i)
    local dist = ctx.distancia(d.x, d.y, d.z or 0)
    local preco = CL.precoCorrida(c, dist, desconto)
    T.cartao('dest', 60, function()
      T.cor_txt(T.cor.texto, d.nome)
      T.suave(string.format('%.1f km  •  $%d', dist / 1000, preco))
      if T.botaoVerde('Pedir corrida') then ctx.chamarCorrida(d, preco) end
    end)
    imgui.PopID()
  end
end

------------------------------------------------------------------------
A.rango = function(ctx, ui)
  local c = ctx.c()
  local CL = ctx.CL
  local desconto = ctx.B.nivelDef(c).desconto
  T.titulo('Rango', 1.1)
  T.suave('Delivery: a comida chega onde você estiver.')
  for _, p in ipairs(c.celular.pedidos) do
    T.cor_txt(T.cor.verde, string.format('A caminho: %s (%d min)', p.nome, math.max(0, p.chega - c.agora)))
  end
  for i, item in ipairs(CL.cardapio) do
    imgui.PushIDInt(i)
    local preco = math.floor(item.preco * (1 - desconto) + 0.5)
    T.cartao('rg', 62, function()
      T.cor_txt(T.cor.texto, item.nome)
      local ef = {}
      if item.vida then ef[#ef + 1] = '+' .. item.vida .. ' vida' end
      if item.energia then ef[#ef + 1] = '+' .. item.energia .. ' energia' end
      if item.fome then ef[#ef + 1] = '+' .. item.fome .. ' fome' end
      if item.cafe then ef[#ef + 1] = '+' .. item.cafe .. ' cafés' end
      T.suave(table.concat(ef, '  •  ') .. string.format('  •  %d min', item.tempo))
      if T.botaoPrimario(string.format('Pedir $%d', preco)) then
        local id = item.id
        ctx.agir(function()
          if ctx.saldo() < preco then return { msg = 'Saldo insuficiente.', tipo = 'erro' } end
          local ok, msg = CL.pedirComida(c, id)
          if ok then ctx.debitar(preco, 'Rango: ' .. item.nome) end
          return { msg = msg, tipo = ok and 'ok' or 'erro' }
        end)
      end
    end)
    imgui.PopID()
  end
end

------------------------------------------------------------------------
A.agenda = function(ctx, ui)
  local c = ctx.c()
  T.titulo('Agenda', 1.1)
  local itens = ctx.CL.agenda(c)
  if #itens == 0 then T.suave('Nada agendado. Aproveite!') end
  for _, it in ipairs(itens) do
    local falta = it.quando - c.agora
    T.cor_txt(it.acao and T.cor.amarelo or T.cor.texto, it.texto)
    T.suave('   em ' .. ctx.U.textoPrazo(falta))
  end
  if c.emprego then
    imgui.Separator()
    T.txt(string.format('Expediente de hoje: %s de %dh', ctx.U.horasMin(c.minutos_hoje), ctx.T.limiteHoje(c) / 60))
    T.txt(string.format('Próxima avaliação: %d meses de casa', c.emprego.prox_avaliacao))
  end
end

------------------------------------------------------------------------
A.saude = function(ctx, ui)
  local c = ctx.c()
  T.titulo('Saúde', 1.1)
  local vida, colete = ctx.vida(), ctx.colete()
  T.barra('Vida', math.min(1, vida / 100), vida < 30 and T.cor.vermelho or T.cor.verde, tostring(vida))
  T.barra('Colete', math.min(1, colete / 100), T.cor.destaque, tostring(colete))
  local e = c.atributos.energia
  T.barra('Energia', e / 100, e < 25 and T.cor.vermelho or T.cor.amarelo, string.format('%d%%', e))
  T.suave(string.format('Cafés: %d', c.inventario.cafe or 0))
  imgui.Spacing()
  local NEC = ctx.NEC
  if NEC.ATIVO then
  local hum = NEC.humor(c)
  T.barra('Humor: ' .. NEC.rotuloHumor(hum), hum / 100, hum < 35 and T.cor.vermelho or hum < 55 and T.cor.amarelo or T.cor.verde, string.format('%d%%', math.floor(hum)))
  for _, b in ipairs(NEC.BARRAS) do
    local v = NEC.valor(c, b.id)
    T.barra(b.nome, v / 100, v < 25 and T.cor.vermelho or v < 50 and T.cor.amarelo or T.cor.verde, string.format('%d%%', math.floor(v)))
  end
  if ctx.dormir then
    if T.botaoPrimario('Dormir em casa (até 7h)') then ctx.dormir() end
  end
  end
  imgui.Spacing()
  if c.emprego and c.emprego.saude then T.cor_txt(T.cor.verde, 'Plano de saúde ativo (vida cheia ao iniciar o expediente).')
  else T.suave('Sem plano de saúde. Vagas CLT costumam oferecer.') end
  if e < 40 then T.cor_txt(T.cor.amarelo, 'Energia baixa: peça um açaí ou energético no Rango.') end
  if T.botaoPrimario('Abrir Rango') then ui.pagina = 'rango' end
end

------------------------------------------------------------------------
A.calc = function(ctx, ui)
  ui.calc = ui.calc or { visor = '0', acc = nil, op = nil, novo = true }
  local k = ui.calc
  local largura = imgui.GetContentRegionAvail().x
  imgui.SetWindowFontScale((2.2) * T.base)
  local tw = imgui.CalcTextSize(k.visor).x
  imgui.SetCursorPosX(math.max(0, largura - tw))
  T.txt(k.visor)
  imgui.SetWindowFontScale(T.base)
  imgui.Spacing()
  local teclas = { { 'C', '+/-', '%', '/' }, { '7', '8', '9', 'x' }, { '4', '5', '6', '-' }, { '1', '2', '3', '+' }, { '0', '.', '', '=' } }
  local w = (largura - 3 * 8) / 4
  for _, linha in ipairs(teclas) do
    for j, t in ipairs(linha) do
      if j > 1 then imgui.SameLine(0, 8) end
      if t == '' then imgui.Dummy(V2(w, 52)) else
        local op = t == '/' or t == 'x' or t == '-' or t == '+' or t == '='
        if op then imgui.PushStyleColor(imgui.Col.Button, V4(0.95, 0.60, 0.15, 1)) end
        imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 26)
        if imgui.Button(t .. '##calc', V2(w, 52)) then
          local v = tonumber(k.visor) or 0
          if t:match('%d') then
            k.visor = (k.novo or k.visor == '0') and t or (k.visor .. t)
            k.novo = false
          elseif t == '.' then
            if k.novo then k.visor = '0.'; k.novo = false elseif not k.visor:find('%.') then k.visor = k.visor .. '.' end
          elseif t == 'C' then k.visor, k.acc, k.op, k.novo = '0', nil, nil, true
          elseif t == '+/-' then k.visor = tostring(-v)
          elseif t == '%' then k.visor = tostring(v / 100)
          else
            if k.op and k.acc and not k.novo then v = ctx.CL.calcular(k.acc, k.op, v) end
            local s = string.format('%.10g', v)
            k.visor = s
            k.acc, k.op, k.novo = v, (t ~= '=' and t or nil), true
          end
        end
        imgui.PopStyleVar(1)
        if op then imgui.PopStyleColor(1) end
      end
    end
  end
end

------------------------------------------------------------------------
A.ajustes = function(ctx, ui)
  local c = ctx.c()
  local cc = c.celular
  local CL = ctx.CL
  T.titulo('Ajustes', 1.1)
  T.txt('Papel de parede')
  local dl = imgui.GetWindowDrawList()
  for i, w in ipairs(CL.wallpapers) do
    if (i - 1) % 3 ~= 0 then imgui.SameLine(0, 8) end
    local p = imgui.GetCursorScreenPos()
    if imgui.InvisibleButton('wp' .. i, V2(80, 60)) then cc.wallpaper = i end
    dl:AddRectFilledMultiColor(p, V2(p.x + 80, p.y + 60), T.u32(V4(w.a[1], w.a[2], w.a[3], 1)), T.u32(V4(w.a[1], w.a[2], w.a[3], 1)),
      T.u32(V4(w.b[1], w.b[2], w.b[3], 1)), T.u32(V4(w.b[1], w.b[2], w.b[3], 1)))
    if cc.wallpaper == i then dl:AddRect(p, V2(p.x + 80, p.y + 60), T.u32(T.cor.amarelo), 6, 15, 3) end
  end
  imgui.Spacing()
  T.txt('Sons de notificação: ' .. (cc.som and 'ligados' or 'desligados'))
  imgui.SameLine(); if T.botao('Trocar##som') then cc.som = not cc.som end
  T.txt('Economia de bateria: ' .. (cc.economia and 'ligada' or 'desligada'))
  imgui.SameLine(); if T.botao('Trocar##eco') then cc.economia = not cc.economia end
  if ctx.hudDinheiro then
    T.txt('Dinheiro no HUD do jogo: ' .. (ctx.hudDinheiro() and 'escondido' or 'visível'))
    imgui.SameLine(); if T.botao('Trocar##hud') then ctx.alternarHudDinheiro() end
    T.suave('Com ele escondido, veja seu dinheiro no widget do Ipê Bank.')
  end
  T.barra('Bateria', cc.bateria / 100, cc.bateria < 20 and T.cor.vermelho or T.cor.verde, string.format('%d%%', cc.bateria))
  T.suave('A bateria carrega quando você está no PC ou dentro de um carro.')
  imgui.Separator()
  T.txt('Sobre')
  T.suave('DevPhone 17 Pro Max  •  DevOS Mobile 3.0')
  T.suave('Tecla para abrir: ' .. (ctx.teclaCelularNome or 'P'))
end

------------------------------------------------------------------------
-- Apps que reaproveitam páginas do DevOS
A.email = function(ctx, ui) Pg.email(ctx, ui) end
A.devlink = function(ctx, ui)
  if imgui.BeginTabBar('dl_abas', 0) then
    if imgui.BeginTabItem('Vagas', nil, 0) then Pg.vagas(ctx, ui); imgui.EndTabItem() end
    if imgui.BeginTabItem('Perfil', nil, 0) then Pg.perfil(ctx, ui); imgui.EndTabItem() end
    imgui.EndTabBar()
  end
end
A.trabalho = function(ctx, ui) Pg.trabalho(ctx, ui) end
A.loja = function(ctx, ui) Pg.devshop(ctx, ui) end
A.banco = function(ctx, ui) BancoUI.desenhar(ctx, ui) end
A.bolsa = function(ctx, ui) BancoUI.desenhar(ctx, ui, 'investir') end

A.garagem = function(ctx, ui)
  local c = ctx.c()
  local CR, U = ctx.CR, ctx.U
  local DocUI = require 'devremoto.ui.documentos_ui'
  DocUI.abas(ctx, ui, c)
  if ui.garAba == 'cnh' then DocUI.cnh(ctx, ui) return end
  if ui.garAba == 'multas' then DocUI.multas(ctx, ui) return end
  if ui.garAba == 'impostos' then DocUI.impostos(ctx, ui) return end
  if ui.garAba == 'comprar' then ui.co = ui.co or {}; require('devremoto.ui.concessionaria').online(ctx, ui.co, c) return end
  local lista = CR.ativos(c)
  T.suave(string.format('%d de %d vagas na garagem  •  conta $%s', #lista, CR.max_carros, U.dinheiro(c.banco.saldo)))
  T.cartao('registrar', 78, function()
    T.cor_txt(T.cor.texto, 'Já tem um carro? Registre na garagem')
    -- o botão sempre aparece; fora do carro, ao clicar, o app explica o que fazer
    if T.botaoPrimario(string.format('Registrar o carro em que estou ($%s)', U.dinheiro(CR.taxa_emplacamento))) then ctx.registrarCarro() end
    if not (ctx.noCarro and ctx.noCarro()) then
      T.suave('Dica: entre no carro, abra este app e toque no botão.')
    end
  end)
  if #lista == 0 then
    T.wrap('Você ainda não tem carros. Visite uma concessionária: Otto\'s Autos e Wang Cars (San Fierro) ou Vegas Car Show (Las Venturas).')
    return
  end
  for _, car in ipairs(lista) do
    imgui.PushIDInt(car.id)
    T.cartao('mc', 262, function()
      local dl = imgui.GetWindowDrawList()
      local p = imgui.GetCursorScreenPos()
      I.carro(dl, V2(p.x + 28, p.y + 28), 56, car.modelo, (CR.POR_ID[car.tipo] or {}).cat)
      imgui.Dummy(V2(56, 56))
      imgui.SameLine(0, 10)
      imgui.BeginGroup()
      T.cor_txt(T.cor.texto, car.nome)
      T.suave('Placa ' .. car.placa)
      if car.entrega then T.cor_txt(T.cor.amarelo, CR.descricaoEntrega(c, car)) end
      T.suave(string.format('Valor de mercado $%s', U.dinheiro(CR.valorAtual(c, car))))
      imgui.EndGroup()
      T.barra('Estado', (car.estado or 100) / 100, (car.estado or 100) > 40 and T.cor.verde or T.cor.vermelho,
        string.format('%d%%  •  %.0f km', car.estado or 100, car.km or 0))
      do
        local defC = CR.POR_ID[car.tipo]
        if ctx.F and not ctx.F.eletrico(defC) then
          local pct = car.combustivel or 0
          T.barra('Combustível', pct / 100, pct > ctx.F.AVISO_PCT and T.cor.verde or T.cor.vermelho,
            string.format('%.0f%%  •  autonomia %.0f km', pct, ctx.F.autonomia(car, defC)))
        end
      end
      if car.financ then
        T.cor_txt(T.cor.amarelo, string.format('Financiado: %dx de $%s  •  deve $%s', car.financ.restantes,
          U.dinheiro(car.financ.parcela), U.dinheiro(CR.saldoDevedor(car))))
      else
        T.cor_txt(T.cor.verde, 'Quitado')
      end
      T.suave(car.seguro and 'Seguro ativo' or 'Sem seguro')
      if T.botaoPrimario('Localizar') then ctx.localizarCarro(car.id) end
      imgui.SameLine()
      if T.botao(car.seguro and 'Cancelar seguro' or 'Contratar seguro') then
        local id = car.id
        ctx.agir(function() local ok, msg = CR.alternarSeguro(c, id) return { msg = msg, tipo = ok and 'ok' or 'erro' } end)
      end
      if car.financ then
        imgui.SameLine()
        if T.botao('Negociar') then ui.negId = (ui.negId ~= car.id) and car.id or nil end
      end
      if car.financ then
        imgui.SameLine()
        if T.botao('Quitar') then
          local id = car.id
          ctx.agir(function() local ok, msg = CR.quitar(c, id) return { msg = msg, tipo = ok and 'ok' or 'erro' } end)
        end
      end
      imgui.SameLine()
      if T.botaoVermelho('Vender') then ctx.venderCarro(car.id) end
      imgui.SameLine()
      if T.botao('Pintar') then ui.pintarId = (ui.pintarId ~= car.id) and car.id or nil; ui.pintarCor = nil end
    end)
    if ui.negId == car.id then
      local op, motivo = CR.opcaoNegociar(c, car)
      T.cartao('neg', 150, function()
        if not op then T.suave(motivo or 'Sem proposta.') return end
        T.cor_txt(T.cor.texto, 'Proposta do Ipê Bank')
        T.suave(string.format('Hoje: %dx de $%s (deve $%s)', car.financ.restantes, U.dinheiro(car.financ.parcela), U.dinheiro(CR.saldoDevedor(car))))
        T.cor_txt(T.cor.amarelo, string.format('Acordo: %dx de $%s  (juros %.1f%% ao mês)', op.parcelas, U.dinheiro(op.parcela), op.juros * 100))
        T.suave(string.format('Entrada do acordo: 1 parcela ($%s). Zera os atrasos; score -20; só 1 vez.', U.dinheiro(op.entrada)))
        if T.botaoPrimario('Fechar acordo') then
          local id = car.id
          ctx.agir(function() local ok, msg = CR.negociar(c, id, ctx.carteira and ctx.carteira() or 0) return { msg = msg, tipo = ok and 'ok' or 'erro' } end)
          ui.negId = nil
        end
      end)
    end
    if ui.pintarId == car.id then
      T.cartao('pint', 118, function()
        T.suave(string.format('Pintura completa: $%s', U.dinheiro(CR.PINTURA)))
        ui.pintarCor = require('devremoto.ui.concessionaria').seletorCor(ctx, ui.pintarCor, 'pt', false)
        if ui.pintarCor and T.botaoPrimario('Pintar nesta cor') then ctx.pintarCarro(car.id, ui.pintarCor); ui.pintarId = nil end
      end)
    end
    imgui.PopID()
  end
end

A.imoveis = function(ctx, ui) require('devremoto.ui.imoveis_ui').desenhar(ctx, ui) end
A.tinder = function(ctx, ui) require('devremoto.ui.tinder_ui').desenhar(ctx, ui) end
A.role = function(ctx, ui) require('devremoto.ui.role_ui').desenhar(ctx, ui) end

A.nomes = {
  imoveis = 'Imóveis', tinder = 'Tinder', role = 'Rolê',
  telefone = 'Telefone', zap = 'Zap', email = 'E-mail', mapa = 'Mapa', devlink = 'DevLink', trabalho = 'Trabalho',
  garagem = 'Meu Carro', banco = 'Ipê Bank', bolsa = 'Bolsa', corrida = 'Corrida', rango = 'Rango', agenda = 'Agenda', loja = 'DevShop',
  saude = 'Saúde', calc = 'Calculadora', ajustes = 'Ajustes',
}

return A
