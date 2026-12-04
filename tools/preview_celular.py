"""Pré-visualização do DevPhone: executa ui/celular.lua com um imgui falso que grava os comandos de
desenho e os renderiza com matplotlib. Gera tools/out/celular_<tela>.png.
Uso: python tools/preview_celular.py [resX resY]
"""
import os, sys, math
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Circle, Polygon, Wedge
from matplotlib.collections import LineCollection

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
resX, resY = (int(sys.argv[1]), int(sys.argv[2])) if len(sys.argv) > 2 else (1280, 1024)
lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
lua.execute(f"RES_X, RES_Y = {resX}, {resY}")
lua.execute(r'''
CMDS = {}
local function V(x, y) return { x = x or 0, y = y or 0 } end
local function rec(...) CMDS[#CMDS + 1] = { ... } end
local path = {}
local dl = {
  AddRectFilled = function(_, a, b, col, r) rec('rect', a.x, a.y, b.x, b.y, col, r or 0) end,
  AddRect = function(_, a, b, col, r, f, th) rec('rectline', a.x, a.y, b.x, b.y, col, r or 0, th or 1) end,
  AddRectFilledMultiColor = function(_, a, b, c1, c2, c3, c4) rec('grad', a.x, a.y, b.x, b.y, c1, c3) end,
  AddCircleFilled = function(_, c, r, col) rec('circle', c.x, c.y, r, col) end,
  AddCircle = function(_, c, r, col, n, th) rec('circleline', c.x, c.y, r, col, th or 1) end,
  AddLine = function(_, a, b, col, th) rec('line', a.x, a.y, b.x, b.y, col, th or 1) end,
  AddTriangleFilled = function(_, a, b, c, col) rec('poly', col, a.x, a.y, b.x, b.y, c.x, c.y) end,
  AddQuadFilled = function(_, a, b, c, d, col) rec('poly', col, a.x, a.y, b.x, b.y, c.x, c.y, d.x, d.y) end,
  AddTextFontPtr = function(_, f, size, pos, col, txt) rec('text', pos.x, pos.y, size, col, txt) end,
  AddText = function(_, pos, col, txt) rec('text', pos.x, pos.y, 14, col, txt) end,
  PathArcTo = function(_, c, r, a0, a1, n)
    n = math.max(n or 12, 6)
    for i = 0, n do local a = a0 + (a1 - a0) * i / n; path[#path + 1] = c.x + math.cos(a) * r; path[#path + 1] = c.y + math.sin(a) * r end
  end,
  PathLineTo = function(_, p) path[#path + 1] = p.x; path[#path + 1] = p.y end,
  PathFillConvex = function(_, col) rec('poly', col, unpack(path)); path = {} end,
  PathStroke = function(_, col, closed, th) rec('stroke', col, th or 1, unpack(path)); path = {} end,
  PushClipRect = function() end, PopClipRect = function() end,
}
local enum = function() return setmetatable({}, { __index = function() return 1 end }) end
local subs = {}
local cursor = V(0, 0)
local fake = {
  new = { bool = function(v) return { [0] = v } end },
  ImVec2 = V, ImVec4 = function(r, g, b, a) return { x = r, y = g, z = b, w = a } end,
  Col = enum(), Cond = enum(), WindowFlags = enum(), StyleVar = enum(),
  OnFrame = function(cond, f) local s = { cond = cond, f = f }; subs[#subs + 1] = s; return s end,
  GetStyle = function() return { Colors = {} } end, GetTime = function() return 99 end,
  CalcTextSize = function(s) return V(#s * 7, 14) end, GetContentRegionAvail = function() return V(300, 400) end,
  GetWindowSize = function() return V(380, 790) end, GetCursorScreenPos = function() return cursor end,
  SetCursorScreenPos = function(p) cursor = p end,
  GetWindowPos = function() return SETNEXT.pos or V(0, 0) end, GetFont = function() return {} end, GetFontSize = function() return 14 end,
  GetWindowDrawList = function() return dl end, ColorConvertFloat4ToU32 = function(v) return v end,
  Begin = function() return true end, BeginChild = function() return true end,
  BeginTabBar = function() return false end, BeginTabItem = function() return false end,
  Button = function() return false end, Selectable = function() return false end, InvisibleButton = function() return false end,
  IsItemHovered = function() return false end,
}
SETNEXT = {}
fake.SetNextWindowPos = function(p) SETNEXT.pos = p end
fake.SetNextWindowSize = function(s) SETNEXT.size = s end
package.loaded['mimgui'] = setmetatable(fake, { __index = function() return function() end end })
function getScreenResolution() return RES_X, RES_Y end
function isPauseMenuActive() return false end
local C = require 'devremoto.carreira'; local S = require 'devremoto.sim'; local P = require 'devremoto.processo'
local c = C.novoEstado(); S.inicializar(c, function() return 0.3 end)
c.agora = c.dia * 1440 + 14 * 60 + 37
c.banco.saldo = 18450; c.banco.nivel = 'gold'
C.contratar(c, P.montarProposta(function() return 0.3 end, 'local', 'jr'))
c.minutos_hoje = 290
local CL = require 'devremoto.celular_logica'
CL.notificar(c, 'email', 'E-mail: vagas@capivaralabs.com.br', 'Resultado da triagem - Capivara Labs')
CL.notificar(c, 'zap', 'Mãe', 'Filho(a), fiquei sabendo do emprego novo! <3')
CL.notificar(c, 'banco', 'Ipê Bank', 'Pix recebido: $2.550 - Salário')
c.celular.notifs[1].quando = c.agora - 3
local ctx = { C = C, P = P, T = require 'devremoto.trabalho', L = require 'devremoto.loja', E = require 'devremoto.email',
  D = C.dados, U = C.util, B = require 'devremoto.banco', CL = CL,
  c = function() return c end, saldo = function() return c.banco.saldo end, carteira = function() return 1320 end,
  agir = function() end, mensagem = function() return nil end, sessao = function() return nil end,
  carregando = function() return false end, ultimaNotificacao = function() return nil end,
  tamanhoCelular = function() return 0.70 end, teclas = {}, hud = { toasts = {} } }
CEL = require('devremoto.ui.celular').criar(ctx)
SUB = subs[#subs]
function desenhar(tela)
  CMDS = {}
  CEL.abrir()
  if tela == 'bloqueio' then CEL.bloqueado = true
  elseif tela == 'inicio' then CEL.bloqueado = false; CEL.pagina = nil
  elseif tela == 'banco' then CEL.bloqueado = false; CEL.pagina = 'banco'; CEL.bancoAba = 'inicio'; CEL.ultimaPagina = 'banco'; CEL.paginaDesde = -10
  elseif tela == 'ligacao' then CEL.bloqueado = false; c._chamada = { tipo = 'recrutador', nome = 'Ana Souza', estado = 'tocando' } end
  CEL.abertoEm = -10
  SUB.f({})
  c._chamada = nil
  return CMDS
end
''')
g = lua.globals()

def cor(v):
    if v is None: return (1, 1, 1, 1)
    return (float(v.x), float(v.y), float(v.z), float(v.w if v.w is not None else 1))

def render(tela):
    cmds = g.desenhar(tela)
    pos, size = g.SETNEXT.pos, g.SETNEXT.size
    x0, y0, w, h = pos.x - 10, pos.y - 10, size.x + 20, size.y + 20
    fig = plt.figure(figsize=(w / 100, h / 100), dpi=100)
    ax = fig.add_axes([0, 0, 1, 1]); ax.set_xlim(x0, x0 + w); ax.set_ylim(y0 + h, y0); ax.axis('off')
    fig.patch.set_facecolor((0.55, 0.62, 0.55))
    for k in range(1, len(cmds) + 1):
        cm = list(cmds[k].values())
        t = cm[0]
        if t == 'rect':
            _, ax_, ay, bx, by, col, r = cm
            r = min(float(r), abs(bx - ax_) / 2, abs(by - ay) / 2)
            ax.add_patch(FancyBboxPatch((ax_ + r, ay + r), bx - ax_ - 2 * r, by - ay - 2 * r, boxstyle=f'round,pad={r}', fc=cor(col), ec='none'))
        elif t == 'rectline':
            _, ax_, ay, bx, by, col, r, th = cm
            r = min(float(r), abs(bx - ax_) / 2, abs(by - ay) / 2)
            ax.add_patch(FancyBboxPatch((ax_ + r, ay + r), bx - ax_ - 2 * r, by - ay - 2 * r, boxstyle=f'round,pad={r}', fc='none', ec=cor(col), lw=th * 0.7))
        elif t == 'grad':
            _, ax_, ay, bx, by, c1, c2 = cm
            n = 24
            for i in range(n):
                f = i / (n - 1)
                a, b = cor(c1), cor(c2)
                ax.add_patch(plt.Rectangle((ax_, ay + (by - ay) * i / n), bx - ax_, (by - ay) / n + 0.5,
                    fc=tuple(a[j] * (1 - f) + b[j] * f for j in range(4)), ec='none'))
        elif t == 'circle':
            _, cx, cy, r, col = cm
            ax.add_patch(Circle((cx, cy), r, fc=cor(col), ec='none'))
        elif t == 'circleline':
            _, cx, cy, r, col, th = cm
            ax.add_patch(Circle((cx, cy), r, fc='none', ec=cor(col), lw=th * 0.7))
        elif t == 'line':
            _, ax_, ay, bx, by, col, th = cm
            ax.plot([ax_, bx], [ay, by], color=cor(col), lw=th * 0.7, solid_capstyle='round')
        elif t == 'poly':
            col = cm[1]; pts = cm[2:]
            if len(pts) >= 6:
                ax.add_patch(Polygon(list(zip(pts[0::2], pts[1::2])), fc=cor(col), ec='none'))
        elif t == 'stroke':
            col, th = cm[1], cm[2]; pts = cm[3:]
            if len(pts) >= 4: ax.plot(pts[0::2], pts[1::2], color=cor(col), lw=th * 0.7)
        elif t == 'text':
            _, tx, ty, tam, col, txt = cm
            ax.text(tx, ty, txt, color=cor(col), fontsize=tam * 0.72, va='top', ha='left', family='DejaVu Sans', fontweight='bold')
    out = os.path.join(raiz, 'tools', 'out', f'celular_{tela}.png')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    fig.savefig(out, dpi=100); plt.close(fig)
    print(out, f'janela {size.x:.0f}x{size.y:.0f} em tela {resX}x{resY}')

for tela in ['bloqueio', 'inicio', 'banco', 'ligacao']:
    render(tela)
