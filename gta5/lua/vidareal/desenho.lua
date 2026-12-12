-- vidareal/desenho.lua - Primitivas de desenho do celular (GTA 5 / LuaV).
-- Coordenadas: frações da tela (x da largura, y da altura), canto superior esquerdo.
-- Ordem: retângulos e textos nativos ficam POR BAIXO das texturas (Script Hook V desenha as texturas por último).
-- Por isso cantos arredondados são máscaras (texturas na cor do fundo) só nos cantos, onde nunca há texto.

local ffi = require 'ffi'
local D = {}

pcall(ffi.cdef, [[
  int  shv_createTexture(const char* arquivo) __asm__("?createTexture@@YAHPEBD@Z");
  void shv_drawTexture(int id, int index, int level, int time, float sizeX, float sizeY, float centerX, float centerY,
                       float posX, float posY, float rotation, float screenHeightScaleFactor,
                       float r, float g, float b, float a) __asm__("?drawTexture@@YAXHHHHMMMMMMMMMMMM@Z");
]])
local SHV = ffi.load('ScriptHookV.dll')

-- tema escuro, moderno e limpo (mesma família de cores do DevOS do SA)
D.tema = {
  fundo    = { 10, 11, 15 },
  cartao   = { 24, 26, 33 },
  cartao2  = { 34, 37, 47 },
  linha    = { 44, 47, 58 },
  texto    = { 238, 240, 245 },
  suave    = { 140, 146, 160 },
  azul     = { 92, 140, 255 },
  verde    = { 72, 209, 133 },
  vermelho = { 242, 97, 102 },
  amarelo  = { 255, 199, 71 },
  roxo     = { 178, 128, 255 },
}

D.aspecto = 16 / 9
D.ANCHO_CHAR = 0.015   -- largura média de um caractere (fração da largura da tela) por 1.0 de escala do texto
D.TEX = {}

function D.carregarTexturas(pasta, nomes, log)
  for _, n in ipairs(nomes) do
    local ok, id = pcall(SHV.shv_createTexture, pasta .. n .. '.png')
    D.TEX[n] = ok and id or -1
    if log then log('textura', n, D.TEX[n]) end
  end
end

local indice = {}
function D.novoQuadro()
  indice = {}
  local ok, a = pcall(GRAPHICS.GET_ASPECT_RATIO, false)
  if ok and type(a) == 'number' and a > 0.5 then D.aspecto = a end
end

-- textura: w = fração da largura, h = fração da altura
function D.tex(nome, nivel, x, y, w, h, cor, a)
  local id = D.TEX[nome]
  if not id or id < 0 then return end
  indice[nome] = (indice[nome] or -1) + 1
  cor = cor or { 255, 255, 255 }
  SHV.shv_drawTexture(id, indice[nome], nivel, 100, w, h / D.aspecto, 0.5, 0.5, x + w / 2, y + h / 2, 0.0, D.aspecto,
    cor[1] / 255, cor[2] / 255, cor[3] / 255, (a or cor[4] or 255) / 255)
end

function D.ret(x, y, w, h, cor, a)
  GRAPHICS.DRAW_RECT(x + w / 2, y + h / 2, w, h, cor[1], cor[2], cor[3], a or cor[4] or 255, false)
end

-- retângulo com cantos arredondados. raio em fração da ALTURA; fundo = cor do que está atrás do cartão.
function D.cartao(x, y, w, h, raio, cor, fundo, a)
  D.ret(x, y, w, h, cor, a)
  D.cantos(x, y, w, h, raio, fundo)
end

function D.cantos(x, y, w, h, raio, fundo)
  local rw = raio / D.aspecto
  D.tex('canto_se', 2, x, y, rw, raio, fundo)
  D.tex('canto_sd', 2, x + w - rw, y, rw, raio, fundo)
  D.tex('canto_ie', 2, x, y + h - raio, rw, raio, fundo)
  D.tex('canto_id', 2, x + w - rw, y + h - raio, rw, raio, fundo)
end

-- painel arredondado "solto" (sobre o mundo do jogo, onde não há cor de fundo para as máscaras):
-- cruz de dois retângulos + 4 círculos nos cantos (texturas, mas só nos cantos, onde não há texto). Use cor opaca.
function D.painel(x, y, w, h, raio, cor)
  local rw = raio / D.aspecto
  D.ret(x + rw, y, w - 2 * rw, h, cor)
  D.ret(x, y + raio, w, h - 2 * raio, cor)
  for _, k in ipairs({ { x, y }, { x + w - 2 * rw, y }, { x, y + h - 2 * raio }, { x + w - 2 * rw, y + h - 2 * raio } }) do
    D.tex('circulo', 1, k[1], k[2], 2 * rw, 2 * raio, cor)
  end
end

-- aviso no canto da tela (feed do jogo)
function D.notificar(txt)
  HUD.BEGIN_TEXT_COMMAND_THEFEED_POST('STRING')
  HUD.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(tostring(txt))
  HUD.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, true)
end

-- dica no canto superior esquerdo (chamar todo quadro)
function D.ajuda(txt)
  HUD.BEGIN_TEXT_COMMAND_DISPLAY_HELP('STRING')
  HUD.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(tostring(txt))
  HUD.END_TEXT_COMMAND_DISPLAY_HELP(0, false, false, -1)
end

-- degradê vertical de c1 para c2 em faixas
function D.degrade(x, y, w, h, c1, c2, faixas)
  faixas = faixas or 10
  for i = 0, faixas - 1 do
    local k = i / (faixas - 1)
    local cor = { math.floor(c1[1] + (c2[1] - c1[1]) * k), math.floor(c1[2] + (c2[2] - c1[2]) * k), math.floor(c1[3] + (c2[3] - c1[3]) * k) }
    D.ret(x, y + h * i / faixas, w, h / faixas + 0.001, cor)
  end
end

-- altura aproximada do texto (fonte 0) em fração da altura da tela
function D.alturaTexto(escala) return escala * 0.072 end

-- alinhar: 'e' esquerda, 'c' centro (x = centro), 'd' direita (x = borda direita)
function D.texto(s, x, y, escala, cor, alinhar, fonte, quebraEm)   -- quebraEm: borda direita para quebrar linha
  cor = cor or D.tema.texto
  HUD.SET_TEXT_FONT(fonte or 0)
  HUD.SET_TEXT_SCALE(escala, escala)
  HUD.SET_TEXT_COLOUR(cor[1], cor[2], cor[3], cor[4] or 255)
  if alinhar == 'c' then HUD.SET_TEXT_JUSTIFICATION(0)
  elseif alinhar == 'd' then HUD.SET_TEXT_JUSTIFICATION(2) HUD.SET_TEXT_WRAP(0.0, x)
  elseif quebraEm then HUD.SET_TEXT_WRAP(x, quebraEm) end
  HUD.BEGIN_TEXT_COMMAND_DISPLAY_TEXT('STRING')
  HUD.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(tostring(s))
  HUD.END_TEXT_COMMAND_DISPLAY_TEXT(alinhar == 'd' and 0.0 or x, y, 0)
end

-- barra de progresso fina
function D.barra(x, y, w, h, frac, cor, trilho)
  D.ret(x, y, w, h, trilho or D.tema.linha)
  frac = math.max(0, math.min(1, frac or 0))
  if frac > 0 then D.ret(x, y, w * frac, h, cor or D.tema.azul) end
end

-- corta texto UTF-8 em n caracteres
function D.corta(s, n)
  s = tostring(s or '')
  local out, k = {}, 0
  for ch in s:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
    k = k + 1
    if k > n then return table.concat(out) .. '...' end
    out[k] = ch
  end
  return s
end

function D.dentro(mx, my, x, y, w, h) return mx and mx >= x and mx <= x + w and my >= y and my <= y + h end

return D
