-- devremoto/ui/posto.lua - Bomba de combustível: visor LCD de 7 segmentos, botões de grau e teclado de valor.
-- ctx.F (combustivel), ctx.abastecer(carId, tipo, modo, meio). O abastecimento "enche" aos poucos (visor contando)
-- e só no fim cobra e grava. Text* sempre com '%s'.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4

local function u32(c) return T.u32(c) end
local function cor(r, g, b, a) return V4(r, g, b, a or 1) end

local C = {
  carcaca = cor(0.10, 0.11, 0.14), visor = cor(0.04, 0.09, 0.07), led = cor(0.36, 0.96, 0.56), ledFraco = cor(0.36, 0.96, 0.56, 0.07),
  ambar = cor(1.0, 0.74, 0.22), ambarFraco = cor(1.0, 0.74, 0.22, 0.07), vermelho = cor(0.86, 0.17, 0.15), branco = cor(1, 1, 1),
  suave = cor(1, 1, 1, 0.55),
}

local GRAUS = {                                    -- cor do botão de cada combustível (como nas bombas)
  gasolina = cor(0.20, 0.62, 0.34), aditivada = cor(0.18, 0.46, 0.86), etanol = cor(0.95, 0.72, 0.16),
}

local function texto(dl, txt, x, y, tam, col, centro)
  local font = imgui.GetFont()
  if centro then
    local base = imgui.CalcTextSize(txt)
    local esc = tam / imgui.GetFontSize()
    x, y = x - base.x * esc / 2, y - base.y * esc / 2
  end
  dl:AddTextFontPtr(font, tam, V2(x, y), u32(col), txt)
end

-- ---------------- 7 segmentos ----------------
local SEG = { ['0'] = 'abcdef', ['1'] = 'bc', ['2'] = 'abdeg', ['3'] = 'abcdg', ['4'] = 'bcfg', ['5'] = 'acdfg',
  ['6'] = 'acdefg', ['7'] = 'abc', ['8'] = 'abcdefg', ['9'] = 'abcdfg', ['-'] = 'g', [' '] = '' }

local function digito(dl, x, y, w, h, t, ch, on, off)
  local liga = SEG[ch] or ''
  local m = h / 2
  local partes = {
    a = { x + t, y, x + w - t, y + t }, b = { x + w - t, y + t, x + w, m + y - t / 2 },
    c = { x + w - t, m + y + t / 2, x + w, y + h - t }, d = { x + t, y + h - t, x + w - t, y + h },
    e = { x, m + y + t / 2, x + t, y + h - t }, f = { x, y + t, x + t, m + y - t / 2 },
    g = { x + t, m + y - t / 2, x + w - t, m + y + t / 2 },
  }
  for nome, r in pairs(partes) do
    local aceso = liga:find(nome, 1, true) ~= nil
    dl:AddRectFilled(V2(r[1], r[2]), V2(r[3], r[4]), u32(aceso and on or off), 1.5, 15)
  end
end

-- escreve `txt` alinhado à direita em `casas` posições (o ponto não ocupa casa)
local function seg7(dl, xDir, y, w, h, t, txt, casas, on, off)
  local gap = w * 0.28
  local larg = casas * (w + gap)
  local x = xDir - larg
  -- posições vazias (apagadas) à esquerda
  local chars = {}
  for ch in txt:gmatch('.') do chars[#chars + 1] = ch end
  local nd = 0
  for _, ch in ipairs(chars) do if ch ~= '.' then nd = nd + 1 end end
  for _ = 1, casas - nd do digito(dl, x, y, w, h, t, ' ', on, off); x = x + w + gap end
  for _, ch in ipairs(chars) do
    if ch == '.' then
      dl:AddRectFilled(V2(x - gap * 0.85, y + h - t), V2(x - gap * 0.85 + t, y + h), u32(on), 1, 15)
    else
      digito(dl, x, y, w, h, t, ch, on, off); x = x + w + gap
    end
  end
end

-- ---------------- botão desenhado ----------------
local function botao(id, w, h, rotulo, sub, base, sel, desligado)
  local dl = imgui.GetWindowDrawList()
  local clicou = imgui.InvisibleButton(id, V2(w, h))
  local p = imgui.GetItemRectMin()        -- depois do botão: o SameLine do tema é adiado e o cursor lido antes ficava errado
  local hover = imgui.IsItemHovered()
  local a = sel and 1.0 or (hover and 0.55 or 0.30)
  if desligado then a = 0.15 end
  dl:AddRectFilled(p, V2(p.x + w, p.y + h), u32(cor(base.x, base.y, base.z, a)), 9, 15)
  dl:AddRect(p, V2(p.x + w, p.y + h), u32(sel and C.branco or cor(1, 1, 1, 0.18)), 9, 15, sel and 2.5 or 1)
  if sub then
    texto(dl, rotulo, p.x + w / 2, p.y + h * 0.36, 16, C.branco, true)
    texto(dl, sub, p.x + w / 2, p.y + h * 0.70, 12, cor(1, 1, 1, 0.85), true)
  else
    texto(dl, rotulo, p.x + w / 2, p.y + h / 2, 16, C.branco, true)
  end
  if sel then dl:AddCircleFilled(V2(p.x + 12, p.y + 12), 4.5, u32(C.branco), 12) end     -- luz do bico selecionado
  return clicou and not desligado
end

local function rotuloSecao(txt)
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  texto(dl, txt, p.x, p.y + 2, 12, C.suave, false)
  imgui.Dummy(V2(10, 18))
end

local function desenhar(ctx, ui)
  local c, F, CR = ctx.c(), ctx.F, ctx.CR
  local car = CR.achar(c, ui.carro)
  local posto = ui.posto
  if not car or not posto then ui.aberto[0] = false return end
  local def = CR.POR_ID[car.tipo]
  local resX, resY = getScreenResolution()
  local W = math.min(580, resX * 0.92)
  imgui.SetNextWindowPos(V2(resX / 2, resY / 2), imgui.Cond.Always, V2(0.5, 0.5))
  imgui.SetNextWindowSize(V2(W, math.min(690, resY * 0.95)), imgui.Cond.Always)
  imgui.PushStyleColor(imgui.Col.WindowBg, C.carcaca)
  if imgui.Begin('Posto##posto', nil, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoSavedSettings + imgui.WindowFlags.NoTitleBar) then
    local dl = imgui.GetWindowDrawList()
    local p0 = imgui.GetCursorScreenPos()
    local larg = imgui.GetContentRegionAvail().x

    -- faixa do posto
    dl:AddRectFilled(p0, V2(p0.x + larg, p0.y + 58), u32(C.vermelho), 10, 15)
    dl:AddRectFilled(V2(p0.x, p0.y + 40), V2(p0.x + larg, p0.y + 58), u32(cor(0.62, 0.10, 0.09)), 10, 12)
    dl:AddCircleFilled(V2(p0.x + 32, p0.y + 29), 20, u32(C.branco), 28)
    dl:AddRectFilled(V2(p0.x + 25, p0.y + 19), V2(p0.x + 36, p0.y + 40), u32(C.vermelho), 2, 15)
    dl:AddRectFilled(V2(p0.x + 27, p0.y + 22), V2(p0.x + 34, p0.y + 27), u32(C.branco), 1, 15)
    dl:AddLine(V2(p0.x + 36, p0.y + 24), V2(p0.x + 40, p0.y + 27), u32(C.vermelho), 2)
    dl:AddLine(V2(p0.x + 40, p0.y + 27), V2(p0.x + 40, p0.y + 35), u32(C.vermelho), 2)
    texto(dl, posto.nome:upper(), p0.x + 62, p0.y + 8, 20, C.branco, false)
    texto(dl, string.format('%s  •  placa %s', car.nome, car.placa), p0.x + 62, p0.y + 33, 13, cor(1, 1, 1, 0.85), false)
    imgui.Dummy(V2(10, 66))

    -- andamento do abastecimento (visor conta)
    local en = ui.enchendo
    local litrosMostra, custoMostra, pctMostra = 0, 0, car.combustivel or 0
    local litros = F.litrosPara(car, def, ui.tipo, ui.modo)
    local custo = F.custo(ui.tipo, litros)
    local preco = F.POR_ID[ui.tipo].preco
    if en then
      local p = math.min(1, (os.clock() - en.t0) / en.dur)
      litrosMostra, custoMostra = en.litros * p, en.custo * p
      pctMostra = en.pct0 + (en.pct1 - en.pct0) * p
      ui.prog = p
      if p >= 1 then
        ui.enchendo = nil
        ctx.abastecer(car.id, en.tipo, en.modo, en.meio)
      end
    else
      litrosMostra, custoMostra = litros, custo
    end

    -- visor LCD
    local pv = imgui.GetCursorScreenPos()
    local altV = 170
    dl:AddRectFilled(pv, V2(pv.x + larg, pv.y + altV), u32(cor(0.02, 0.03, 0.04)), 12, 15)
    dl:AddRectFilled(V2(pv.x + 6, pv.y + 6), V2(pv.x + larg - 6, pv.y + altV - 6), u32(C.visor), 9, 15)
    texto(dl, 'TOTAL A PAGAR  R$', pv.x + 20, pv.y + 14, 12, C.suave, false)
    seg7(dl, pv.x + larg - 24, pv.y + 32, 34, 62, 6, string.format('%.2f', custoMostra), 6, C.led, C.ledFraco)
    texto(dl, 'LITROS', pv.x + 20, pv.y + 108, 12, C.suave, false)
    seg7(dl, pv.x + larg / 2 - 18, pv.y + 124, 18, 32, 3.5, string.format('%.2f', litrosMostra), 5, C.ambar, C.ambarFraco)
    texto(dl, 'R$ / LITRO', pv.x + larg / 2 + 10, pv.y + 108, 12, C.suave, false)
    seg7(dl, pv.x + larg - 24, pv.y + 124, 18, 32, 3.5, string.format('%.2f', preco), 4, C.ambar, C.ambarFraco)
    imgui.Dummy(V2(10, altV + 8))

    -- tanque: barra de blocos
    local pt = imgui.GetCursorScreenPos()
    local n = 25
    local celula = (larg - 4) / n
    local baixo = pctMostra <= F.AVISO_PCT
    texto(dl, string.format('TANQUE  %.0f%%   •   %.1f L   •   autonomia %.0f km', pctMostra, def and (pctMostra / 100 * (def.tanque or 50)) or 0,
      F.autonomia({ combustivel = pctMostra, tipo_comb = car.tipo_comb, tipo = car.tipo }, def)), pt.x, pt.y, 12, baixo and cor(1, 0.45, 0.45) or C.suave, false)
    for i = 1, n do
      local acesa = (i / n) * 100 <= pctMostra + 0.01
      local x = pt.x + 2 + (i - 1) * celula
      dl:AddRectFilled(V2(x, pt.y + 18), V2(x + celula - 3, pt.y + 32), u32(acesa and (baixo and cor(0.95, 0.30, 0.30) or C.led) or cor(1, 1, 1, 0.08)), 2, 15)
    end
    imgui.Dummy(V2(10, 40))

    local ocupado = en ~= nil
    -- grau do combustível
    rotuloSecao('COMBUSTÍVEL')
    local wb = (larg - 16) / 3
    for i, f in ipairs(F.COMBUSTIVEIS) do
      if i > 1 then imgui.SameLine(0, 8) end
      if botao('g' .. i, wb, 52, f.nome:upper(), string.format('R$ %.2f / L', f.preco), GRAUS[f.id] or C.led, ui.tipo == f.id, ocupado) then ui.tipo = f.id end
    end
    -- valor
    rotuloSecao('QUANTO')
    local opc = { { 'cheio', 'COMPLETAR' }, { 50, 'R$ 50' }, { 100, 'R$ 100' }, { 200, 'R$ 200' } }
    local wk = (larg - 24) / 4
    for i, m in ipairs(opc) do
      if i > 1 then imgui.SameLine(0, 8) end
      if botao('m' .. i, wk, 44, m[2], nil, cor(0.40, 0.44, 0.52), ui.modo == m[1], ocupado) then ui.modo = m[1] end
    end
    -- pagamento
    rotuloSecao('PAGAMENTO')
    local wp = (larg - 8) / 2
    for i, m in ipairs({ { 'debito', 'CONTA / DINHEIRO' }, { 'credito', 'CARTÃO DE CRÉDITO' } }) do
      if i > 1 then imgui.SameLine(0, 8) end
      if botao('p' .. i, wp, 40, m[2], nil, cor(0.40, 0.44, 0.52), ui.meio == m[1], ocupado) then ui.meio = m[1] end
    end
    imgui.Dummy(V2(10, 6))
    local msg, tipo = ctx.mensagem()
    if msg then T.cor_txt(tipo == 'ok' and T.cor.verde or tipo == 'erro' and T.cor.vermelho or T.cor.amarelo, msg) end
    T.suave(string.format('Conta $%s  •  dinheiro $%s', ctx.U.dinheiro(ctx.saldo()), ctx.U.dinheiro(ctx.carteira())))
    imgui.Dummy(V2(10, 2))
    -- ação
    if ocupado then
      if botao('parar', larg, 46, string.format('PARAR  (%d%%)', math.floor((ui.prog or 0) * 100)), nil, C.vermelho, true, false) then
        local parcial = math.floor(en.custo * (ui.prog or 0))
        ui.enchendo = nil
        if parcial >= 1 then ctx.abastecer(car.id, en.tipo, parcial, en.meio) end
      end
    else
      if botao('iniciar', larg, 46, 'INICIAR ABASTECIMENTO', nil, cor(0.20, 0.72, 0.38), true, litros < 0.5) then
        ui.enchendo = { t0 = os.clock(), dur = math.min(5.0, 0.9 + litros * 0.07), litros = litros, custo = custo, tipo = ui.tipo,
          modo = ui.modo, meio = ui.meio, pct0 = car.combustivel or 0,
          pct1 = math.min(100, (car.combustivel or 0) + litros / ((def and def.tanque) or 50) * 100) }
        ui.prog = 0
      end
    end
    imgui.Dummy(V2(10, 4))
    if botao('sair', larg, 34, 'SAIR DO POSTO', nil, cor(0.40, 0.44, 0.52), false, ocupado) then ui.aberto[0] = false end
  end
  imgui.End()
  imgui.PopStyleColor(1)
end

function M.criar(ctx)
  local ui = { aberto = imgui.new.bool(false), carro = nil, posto = nil, tipo = 'gasolina', modo = 'cheio', meio = 'debito', enchendo = nil }
  function ui.abrir(carroId, posto) ui.carro, ui.posto, ui.enchendo = carroId, posto, nil; ui.aberto[0] = true end
  function ui.fechar() ui.aberto[0] = false; ui.enchendo = nil end
  function ui.estaAberto() return ui.aberto[0] end
  local sub = imgui.OnFrame(function() return ui.aberto[0] and not isPauseMenuActive() end, function()
    local ok = T.protegido('posto', desenhar, ctx, ui)
    if not ok then ui.aberto[0] = false end
  end)
  sub.LockPlayer = true
  return ui
end

return M
