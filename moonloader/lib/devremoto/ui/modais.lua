-- devremoto/ui/modais.lua - Telas que substituem a página: roleta, teste técnico e entrevista.
-- O teste lê as letras de ctx.teclas (preenchido pelo script do jogo quando ctx.capturando = true).

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2 = imgui.ImVec2

function M.abrir(ctx, ui, tipo, dados)
  local c = ctx.c()
  if tipo == 'teste' then
    local cand = ctx.P.buscarCand(c, dados.cand)
    if not cand then return end
    ui.modal = { tipo = 'teste', cand = cand.id, empresa = cand.vaga.empresa,
      rodadas = ctx.P.gerarTeste(c, cand), r = 1, pos = 1, erros = 0, inicio = imgui.GetTime(), notas = {} }
    ctx.teclas = {}
    ctx.capturando = true
  elseif tipo == 'entrevista' then
    local cand = ctx.P.buscarCand(c, dados.cand)
    if not cand then return end
    local idx = cand.perguntas or ctx.P.gerarPerguntas(c, cand)
    local banco = ctx.D.perguntas[cand.vaga.mercado]
    local perguntas = {}
    for i, k in ipairs(idx) do
      local q = banco[k]
      local ordem = { 1, 2, 3 }
      for a = 3, 2, -1 do
        local b = math.random(1, a)
        ordem[a], ordem[b] = ordem[b], ordem[a]
      end
      perguntas[i] = { p = q.p, r = q.r, ordem = ordem }
    end
    ui.modal = { tipo = 'entrevista', cand = cand.id, empresa = cand.vaga.empresa, perguntas = perguntas, i = 1, pontos = {} }
  elseif tipo == 'roleta' then
    ui.modal = { tipo = 'roleta', rl = T.novaRoleta(dados.chance, dados.aprovado, dados.titulo), msg = dados.msg }
  elseif tipo == 'aguardando' then
    ui.modal = { tipo = 'aguardando', texto = dados.texto }
  end
end

local function fechar(ctx, ui)
  ui.modal = nil
  ctx.capturando = false
end
M.fechar = fechar

local function desenharTeste(ctx, ui, md)
  local D = ctx.D
  local seq = md.rodadas[md.r]
  local agora = imgui.GetTime()
  local limite = D.teste_tempo_ms / 1000
  local restante = limite - (agora - md.inicio)

  -- consome teclas
  for _, k in ipairs(ctx.teclas) do
    if md.pos <= #seq then
      if k == seq:sub(md.pos, md.pos) then md.pos = md.pos + 1 else md.erros = md.erros + 1 end
    end
  end
  ctx.teclas = {}

  local fim = md.pos > #seq or restante <= 0
  if fim then
    local nota
    if md.pos > #seq then nota = math.max(0.3, 1 - 0.15 * md.erros)
    else nota = 0.5 * (md.pos - 1) / #seq end
    md.notas[#md.notas + 1] = nota
    if md.r >= #md.rodadas then
      local soma = 0
      for _, n in ipairs(md.notas) do soma = soma + n end
      local score = soma / #md.notas
      local c, id = ctx.c(), md.cand
      ctx.capturando = false
      M.abrir(ctx, ui, 'aguardando', { texto = string.format('Corrigindo seu teste... nota %d%%', math.floor(score * 100)) })
      ctx.agir(function()
        local ok, ch = ctx.P.concluirTeste(c, id, score)
        return { roleta = { ch, ok, 'Teste técnico' }, tipo = ok and 'ok' or 'erro',
          msg = ok and 'Você passou no teste! O convite para a entrevista chegou no e-mail.' or 'Não passou no teste técnico desta vez.' }
      end)
      return
    end
    md.r, md.pos, md.erros, md.inicio = md.r + 1, 1, 0, agora
    seq = md.rodadas[md.r]
    restante = limite
  end

  T.titulo('Teste técnico - ' .. md.empresa)
  T.suave(string.format('Rodada %d de %d  •  Digite as letras na ordem, o mais rápido possível.', md.r, #md.rodadas))
  imgui.Spacing(); imgui.Spacing()
  imgui.SetWindowFontScale((2.4) * T.base)
  local largura = imgui.CalcTextSize(seq).x + (#seq - 1) * 14
  imgui.SetCursorPosX(math.max(10, (imgui.GetWindowSize().x - largura) / 2))
  for i = 1, #seq do
    if i > 1 then imgui.SameLine(0, 14) end
    local cor = i < md.pos and T.cor.verde or (i == md.pos and T.cor.amarelo or T.cor.texto)
    T.cor_txt(cor, seq:sub(i, i))
  end
  imgui.SetWindowFontScale(T.base)
  imgui.Spacing(); imgui.Spacing()
  T.barra('Tempo', restante / limite, restante < 2 and T.cor.vermelho or T.cor.destaque, string.format('%.1fs', math.max(0, restante)))
  if md.erros > 0 then T.cor_txt(T.cor.vermelho, string.format('Erros: %d', md.erros)) end
end

local function desenharEntrevista(ctx, ui, md)
  local q = md.perguntas[md.i]
  T.titulo('Entrevista - ' .. md.empresa)
  T.suave(string.format('Pergunta %d de %d', md.i, #md.perguntas))
  imgui.Spacing()
  T.cartao('pergunta', 54, function()
    imgui.SetWindowFontScale((1.15) * T.base)
    T.wrap(q.p)
    imgui.SetWindowFontScale(T.base)
  end)
  imgui.Spacing()
  local letras = { 'A', 'B', 'C' }
  for n, k in ipairs(q.ordem) do
    imgui.PushIDInt(n)
    local resp = q.r[k]
    if imgui.Button(letras[n] .. ')##r', V2(36, 0)) then
      md.pontos[#md.pontos + 1] = resp[2]
      if md.i >= #md.perguntas then
        local soma = 0
        for _, p in ipairs(md.pontos) do soma = soma + p end
        local score = soma / #md.pontos
        local c, id = ctx.c(), md.cand
        fechar(ctx, ui)
        ctx.agir(function()
          ctx.P.concluirEntrevista(c, id, score)
          return { msg = string.format('Entrevista concluída (nota %d%%). O resultado chega por e-mail em algumas horas.',
            math.floor(score * 100)), tipo = 'ok' }
        end)
        imgui.PopID()
        return
      end
      md.i = md.i + 1
    end
    imgui.SameLine()
    T.wrap(resp[1])
    imgui.PopID()
    imgui.Spacing()
  end
end

-- Desenha o modal ativo. Retorna true se desenhou algo (a página não deve ser desenhada).
function M.desenhar(ctx, ui)
  local md = ui.modal
  if not md then return false end
  if md.tipo == 'teste' then
    desenharTeste(ctx, ui, md)
  elseif md.tipo == 'entrevista' then
    desenharEntrevista(ctx, ui, md)
  elseif md.tipo == 'roleta' then
    if md.rl.titulo then T.titulo(md.rl.titulo) end
    if T.roleta(md.rl, ui.compacto and 75 or 100) then
      if md.msg then T.wrap(md.msg) end
      imgui.Spacing()
      if T.botaoPrimario('Continuar', V2(160, 30)) then fechar(ctx, ui) end
    end
  elseif md.tipo == 'aguardando' then
    T.titulo('Aguarde...')
    T.suave(md.texto or '')
  end
  return true
end

return M
