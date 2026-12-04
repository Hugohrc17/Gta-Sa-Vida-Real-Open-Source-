-- devremoto/ui/painel_carro.lua - painel de comandos do carro (sem cursor: as teclas 1-8 acionam os itens).
-- ctx.carroCtl = controlador de devremoto.controle_carro; ctx.teclaPainelNome = texto da tecla que abre o painel.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'
local CC = require 'devremoto.controle_carro'

local M = {}
local V2 = imgui.ImVec2

local FLAGS
local function flags()
  if not FLAGS then
    local f = imgui.WindowFlags
    FLAGS = f.NoDecoration + f.AlwaysAutoResize + f.NoInputs + f.NoFocusOnAppearing + f.NoSavedSettings + f.NoMove
  end
  return FLAGS
end

local function painel(ctx, resY)
  local ctl = ctx.carroCtl
  imgui.SetNextWindowPos(V2(24, resY * 0.40), imgui.Cond.Always, V2(0, 0.5))
  imgui.SetNextWindowBgAlpha(0.9)
  if imgui.Begin('##painel_carro', nil, flags()) then
    imgui.SetWindowFontScale(1.15 * T.base)
    T.cor_txt(T.cor.destaque2, 'PAINEL DO CARRO')
    imgui.SetWindowFontScale(T.base)
    imgui.Separator()
    for _, it in ipairs(CC.ITENS) do
      local on = ctl.ativo(it.id)
      T.cor_txt(T.cor.amarelo, '[' .. it.tecla .. ']')
      imgui.SameLine()
      T.txt(it.nome)
      imgui.SameLine(190 * T.base)
      T.cor_txt(on and T.cor.verde or T.cor.suave, ctl.estadoTexto(it.id))
    end
    imgui.Separator()
    if ctl.msg then T.cor_txt(T.cor.verde, ctl.msg) else T.suave('Aperte ' .. (ctx.teclaPainelNome or 'L') .. ' para fechar') end
    imgui.Dummy(V2(250 * T.base, 0))
  end
  imgui.End()
end

-- indicador no painel de instrumentos: setas piscando enquanto você dirige
local function indicador(ctx, resX, resY)
  local seta = ctx.carroCtl.setaDoMotorista()
  if not seta or not ctx.carroCtl.piscaLigado() then return end
  imgui.SetNextWindowPos(V2(resX / 2, resY - 70), imgui.Cond.Always, V2(0.5, 1))
  imgui.SetNextWindowBgAlpha(0.0)
  if imgui.Begin('##seta_ind', nil, flags()) then
    imgui.SetWindowFontScale(2.4 * T.base)
    local esq = seta == 'esq' or seta == 'alerta'
    local dir = seta == 'dir' or seta == 'alerta'
    T.cor_txt(esq and T.cor.amarelo or T.cor.suave, '<<<')
    imgui.SameLine(0, 40)
    T.cor_txt(dir and T.cor.amarelo or T.cor.suave, '>>>')
    imgui.SetWindowFontScale(T.base)
  end
  imgui.End()
end

function M.criar(ctx)
  local sub = imgui.OnFrame(function()
    if isPauseMenuActive() then return false end
    local ctl = ctx.carroCtl
    return ctl ~= nil and (ctl.aberto or ctl.setaDoMotorista() ~= nil)
  end, function()
    local resX, resY = getScreenResolution()
    if ctx.carroCtl.aberto then T.protegido('painel do carro', painel, ctx, resY) end
    T.protegido('indicador de seta', indicador, ctx, resX, resY)
  end)
  sub.HideCursor = true
  return sub
end

return M
