-- devremoto/ui/tema.lua - Tema visual do DevOS e componentes (cartões, etiquetas, barras, roleta).
-- API: docs/mimgui_api.md. Text* do imgui é printf: sempre passar '%s'.

local imgui = require 'mimgui'

local T = {}
T.base = 1   -- escala base da fonte (o celular muda isto enquanto desenha o conteúdo dos apps)
local V2, V4 = imgui.ImVec2, imgui.ImVec4

T.cor = {
  fundo      = V4(0.07, 0.08, 0.11, 0.98),
  painel     = V4(0.11, 0.12, 0.16, 1.00),
  cartao     = V4(0.14, 0.16, 0.21, 1.00),
  cartaoHover= V4(0.18, 0.20, 0.27, 1.00),
  borda      = V4(0.22, 0.25, 0.33, 1.00),
  texto      = V4(0.92, 0.93, 0.96, 1.00),
  suave      = V4(0.58, 0.62, 0.70, 1.00),
  destaque   = V4(0.36, 0.55, 1.00, 1.00),
  destaque2  = V4(0.46, 0.64, 1.00, 1.00),
  verde      = V4(0.30, 0.82, 0.52, 1.00),
  vermelho   = V4(0.95, 0.38, 0.40, 1.00),
  amarelo    = V4(1.00, 0.78, 0.28, 1.00),
  roxo       = V4(0.70, 0.50, 1.00, 1.00),
  laranja    = V4(1.00, 0.58, 0.25, 1.00),
}

local function u32(v) return imgui.ColorConvertFloat4ToU32(v) end
T.u32 = u32

-- BeginChild que herda a escala base da fonte (a escala do ImGui é por janela).
function T.beginChild(id, tam, borda, flags)
  local r = imgui.BeginChild(id, tam, borda, flags)
  if T.base ~= 1 then imgui.SetWindowFontScale(T.base) end
  return r
end

-- Executa fn protegida: um erro de Lua no meio do desenho deixaria o ImGui com janelas abertas e
-- derrubaria o jogo frames depois (o mimgui não protege). Aqui o erro vai para o moonloader.log.
local errosVistos = {}
function T.protegido(nome, fn, ...)
  local ok, err = xpcall(fn, debug.traceback, ...)
  if not ok then
    local chave = nome .. tostring(err):sub(1, 120)
    if not errosVistos[chave] then
      errosVistos[chave] = true
      print('[dev_remoto] ERRO na interface (' .. nome .. '): ' .. tostring(err))
    end
  end
  return ok
end

function T.aplicar()
  local s = imgui.GetStyle()
  s.WindowRounding, s.ChildRounding, s.FrameRounding = 12, 10, 7
  s.GrabRounding, s.TabRounding, s.ScrollbarRounding, s.PopupRounding = 7, 7, 8, 8
  s.WindowPadding = V2(14, 12)
  s.FramePadding = V2(10, 6)
  s.ItemSpacing = V2(8, 7)
  s.WindowBorderSize, s.ChildBorderSize, s.FrameBorderSize = 1, 0, 0
  s.WindowTitleAlign = V2(0.5, 0.5)
  s.ScrollbarSize = 10
  local c, col = s.Colors, imgui.Col
  c[col.WindowBg]        = T.cor.fundo
  c[col.ChildBg]         = T.cor.painel
  c[col.PopupBg]         = T.cor.painel
  c[col.Border]          = T.cor.borda
  c[col.Text]            = T.cor.texto
  c[col.TextDisabled]    = T.cor.suave
  c[col.TitleBg]         = T.cor.fundo
  c[col.TitleBgActive]   = T.cor.painel
  c[col.FrameBg]         = T.cor.cartao
  c[col.FrameBgHovered]  = T.cor.cartaoHover
  c[col.Button]          = V4(0.20, 0.24, 0.33, 1)
  c[col.ButtonHovered]   = V4(0.27, 0.32, 0.45, 1)
  c[col.ButtonActive]    = T.cor.destaque
  c[col.Header]          = V4(0.20, 0.27, 0.45, 1)
  c[col.HeaderHovered]   = V4(0.24, 0.32, 0.52, 1)
  c[col.HeaderActive]    = T.cor.destaque
  c[col.Separator]       = T.cor.borda
  c[col.PlotHistogram]   = T.cor.destaque
  c[col.ScrollbarBg]     = V4(0, 0, 0, 0)
  c[col.ScrollbarGrab]   = V4(0.25, 0.28, 0.36, 1)
  c[col.Tab]             = T.cor.cartao
  c[col.TabHovered]      = T.cor.cartaoHover
  c[col.TabActive]       = T.cor.destaque
end

------------------------------------------------------------------------
-- Texto
------------------------------------------------------------------------
function T.txt(s) imgui.Text('%s', s) end
function T.cor_txt(cor, s) imgui.TextColored(cor, '%s', s) end
function T.suave(s) imgui.TextColored(T.cor.suave, '%s', s) end
function T.wrap(s) imgui.TextWrapped('%s', s) end

function T.titulo(s, escala)
  imgui.SetWindowFontScale((escala or 1.35) * T.base)
  imgui.TextColored(T.cor.texto, '%s', s)
  imgui.SetWindowFontScale(T.base)
end

-- Etiqueta colorida arredondada na linha atual.
function T.badge(texto, cor)
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local tam = imgui.CalcTextSize(texto)
  local pad = V2(7, 2)
  local fim = V2(p.x + tam.x + pad.x * 2, p.y + tam.y + pad.y * 2)
  dl:AddRectFilled(p, fim, u32(V4(cor.x, cor.y, cor.z, 0.22)), 6, 15)
  dl:AddText(V2(p.x + pad.x, p.y + pad.y), u32(cor), texto)
  imgui.Dummy(V2(fim.x - p.x, fim.y - p.y))
end

function T.badges(lista)
  for i, b in ipairs(lista) do
    if i > 1 then imgui.SameLine(0, 5) end
    T.badge(b[1], b[2])
  end
end

-- Barra de progresso fina com rótulo à esquerda e valor à direita.
function T.barra(rotulo, frac, cor, valor)
  local largura = imgui.GetContentRegionAvail().x
  T.suave(rotulo)
  if valor then
    local tv = imgui.CalcTextSize(valor)
    imgui.SameLine(largura - tv.x)
    T.txt(valor)
  end
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local h = 7
  dl:AddRectFilled(p, V2(p.x + largura, p.y + h), u32(T.cor.cartao), 4, 15)
  local f = math.max(0, math.min(1, frac))
  if f > 0 then dl:AddRectFilled(p, V2(p.x + largura * f, p.y + h), u32(cor or T.cor.destaque), 4, 15) end
  imgui.Dummy(V2(largura, h + 2))
end

------------------------------------------------------------------------
-- Botões
------------------------------------------------------------------------
local function botaoCor(label, cor, tam)
  imgui.PushStyleColor(imgui.Col.Button, V4(cor.x * 0.75, cor.y * 0.75, cor.z * 0.75, 1))
  imgui.PushStyleColor(imgui.Col.ButtonHovered, cor)
  imgui.PushStyleColor(imgui.Col.ButtonActive, V4(cor.x * 0.6, cor.y * 0.6, cor.z * 0.6, 1))
  local r = imgui.Button(label, tam)
  imgui.PopStyleColor(3)
  return r
end
function T.botao(label, tam) return imgui.Button(label, tam) end
function T.botaoPrimario(label, tam) return botaoCor(label, T.cor.destaque, tam) end
function T.botaoVerde(label, tam) return botaoCor(label, T.cor.verde, tam) end
function T.botaoVermelho(label, tam) return botaoCor(label, T.cor.vermelho, tam) end

------------------------------------------------------------------------
-- Cartões (BeginChild com fundo próprio)
------------------------------------------------------------------------
function T.cartao(id, altura, fn)
  imgui.PushStyleColor(imgui.Col.ChildBg, T.cor.cartao)
  imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V2(12, 10))
  T.beginChild(id, V2(0, altura * T.base), false, 0)
  fn()
  imgui.EndChild()
  imgui.PopStyleVar(1)
  imgui.PopStyleColor(1)
end

-- Bloco de estatística: rótulo pequeno e valor grande.
function T.stat(rotulo, valor, cor)
  imgui.BeginGroup()
  T.suave(rotulo)
  imgui.SetWindowFontScale((1.25) * T.base)
  T.cor_txt(cor or T.cor.texto, valor)
  imgui.SetWindowFontScale(T.base)
  imgui.EndGroup()
end

------------------------------------------------------------------------
-- Roleta
------------------------------------------------------------------------
-- Cria o estado de uma roleta com resultado já definido (a lógica sorteia; a roleta só revela).
function T.novaRoleta(chance, aprovado, titulo)
  local margem = 0.08
  local verde = chance * 2 * math.pi
  local alvo
  if aprovado then
    alvo = verde * (margem + math.random() * (1 - 2 * margem))
  else
    alvo = verde + (2 * math.pi - verde) * (margem + math.random() * (1 - 2 * margem))
  end
  local voltas = 5
  return {
    chance = chance, aprovado = aprovado, titulo = titulo,
    inicio = imgui.GetTime(), dur = 3.6,
    rotFinal = -math.pi / 2 - alvo + voltas * 2 * math.pi,
  }
end

local function setor(dl, c, r, a0, a1, col)
  local passo = math.pi / 2
  local a = a0
  while a < a1 - 1e-4 do
    local b = math.min(a1, a + passo)
    dl:PathLineTo(c)
    dl:PathArcTo(c, r, a, b, 24)
    dl:PathFillConvex(col)
    a = b
  end
end

-- Desenha a roleta. Retorna true quando terminou de girar.
function T.roleta(rl, raio)
  raio = raio or 90
  local t = math.min(1, (imgui.GetTime() - rl.inicio) / rl.dur)
  local ease = 1 - (1 - t) ^ 3
  local rot = rl.rotFinal * ease
  local dl = imgui.GetWindowDrawList()
  local p = imgui.GetCursorScreenPos()
  local largura = imgui.GetContentRegionAvail().x
  local c = V2(p.x + largura / 2, p.y + raio + 14)
  local verde = rl.chance * 2 * math.pi

  dl:AddCircleFilled(c, raio + 6, u32(T.cor.borda), 64)
  setor(dl, c, raio, rot, rot + verde, u32(T.cor.verde))
  setor(dl, c, raio, rot + verde, rot + 2 * math.pi, u32(T.cor.vermelho))
  -- divisórias decorativas
  for i = 0, 11 do
    local a = rot + i * math.pi / 6
    dl:AddLine(c, V2(c.x + math.cos(a) * raio, c.y + math.sin(a) * raio), u32(V4(0, 0, 0, 0.18)), 1)
  end
  dl:AddCircleFilled(c, raio * 0.42, u32(T.cor.fundo), 48)
  local pct = string.format('%d%%', math.floor(rl.chance * 100 + 0.5))
  local tp = imgui.CalcTextSize(pct)
  dl:AddText(V2(c.x - tp.x / 2, c.y - tp.y / 2), u32(T.cor.texto), pct)
  -- ponteiro no topo
  local topo = c.y - raio - 4
  dl:AddTriangleFilled(V2(c.x - 11, topo - 14), V2(c.x + 11, topo - 14), V2(c.x, topo + 8), u32(T.cor.amarelo))

  imgui.Dummy(V2(largura, raio * 2 + 30))
  if t >= 1 then
    local txt = rl.aprovado and 'APROVADO!' or 'NÃO FOI DESSA VEZ'
    local cor = rl.aprovado and T.cor.verde or T.cor.vermelho
    imgui.SetWindowFontScale((1.5) * T.base)
    local tt = imgui.CalcTextSize(txt)
    imgui.SetCursorPosX((imgui.GetWindowSize().x - tt.x) / 2)
    T.cor_txt(cor, txt)
    imgui.SetWindowFontScale(T.base)
    return true
  end
  local txt = 'Girando...'
  local tt = imgui.CalcTextSize(txt)
  imgui.SetCursorPosX((imgui.GetWindowSize().x - tt.x) / 2)
  T.suave(txt)
  return false
end

------------------------------------------------------------------------
-- Quebra de linha automática de botões: no celular a largura é pequena e fileiras de botões "na mesma linha"
-- passavam da borda (e não dava para clicar nos que ficavam fora). O SameLine sem posição fica pendente até o próximo
-- item; se for um botão que não cabe na linha, ele desce para a linha de baixo.
------------------------------------------------------------------------
do
  local orig = {}
  local pend            -- { gap } do SameLine pendente
  local function real(gap)
    if gap then orig.SameLine(0, gap) else orig.SameLine() end
  end
  local function flush()
    if pend then local p = pend; pend = nil; real(p.gap) end
  end
  orig.SameLine = imgui.SameLine
  imgui.SameLine = function(off, gap)
    if off and off ~= 0 then flush(); orig.SameLine(off, gap) return end   -- posição absoluta: segue como era
    flush()
    pend = { gap = gap }
  end
  local function cabe(label, tam, gapPend)
    local ok, r = pcall(function()
      if tam and tam.x and tam.x ~= 0 then return true end
      local txt = tostring(label):gsub('##.*$', '')
      local w = imgui.CalcTextSize(txt).x + imgui.GetStyle().FramePadding.x * 2
      local ult = imgui.GetItemRectMax().x
      local dir = imgui.GetWindowPos().x + imgui.GetWindowContentRegionMax().x
      local gap = gapPend or imgui.GetStyle().ItemSpacing.x
      return ult + gap + w <= dir + 1
    end)
    return (not ok) or r == nil or r
  end
  orig.Button = imgui.Button
  imgui.Button = function(label, tam)
    if pend then
      local p = pend; pend = nil
      if cabe(label, tam, p.gap) then real(p.gap) end
    end
    return orig.Button(label, tam)
  end
  for _, nome in ipairs({ 'Text', 'TextColored', 'TextWrapped', 'TextDisabled', 'Dummy', 'BeginGroup', 'BeginChild', 'Selectable',
    'InvisibleButton', 'Checkbox', 'SliderFloat', 'SliderInt', 'InputText', 'ProgressBar', 'NewLine', 'Spacing', 'Separator',
    'Image', 'Combo', 'SmallButton' }) do
    local f = imgui[nome]
    if f then
      orig[nome] = f
      imgui[nome] = function(...) flush() return f(...) end
    end
  end
  -- quem lê a posição do cursor (para desenhar por cima) precisa do SameLine já aplicado
  for _, nome in ipairs({ 'GetCursorScreenPos', 'GetCursorPos', 'GetCursorPosX', 'GetCursorPosY' }) do
    local f = imgui[nome]
    if f then imgui[nome] = function(...) flush() return f(...) end end
  end
  for _, nome in ipairs({ 'EndChild', 'End', 'EndGroup', 'EndTabItem', 'EndTabBar', 'SetCursorPos', 'SetCursorPosX', 'SetCursorPosY', 'SetCursorScreenPos' }) do
    local f = imgui[nome]
    if f then imgui[nome] = function(...) pend = nil return f(...) end end
  end
end

function T.din(ctx, v) return '$' .. ctx.U.dinheiro(v) end

return T
