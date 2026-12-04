-- devremoto/ui/hud.lua - Sobreposições sem cursor: painel do expediente, tarefa ativa e notificações.
--
-- ctx.hud = { sessao = nil|'emprego'|'freela'|'estudo', tarefa = nil|{ t, pos, erros, inicio_ms, agora_ms },
--             toasts = { {texto, ate_ms} }, agora_ms = getGameTimer() }

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4

local FLAGS_OVERLAY = nil
local function flags()
  if not FLAGS_OVERLAY then
    local f = imgui.WindowFlags
    FLAGS_OVERLAY = f.NoDecoration + f.AlwaysAutoResize + f.NoInputs + f.NoFocusOnAppearing + f.NoSavedSettings + f.NoMove
  end
  return FLAGS_OVERLAY
end

local function painel(ctx, resX)
  local c, C, U, Tr = ctx.c(), ctx.C, ctx.U, ctx.T
  local h = ctx.hud
  imgui.SetNextWindowPos(V2(resX - 24, 24), imgui.Cond.Always, V2(1, 0))
  imgui.SetNextWindowSize(V2(310, 0), imgui.Cond.Always)
  imgui.SetNextWindowBgAlpha(0.88)
  if imgui.Begin('##hud_painel', nil, flags()) then
    if h.sessao == 'emprego' and c.emprego then
      local emp = c.emprego
      T.cor_txt(T.cor.destaque2, 'EXPEDIENTE')
      imgui.SameLine(); T.suave(emp.empresa)
      T.cor_txt(T.cor.verde, string.format('$%s/h', U.dinheiro(C.ganhoPorHora(emp))))
      T.barra('Hoje', c.minutos_hoje / Tr.limiteHoje(c), T.cor.destaque,
        string.format('%s / %dh', U.horasMin(c.minutos_hoje), Tr.limiteHoje(c) / 60))
      local s = emp.satisfacao
      T.barra('Satisfação', s / 100, s >= 70 and T.cor.verde or s >= 40 and T.cor.amarelo or T.cor.vermelho, s .. '%')
    elseif h.sessao == 'freela' and c.freela then
      T.cor_txt(T.cor.destaque2, 'FREELA')
      imgui.SameLine(); T.suave(c.freela.titulo)
      T.barra('Progresso', c.freela.feitos / c.freela.total, T.cor.verde,
        string.format('%s / %s', U.horasMin(c.freela.feitos), U.horasMin(c.freela.total)))
    elseif h.sessao == 'estudo' and c.estudo then
      T.cor_txt(T.cor.roxo, 'ESTUDANDO')
      imgui.SameLine(); T.suave(c.estudo.nome)
      T.barra('Curso', c.estudo.feitos / c.estudo.total, T.cor.roxo, U.horasMin(c.estudo.total - c.estudo.feitos) .. ' restantes')
    end
    local e = c.atributos.energia
    T.barra('Energia', e / 100, e < 25 and T.cor.vermelho or T.cor.verde, string.format('%d%%  •  %d café(s)', e, c.inventario.cafe or 0))
    if c.agora < c.bloqueio_ate then
      T.cor_txt(T.cor.vermelho, string.format('SEM INTERNET  (%d min)', c.bloqueio_ate - c.agora))
    end
    T.suave('Y: pausar e voltar ao PC   •   C: tomar café   •   F: pular o expediente')
  end
  imgui.End()
end

local function tarefa(ctx, resX)
  local tf = ctx.hud.tarefa
  local t = tf.t
  local restante = (t.tempo_ms - (ctx.hud.agora_ms - tf.inicio_ms)) / 1000
  imgui.SetNextWindowPos(V2(resX / 2, 90), imgui.Cond.Always, V2(0.5, 0))
  imgui.SetNextWindowBgAlpha(0.92)
  if imgui.Begin('##hud_tarefa', nil, flags()) then
    local cor = t.tipo == 'bug' and T.cor.vermelho or t.tipo == 'reuniao' and T.cor.amarelo or T.cor.destaque2
    imgui.SetWindowFontScale((1.3) * T.base)
    T.cor_txt(cor, t.titulo)
    imgui.SetWindowFontScale(T.base)
    if t.sequencia == '' then
      T.txt('Aperte Y para entrar na reunião!')
    else
      T.suave('Digite as letras:')
      imgui.SetWindowFontScale((2.2) * T.base)
      for i = 1, #t.sequencia do
        if i > 1 then imgui.SameLine(0, 12) end
        local c2 = i < tf.pos and T.cor.verde or (i == tf.pos and T.cor.amarelo or T.cor.texto)
        T.cor_txt(c2, t.sequencia:sub(i, i))
      end
      imgui.SetWindowFontScale(T.base)
    end
    imgui.Dummy(V2(280, 0))
    T.barra('Tempo', restante / (t.tempo_ms / 1000), restante < 2 and T.cor.vermelho or T.cor.destaque,
      string.format('%.1fs', math.max(0, restante)))
  end
  imgui.End()
end

local function toasts(ctx, resX, resY)
  local lista = ctx.hud.toasts
  if #lista == 0 then return end
  imgui.SetNextWindowPos(V2(resX - 24, resY - (ctx.inst and 230 or 120)), imgui.Cond.Always, V2(1, 1))
  imgui.SetNextWindowBgAlpha(0.9)
  if imgui.Begin('##hud_toasts', nil, flags()) then
    for i = math.max(1, #lista - 3), #lista do
      local ts = lista[i]
      T.cor_txt(ts.cor or T.cor.texto, ts.titulo or 'Notificação')
      if ts.texto then T.suave(ts.texto) end
      if i < #lista then imgui.Separator() end
    end
    imgui.Dummy(V2(260, 0))
  end
  imgui.End()
end

function M.criar(ctx)
  local sub = imgui.OnFrame(function()
    local h = ctx.hud
    if isPauseMenuActive() then return false end
    return (h.sessao ~= nil and not ctx.pcAberto()) or h.tarefa ~= nil or #h.toasts > 0
  end, function()
    local resX, resY = getScreenResolution()
    local h = ctx.hud
    if h.sessao and not ctx.pcAberto() then T.protegido('hud painel', painel, ctx, resX) end
    if h.tarefa then T.protegido('hud tarefa', tarefa, ctx, resX) end
    T.protegido('hud avisos', toasts, ctx, resX, resY)
  end)
  sub.HideCursor = true
  return sub
end

return M
