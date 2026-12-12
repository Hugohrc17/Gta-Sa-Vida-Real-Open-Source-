-- vidareal/pc.lua - PC de casa. O lugar é marcado pelo app Casa do celular (c.gta5.pc), como a "estação" do SA.
-- Perto dele, a pé: E abre o computador (VidaOS) em tela grande, com os mesmos apps do celular.
-- Teclas: 1-9 e 0 trocam de app (1 = Expediente) (ou clique na barra lateral); setas/Enter/rodinha como no celular; Backspace volta e,
-- no início de um app, desliga o PC.

local D = require 'vidareal.desenho'
local A = require 'vidareal.apps'
local X = require 'vidareal.expediente'
local T = D.tema

local PC = { aberto = false, cel = { sel = 1, acao = 1, scroll = 0, app = 'expediente' } }

-- itens da barra lateral: o Expediente (só no PC) e os apps do celular
local function itens()
  local l = { { id = 'expediente', nome = 'Expediente', icone = 'ic_trabalho', cor = { 40, 170, 120 } } }
  for _, a in ipairs(A.APPS) do l[#l + 1] = a end
  return l
end

local function desligar(c)
  PC.aberto = false
  if X.sessao then X.pararSessao(c, 'Você saiu do PC: expediente pausado.') end
end
PC.desligar = desligar
local RAIO = 1.6

function PC.perto(c)
  local pc = c.gta5 and c.gta5.pc
  if not pc then return false end
  local ped = PLAYER.PLAYER_PED_ID()
  if PED.IS_PED_IN_ANY_VEHICLE(ped, false) then return false end
  local p = ENTITY.GET_ENTITY_COORDS(ped, true)
  return (p.x - pc.x) ^ 2 + (p.y - pc.y) ^ 2 + (p.z - pc.z) ^ 2 < RAIO * RAIO
end

function PC.marcar(c)
  local ped = PLAYER.PLAYER_PED_ID()
  local p = ENTITY.GET_ENTITY_COORDS(ped, true)
  c.gta5 = c.gta5 or {}
  c.gta5.pc = { x = p.x, y = p.y, z = p.z, h = ENTITY.GET_ENTITY_HEADING(ped) }
end

local function desenhar(c, inp)
  -- monitor
  local mx, my, mw, mh = 0.15, 0.08, 0.70, 0.82
  D.painel(mx, my, mw, mh, 0.025, { 30, 31, 38 })
  local sx, sy, sw, sh = mx + 0.008, my + 0.014, mw - 0.016, mh - 0.028
  D.ret(sx, sy, sw, sh, T.fundo)
  -- barra superior
  D.ret(sx, sy, sw, 0.034, { 18, 19, 25 })
  D.texto('VidaOS', sx + 0.012, sy + 0.006, 0.28, T.texto)
  D.texto(string.format('%d:%02d', CLOCK.GET_CLOCK_HOURS(), CLOCK.GET_CLOCK_MINUTES()), sx + sw - 0.012, sy + 0.006, 0.28, T.texto, 'd')
  D.texto('Backspace: voltar / desligar', sx + sw / 2, sy + 0.008, 0.22, T.suave, 'c')
  -- barra lateral
  local lx, ly, lw = sx + 0.01, sy + 0.05, 0.13
  for i, app in ipairs(itens()) do
    local y = ly + (i - 1) * 0.06
    local sel = PC.cel.app == app.id
    if sel then D.painel(lx, y, lw, 0.05, 0.012, T.cartao2) end
    local lado = 0.022
    D.tex('squircle', 5, lx + 0.006, y + 0.005, lado, lado * D.aspecto, app.cor)
    D.tex(app.icone, 6, lx + 0.006 + lado * 0.18, y + 0.005 + lado * D.aspecto * 0.18, lado * 0.64, lado * D.aspecto * 0.64)
    D.texto(i .. '  ' .. app.nome, lx + 0.036, y + 0.012, 0.28, sel and T.texto or T.suave)
    if (inp.clicou and D.dentro(inp.mx, inp.my, lx, y, lw, 0.05)) or wasKeyPressed(i < 10 and 0x30 + i or 0x30) then
      PC.cel.app, PC.cel.sub, PC.cel.scroll = app.id, nil, 0
    end
  end
  -- conteúdo: coluna central (os apps são pensados para a largura de um celular)
  local cw = 0.30
  local t = { x = lx + lw + (sx + sw - (lx + lw) - cw) / 2, y = sy + 0.04, w = cw, h = sh - 0.05 }
  if PC.cel.app == 'expediente' then
    X.desenharPC(c, t, inp)
    if inp.voltar then desligar(c) end
  else
    A.desenhar(PC.cel, t, inp, c, 'pc')
    if not PC.cel.app then desligar(c) end              -- Backspace no início do app: desliga
  end
  X.noExpediente = PC.cel.app == 'expediente'
  X.processarTeclas(c)
end

function PC.quadro(c, log, ocupado)
  if not PC.aberto then
    if not ocupado and PC.perto(c) then
      D.ajuda('Pressione E para usar o PC')
      if wasKeyPressed(0x45) then
        PC.aberto, PC.cel.app, PC.cel.sub, PC.cel.scroll = true, 'expediente', nil, 0
        AUDIO.PLAY_SOUND_FRONTEND(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
      end
    end
    return
  end
  if not PC.perto(c) then desligar(c) return end
  PAD.DISABLE_ALL_CONTROL_ACTIONS(0)
  HUD.SET_MOUSE_CURSOR_THIS_FRAME()
  local inp = {
    mx = PAD.GET_DISABLED_CONTROL_NORMAL(0, 239), my = PAD.GET_DISABLED_CONTROL_NORMAL(0, 240),
    clicou = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 24),
    rodaCima = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 241), rodaBaixo = PAD.IS_DISABLED_CONTROL_JUST_PRESSED(0, 242),
    esq = wasKeyPressed(0x25), dir = wasKeyPressed(0x27), cima = wasKeyPressed(0x26), baixo = wasKeyPressed(0x28),
    enter = wasKeyPressed(0x0D), voltar = wasKeyPressed(0x08),
  }
  desenhar(c, inp)
end

return PC
