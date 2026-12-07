-- devremoto/ui/icones.lua - Ícones vetoriais dos apps do DevPhone (desenhados com ImDrawList).

local imgui = require 'mimgui'

local I = {}
I.fonteExtra = 1   -- aumento aplicado pelo desenhador (para centralizar certo)
I.escala = 1   -- multiplicador dos tamanhos de texto (conteúdo dos apps no celular)
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local function u32(r, g, b, a) return imgui.ColorConvertFloat4ToU32(V4(r, g, b, a or 1)) end

function I.texto(dl, txt, x, y, tam, cor, centro)
  tam = tam * I.escala
  local font = imgui.GetFont()
  if centro then
    local base = imgui.CalcTextSize(txt)
    local esc = tam * (I.fonteExtra or 1) / imgui.GetFontSize()
    x = x - base.x * esc / 2
    y = y - base.y * esc / 2
  end
  dl:AddTextFontPtr(font, tam, V2(x, y), cor, txt)
end

local DESENHO = {}

DESENHO.telefone = function(dl, c, s, fg)
  dl:PathArcTo(c, s * 0.26, math.pi * 0.70, math.pi * 1.30, 16)
  dl:PathStroke(fg, false, s * 0.10)
  dl:AddCircleFilled(V2(c.x - s * 0.15, c.y - s * 0.20), s * 0.08, fg, 12)
  dl:AddCircleFilled(V2(c.x - s * 0.15, c.y + s * 0.20), s * 0.08, fg, 12)
end

DESENHO.zap = function(dl, c, s, fg, bg)
  dl:AddCircleFilled(c, s * 0.30, fg, 32)
  dl:AddTriangleFilled(V2(c.x - s * 0.24, c.y + s * 0.12), V2(c.x - s * 0.06, c.y + s * 0.26), V2(c.x - s * 0.32, c.y + s * 0.34), fg)
  for i = -1, 1 do dl:AddCircleFilled(V2(c.x + i * s * 0.12, c.y), s * 0.04, bg, 8) end
end

DESENHO.email = function(dl, c, s, fg, bg)
  local a, b = V2(c.x - s * 0.30, c.y - s * 0.20), V2(c.x + s * 0.30, c.y + s * 0.20)
  dl:AddRectFilled(a, b, fg, s * 0.04, 15)
  dl:AddLine(a, V2(c.x, c.y + s * 0.03), bg, s * 0.05)
  dl:AddLine(V2(b.x, a.y), V2(c.x, c.y + s * 0.03), bg, s * 0.05)
end

DESENHO.mapa = function(dl, c, s, fg, bg)
  local cc = V2(c.x, c.y - s * 0.08)
  dl:AddCircleFilled(cc, s * 0.20, fg, 24)
  dl:AddTriangleFilled(V2(c.x - s * 0.17, c.y - s * 0.0), V2(c.x + s * 0.17, c.y - s * 0.0), V2(c.x, c.y + s * 0.32), fg)
  dl:AddCircleFilled(cc, s * 0.08, bg, 16)
end

DESENHO.devlink = function(dl, c, s, fg)
  I.texto(dl, 'in', c.x, c.y, s * 0.55, fg, true)
end

DESENHO.trabalho = function(dl, c, s, fg, bg)
  dl:AddRectFilled(V2(c.x - s * 0.30, c.y - s * 0.12), V2(c.x + s * 0.30, c.y + s * 0.24), fg, s * 0.05, 15)
  dl:AddRect(V2(c.x - s * 0.10, c.y - s * 0.24), V2(c.x + s * 0.10, c.y - s * 0.12), fg, s * 0.03, 15, s * 0.05)
  dl:AddLine(V2(c.x - s * 0.30, c.y + s * 0.04), V2(c.x + s * 0.30, c.y + s * 0.04), bg, s * 0.03)
end

DESENHO.banco = function(dl, c, s, fg, bg)
  dl:AddRectFilled(V2(c.x - s * 0.32, c.y - s * 0.20), V2(c.x + s * 0.32, c.y + s * 0.20), fg, s * 0.05, 15)
  dl:AddRectFilled(V2(c.x - s * 0.32, c.y - s * 0.10), V2(c.x + s * 0.32, c.y - s * 0.02), bg)
  dl:AddRectFilled(V2(c.x - s * 0.24, c.y + s * 0.06), V2(c.x - s * 0.06, c.y + s * 0.12), bg)
end

DESENHO.bolsa = function(dl, c, s, fg)
  local pts = { { -0.30, 0.20 }, { -0.12, 0.02 }, { 0.02, 0.12 }, { 0.28, -0.20 } }
  for i = 1, #pts - 1 do
    dl:AddLine(V2(c.x + pts[i][1] * s, c.y + pts[i][2] * s), V2(c.x + pts[i + 1][1] * s, c.y + pts[i + 1][2] * s), fg, s * 0.07)
  end
  dl:AddTriangleFilled(V2(c.x + s * 0.32, c.y - s * 0.26), V2(c.x + s * 0.14, c.y - s * 0.22), V2(c.x + s * 0.30, c.y - s * 0.08), fg)
end

DESENHO.corrida = function(dl, c, s, fg, bg)
  dl:AddRectFilled(V2(c.x - s * 0.32, c.y - s * 0.02), V2(c.x + s * 0.32, c.y + s * 0.16), fg, s * 0.06, 15)
  dl:AddRectFilled(V2(c.x - s * 0.18, c.y - s * 0.16), V2(c.x + s * 0.16, c.y + s * 0.0), fg, s * 0.06, 3)
  dl:AddCircleFilled(V2(c.x - s * 0.18, c.y + s * 0.18), s * 0.08, fg, 12)
  dl:AddCircleFilled(V2(c.x + s * 0.18, c.y + s * 0.18), s * 0.08, fg, 12)
  dl:AddCircleFilled(V2(c.x - s * 0.18, c.y + s * 0.18), s * 0.035, bg, 8)
  dl:AddCircleFilled(V2(c.x + s * 0.18, c.y + s * 0.18), s * 0.035, bg, 8)
end

DESENHO.garagem = function(dl, c, s, fg, bg)
  DESENHO.corrida(dl, c, s, fg, bg)
  dl:AddRectFilled(V2(c.x - s * 0.34, c.y - s * 0.26), V2(c.x + s * 0.34, c.y - s * 0.20), fg, 2, 15)
end

DESENHO.imoveis = function(dl, c, s, fg, bg)
  dl:AddTriangleFilled(V2(c.x - s * 0.36, c.y - s * 0.02), V2(c.x + s * 0.36, c.y - s * 0.02), V2(c.x, c.y - s * 0.32), fg)
  dl:AddRectFilled(V2(c.x - s * 0.27, c.y - s * 0.02), V2(c.x + s * 0.27, c.y + s * 0.28), fg, s * 0.03, 15)
  dl:AddRectFilled(V2(c.x - s * 0.07, c.y + s * 0.08), V2(c.x + s * 0.07, c.y + s * 0.28), bg, s * 0.02, 15)
  dl:AddRectFilled(V2(c.x + s * 0.12, c.y - s * 0.30), V2(c.x + s * 0.21, c.y - s * 0.12), fg, 0, 15)
end

DESENHO.tinder = function(dl, c, s, fg, bg)
  -- chama: gota com ponta para cima + miolo
  dl:AddCircleFilled(V2(c.x, c.y + s * 0.08), s * 0.24, fg, 24)
  dl:AddTriangleFilled(V2(c.x - s * 0.22, c.y - s * 0.02), V2(c.x + s * 0.22, c.y - s * 0.02), V2(c.x + s * 0.04, c.y - s * 0.36), fg)
  dl:AddCircleFilled(V2(c.x, c.y + s * 0.14), s * 0.11, bg, 16)
end

DESENHO.role = function(dl, c, s, fg, bg)
  -- sol sobre ondas
  dl:AddCircleFilled(V2(c.x, c.y - s * 0.08), s * 0.18, fg, 20)
  for k = -1, 1 do
    local a = c.x + k * s * 0.21
    dl:AddLine(V2(a - s * 0.14, c.y + s * 0.20), V2(a, c.y + s * 0.12), fg, s * 0.05)
    dl:AddLine(V2(a, c.y + s * 0.12), V2(a + s * 0.14, c.y + s * 0.20), fg, s * 0.05)
  end
end

DESENHO.rango = function(dl, c, s, fg, bg)
  dl:PathArcTo(V2(c.x, c.y - s * 0.04), s * 0.30, math.pi, 2 * math.pi, 16)
  dl:PathFillConvex(fg)
  dl:AddRectFilled(V2(c.x - s * 0.32, c.y), V2(c.x + s * 0.32, c.y + s * 0.07), bg, s * 0.03, 15)
  dl:AddRectFilled(V2(c.x - s * 0.30, c.y + s * 0.10), V2(c.x + s * 0.30, c.y + s * 0.22), fg, s * 0.06, 15)
end

DESENHO.agenda = function(dl, c, s, fg, bg, extra)
  dl:AddRectFilled(V2(c.x - s * 0.28, c.y - s * 0.26), V2(c.x + s * 0.28, c.y + s * 0.28), fg, s * 0.06, 15)
  dl:AddRectFilled(V2(c.x - s * 0.28, c.y - s * 0.26), V2(c.x + s * 0.28, c.y - s * 0.10), u32(0.95, 0.30, 0.30), s * 0.06, 3)
  I.texto(dl, extra or '1', c.x, c.y + s * 0.09, s * 0.30, bg, true)
end

DESENHO.loja = function(dl, c, s, fg, bg)
  dl:AddRectFilled(V2(c.x - s * 0.26, c.y - s * 0.10), V2(c.x + s * 0.26, c.y + s * 0.28), fg, s * 0.05, 15)
  dl:PathArcTo(V2(c.x, c.y - s * 0.10), s * 0.13, math.pi, 2 * math.pi, 12)
  dl:PathStroke(fg, false, s * 0.05)
end

DESENHO.saude = function(dl, c, s, fg)
  dl:AddCircleFilled(V2(c.x - s * 0.12, c.y - s * 0.08), s * 0.15, fg, 20)
  dl:AddCircleFilled(V2(c.x + s * 0.12, c.y - s * 0.08), s * 0.15, fg, 20)
  dl:AddTriangleFilled(V2(c.x - s * 0.265, c.y - s * 0.02), V2(c.x + s * 0.265, c.y - s * 0.02), V2(c.x, c.y + s * 0.28), fg)
end

DESENHO.calc = function(dl, c, s, fg, bg)
  for i = 0, 1 do
    for j = 0, 1 do
      local x, y = c.x - s * 0.25 + i * s * 0.27, c.y - s * 0.25 + j * s * 0.27
      dl:AddRectFilled(V2(x, y), V2(x + s * 0.23, y + s * 0.23), fg, s * 0.05, 15)
    end
  end
  local sym = { '+', '-', 'x', '=' }
  for k = 0, 3 do
    local i, j = k % 2, math.floor(k / 2)
    I.texto(dl, sym[k + 1], c.x - s * 0.135 + i * s * 0.27, c.y - s * 0.135 + j * s * 0.27, s * 0.22, bg, true)
  end
end

DESENHO.ajustes = function(dl, c, s, fg, bg)
  for k = 0, 7 do
    local a = k * math.pi / 4
    local ca, sa = math.cos(a), math.sin(a)
    local w = s * 0.06
    local r1, r2 = s * 0.20, s * 0.33
    dl:AddQuadFilled(V2(c.x + ca * r1 - sa * w, c.y + sa * r1 + ca * w), V2(c.x + ca * r2 - sa * w, c.y + sa * r2 + ca * w),
      V2(c.x + ca * r2 + sa * w, c.y + sa * r2 - ca * w), V2(c.x + ca * r1 + sa * w, c.y + sa * r1 - ca * w), fg)
  end
  dl:AddCircleFilled(c, s * 0.24, fg, 24)
  dl:AddCircleFilled(c, s * 0.10, bg, 16)
end

-- Glifos extras (ações do banco e status)
DESENHO.seta_baixo = function(dl, c, s, fg)
  dl:AddLine(V2(c.x, c.y - s * 0.28), V2(c.x, c.y + s * 0.10), fg, s * 0.09)
  dl:AddTriangleFilled(V2(c.x - s * 0.20, c.y + s * 0.02), V2(c.x + s * 0.20, c.y + s * 0.02), V2(c.x, c.y + s * 0.28), fg)
end
DESENHO.seta_cima = function(dl, c, s, fg)
  dl:AddLine(V2(c.x, c.y + s * 0.28), V2(c.x, c.y - s * 0.10), fg, s * 0.09)
  dl:AddTriangleFilled(V2(c.x - s * 0.20, c.y - s * 0.02), V2(c.x, c.y - s * 0.28), V2(c.x + s * 0.20, c.y - s * 0.02), fg)
end
DESENHO.lista = function(dl, c, s, fg)
  for k = -1, 1 do
    dl:AddCircleFilled(V2(c.x - s * 0.22, c.y + k * s * 0.18), s * 0.045, fg, 8)
    dl:AddLine(V2(c.x - s * 0.12, c.y + k * s * 0.18), V2(c.x + s * 0.28, c.y + k * s * 0.18), fg, s * 0.07)
  end
end
DESENHO.cofre = function(dl, c, s, fg, bg)
  dl:AddCircleFilled(V2(c.x, c.y + s * 0.04), s * 0.27, fg, 24)
  dl:AddRectFilled(V2(c.x - s * 0.10, c.y - s * 0.20), V2(c.x + s * 0.10, c.y - s * 0.15), bg, 2, 15)
  dl:AddCircleFilled(V2(c.x + s * 0.12, c.y), s * 0.035, bg, 8)
end
DESENHO.estrela = function(dl, c, s, fg)
  local function pt(a, r) return V2(c.x + math.cos(a) * r, c.y + math.sin(a) * r) end
  local r = s * 0.32
  for k = 0, 4 do
    local a = -math.pi / 2 + k * 2 * math.pi / 5
    dl:AddTriangleFilled(pt(a, r), pt(a + 2.2, r * 0.42), pt(a - 2.2, r * 0.42), fg)
  end
  dl:AddCircleFilled(c, r * 0.42, fg, 12)
end
DESENHO.cifrao = function(dl, c, s, fg) I.texto(dl, '$', c.x, c.y, s * 0.6, fg, true) end
DESENHO.raio = function(dl, c, s, fg)
  dl:AddTriangleFilled(V2(c.x + s * 0.10, c.y - s * 0.32), V2(c.x - s * 0.16, c.y + s * 0.04), V2(c.x + s * 0.02, c.y + s * 0.04), fg)
  dl:AddTriangleFilled(V2(c.x - s * 0.10, c.y + s * 0.32), V2(c.x + s * 0.16, c.y - s * 0.04), V2(c.x - s * 0.02, c.y - s * 0.04), fg)
end

-- Ilustrações de produtos da DevShop (vetoriais). c = centro, s = tamanho do quadro.
local PRODUTO = {}
PRODUTO.notebook = function(dl, c, s)
  local tela = u32(0.15, 0.17, 0.22)
  dl:AddRectFilled(V2(c.x - s * 0.34, c.y - s * 0.30), V2(c.x + s * 0.34, c.y + s * 0.12), u32(0.72, 0.74, 0.78), s * 0.03, 15)
  dl:AddRectFilled(V2(c.x - s * 0.30, c.y - s * 0.26), V2(c.x + s * 0.30, c.y + s * 0.09), tela, s * 0.02, 15)
  dl:AddRectFilledMultiColor(V2(c.x - s * 0.30, c.y - s * 0.26), V2(c.x + s * 0.30, c.y + s * 0.09),
    u32(0.25, 0.40, 0.85), u32(0.50, 0.25, 0.80), u32(0.10, 0.12, 0.30), u32(0.10, 0.20, 0.45))
  dl:AddQuadFilled(V2(c.x - s * 0.40, c.y + s * 0.20), V2(c.x - s * 0.34, c.y + s * 0.12), V2(c.x + s * 0.34, c.y + s * 0.12),
    V2(c.x + s * 0.40, c.y + s * 0.20), u32(0.62, 0.64, 0.68))
  dl:AddRectFilled(V2(c.x - s * 0.08, c.y + s * 0.15), V2(c.x + s * 0.08, c.y + s * 0.18), u32(0.50, 0.52, 0.56), 2, 15)
end
PRODUTO.monitor = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.38, c.y - s * 0.28), V2(c.x + s * 0.38, c.y + s * 0.14), u32(0.10, 0.10, 0.12), s * 0.03, 15)
  dl:AddRectFilledMultiColor(V2(c.x - s * 0.35, c.y - s * 0.25), V2(c.x + s * 0.35, c.y + s * 0.11),
    u32(0.10, 0.55, 0.65), u32(0.20, 0.30, 0.70), u32(0.05, 0.10, 0.25), u32(0.05, 0.25, 0.35))
  dl:AddRectFilled(V2(c.x - s * 0.04, c.y + s * 0.14), V2(c.x + s * 0.04, c.y + s * 0.26), u32(0.30, 0.30, 0.34))
  dl:AddRectFilled(V2(c.x - s * 0.18, c.y + s * 0.26), V2(c.x + s * 0.18, c.y + s * 0.30), u32(0.30, 0.30, 0.34), 3, 15)
end
PRODUTO.tv = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.42, c.y - s * 0.26), V2(c.x + s * 0.42, c.y + s * 0.18), u32(0.06, 0.06, 0.07), s * 0.02, 15)
  dl:AddRectFilledMultiColor(V2(c.x - s * 0.40, c.y - s * 0.24), V2(c.x + s * 0.40, c.y + s * 0.16),
    u32(0.95, 0.55, 0.25), u32(0.85, 0.25, 0.45), u32(0.20, 0.10, 0.35), u32(0.40, 0.20, 0.20))
  dl:AddLine(V2(c.x - s * 0.20, c.y + s * 0.18), V2(c.x - s * 0.26, c.y + s * 0.28), u32(0.25, 0.25, 0.28), s * 0.03)
  dl:AddLine(V2(c.x + s * 0.20, c.y + s * 0.18), V2(c.x + s * 0.26, c.y + s * 0.28), u32(0.25, 0.25, 0.28), s * 0.03)
end
PRODUTO.cadeira = function(dl, c, s)
  local preto, cinza = u32(0.12, 0.12, 0.14), u32(0.35, 0.35, 0.38)
  dl:AddRectFilled(V2(c.x - s * 0.16, c.y - s * 0.36), V2(c.x + s * 0.16, c.y + s * 0.02), preto, s * 0.08, 15)
  dl:AddRectFilled(V2(c.x - s * 0.22, c.y + s * 0.02), V2(c.x + s * 0.22, c.y + s * 0.10), preto, s * 0.04, 15)
  dl:AddRectFilled(V2(c.x - s * 0.02, c.y + s * 0.10), V2(c.x + s * 0.02, c.y + s * 0.24), cinza)
  dl:AddLine(V2(c.x - s * 0.22, c.y + s * 0.30), V2(c.x + s * 0.22, c.y + s * 0.30), cinza, s * 0.04)
  dl:AddCircleFilled(V2(c.x - s * 0.22, c.y + s * 0.32), s * 0.035, preto, 10)
  dl:AddCircleFilled(V2(c.x + s * 0.22, c.y + s * 0.32), s * 0.035, preto, 10)
end
PRODUTO.cafeteira = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.24, c.y - s * 0.32), V2(c.x + s * 0.24, c.y + s * 0.30), u32(0.75, 0.15, 0.15), s * 0.05, 15)
  dl:AddRectFilled(V2(c.x - s * 0.18, c.y - s * 0.06), V2(c.x + s * 0.18, c.y + s * 0.24), u32(0.12, 0.12, 0.14), s * 0.03, 15)
  dl:AddRectFilled(V2(c.x - s * 0.08, c.y + s * 0.08), V2(c.x + s * 0.08, c.y + s * 0.22), u32(0.95, 0.95, 0.95), s * 0.02, 15)
  dl:AddRectFilled(V2(c.x - s * 0.06, c.y + s * 0.08), V2(c.x + s * 0.06, c.y + s * 0.12), u32(0.40, 0.22, 0.10))
end
PRODUTO.roteador = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.34, c.y + s * 0.02), V2(c.x + s * 0.34, c.y + s * 0.20), u32(0.92, 0.92, 0.94), s * 0.04, 15)
  for k = -1, 1 do dl:AddCircleFilled(V2(c.x + k * s * 0.10, c.y + s * 0.11), s * 0.025, u32(0.20, 0.80, 0.40), 8) end
  dl:AddLine(V2(c.x - s * 0.24, c.y + s * 0.02), V2(c.x - s * 0.28, c.y - s * 0.30), u32(0.85, 0.85, 0.88), s * 0.04)
  dl:AddLine(V2(c.x + s * 0.24, c.y + s * 0.02), V2(c.x + s * 0.28, c.y - s * 0.30), u32(0.85, 0.85, 0.88), s * 0.04)
  for k = 1, 3 do
    dl:PathArcTo(V2(c.x, c.y - s * 0.02), k * s * 0.07, -math.pi * 0.80, -math.pi * 0.20, 12)
    dl:PathStroke(u32(0.35, 0.65, 1.0), false, s * 0.025)
  end
end
PRODUTO.powerbank = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.18, c.y - s * 0.32), V2(c.x + s * 0.18, c.y + s * 0.32), u32(0.18, 0.20, 0.25), s * 0.06, 15)
  for k = 0, 3 do
    dl:AddRectFilled(V2(c.x - s * 0.10, c.y + s * 0.20 - k * s * 0.12), V2(c.x + s * 0.10, c.y + s * 0.28 - k * s * 0.12),
      u32(0.25, 0.85, 0.45), 2, 15)
  end
end
PRODUTO.energetico = function(dl, c, s)
  dl:AddRectFilled(V2(c.x - s * 0.15, c.y - s * 0.32), V2(c.x + s * 0.15, c.y + s * 0.32), u32(0.20, 0.35, 0.85), s * 0.05, 15)
  dl:AddRectFilled(V2(c.x - s * 0.15, c.y - s * 0.32), V2(c.x + s * 0.15, c.y - s * 0.26), u32(0.75, 0.77, 0.80), s * 0.03, 3)
  DESENHO.raio(dl, V2(c.x, c.y + s * 0.02), s * 0.5, u32(1.0, 0.85, 0.20))
end
PRODUTO.cafe = function(dl, c, s)
  for k = -1, 1 do
    local x = c.x + k * s * 0.20
    dl:AddRectFilled(V2(x - s * 0.08, c.y - s * 0.06), V2(x + s * 0.08, c.y + s * 0.18), u32(0.45, 0.25, 0.12), s * 0.04, 15)
    dl:AddRectFilled(V2(x - s * 0.09, c.y - s * 0.10), V2(x + s * 0.09, c.y - s * 0.05), u32(0.85, 0.70, 0.30), 2, 15)
  end
end

-- Fotos reais dos modelos 3D (moonloader/recursos/fotos/<id>.png), carregadas sob demanda e guardadas.
local FOTOS = {}
function I.foto(id)
  if not id then return nil end
  local f = FOTOS[id]
  if f ~= nil then return f or nil end
  FOTOS[id] = false                                   -- marca antes: se falhar, não tenta de novo a cada frame
  local caminho = getWorkingDirectory() .. '\\recursos\\fotos\\' .. id .. '.png'
  if not doesFileExist(caminho) then return nil end
  local ok, tex = pcall(imgui.CreateTextureFromFile, caminho)
  if ok and tex ~= nil then FOTOS[id] = tex; return tex end
  print('[dev_remoto] foto não carregada: ' .. caminho)
  return nil
end

-- Desenha a foto do produto (ou a ilustração por código, se não houver foto) num quadro arredondado.
function I.produto(dl, ilus, centro, tam, foto)
  local h = tam / 2
  dl:AddRectFilled(V2(centro.x - h, centro.y - h), V2(centro.x + h, centro.y + h), u32(0.93, 0.94, 0.96), tam * 0.14, 15)
  local tex = I.foto(foto)
  if tex then
    dl:AddImage(tex, V2(centro.x - h, centro.y - h), V2(centro.x + h, centro.y + h))
    return
  end
  local fn = PRODUTO[ilus]
  if fn then fn(dl, centro, tam) end
end

-- Silhueta de carro (vista lateral) para a vitrine das concessionárias. idx = cor (índice de cor do jogo).
local PALETA = { { 0.10, 0.10, 0.12 }, { 0.92, 0.92, 0.94 }, { 0.60, 0.62, 0.66 }, { 0.75, 0.12, 0.14 }, { 0.12, 0.30, 0.70 },
  { 0.12, 0.45, 0.25 }, { 0.85, 0.65, 0.15 }, { 0.40, 0.18, 0.55 } }
function I.carro(dl, centro, tam, idx, tipo)
  local k = PALETA[((idx or 0) % #PALETA) + 1]
  local corpo, vidro = u32(k[1], k[2], k[3]), u32(0.55, 0.75, 0.90)
  local h = tam / 2
  dl:AddRectFilled(V2(centro.x - h, centro.y - h), V2(centro.x + h, centro.y + h), u32(0.93, 0.94, 0.96), tam * 0.12, 15)
  if tipo == 'Moto' then
    local y1 = centro.y + tam * 0.16
    for _, dx in ipairs({ -0.25, 0.25 }) do
      dl:AddCircle(V2(centro.x + tam * dx, y1), tam * 0.13, u32(0.08, 0.08, 0.09), 16, tam * 0.04)
    end
    dl:AddLine(V2(centro.x - tam * 0.25, y1), V2(centro.x - tam * 0.02, centro.y - tam * 0.05), corpo, tam * 0.05)
    dl:AddLine(V2(centro.x - tam * 0.02, centro.y - tam * 0.05), V2(centro.x + tam * 0.25, y1), corpo, tam * 0.05)
    dl:AddLine(V2(centro.x - tam * 0.10, centro.y - tam * 0.06), V2(centro.x + tam * 0.10, centro.y - tam * 0.06), u32(0.08, 0.08, 0.09), tam * 0.05)
    dl:AddLine(V2(centro.x + tam * 0.12, centro.y - tam * 0.18), V2(centro.x + tam * 0.20, centro.y - tam * 0.02), corpo, tam * 0.04)
    return
  end
  local alto = (tipo == 'SUV' or tipo == 'Picape') and 0.20 or 0.15
  local baixo = (tipo == 'Esportivo' or tipo == 'Superesportivo') and 0.09 or alto
  local y0 = centro.y + tam * 0.10
  dl:AddRectFilled(V2(centro.x - tam * 0.40, y0 - tam * 0.12), V2(centro.x + tam * 0.40, y0 + tam * 0.06), corpo, tam * 0.05, 15)
  dl:AddQuadFilled(V2(centro.x - tam * 0.24, y0 - tam * 0.12), V2(centro.x - tam * 0.14, y0 - tam * (0.12 + baixo)),
    V2(centro.x + tam * 0.16, y0 - tam * (0.12 + baixo)), V2(centro.x + tam * 0.30, y0 - tam * 0.12), corpo)
  dl:AddQuadFilled(V2(centro.x - tam * 0.20, y0 - tam * 0.13), V2(centro.x - tam * 0.12, y0 - tam * (0.11 + baixo)),
    V2(centro.x + tam * 0.14, y0 - tam * (0.11 + baixo)), V2(centro.x + tam * 0.25, y0 - tam * 0.13), vidro)
  for _, dx in ipairs({ -0.24, 0.24 }) do
    dl:AddCircleFilled(V2(centro.x + tam * dx, y0 + tam * 0.07), tam * 0.075, u32(0.08, 0.08, 0.09), 14)
    dl:AddCircleFilled(V2(centro.x + tam * dx, y0 + tam * 0.07), tam * 0.035, u32(0.70, 0.72, 0.76), 10)
  end
end

-- Só o símbolo, sem o fundo do app.
function I.glifo(dl, id, centro, tam, fg, bg)
  local fn = DESENHO[id]
  if fn then fn(dl, centro, tam, fg, bg or u32(0, 0, 0, 1)) end
end

I.cores = {
  telefone = { 0.20, 0.78, 0.35 }, zap = { 0.15, 0.70, 0.40 }, email = { 0.20, 0.50, 0.95 }, mapa = { 0.95, 0.35, 0.30 },
  devlink = { 0.05, 0.40, 0.75 }, trabalho = { 0.45, 0.32, 0.22 }, banco = { 0.50, 0.25, 0.80 }, bolsa = { 0.10, 0.60, 0.45 },
  corrida = { 0.10, 0.10, 0.12 }, garagem = { 0.20, 0.28, 0.45 }, imoveis = { 0.15, 0.55, 0.50 }, tinder = { 0.95, 0.30, 0.38 }, role = { 0.98, 0.60, 0.12 }, rango = { 0.92, 0.25, 0.25 }, agenda = { 0.96, 0.96, 0.96 }, loja = { 0.20, 0.55, 0.95 },
  saude = { 0.96, 0.96, 0.96 }, calc = { 0.18, 0.18, 0.20 }, ajustes = { 0.45, 0.47, 0.52 },
}
local FG_ESCURO = { agenda = true, saude = true }

-- Desenha o ícone do app (quadrado arredondado + símbolo). badge = número (ou nil).
function I.desenhar(dl, id, centro, tam, badge, extra)
  local cor = I.cores[id] or { 0.4, 0.4, 0.4 }
  local h = tam / 2
  local a, b = V2(centro.x - h, centro.y - h), V2(centro.x + h, centro.y + h)
  dl:AddRectFilled(a, b, u32(cor[1], cor[2], cor[3]), tam * 0.24, 15)
  dl:AddRectFilled(a, V2(b.x, centro.y), u32(1, 1, 1, 0.08), tam * 0.24, 3)
  local fg = FG_ESCURO[id] and u32(0.95, 0.30, 0.35) or u32(1, 1, 1)
  if id == 'agenda' then fg = u32(0.96, 0.96, 0.96) end
  local bg = u32(cor[1], cor[2], cor[3])
  if id == 'agenda' then bg = u32(0.15, 0.15, 0.18) end
  local fn = DESENHO[id]
  if fn then fn(dl, centro, tam, fg, bg, extra) end
  if badge and badge > 0 then
    local p = V2(b.x - tam * 0.06, a.y + tam * 0.06)
    dl:AddCircleFilled(p, tam * 0.19, u32(0.95, 0.20, 0.22), 20)
    I.texto(dl, badge > 99 and '99+' or tostring(badge), p.x, p.y, tam * 0.22, u32(1, 1, 1), true)
  end
end

return I
