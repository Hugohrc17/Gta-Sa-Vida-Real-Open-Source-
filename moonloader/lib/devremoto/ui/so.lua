-- devremoto/ui/so.lua - Sistemas dos computadores: shell estilo Windows e estilo macOS.
-- Desenha a área de trabalho e a janela do app; o conteúdo do app vem de conteudo() (páginas do DevOS).
-- ui.so = 'windows' | 'mac'; ui.janelaAberta; ui.pagina; ui.maxim; ui.menu (iniciar/maçã aberto).

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local u32 = T.u32

local APPS = {
  { 'inicio', 'Painel', 'agenda' }, { 'email', 'E-mail', 'email' }, { 'vagas', 'Vagas', 'devlink' },
  { 'trabalho', 'Trabalho', 'trabalho' }, { 'devshop', 'DevShop', 'loja' }, { 'imoveis', 'Imóveis', 'imoveis' }, { 'banco', 'Ipê Bank', 'banco' },
  { 'perfil', 'Perfil', 'ajustes' },
}
local POR_ID = {}
for _, a in ipairs(APPS) do POR_ID[a[1]] = a end

local function cor(r, g, b, a) return u32(V4(r, g, b, a or 1)) end

local function area(ctx, id, x, y, w, h)
  imgui.SetCursorScreenPos(V2(x, y))
  local clicou = imgui.InvisibleButton(id, V2(w, h))
  return clicou, imgui.IsItemHovered()
end

local function emblema(ctx, app)
  local c = ctx.c()
  if app == 'email' then return ctx.E.naoLidos(c) end
  if app == 'vagas' then return #c.candidaturas end
end

local function abrirApp(ui, id)
  ui.setPagina(id)
  ui.menu = false
end

local function textoCentro(dl, txt, cx, y, tam, c)
  I.texto(dl, txt, cx, y, tam, c, true)
end

local function relogio(ctx)
  local c = ctx.c()
  local _, h, m = ctx.U.relogio(c.agora)
  return string.format('%02d:%02d', h, m), c.dia
end

------------------------------------------------------------------------
-- Janela do app (compartilhada): devolve o retângulo do corpo
------------------------------------------------------------------------
local function corpo(ctx, ui, conteudo, x, y, w, h, escondido)
  imgui.SetCursorScreenPos(V2(x, y))
  imgui.PushStyleColor(imgui.Col.ChildBg, T.cor.fundo)
  T.beginChild('so_corpo', V2(w, h), false, 0)
  if not escondido then conteudo() end
  imgui.EndChild()
  imgui.PopStyleColor(1)
end

------------------------------------------------------------------------
-- Windows
------------------------------------------------------------------------
local function windows(ctx, ui, conteudo, dl, x0, y0, x1, y1)
  local W, H = x1 - x0, y1 - y0
  local TB = 42
  -- papel de parede
  dl:AddRectFilledMultiColor(V2(x0, y0), V2(x1, y1 - TB), cor(0.05, 0.25, 0.60), cor(0.10, 0.45, 0.85),
    cor(0.02, 0.10, 0.35), cor(0.05, 0.20, 0.55))
  dl:AddCircleFilled(V2(x0 + W * 0.72, y0 + H * 0.38), H * 0.30, cor(1, 1, 1, 0.05), 48)
  dl:AddCircleFilled(V2(x0 + W * 0.72, y0 + H * 0.38), H * 0.18, cor(1, 1, 1, 0.06), 48)
  -- ícones da área de trabalho
  local c = ctx.c()
  for i, a in ipairs(APPS) do
    local col, lin = math.floor((i - 1) / 6), (i - 1) % 6
    local x, y = x0 + 16 + col * 92, y0 + 14 + lin * 88
    local clicou, hover = area(ctx, 'ic_' .. a[1], x, y, 84, 82)
    if hover then dl:AddRectFilled(V2(x, y), V2(x + 84, y + 82), cor(1, 1, 1, 0.14), 6, 15) end
    I.desenhar(dl, a[3], V2(x + 42, y + 30), 44, emblema(ctx, a[1]), tostring(c.dia))
    textoCentro(dl, a[2], x + 42, y + 58, 12, cor(1, 1, 1))
    if clicou then abrirApp(ui, a[1]) end
  end

  -- janela do app
  local app = POR_ID[ui.pagina] or APPS[1]
  if ui.janelaAberta then
    local ax, ay, bx, by
    if ui.maxim then ax, ay, bx, by = x0, y0, x1, y1 - TB
    else ax, ay, bx, by = x0 + 110, y0 + 24, x1 - 40, y1 - TB - 24 end
    dl:AddRectFilled(V2(ax - 1, ay - 1), V2(bx + 1, by + 1), cor(0, 0, 0, 0.35), 8, 15)
    dl:AddRectFilled(V2(ax, ay), V2(bx, ay + 34), cor(0.10, 0.14, 0.24), 8, 3)
    I.desenhar(dl, app[3], V2(ax + 20, ay + 17), 22)
    I.texto(dl, app[2] .. ' - DevOS', ax + 38, ay + 9, 14, cor(1, 1, 1))
    local bw = 46
    local _, hm = area(ctx, 'w_min', bx - bw * 3, ay, bw, 34)
    if hm then dl:AddRectFilled(V2(bx - bw * 3, ay), V2(bx - bw * 2, ay + 34), cor(1, 1, 1, 0.12)) end
    dl:AddLine(V2(bx - bw * 2.5 - 6, ay + 17), V2(bx - bw * 2.5 + 6, ay + 17), cor(1, 1, 1), 1.5)
    if imgui.IsItemClicked() then ui.janelaAberta = false end
    local _, hx = area(ctx, 'w_max', bx - bw * 2, ay, bw, 34)
    if hx then dl:AddRectFilled(V2(bx - bw * 2, ay), V2(bx - bw, ay + 34), cor(1, 1, 1, 0.12)) end
    dl:AddRect(V2(bx - bw * 1.5 - 5, ay + 12), V2(bx - bw * 1.5 + 5, ay + 22), cor(1, 1, 1), 0, 15, 1.5)
    if imgui.IsItemClicked() then ui.maxim = not ui.maxim end
    local _, hc = area(ctx, 'w_fechar', bx - bw, ay, bw, 34)
    if hc then dl:AddRectFilled(V2(bx - bw, ay), V2(bx, ay + 34), cor(0.85, 0.20, 0.22), 8, 4) end
    dl:AddLine(V2(bx - bw / 2 - 5, ay + 12), V2(bx - bw / 2 + 5, ay + 22), cor(1, 1, 1), 1.5)
    dl:AddLine(V2(bx - bw / 2 + 5, ay + 12), V2(bx - bw / 2 - 5, ay + 22), cor(1, 1, 1), 1.5)
    if imgui.IsItemClicked() then ui.janelaAberta = false; ui.pagina = 'inicio' end
    corpo(ctx, ui, conteudo, ax, ay + 34, bx - ax, by - ay - 34, ui.menu)
  end

  -- barra de tarefas
  dl:AddRectFilled(V2(x0, y1 - TB), V2(x1, y1), cor(0.07, 0.08, 0.12, 0.96))
  local _, hi = area(ctx, 'w_iniciar', x0 + 6, y1 - TB + 4, 46, TB - 8)
  if hi or ui.menu then dl:AddRectFilled(V2(x0 + 6, y1 - TB + 4), V2(x0 + 52, y1 - 4), cor(1, 1, 1, 0.12), 6, 15) end
  local lx, ly = x0 + 29, y1 - TB / 2
  for dx = -1, 0 do
    for dy = -1, 0 do
      dl:AddRectFilled(V2(lx + dx * 9 + 1, ly + dy * 9 + 1), V2(lx + dx * 9 + 8, ly + dy * 9 + 8), cor(0.35, 0.65, 1), 1, 15)
    end
  end
  if imgui.IsItemClicked() then ui.menu = not ui.menu end
  if ui.janelaAberta or ui.pagina ~= 'inicio' then
    local aberto = ui.janelaAberta
    local clicou, hov = area(ctx, 'w_tarefa', x0 + 64, y1 - TB + 4, 150, TB - 8)
    dl:AddRectFilled(V2(x0 + 64, y1 - TB + 4), V2(x0 + 214, y1 - 4), cor(1, 1, 1, aberto and 0.16 or (hov and 0.10 or 0.05)), 6, 15)
    if aberto then dl:AddRectFilled(V2(x0 + 76, y1 - 6), V2(x0 + 202, y1 - 3), cor(0.35, 0.65, 1), 2, 15) end
    I.desenhar(dl, app[3], V2(x0 + 86, y1 - TB / 2), 22)
    I.texto(dl, app[2], x0 + 104, y1 - TB / 2 - 8, 13, cor(1, 1, 1))
    if clicou then ui.janelaAberta = not ui.janelaAberta end
  end
  local hora, dia = relogio(ctx)
  I.texto(dl, hora, x1 - 56, y1 - TB + 6, 14, cor(1, 1, 1))
  I.texto(dl, ctx.U.data(dia), x1 - 56, y1 - TB + 23, 11, cor(0.8, 0.85, 0.95))
  I.texto(dl, '$' .. ctx.U.dinheiro(ctx.saldo()), x1 - 200, y1 - TB / 2 - 8, 13, cor(0.55, 0.95, 0.65))

  -- menu Iniciar
  if ui.menu then
    local mx, my, mw, mh = x0 + 6, y1 - TB - 392, 290, 388
    dl:AddRectFilled(V2(mx, my), V2(mx + mw, my + mh), cor(0.10, 0.12, 0.18, 0.98), 10, 15)
    dl:AddRect(V2(mx, my), V2(mx + mw, my + mh), cor(1, 1, 1, 0.10), 10, 15, 1)
    I.texto(dl, 'DevOS', mx + 18, my + 12, 15, cor(0.55, 0.75, 1))
    for i, a in ipairs(APPS) do
      local y = my + 40 + (i - 1) * 40
      local clicou, hov = area(ctx, 'mi_' .. a[1], mx + 8, y, mw - 16, 38)
      if hov then dl:AddRectFilled(V2(mx + 8, y), V2(mx + mw - 8, y + 38), cor(1, 1, 1, 0.10), 6, 15) end
      I.desenhar(dl, a[3], V2(mx + 30, y + 19), 28)
      I.texto(dl, a[2], mx + 54, y + 11, 14, cor(1, 1, 1))
      if clicou then abrirApp(ui, a[1]) end
    end
    local py = my + mh - 52
    local clicou, hov = area(ctx, 'mi_desligar', mx + 8, py, mw - 16, 42)
    dl:AddRectFilled(V2(mx + 8, py), V2(mx + mw - 8, py + 42), cor(hov and 0.80 or 0.55, 0.18, 0.20, 1), 8, 15)
    I.texto(dl, 'Desligar e levantar', mx + mw / 2, py + 21, 14, cor(1, 1, 1), true)
    if clicou then ui.menu = false; ctx.levantar() end
  end
end

------------------------------------------------------------------------
-- macOS
------------------------------------------------------------------------
local function mac(ctx, ui, conteudo, dl, x0, y0, x1, y1)
  local W, H = x1 - x0, y1 - y0
  local MB, DOCK = 28, 84
  dl:AddRectFilledMultiColor(V2(x0, y0), V2(x1, y1), cor(0.35, 0.18, 0.62), cor(0.85, 0.40, 0.55),
    cor(0.10, 0.20, 0.50), cor(0.95, 0.65, 0.40))
  dl:AddCircleFilled(V2(x0 + W * 0.30, y0 + H * 0.65), H * 0.40, cor(1, 1, 1, 0.05), 48)
  local app = POR_ID[ui.pagina] or APPS[1]

  -- janela do app
  if ui.janelaAberta then
    local ax, ay, bx, by
    if ui.maxim then ax, ay, bx, by = x0 + 4, y0 + MB, x1 - 4, y1 - DOCK + 8
    else ax, ay, bx, by = x0 + 70, y0 + MB + 22, x1 - 70, y1 - DOCK - 6 end
    dl:AddRectFilled(V2(ax - 2, ay - 1), V2(bx + 2, by + 4), cor(0, 0, 0, 0.30), 12, 15)
    dl:AddRectFilled(V2(ax, ay), V2(bx, ay + 36), cor(0.16, 0.16, 0.19), 10, 3)
    local luzes = { { 0.98, 0.37, 0.34 }, { 0.99, 0.74, 0.18 }, { 0.16, 0.80, 0.27 } }
    for i, l in ipairs(luzes) do
      local cx = ax + 18 + (i - 1) * 20
      local _, hov = area(ctx, 'm_luz' .. i, cx - 8, ay + 10, 16, 16)
      dl:AddCircleFilled(V2(cx, ay + 18), 6.5, cor(l[1], l[2], l[3]), 16)
      if hov then
        local g = { 'x', '-', '+' }
        I.texto(dl, g[i], cx, ay + 18, 11, cor(0, 0, 0, 0.65), true)
      end
      if imgui.IsItemClicked() then
        if i == 1 then ui.janelaAberta = false; ui.pagina = 'inicio'
        elseif i == 2 then ui.janelaAberta = false
        else ui.maxim = not ui.maxim end
      end
    end
    I.texto(dl, app[2], (ax + bx) / 2, ay + 18, 14, cor(0.92, 0.92, 0.95), true)
    corpo(ctx, ui, conteudo, ax, ay + 36, bx - ax, by - ay - 36, ui.menu)
  else
    I.texto(dl, 'DevOS', x0 + W / 2, y0 + H * 0.36, 44, cor(1, 1, 1, 0.85), true)
    I.texto(dl, 'Abra um app pelo Dock', x0 + W / 2, y0 + H * 0.36 + 44, 15, cor(1, 1, 1, 0.65), true)
  end

  -- barra de menus
  dl:AddRectFilled(V2(x0, y0), V2(x1, y0 + MB), cor(0.05, 0.05, 0.08, 0.72))
  local _, ha = area(ctx, 'm_maca', x0 + 8, y0, 34, MB)
  dl:AddCircleFilled(V2(x0 + 24, y0 + MB / 2 + 1), 7, cor(1, 1, 1, ha and 1 or 0.9), 16)
  dl:AddCircleFilled(V2(x0 + 28, y0 + MB / 2 - 5), 3, cor(1, 1, 1, ha and 1 or 0.9), 8)
  if imgui.IsItemClicked() then ui.menu = not ui.menu end
  I.texto(dl, ui.janelaAberta and app[2] or 'DevOS', x0 + 54, y0 + 6, 14, cor(1, 1, 1))
  local hora, dia = relogio(ctx)
  I.texto(dl, string.format('$%s    %s    %s', ctx.U.dinheiro(ctx.saldo()), ctx.U.data(dia), hora), x1 - 230, y0 + 7, 13, cor(1, 1, 1))

  -- dock
  local tam, gap = 54, 14
  local n = #APPS
  local dw = n * tam + (n + 1) * gap
  local dx, dy = x0 + (W - dw) / 2, y1 - DOCK + 8
  dl:AddRectFilled(V2(dx, dy + 6), V2(dx + dw, dy + tam + 22), cor(1, 1, 1, 0.20), 20, 15)
  dl:AddRect(V2(dx, dy + 6), V2(dx + dw, dy + tam + 22), cor(1, 1, 1, 0.18), 20, 15, 1)
  local c = ctx.c()
  for i, a in ipairs(APPS) do
    local cx = dx + gap + (i - 1) * (tam + gap) + tam / 2
    local clicou, hov = area(ctx, 'd_' .. a[1], cx - tam / 2, dy - 4, tam, tam + 24)
    local alt = hov and 8 or 0
    I.desenhar(dl, a[3], V2(cx, dy + 6 + tam / 2 + 8 - alt), tam + (hov and 6 or 0), emblema(ctx, a[1]), tostring(c.dia))
    if ui.janelaAberta and ui.pagina == a[1] then dl:AddCircleFilled(V2(cx, dy + tam + 18), 2.5, cor(1, 1, 1, 0.9), 8) end
    if hov then
      local tw = imgui.CalcTextSize(a[2]).x + 16
      dl:AddRectFilled(V2(cx - tw / 2, dy - 30), V2(cx + tw / 2, dy - 8), cor(0.10, 0.10, 0.13, 0.92), 6, 15)
      I.texto(dl, a[2], cx, dy - 19, 12, cor(1, 1, 1), true)
    end
    if clicou then abrirApp(ui, a[1]); ui.janelaAberta = true end
  end

  -- menu da maçã
  if ui.menu then
    local mx, my, mw, mh = x0 + 8, y0 + MB, 230, 84
    dl:AddRectFilled(V2(mx, my), V2(mx + mw, my + mh), cor(0.15, 0.15, 0.18, 0.97), 8, 15)
    I.texto(dl, 'Este Mac - DevOS', mx + 14, my + 10, 13, cor(0.8, 0.8, 0.85))
    local clicou, hov = area(ctx, 'm_desligar', mx + 6, my + 36, mw - 12, 38)
    dl:AddRectFilled(V2(mx + 6, my + 36), V2(mx + mw - 6, my + 74), cor(hov and 0.80 or 0.30, 0.20, 0.22, hov and 1 or 0.9), 6, 15)
    I.texto(dl, 'Desligar e levantar', mx + 18, my + 47, 14, cor(1, 1, 1))
    if clicou then ui.menu = false; ctx.levantar() end
  end
end

function M.desenhar(ctx, ui, conteudo)
  local p = imgui.GetWindowPos()
  local s = imgui.GetWindowSize()
  local dl = imgui.GetWindowDrawList()
  local f = ui.so == 'mac' and mac or windows
  f(ctx, ui, conteudo, dl, p.x, p.y, p.x + s.x, p.y + s.y)
end

return M
