-- devremoto/ui/celular.lua - DevPhone 17 Pro Max: moldura de titânio, ilha dinâmica, tela de bloqueio,
-- tela inicial com widgets, apps com transição e ligações. Desenho com ImDrawList; conteúdo dos apps com widgets.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local I = require 'devremoto.ui.icones'
local Apps = require 'devremoto.ui.apps'
local Modais = require 'devremoto.ui.modais'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local u32 = T.u32

local W, H = 380, 790          -- tamanho do aparelho
local BORDA, RAIO = 12, 58     -- moldura e cantos
local RAIO_TELA = RAIO - 12
local GRADE = { 'devlink', 'trabalho', 'bolsa', 'corrida', 'garagem', 'imoveis', 'tinder', 'role', 'rango', 'agenda', 'loja', 'saude', 'mapa', 'calc', 'ajustes' }
local DOCK = { 'telefone', 'zap', 'email', 'banco' }
local ROTULOS = { calc = 'Calc', devlink = 'DevLink', trabalho = 'Trabalho' }   -- rótulos curtos na tela inicial
local DIAS = { 'Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado' }

local function cor(r, g, b, a) return u32(V4(r, g, b, a or 1)) end
local function corApp(app, a)
  local k = I.cores[app] or { 0.36, 0.55, 1.0 }
  return V4(k[1], k[2], k[3], a or 1)
end

-- texto com sombra suave
local function textoS(dl, txt, x, y, tam, c, centro)
  I.texto(dl, txt, x + 1, y + 1, tam, cor(0, 0, 0, 0.45), centro)
  I.texto(dl, txt, x, y, tam, c, centro)
end

-- Escala: o celular é desenhado nas medidas originais (W x H) e este proxy converte tudo para a
-- tela real (posições relativas à origem, raios, espessuras e tamanhos de fonte multiplicados por ESC.S).
local ESC = { S = 1, O = V2(0, 0) }
local FONTE_APARELHO = 1.20   -- textos da moldura/telas (relógio, ícones, widgets)
local FONTE_APPS = 1.25       -- conteúdo dos apps (listas, botões, textos)
local function vp(p) return V2(ESC.O.x + (p.x - ESC.O.x) * ESC.S, ESC.O.y + (p.y - ESC.O.y) * ESC.S) end
local function vs(v) return V2(v.x * ESC.S, v.y * ESC.S) end

local function escalar(dl)
  local S = ESC.S
  local P = {}
  function P:AddRectFilled(a, b, col, r, f) dl:AddRectFilled(vp(a), vp(b), col, (r or 0) * S, f or 15) end
  function P:AddRect(a, b, col, r, f, th) dl:AddRect(vp(a), vp(b), col, (r or 0) * S, f or 15, (th or 1) * S) end
  function P:AddRectFilledMultiColor(a, b, c1, c2, c3, c4) dl:AddRectFilledMultiColor(vp(a), vp(b), c1, c2, c3, c4) end
  function P:AddCircleFilled(c, r, col, n) dl:AddCircleFilled(vp(c), r * S, col, n or 24) end
  function P:AddCircle(c, r, col, n, th) dl:AddCircle(vp(c), r * S, col, n or 24, (th or 1) * S) end
  function P:AddLine(a, b, col, th) dl:AddLine(vp(a), vp(b), col, (th or 1) * S) end
  function P:AddTriangleFilled(a, b, c, col) dl:AddTriangleFilled(vp(a), vp(b), vp(c), col) end
  function P:AddQuadFilled(a, b, c, d, col) dl:AddQuadFilled(vp(a), vp(b), vp(c), vp(d), col) end
  function P:AddTextFontPtr(font, tam, pos, col, txt) dl:AddTextFontPtr(font, tam * S * FONTE_APARELHO, vp(pos), col, txt) end
  function P:AddText(pos, col, txt) dl:AddText(vp(pos), col, txt) end
  function P:PathArcTo(c, r, a0, a1, n) dl:PathArcTo(vp(c), r * S, a0, a1, n or 16) end
  function P:PathLineTo(p) dl:PathLineTo(vp(p)) end
  function P:PathStroke(col, fechado, th) dl:PathStroke(col, fechado, (th or 1) * S) end
  function P:PathFillConvex(col) dl:PathFillConvex(col) end
  function P:PushClipRect(a, b, i) dl:PushClipRect(vp(a), vp(b), i) end
  function P:PopClipRect() dl:PopClipRect() end
  return P
end

local function cursor(p) imgui.SetCursorScreenPos(vp(p)) end
local function invis(id, tam) return imgui.InvisibleButton(id, vs(tam)) end
local function filho(id, tam, borda, flags)
  local r = imgui.BeginChild(id, vs(tam), borda, flags)
  local f = ESC.S * FONTE_APPS
  T.base, I.escala, I.fonteExtra = f, f, 1
  imgui.SetWindowFontScale(f)
  return r
end
local function fimFilho()
  imgui.EndChild()
  T.base, I.escala, I.fonteExtra = 1, 1, FONTE_APARELHO
end

-- Diagnóstico: no primeiro frame de cada tela, registra cada etapa do desenho no moonloader.log.

local function haQuanto(min)
  if min < 1 then return 'agora' end
  if min < 60 then return string.format('há %d min', min) end
  return string.format('há %d h', math.floor(min / 60))
end

function M.criar(ctx)
  local aberto = imgui.new.bool(false)
  local ui = { pagina = nil, compacto = true, bloqueado = true, abertoEm = 0, desbloqueioEm = nil, paginaDesde = 0 }

  function ui.setPagina(p) ui.pagina = p end
  function ui.abrirModal(tipo, dados) Modais.abrir(ctx, ui, tipo, dados) end
  function ui.abrir()
    aberto[0] = true
    ui.bloqueado, ui.desbloqueioEm, ui.abertoEm = true, nil, imgui.GetTime()
  end
  function ui.fechar() aberto[0] = false; Modais.fechar(ctx, ui) end
  function ui.estaAberto() return aberto[0] end
  function ui.mostrarResultado(r)
    if r.roleta then
      ui.abrirModal('roleta', { chance = r.roleta[1], aprovado = r.roleta[2], titulo = r.roleta[3], msg = r.msg })
    end
  end
  function ui.irPara(app) ui.bloqueado = false; ui.pagina = app end

  local function badge(c, app)
    if app == 'email' then return ctx.E.naoLidos(c) end
    if app == 'zap' then return ctx.CL.zapNaoLidas(c) end
    if app == 'devlink' then return #c.candidaturas end
    if app == 'telefone' then
      local n = 0
      for _, r in ipairs(c.celular.recentes) do if r.tipo == 'perdida' and not r.visto then n = n + 1 end end
      return n
    end
  end

  ----------------------------------------------------------------------
  -- Aparelho
  ----------------------------------------------------------------------
  local function moldura(dl, p)
    local a, b = p, V2(p.x + W, p.y + H)
    -- sombra
    for k = 1, 6 do
      dl:AddRectFilled(V2(a.x - k + 4, a.y - k + 10), V2(b.x + k + 4, b.y + k + 10), cor(0, 0, 0, 0.05), RAIO + k, 15)
    end
    -- titânio em camadas (efeito de chanfro)
    dl:AddRectFilled(a, b, cor(0.28, 0.27, 0.26), RAIO, 15)
    dl:AddRectFilled(V2(a.x + 1.5, a.y + 1.5), V2(b.x - 1.5, b.y - 1.5), cor(0.66, 0.64, 0.61), RAIO - 1, 15)
    dl:AddRectFilled(V2(a.x + 3.5, a.y + 3.5), V2(b.x - 3.5, b.y - 3.5), cor(0.42, 0.41, 0.39), RAIO - 3, 15)
    dl:AddRectFilled(V2(a.x + 5, a.y + 5), V2(b.x - 5, b.y - 5), cor(0.02, 0.02, 0.02), RAIO - 5, 15)
    -- botões laterais
    local bt = cor(0.50, 0.48, 0.45)
    dl:AddRectFilled(V2(a.x - 3, a.y + 140), V2(a.x + 1, a.y + 172), bt, 2, 15)
    dl:AddRectFilled(V2(a.x - 3, a.y + 200), V2(a.x + 1, a.y + 258), bt, 2, 15)
    dl:AddRectFilled(V2(a.x - 3, a.y + 272), V2(a.x + 1, a.y + 330), bt, 2, 15)
    dl:AddRectFilled(V2(b.x - 1, a.y + 215), V2(b.x + 3, a.y + 300), bt, 2, 15)
    dl:AddRectFilled(V2(b.x - 1, a.y + 360), V2(b.x + 3, a.y + 410), bt, 2, 15)
  end

  local function areaTela(p) return V2(p.x + BORDA, p.y + BORDA), V2(p.x + W - BORDA, p.y + H - BORDA) end

  -- degradê vertical que respeita os cantos arredondados da tela
  local function gradiente(dl, s0, s1, ca, cb, yFim)
    yFim = yFim or s1.y
    dl:AddRectFilled(s0, V2(s1.x, s0.y + RAIO_TELA * 2), ca, RAIO_TELA, 3)
    if yFim >= s1.y then dl:AddRectFilled(V2(s0.x, s1.y - RAIO_TELA * 2), s1, cb, RAIO_TELA, 12) end
    dl:AddRectFilledMultiColor(V2(s0.x, s0.y + RAIO_TELA), V2(s1.x, math.min(yFim, s1.y - RAIO_TELA)), ca, ca, cb, cb)
  end

  local function vidro(dl, s0, s1)
    dl:AddQuadFilled(V2(s0.x + 10, s0.y + 80), V2(s0.x + 80, s0.y + 10), V2(s0.x + 200, s0.y + 10), V2(s0.x + 10, s0.y + 200), cor(1, 1, 1, 0.025))
  end

  local function wallpaper(dl, s0, s1, c)
    local w = ctx.CL.wallpapers[c.celular.wallpaper] or ctx.CL.wallpapers[1]
    local ca, cb = cor(w.a[1], w.a[2], w.a[3]), cor(w.b[1], w.b[2], w.b[3])
    gradiente(dl, s0, s1, ca, cb)
    dl:PushClipRect(V2(s0.x, s0.y + RAIO_TELA), V2(s1.x, s1.y - RAIO_TELA), true)
    -- manchas de luz (efeito aurora)
    local t = imgui.GetTime() * 0.15
    local cx, cy = (s0.x + s1.x) / 2, (s0.y + s1.y) / 2
    for k = 1, 3 do
      local ang = t + k * 2.1
      local px, py = cx + math.cos(ang) * 90, cy + math.sin(ang * 1.3) * 220
      local base = k == 2 and w.a or w.b
      for r = 5, 1, -1 do
        dl:AddCircleFilled(V2(px, py), 40 + r * 26, cor(math.min(1, base[1] * 1.6), math.min(1, base[2] * 1.6), math.min(1, base[3] * 1.6), 0.05), 40)
      end
    end
    dl:PopClipRect()
  end

  local function barraStatus(dl, s0, s1, c)
    local fg = cor(1, 1, 1)
    local _, h, m = ctx.U.relogio(c.agora)
    textoS(dl, string.format('%d:%02d', h, m), s0.x + 36, s0.y + 15, 16, fg)
    local x = s1.x - 128
    for k = 1, 4 do dl:AddRectFilled(V2(x + (k - 1) * 5, s0.y + 29 - k * 3.2), V2(x + (k - 1) * 5 + 3, s0.y + 29), fg, 1, 15) end
    textoS(dl, '5G', x + 24, s0.y + 16, 13, fg)
    local bat = c.celular.bateria
    local bx, by = s1.x - 72, s0.y + 16
    dl:AddRect(V2(bx, by), V2(bx + 27, by + 13), cor(1, 1, 1, 0.6), 4, 15, 1.2)
    dl:AddRectFilled(V2(bx + 28, by + 4), V2(bx + 30, by + 9), cor(1, 1, 1, 0.6), 1, 15)
    local carregando = ctx.carregando()
    local corBat = bat <= 20 and cor(0.95, 0.30, 0.30) or (carregando and cor(0.30, 0.85, 0.45) or fg)
    dl:AddRectFilled(V2(bx + 2, by + 2), V2(bx + 2 + 23 * bat / 100, by + 11), corBat, 2, 15)
    if carregando then I.glifo(dl, 'raio', V2(bx + 13.5, by + 6.5), 16, cor(1, 1, 1), cor(0, 0, 0)) end
    textoS(dl, string.format('%d', bat), bx + 33, by, 10, fg)
  end

  local function ilha(dl, s0, s1, c)
    local cx = (s0.x + s1.x) / 2
    local larg, alt = 116, 33
    local ch = c._chamada
    local notif = ctx.ultimaNotificacao and ctx.ultimaNotificacao()
    local texto
    if ch then
      larg, alt = 210, 36
      texto = ch.nome
    elseif notif and os.clock() - notif.t < 4 then
      larg, alt = 310, 58
      texto = notif.titulo
    end
    ui.ilhaW = (ui.ilhaW or larg) + (larg - (ui.ilhaW or larg)) * 0.18
    ui.ilhaH = (ui.ilhaH or alt) + (alt - (ui.ilhaH or alt)) * 0.18
    local a = V2(cx - ui.ilhaW / 2, s0.y + 10)
    dl:AddRectFilled(a, V2(cx + ui.ilhaW / 2, a.y + ui.ilhaH), cor(0, 0, 0), ui.ilhaH / 2, 15)
    dl:AddCircleFilled(V2(cx + ui.ilhaW / 2 - 19, a.y + 16.5), 6, cor(0.06, 0.06, 0.10), 16)
    dl:AddCircleFilled(V2(cx + ui.ilhaW / 2 - 21, a.y + 14.5), 1.8, cor(0.25, 0.30, 0.55), 8)
    if texto and ui.ilhaW > (ch and 180 or 220) then
      if ch then
        local pulso = 0.6 + 0.4 * math.abs(math.sin(imgui.GetTime() * 4))
        dl:AddCircleFilled(V2(a.x + 21, a.y + ui.ilhaH / 2), 8, cor(0.25, 0.85, 0.40, pulso), 16)
      else
        I.desenhar(dl, notif.app or 'email', V2(a.x + 26, a.y + ui.ilhaH / 2), 30)
      end
      local t = texto
      local lim = ch and 18 or 32
      if #t > lim then t = t:sub(1, lim - 2) .. '...' end
      I.texto(dl, t, a.x + (ch and 36 or 48), a.y + (ch and 10 or 10), 14, cor(1, 1, 1))
      if not ch and notif.texto then
        local tx = notif.texto
        if #tx > 36 then tx = tx:sub(1, 34) .. '...' end
        I.texto(dl, tx, a.x + 48, a.y + 30, 12, cor(0.75, 0.75, 0.80))
      end
    end
  end

  ----------------------------------------------------------------------
  -- Telas
  ----------------------------------------------------------------------
  local function telaBloqueio(dl, s0, s1, c)
    local cx = (s0.x + s1.x) / 2
    local _, h, m = ctx.U.relogio(c.agora)
    textoS(dl, string.format('%s, %s', DIAS[c.dia % 7 + 1], ctx.U.data(c.dia)), cx, s0.y + 92, 17, cor(1, 1, 1, 0.9), true)
    textoS(dl, string.format('%d:%02d', h, m), cx, s0.y + 150, 70, cor(1, 1, 1), true)
    -- notificações
    local y = s0.y + 222
    for i = 1, math.min(4, #c.celular.notifs) do
      local n = c.celular.notifs[i]
      dl:AddRectFilled(V2(s0.x + 12, y), V2(s1.x - 12, y + 62), cor(0.10, 0.10, 0.14, 0.62), 20, 15)
      dl:AddRect(V2(s0.x + 12, y), V2(s1.x - 12, y + 62), cor(1, 1, 1, 0.06), 20, 15, 1)
      I.desenhar(dl, n.app, V2(s0.x + 40, y + 31), 34)
      local tit = n.titulo or ''
      if #tit > 20 then tit = tit:sub(1, 18) .. '...' end
      I.texto(dl, tit, s0.x + 66, y + 11, 14, cor(1, 1, 1))
      local quando = haQuanto(math.max(0, c.agora - (n.quando or c.agora)))
      I.texto(dl, quando, s1.x - 26 - imgui.CalcTextSize(quando).x * 0.85, y + 12, 12, cor(0.75, 0.75, 0.8))
      local tx = n.texto or ''
      if #tx > 30 then tx = tx:sub(1, 28) .. '...' end
      I.texto(dl, tx, s0.x + 66, y + 33, 13, cor(0.85, 0.85, 0.9))
      y = y + 70
    end
    if #c.celular.notifs == 0 then textoS(dl, 'Nenhuma notificação', cx, s0.y + 250, 14, cor(1, 1, 1, 0.6), true) end
    -- atalhos decorativos (lanterna e câmera)
    local by = s1.y - 78
    for k, lx in ipairs({ s0.x + 52, s1.x - 52 }) do
      dl:AddCircleFilled(V2(lx, by), 24, cor(0, 0, 0, 0.35), 32)
      if k == 1 then
        dl:AddRectFilled(V2(lx - 4, by - 2), V2(lx + 4, by + 12), cor(1, 1, 1), 2, 15)
        dl:AddRectFilled(V2(lx - 7, by - 11), V2(lx + 7, by - 2), cor(1, 1, 1), 2, 15)
      else
        dl:AddRectFilled(V2(lx - 11, by - 7), V2(lx + 11, by + 9), cor(1, 1, 1), 3, 15)
        dl:AddCircleFilled(V2(lx, by + 1), 5, cor(0.1, 0.1, 0.12), 16)
      end
    end
    -- Face ID
    local desb = ui.desbloqueioEm
    local ly = s1.y - 140
    if desb then
      local t = math.min(1, (imgui.GetTime() - desb) / 0.6)
      dl:PathArcTo(V2(cx, ly), 17, -math.pi / 2, -math.pi / 2 + 2 * math.pi * t, 32)
      dl:PathStroke(cor(0.30, 0.85, 0.45), false, 3)
      textoS(dl, 'Face ID', cx, ly + 32, 13, cor(1, 1, 1, 0.9), true)
      if t >= 1 then ui.bloqueado = false end
    else
      dl:AddRect(V2(cx - 9, ly - 3), V2(cx + 9, ly + 12), cor(1, 1, 1), 3, 15, 2)
      dl:PathArcTo(V2(cx, ly - 3), 6, math.pi, 2 * math.pi, 10)
      dl:PathStroke(cor(1, 1, 1), false, 2)
      textoS(dl, 'Toque para desbloquear', cx, ly + 32, 14, cor(1, 1, 1, 0.85), true)
    end
    dl:AddRectFilled(V2(cx - 66, s1.y - 16), V2(cx + 66, s1.y - 11), cor(1, 1, 1, 0.9), 3, 15)
    cursor(s0)
    if invis('desbloquear', V2(s1.x - s0.x, s1.y - s0.y)) and not desb then ui.desbloqueioEm = imgui.GetTime() end
  end

  local function widgets(dl, s0, s1, c, y)
    local larg = (s1.x - s0.x - 16 * 2 - 12) / 2
    local alt = 150
    -- widget do banco
    local a = V2(s0.x + 16, y)
    local nivel = c.banco.nivel
    local cores = { basica = { 0.20, 0.45, 0.85 }, gold = { 0.80, 0.62, 0.20 }, platinum = { 0.62, 0.65, 0.70 },
      black = { 0.15, 0.15, 0.17 }, infinite = { 0.45, 0.20, 0.85 } }
    local k = cores[nivel] or cores.basica
    dl:AddRectFilled(a, V2(a.x + larg, a.y + alt), cor(k[1], k[2], k[3], 0.88), 24, 15)
    dl:AddRectFilled(a, V2(a.x + larg, a.y + alt / 2), cor(1, 1, 1, 0.07), 24, 3)
    I.texto(dl, 'Ipê Bank', a.x + 16, a.y + 14, 14, cor(1, 1, 1, 0.85))
    I.texto(dl, ctx.B.nivelDef(c).nome, a.x + 16, a.y + 32, 12, cor(1, 1, 1, 0.65))
    I.texto(dl, 'Conta digital', a.x + 16, a.y + 64, 12, cor(1, 1, 1, 0.7))
    local saldo = c.banco.ocultar_saldo and '••••' or ('$' .. ctx.U.dinheiro(c.banco.saldo))
    I.texto(dl, saldo, a.x + 16, a.y + 80, saldo:len() > 9 and 18 or 22, cor(1, 1, 1))
    I.texto(dl, 'Vivo: $' .. ctx.U.dinheiro(ctx.carteira()), a.x + 16, a.y + 116, 12, cor(1, 1, 1, 0.75))
    cursor(a)
    if invis('w_banco', V2(larg, alt)) then ui.pagina = 'banco' end
    -- widget do trabalho (anel de progresso)
    local b = V2(a.x + larg + 12, y)
    dl:AddRectFilled(b, V2(b.x + larg, b.y + alt), cor(0.08, 0.08, 0.11, 0.72), 24, 15)
    local emp = c.emprego
    local centro = V2(b.x + larg / 2, b.y + 66)
    local frac = emp and math.min(1, c.minutos_hoje / ctx.T.limiteHoje(c)) or 0
    dl:PathArcTo(centro, 38, 0, 2 * math.pi * 0.999, 48)
    dl:PathStroke(cor(1, 1, 1, 0.12), false, 9)
    if frac > 0 then
      dl:PathArcTo(centro, 38, -math.pi / 2, -math.pi / 2 + 2 * math.pi * frac, 48)
      dl:PathStroke(cor(0.30, 0.85, 0.50), false, 9)
    end
    if emp then
      I.texto(dl, ctx.U.horasMin(c.minutos_hoje), centro.x, centro.y - 4, 16, cor(1, 1, 1), true)
      I.texto(dl, 'hoje', centro.x, centro.y + 14, 11, cor(1, 1, 1, 0.6), true)
      local nome = emp.empresa
      if #nome > 16 then nome = nome:sub(1, 15) .. '.' end
      I.texto(dl, nome, centro.x, b.y + alt - 30, 12, cor(1, 1, 1, 0.85), true)
      I.texto(dl, string.format('satisfação %d%%', emp.satisfacao), centro.x, b.y + alt - 14, 11, cor(1, 1, 1, 0.6), true)
    else
      I.texto(dl, 'Sem', centro.x, centro.y - 8, 14, cor(1, 1, 1, 0.8), true)
      I.texto(dl, 'emprego', centro.x, centro.y + 8, 14, cor(1, 1, 1, 0.8), true)
      I.texto(dl, 'Abra o DevLink', centro.x, b.y + alt - 18, 11, cor(1, 1, 1, 0.6), true)
    end
    cursor(b)
    if invis('w_trab', V2(larg, alt)) then ui.pagina = emp and 'trabalho' or 'devlink' end
    return alt
  end

  local function telaInicial(dl, s0, s1, c)
    local larg = s1.x - s0.x
    local tam = 58
    local colunas = 4
    local espaco = (larg - colunas * tam) / (colunas + 1)
    local y = s0.y + 62
    y = y + widgets(dl, s0, s1, c, y) + 18
    for i, app in ipairs(GRADE) do
      local col = (i - 1) % colunas
      local lin = math.floor((i - 1) / colunas)
      local cx = s0.x + espaco + col * (tam + espaco) + tam / 2
      local cy = y + lin * (tam + 30) + tam / 2
      cursor(V2(cx - tam / 2, cy - tam / 2))
      if invis('app_' .. app, V2(tam, tam + 16)) then ui.pagina = app end
      local hover = imgui.IsItemHovered()
      local yy = cy - (hover and 3 or 0)
      dl:AddRectFilled(V2(cx - tam / 2 + 1, yy - tam / 2 + 4), V2(cx + tam / 2 + 1, yy + tam / 2 + 4), cor(0, 0, 0, 0.30), tam * 0.24, 15)
      I.desenhar(dl, app, V2(cx, yy), tam, badge(c, app), app == 'agenda' and tostring(c.dia) or nil)
      textoS(dl, ROTULOS[app] or Apps.nomes[app], cx, cy + tam / 2 + 10, 11, cor(1, 1, 1), true)
    end
    -- indicador de página
    local cx = (s0.x + s1.x) / 2
    dl:AddCircleFilled(V2(cx - 6, s1.y - 116), 3, cor(1, 1, 1, 0.9), 12)
    dl:AddCircleFilled(V2(cx + 6, s1.y - 116), 3, cor(1, 1, 1, 0.35), 12)
    -- dock
    local dy = s1.y - 102
    dl:AddRectFilled(V2(s0.x + 10, dy), V2(s1.x - 10, dy + 86), cor(1, 1, 1, 0.18), 32, 15)
    dl:AddRect(V2(s0.x + 10, dy), V2(s1.x - 10, dy + 86), cor(1, 1, 1, 0.10), 32, 15, 1)
    local esp = (larg - 20 - 4 * tam) / 5
    for i, app in ipairs(DOCK) do
      local x = s0.x + 10 + esp + (i - 1) * (tam + esp) + tam / 2
      local yy = dy + 43
      cursor(V2(x - tam / 2, yy - tam / 2))
      if invis('dock_' .. app, V2(tam, tam)) then ui.pagina = app end
      local hover = imgui.IsItemHovered()
      I.desenhar(dl, app, V2(x, yy - (hover and 3 or 0)), tam, badge(c, app))
    end
    dl:AddRectFilled(V2(cx - 66, s1.y - 11), V2(cx + 66, s1.y - 6), cor(1, 1, 1, 0.9), 3, 15)
  end

  local function irHome()
    ui.pagina, ui.zapContato, ui.emailSel = nil, nil, nil
    Modais.fechar(ctx, ui)
  end

  local function telaApp(dl, s0, s1, c)
    local app = ui.pagina
    if ui.ultimaPagina ~= app then ui.ultimaPagina, ui.paginaDesde = app, imgui.GetTime() end
    local t = math.min(1, (imgui.GetTime() - ui.paginaDesde) / 0.22)
    local ease = 1 - (1 - t) ^ 3
    local acento = corApp(app)
    -- fundo do app com faixa de cor no topo
    dl:AddRectFilled(s0, s1, cor(0.05, 0.06, 0.09), RAIO_TELA, 15)
    gradiente(dl, s0, s1, u32(V4(acento.x * 0.45, acento.y * 0.45, acento.z * 0.45, 1)), cor(0.05, 0.06, 0.09), s0.y + 170)
    local dx = (1 - ease) * 40
    -- voltar + título grande
    cursor(V2(s0.x + 14 + dx, s0.y + 50))
    imgui.PushStyleColor(imgui.Col.Button, V4(0, 0, 0, 0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, V4(1, 1, 1, 0.08))
    imgui.PushStyleColor(imgui.Col.Text, V4(math.min(1, acento.x + 0.35), math.min(1, acento.y + 0.35), math.min(1, acento.z + 0.35), 1))
    if imgui.Button('<  Voltar##voltar') then
      if ui.zapContato then ui.zapContato = nil elseif ui.emailSel then ui.emailSel = nil
      elseif ui.bancoAba and ui.bancoAba ~= 'inicio' and (app == 'banco') then ui.bancoAba = 'inicio'
      else irHome() end
      Modais.fechar(ctx, ui)
    end
    imgui.PopStyleColor(3)
    I.texto(dl, Apps.nomes[app] or app, s0.x + 22 + dx, s0.y + 82, 28, cor(1, 1, 1))
    -- conteúdo com estilo do celular
    cursor(V2(s0.x + 14 + dx, s0.y + 124))
    imgui.PushStyleVarFloat(imgui.StyleVar.Alpha, 0.3 + 0.7 * ease)
    imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 12)
    imgui.PushStyleVarFloat(imgui.StyleVar.ChildRounding, 16)
    imgui.PushStyleVarVec2(imgui.StyleVar.FramePadding, V2(12, 7))
    imgui.PushStyleVarVec2(imgui.StyleVar.ItemSpacing, V2(8, 8))
    imgui.PushStyleColor(imgui.Col.ChildBg, V4(0, 0, 0, 0))
    imgui.PushStyleColor(imgui.Col.Button, V4(acento.x * 0.55, acento.y * 0.55, acento.z * 0.55, 1))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, V4(acento.x * 0.75, acento.y * 0.75, acento.z * 0.75, 1))
    imgui.PushStyleColor(imgui.Col.ButtonActive, acento)
    filho('app_conteudo', V2(s1.x - s0.x - 28, s1.y - s0.y - 156), false, 0)
    local msg, tipo = ctx.mensagem()
    if msg then
      imgui.PushStyleColor(imgui.Col.Text, tipo == 'ok' and T.cor.verde or tipo == 'erro' and T.cor.vermelho or T.cor.amarelo)
      T.wrap(msg)
      imgui.PopStyleColor(1)
      imgui.Separator()
    end
    if not Modais.desenhar(ctx, ui) then
      local fn = Apps[app]
      if fn and not T.protegido('app ' .. tostring(app), fn, ctx, ui) then
        ui.pagina = nil
      end
    end
    fimFilho()
    imgui.PopStyleColor(4)
    imgui.PopStyleVar(5)
    -- barra home
    local cx = (s0.x + s1.x) / 2
    cursor(V2(cx - 80, s1.y - 26))
    if invis('home_bar', V2(160, 22)) then irHome() end
    dl:AddRectFilled(V2(cx - 66, s1.y - 13), V2(cx + 66, s1.y - 8), cor(1, 1, 1, imgui.IsItemHovered() and 1 or 0.8), 3, 15)
    if app == 'telefone' then
      for _, r in ipairs(c.celular.recentes) do r.visto = true end
    end
  end

  local function botaoRedondo(dl, id, x, y, corB, rot, girar)
    cursor(V2(x - 36, y - 36))
    local clicou = invis(id, V2(72, 72))
    local hover = imgui.IsItemHovered()
    dl:AddCircleFilled(V2(x, y), hover and 38 or 36, corB, 40)
    I.glifo(dl, 'telefone', V2(x, y), 46, cor(1, 1, 1), corB)
    I.texto(dl, rot, x, y + 54, 14, cor(1, 1, 1), true)
    return clicou
  end

  local function telaLigacao(dl, s0, s1, c, ch)
    gradiente(dl, s0, s1, cor(0.16, 0.18, 0.26), cor(0.02, 0.02, 0.04))
    local cx = (s0.x + s1.x) / 2
    local ay = s0.y + 160
    local pulso = ch.estado ~= 'ativa' and (math.sin(imgui.GetTime() * 3) * 0.5 + 0.5) or 0
    for k = 3, 1, -1 do
      dl:AddCircleFilled(V2(cx, ay), 50 + k * 10 * pulso, cor(0.40, 0.70, 1.0, 0.05 * k), 48)
    end
    dl:AddCircleFilled(V2(cx, ay), 50, cor(0.38, 0.42, 0.52), 48)
    I.texto(dl, ch.nome:sub(1, 1):upper(), cx, ay, 44, cor(1, 1, 1), true)
    textoS(dl, ch.nome, cx, ay + 80, 22, cor(1, 1, 1), true)
    if ch.estado ~= 'ativa' then
      textoS(dl, 'DevPhone • chamando...', cx, ay + 106, 14, cor(0.8, 0.8, 0.85), true)
      if botaoRedondo(dl, 'recusar', cx - 92, s1.y - 150, cor(0.92, 0.25, 0.25), 'Recusar') then ctx.recusarLigacao() end
      if botaoRedondo(dl, 'atender', cx + 92, s1.y - 150, cor(0.25, 0.80, 0.40), 'Atender') then ctx.atenderLigacao() end
      return
    end
    local seg = math.floor(os.clock() - (ch.inicioT or os.clock()))
    textoS(dl, string.format('%02d:%02d', math.floor(seg / 60), seg % 60), cx, ay + 106, 14, cor(0.8, 0.8, 0.85), true)
    cursor(V2(s0.x + 20, s0.y + 300))
    imgui.PushStyleColor(imgui.Col.ChildBg, V4(0, 0, 0, 0))
    imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 14)
    filho('ligacao', V2(s1.x - s0.x - 40, s1.y - s0.y - 330), false, 0)
    T.protegido('ligacao', function()
      local rot = ch.roteiro or ctx.CL.roteiro(c, ch)
      ch.roteiro = rot
      T.cartao('fala', 112, function() T.wrap('"' .. rot.fala .. '"') end)
      imgui.Spacing()
      for i, op in ipairs(rot.opcoes) do
        imgui.PushIDInt(i)
        if T.botaoPrimario(op[1], V2(-1, 36)) then ctx.opcaoLigacao(op[2]) end
        imgui.PopID()
      end
      imgui.Spacing()
      if T.botaoVermelho('Encerrar ligação', V2(-1, 36)) then ctx.opcaoLigacao('fim') end
    end)
    fimFilho()
    imgui.PopStyleVar(1)
    imgui.PopStyleColor(1)
  end

  local function semBateria(dl, s0, s1)
    dl:AddRectFilled(s0, s1, cor(0, 0, 0), RAIO_TELA, 15)
    local cx, cy = (s0.x + s1.x) / 2, (s0.y + s1.y) / 2
    dl:AddRect(V2(cx - 40, cy - 20), V2(cx + 40, cy + 20), cor(0.9, 0.3, 0.3), 6, 15, 3)
    dl:AddRectFilled(V2(cx + 41, cy - 7), V2(cx + 47, cy + 7), cor(0.9, 0.3, 0.3), 2, 15)
    dl:AddRectFilled(V2(cx - 36, cy - 16), V2(cx - 30, cy + 16), cor(0.9, 0.3, 0.3), 2, 15)
    I.texto(dl, 'Sem bateria', cx, cy + 48, 16, cor(1, 1, 1), true)
    I.texto(dl, 'Carregue sentando no PC', cx, cy + 70, 13, cor(0.7, 0.7, 0.75), true)
  end

  ----------------------------------------------------------------------
  local function desenharCelular()
    local c = ctx.c()
    local resX, resY = getScreenResolution()
    -- o aparelho ocupa ~70% da altura da tela (ajustável em celular_tamanho no JSON)
    local S = math.max(0.40, math.min(1.0, resY * (ctx.tamanhoCelular and ctx.tamanhoCelular() or 0.70) / H))
    ESC.S = S
    local t = math.min(1, (imgui.GetTime() - ui.abertoEm) / 0.30)
    local ease = 1 - (1 - t) ^ 3
    local altura = H * S
    local alvoY = math.max(10, resY - altura - 12)   -- encostado embaixo: não cobre o HUD do topo (arma, vida)
    local y = alvoY + (1 - ease) * (resY - alvoY + 40)
    imgui.SetNextWindowPos(V2(resX - (W + 50) * S, y), imgui.Cond.Always, V2(0, 0))
    imgui.SetNextWindowSize(V2((W + 24) * S, (H + 30) * S), imgui.Cond.Always)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V2(0, 0))
    local f = imgui.WindowFlags
    if imgui.Begin('##devphone', nil, f.NoDecoration + f.NoMove + f.NoBackground + f.NoSavedSettings) then
      local origem = imgui.GetWindowPos()
      ESC.O = origem
      local dl = escalar(imgui.GetWindowDrawList())
      I.fonteExtra = FONTE_APARELHO
      local p = V2(origem.x + 6, origem.y + 2)
      local ch = c._chamada
      local tela = c.celular.bateria <= 0 and 'sem bateria' or ch and 'ligacao'
        or ui.bloqueado and 'bloqueio' or ui.pagina and ('app ' .. ui.pagina) or 'inicio'
      local ok = T.protegido('celular ' .. tela, function()
        moldura(dl, p)
        local s0, s1 = areaTela(p)
        if c.celular.bateria <= 0 then
          semBateria(dl, s0, s1)
        elseif ch then
          telaLigacao(dl, s0, s1, c, ch)
          barraStatus(dl, s0, s1, c)
          ilha(dl, s0, s1, c)
        else
          if ui.bloqueado or not ui.pagina then wallpaper(dl, s0, s1, c) end
          if ui.bloqueado then telaBloqueio(dl, s0, s1, c)
          elseif ui.pagina then telaApp(dl, s0, s1, c)
          else telaInicial(dl, s0, s1, c) end
          barraStatus(dl, s0, s1, c)
          ilha(dl, s0, s1, c)
        end
        vidro(dl, s0, s1)
      end)
      if not ok then ui.pagina = nil; aberto[0] = false end
    end
    I.fonteExtra = 1
    imgui.End()
    imgui.PopStyleVar(1)
  end

  local primeiroFrame = true
  local sub
  sub = imgui.OnFrame(function() return aberto[0] and not isPauseMenuActive() end, function()
    if primeiroFrame then print('[dev_remoto] celular: primeiro frame da janela'); primeiroFrame = false end
    -- no carro o celular não trava os controles: dá para continuar dirigindo (com cuidado!)
    sub.LockPlayer = not (ctx.noCarro and ctx.noCarro())
    if not T.protegido('janela do celular', desenharCelular) then aberto[0] = false end
  end)
  sub.LockPlayer = true
  ui.sub = sub
  return ui
end

return M
