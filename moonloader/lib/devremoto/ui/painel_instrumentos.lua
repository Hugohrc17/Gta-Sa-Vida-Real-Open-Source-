-- devremoto/ui/painel_instrumentos.lua - Velocímetro (estilo GTA V) e marcador de combustível de painel de carro.
-- Dados (preenchidos pelo loop principal, nenhuma função do jogo é chamada aqui):
--   ctx.inst     = { vel = km/h, marcha = 'N'|'R'|'1'..'6' } enquanto o jogador está num carro, senão nil
--   ctx.hudComb  = { pct, aut } só em carros da garagem (combustível 0-100 e autonomia em km)

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local PI = math.pi

local LARG, ALT = 372, 226      -- janela com folga: os círculos não podem encostar na borda (o ImGui corta o desenho)
local MARGEM = 14
local R_VEL = 84                    -- raio do velocímetro
local VEL_MAX = 240
local ESTADO = { vel = 0, comb = nil, t = 0 }

local FLAGS
local function flags()
  if not FLAGS then
    local f = imgui.WindowFlags
    FLAGS = f.NoDecoration + f.NoInputs + f.NoFocusOnAppearing + f.NoSavedSettings + f.NoMove + f.NoBackground
  end
  return FLAGS
end

local function u32(c) return T.u32(c) end
local function cor(r, g, b, a) return V4(r, g, b, a or 1) end

local function arco(dl, c, r, a0, a1, col, esp)
  dl:PathArcTo(c, r, a0, a1, 56)
  dl:PathStroke(u32(col), false, esp)
end

local function texto(dl, txt, x, y, tam, col, centro)
  local font = imgui.GetFont()
  if centro then
    local base = imgui.CalcTextSize(txt)
    local esc = tam / imgui.GetFontSize()
    x, y = x - base.x * esc / 2, y - base.y * esc / 2
  end
  dl:AddTextFontPtr(font, tam, V2(x, y), u32(col), txt)
end

-- cor do arco conforme a velocidade: azul-claro -> âmbar -> vermelho
local function corVel(f)
  if f < 0.55 then return cor(0.92, 0.95, 1.0) end
  if f < 0.80 then return cor(1.0, 0.78, 0.28) end
  return cor(0.95, 0.30, 0.30)
end

local function velocimetro(dl, cx, cy, vel, marcha)
  local r = R_VEL
  local a0, varr = PI * 0.75, PI * 1.5
  dl:AddCircleFilled(V2(cx, cy), r + 10, u32(cor(0.04, 0.05, 0.08, 0.62)), 64)
  arco(dl, V2(cx, cy), r - 4, a0, a0 + varr, cor(1, 1, 1, 0.12), 7)                  -- trilho
  local f = math.min(1, vel / VEL_MAX)
  if f > 0.004 then arco(dl, V2(cx, cy), r - 4, a0, a0 + varr * f, corVel(f), 7) end -- preenchimento
  for i = 0, 12 do                                                                   -- marcas a cada 20 km/h
    local a = a0 + varr * (i / 12)
    local grande = i % 2 == 0
    local r1, r2 = r - 14, r - (grande and 24 or 20)
    local cs, sn = math.cos(a), math.sin(a)
    dl:AddLine(V2(cx + cs * r1, cy + sn * r1), V2(cx + cs * r2, cy + sn * r2),
      u32(cor(1, 1, 1, grande and 0.75 or 0.35)), grande and 2 or 1)
    if grande then
      local rt = r - 38
      texto(dl, tostring(i * 20), cx + cs * rt, cy + sn * rt, 11, cor(1, 1, 1, 0.55), true)
    end
  end
  local a = a0 + varr * f                                                            -- ponteiro
  local cs, sn = math.cos(a), math.sin(a)
  dl:AddLine(V2(cx + cs * (r - 56), cy + sn * (r - 56)), V2(cx + cs * (r - 14), cy + sn * (r - 14)), u32(cor(0.95, 0.30, 0.30)), 3)
  dl:AddCircleFilled(V2(cx, cy), 5, u32(cor(0.95, 0.30, 0.30)), 16)
  texto(dl, string.format('%d', math.floor(vel + 0.5)), cx, cy - 6, 40, cor(1, 1, 1), true)
  texto(dl, 'km/h', cx, cy + 20, 13, cor(1, 1, 1, 0.6), true)
  -- marcha
  dl:AddRectFilled(V2(cx - 13, cy + 34), V2(cx + 13, cy + 54), u32(cor(1, 1, 1, 0.12)), 5, 15)
  texto(dl, marcha or 'N', cx, cy + 44, 15, marcha == 'R' and cor(1.0, 0.78, 0.28) or cor(1, 1, 1), true)
end

local function bomba(dl, x, y, esc, col)
  dl:AddRectFilled(V2(x - 5 * esc, y - 7 * esc), V2(x + 4 * esc, y + 7 * esc), u32(col), 2, 15)
  dl:AddRectFilled(V2(x - 3 * esc, y - 5 * esc), V2(x + 2 * esc, y - 1 * esc), u32(cor(0.04, 0.05, 0.08, 1)), 1, 15)
  dl:AddLine(V2(x + 4 * esc, y - 4 * esc), V2(x + 7 * esc, y - 2 * esc), u32(col), 1.6)
  dl:AddLine(V2(x + 7 * esc, y - 2 * esc), V2(x + 7 * esc, y + 4 * esc), u32(col), 1.6)
  dl:AddRectFilled(V2(x - 7 * esc, y + 7 * esc), V2(x + 6 * esc, y + 9 * esc), u32(col), 1, 15)
end

-- marcador de combustível estilo painel: semicírculo com pontos, E / 1/2 / F, ponteiro e luz de reserva
local function combustivel(dl, cx, cy, pct, aut, t)
  local r = 52
  local baixo = pct <= 15
  dl:AddCircleFilled(V2(cx, cy), r + 8, u32(cor(0.04, 0.05, 0.08, 0.62)), 48)
  local N = 11
  for i = 0, N - 1 do                                    -- pontos ao longo do arco superior (E -> F)
    local fr = i / (N - 1)
    local a = PI + PI * fr
    local aceso = (fr * 100) <= pct + 0.001
    local col = aceso and (baixo and cor(0.95, 0.30, 0.30) or (fr > 0.75 and cor(0.30, 0.82, 0.52) or cor(1, 1, 1))) or cor(1, 1, 1, 0.16)
    local rr = r - 7
    dl:AddCircleFilled(V2(cx + math.cos(a) * rr, cy + math.sin(a) * rr), (i % 5 == 0) and 3.4 or 2.4, u32(col), 12)
  end
  texto(dl, 'E', cx - r + 8, cy + 6, 12, baixo and cor(0.95, 0.30, 0.30) or cor(1, 1, 1, 0.8), true)
  texto(dl, '1/2', cx, cy - r + 22, 10, cor(1, 1, 1, 0.5), true)
  texto(dl, 'F', cx + r - 8, cy + 6, 12, cor(1, 1, 1, 0.8), true)
  local a = PI + PI * math.max(0, math.min(1, pct / 100))   -- ponteiro
  dl:AddLine(V2(cx, cy), V2(cx + math.cos(a) * (r - 14), cy + math.sin(a) * (r - 14)), u32(cor(0.95, 0.30, 0.30)), 2.4)
  dl:AddCircleFilled(V2(cx, cy), 4, u32(cor(0.9, 0.9, 0.95)), 14)
  local pisca = baixo and (math.floor(t * 2.5) % 2 == 0)
  bomba(dl, cx, cy + 20, 1.0, (baixo and (pisca and cor(0.95, 0.30, 0.30) or cor(0.95, 0.30, 0.30, 0.25))) or cor(1, 1, 1, 0.8))
  texto(dl, string.format('%d km', math.floor(aut + 0.5)), cx, cy + 40, 11, cor(1, 1, 1, 0.55), true)
end

local function desenhar(ctx, resX, resY)
  local inst, comb = ctx.inst, ctx.hudComb
  if not inst then return end
  if ctx.t then ctx.t('ui instrumentos: inicio') end
  ESTADO.t = ESTADO.t + 1 / 60
  ESTADO.vel = ESTADO.vel + (inst.vel - ESTADO.vel) * 0.25            -- ponteiro suave
  if comb then ESTADO.comb = (ESTADO.comb or comb.pct) + (comb.pct - (ESTADO.comb or comb.pct)) * 0.15 else ESTADO.comb = nil end
  imgui.SetNextWindowPos(V2(resX - 8, resY - 8), imgui.Cond.Always, V2(1, 1))
  imgui.SetNextWindowSize(V2(LARG, ALT), imgui.Cond.Always)
  if imgui.Begin('##instrumentos', nil, flags()) then
    local dl = imgui.GetWindowDrawList()
    local p = imgui.GetWindowPos()           -- origem da janela (o cursor tem o padding da janela e cortava a borda)
    velocimetro(dl, p.x + LARG - R_VEL - 10 - MARGEM, p.y + ALT - R_VEL - 10 - MARGEM, ESTADO.vel, inst.marcha)
    if ESTADO.comb then combustivel(dl, p.x + MARGEM + 60, p.y + ALT - MARGEM - 60, ESTADO.comb, comb.aut, ESTADO.t) end
  end
  imgui.End()
  if ctx.t then ctx.t('ui instrumentos: fim') end
end

function M.criar(ctx)
  local sub = imgui.OnFrame(function()
    if isPauseMenuActive() then return false end
    return ctx.inst ~= nil
  end, function()
    local resX, resY = getScreenResolution()
    T.protegido('instrumentos', desenhar, ctx, resX, resY)
  end)
  sub.HideCursor = true
  return sub
end

return M
