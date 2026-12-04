-- devremoto/ui/pc.lua - Janela do DevOS no PC: cabeçalho, menu lateral e conteúdo.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local Pg = require 'devremoto.ui.paginas'
local Modais = require 'devremoto.ui.modais'
local SO = require 'devremoto.ui.so'

local M = {}
local V2 = imgui.ImVec2

function M.criar(ctx)
  local aberto = imgui.new.bool(false)
  local ui = { pagina = 'inicio', compacto = false, so = 'windows', janelaAberta = false, maxim = false, menu = false }

  function ui.setPagina(p) ui.pagina = p; ui.confirmarDemissao = false; ui.janelaAberta = true end
  -- escolhe o sistema do computador (windows/mac) e volta para a área de trabalho
  function ui.setSO(so) ui.so = (so == 'mac') and 'mac' or 'windows'; ui.janelaAberta = false; ui.pagina = 'inicio'; ui.menu = false end
  function ui.abrirModal(tipo, dados) Modais.abrir(ctx, ui, tipo, dados) end
  function ui.abrir() aberto[0] = true end
  function ui.fechar() aberto[0] = false; Modais.fechar(ctx, ui) end
  function ui.estaAberto() return aberto[0] end
  function ui.mostrarResultado(r)
    if r.roleta then
      ui.abrirModal('roleta', { chance = r.roleta[1], aprovado = r.roleta[2], titulo = r.roleta[3], msg = r.msg })
    elseif ui.modal and ui.modal.tipo == 'aguardando' then
      Modais.fechar(ctx, ui)
    end
  end

  local function conteudo()
    local msg, tipo = ctx.mensagem()
    if msg then
      local cor = tipo == 'ok' and T.cor.verde or tipo == 'erro' and T.cor.vermelho or T.cor.amarelo
      imgui.PushStyleColor(imgui.Col.Text, cor)
      T.wrap(msg)
      imgui.PopStyleColor(1)
      imgui.Separator()
    end
    if Modais.desenhar(ctx, ui) then return end
    local fn = Pg[ui.pagina] or Pg.inicio
    if not T.protegido('pc ' .. tostring(ui.pagina), fn, ctx, ui) then ui.pagina = 'inicio' end
  end

  -- Some durante o menu de pausa (ESC); volta sozinha ao sair do menu.
  local sub = imgui.OnFrame(function() return aberto[0] and not isPauseMenuActive() end, function()
    local resX, resY = getScreenResolution()
    local w, h = math.min(1100, resX * 0.92), math.min(680, resY * 0.86)
    imgui.SetNextWindowPos(V2(resX / 2, resY / 2), imgui.Cond.Always, V2(0.5, 0.5))
    imgui.SetNextWindowSize(V2(w, h), imgui.Cond.Always)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V2(0, 0))
    local f = imgui.WindowFlags
    if imgui.Begin('DevOS##pc', nil, f.NoDecoration + f.NoMove + f.NoBackground + f.NoSavedSettings) then
      if ui.modal then ui.janelaAberta = true end   -- teste técnico/entrevista/roleta abrem a janela
      if not T.protegido('sistema ' .. ui.so, SO.desenhar, ctx, ui, conteudo) then ui.janelaAberta = false end
    end
    imgui.End()
    imgui.PopStyleVar(1)
  end)
  sub.LockPlayer = true
  ui.sub = sub
  return ui
end

return M
