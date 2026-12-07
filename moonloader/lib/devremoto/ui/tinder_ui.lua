-- devremoto/ui/tinder_ui.lua - App "Tinder" (celular): descobrir pretendentes, matches, marcar encontros e seu perfil.
-- ctx.NAM = devremoto.namoro.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2, V4 = imgui.ImVec2, imgui.ImVec4
local function u32(c) return T.u32(c) end

local ABAS = { { 'descobrir', 'Descobrir' }, { 'matches', 'Matches' }, { 'encontros', 'Encontros' }, { 'perfil', 'Perfil' } }
local COR_TRACO = { romantica = { 0.90, 0.35, 0.50 }, pratica = { 0.30, 0.55, 0.85 }, festeira = { 0.90, 0.60, 0.15 },
  ciumenta = { 0.75, 0.25, 0.25 }, independente = { 0.45, 0.65, 0.55 }, familia = { 0.60, 0.45, 0.80 } }
local ESTAGIO = { match = 'Conversando', pode_marcar = 'Pode marcar encontro', ficando = 'Ficando', encerrado = 'Encerrado' }

local din = T.din

local function agir(ctx, fn)
  ctx.agir(function()
    local ok, msg = fn(ctx.c(), ctx.carteira())
    return { msg = msg or '', tipo = ok and 'ok' or 'erro' }
  end)
end

local function quando(ctx, abs)
  local dia, h, m = ctx.U.relogio(abs)
  local hoje = math.floor(ctx.c().agora / 1440)
  local d = dia == hoje and 'hoje' or dia == hoje + 1 and 'amanhã' or ctx.U.data(dia)
  return string.format('%s às %02d:%02d', d, h, m)
end

-- "Foto": retrato desenhado (tom de pele, cabelo e roupa vêm do modelo/id do perfil) sobre fundo na cor da personalidade
local PELE = { [9] = 3, [10] = 3, [11] = 3, [12] = 1, [13] = 2, [40] = 1, [41] = 2, [55] = 2, [56] = 1, [90] = 1, [91] = 1, [92] = 1, [93] = 2,
  [138] = 2, [139] = 1, [140] = 1, [145] = 1, [148] = 3, [150] = 1, [131] = 2, [151] = 4, [87] = 2 }
local TONS = { { 0.96, 0.80, 0.69 }, { 0.87, 0.67, 0.52 }, { 0.62, 0.42, 0.30 }, { 0.42, 0.28, 0.20 }, { 0.93, 0.74, 0.60 } }
local CABELOS = { { 0.10, 0.07, 0.05 }, { 0.30, 0.18, 0.10 }, { 0.55, 0.36, 0.16 }, { 0.82, 0.66, 0.30 }, { 0.50, 0.12, 0.10 }, { 0.16, 0.12, 0.20 } }
local ROUPAS = { { 0.85, 0.25, 0.35 }, { 0.20, 0.45, 0.80 }, { 0.95, 0.95, 0.95 }, { 0.15, 0.15, 0.18 }, { 0.30, 0.65, 0.45 }, { 0.80, 0.55, 0.15 }, { 0.55, 0.30, 0.70 } }

local function semente(p)
  local n = tonumber(tostring(p.id):match('%d+')) or 1
  for ch in (p.nome or ''):gmatch('.') do n = (n * 31 + ch:byte()) % 100003 end
  return n
end

local function avatar(p, tam)
  local dl = imgui.GetWindowDrawList()
  local pos = imgui.GetCursorScreenPos()
  local k = COR_TRACO[p.tracos[1]] or { 0.5, 0.5, 0.5 }
  local sd = semente(p)
  local pele = TONS[PELE[p.modelo] or (sd % 5 + 1)] or TONS[1]
  local cab = CABELOS[math.floor(sd / 5) % #CABELOS + 1]
  local rou = ROUPAS[math.floor(sd / 31) % #ROUPAS + 1]
  local longo = (sd % 3) ~= 0
  local cx, cy = pos.x + tam / 2, pos.y + tam / 2
  local x0, y0, x1, y1 = pos.x, pos.y, pos.x + tam, pos.y + tam
  local r = tam * 0.14
  dl:AddRectFilled(V2(x0, y0), V2(x1, y1), u32(V4(k[1] * 0.55, k[2] * 0.55, k[3] * 0.55, 1)), tam * 0.12)
  dl:AddRectFilled(V2(x0, y0), V2(x1, y0 + tam * 0.55), u32(V4(k[1], k[2], k[3], 0.35)), tam * 0.12)
  local okI, I = pcall(require, 'devremoto.ui.icones')
  local tex = okI and I.foto and I.foto('skin_' .. tostring(p.modelo))
  if tex then      -- foto real do modelo (corte do rosto e tronco)
    dl:AddImage(tex, V2(x0, y0), V2(x1, y1), V2(0, 0.01), V2(1, 0.56))
    dl:AddRect(V2(x0, y0), V2(x1, y1), u32(V4(1, 1, 1, 0.35)), tam * 0.12, 0, 2)
    imgui.Dummy(V2(tam, tam))
    return
  end
  local hx, hy, hr = cx, cy - tam * 0.06, tam * 0.20
  if longo then dl:AddRectFilled(V2(hx - hr * 1.15, hy - hr * 0.3), V2(hx + hr * 1.15, hy + hr * 2.1), u32(V4(cab[1], cab[2], cab[3], 1)), hr * 0.8) end
  dl:AddRectFilled(V2(hx - hr * 0.35, hy + hr * 0.7), V2(hx + hr * 0.35, hy + hr * 1.5), u32(V4(pele[1] * 0.9, pele[2] * 0.9, pele[3] * 0.9, 1)))
  dl:AddCircleFilled(V2(cx, y1 + tam * 0.18), tam * 0.42, u32(V4(rou[1], rou[2], rou[3], 1)), 32)   -- ombros
  dl:AddCircleFilled(V2(hx, hy), hr, u32(V4(pele[1], pele[2], pele[3], 1)), 32)
  dl:AddCircleFilled(V2(hx, hy - hr * 0.38), hr * 1.02, u32(V4(cab[1], cab[2], cab[3], 1)), 32)
  dl:AddRectFilled(V2(hx - hr * 1.02, hy - hr * 0.28), V2(hx + hr * 1.02, hy + hr * 0.15), u32(V4(pele[1], pele[2], pele[3], 1)))   -- testa
  dl:AddCircleFilled(V2(hx - hr * 0.38, hy + hr * 0.05), hr * 0.09, u32(V4(0.1, 0.08, 0.08, 1)), 12)
  dl:AddCircleFilled(V2(hx + hr * 0.38, hy + hr * 0.05), hr * 0.09, u32(V4(0.1, 0.08, 0.08, 1)), 12)
  local boca = u32(V4(0.65, 0.2, 0.25, 1))
  local esp = math.max(1, tam * 0.025)
  dl:AddLine(V2(hx - hr * 0.35, hy + hr * 0.45), V2(hx - hr * 0.15, hy + hr * 0.60), boca, esp)
  dl:AddLine(V2(hx - hr * 0.15, hy + hr * 0.60), V2(hx + hr * 0.15, hy + hr * 0.60), boca, esp)
  dl:AddLine(V2(hx + hr * 0.15, hy + hr * 0.60), V2(hx + hr * 0.35, hy + hr * 0.45), boca, esp)
  dl:AddRect(V2(x0, y0), V2(x1, y1), u32(V4(1, 1, 1, 0.35)), tam * 0.12, 0, 2)
  imgui.Dummy(V2(tam, tam))
end

local function badgesTracos(p, ctx)
  local l = {}
  for _, t in ipairs(p.tracos) do
    local k = COR_TRACO[t] or { 0.5, 0.5, 0.5 }
    l[#l + 1] = { ctx.NAM.K.tracos[t].nome, V4(k[1], k[2], k[3], 1) }
  end
  return l
end

local function localDe(ctx, p)
  local im = ctx.NAM.casa(p)
  return im and (im.bairro .. ', ' .. im.cidade) or ''
end

local function familiaTexto(p)
  local r = {}
  for _, f in ipairs(p.familia or {}) do r[#r + 1] = f[1] .. ' ' .. f[2] end
  return table.concat(r, ' • ')
end

------------------------------------------------------------------------
local function descobrir(ctx, st, c)
  local N = ctx.NAM
  local p = N.proximo(c)
  T.suave(string.format('Curtidas de hoje: %d de %d', N.curtidasRestantes(c), N.CURTIDAS_DIA))
  if not p then
    imgui.Spacing()
    T.wrap('Você já viu todo mundo por perto. Volte em alguns dias: novos perfis aparecem e quem você passou volta pra fila.')
    return
  end
  T.cartao('card', 330, function()
    avatar(p, 90)
    imgui.SameLine(0, 12)
    imgui.BeginGroup()
    imgui.SetWindowFontScale(1.25 * T.base)
    T.cor_txt(T.cor.texto, string.format('%s, %d', p.nome, p.idade))
    imgui.SetWindowFontScale(T.base)
    T.suave(p.profissao)
    T.suave(localDe(ctx, p))
    imgui.EndGroup()
    imgui.Spacing()
    T.badges(badgesTracos(p, ctx))
    imgui.Spacing()
    T.wrap(p.bio)
    imgui.Spacing()
    T.suave('Família: ' .. familiaTexto(p))
    if p.nativa then T.cor_txt(T.cor.amarelo, 'Perfil verificado') end
  end)
  if T.botaoVerde('Curtir', V2(130, 36)) then
    local id = p.id
    ctx.agir(function()
      local ok, msg, match = N.curtir(ctx.c(), id)
      return { msg = msg, tipo = ok and (match and 'ok' or 'info') or 'erro' }
    end)
  end
  imgui.SameLine(0, 10)
  if T.botaoVermelho('Passar', V2(130, 36)) then
    local id = p.id
    agir(ctx, function(cc) return N.passar(cc, id) end)
  end
end

------------------------------------------------------------------------
local function painelMarcar(ctx, st, c, p)
  local N = ctx.NAM
  T.cartao('marcar', 270, function()
    T.cor_txt(T.cor.texto, 'Marcar encontro com ' .. p.nome)
    T.suave('Lugar:')
    for _, l in ipairs(N.K.lugares) do
      local sel = st.lugar == l.id
      if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
      if imgui.Button(l.nome .. '##lg' .. l.id) then st.lugar = l.id end
      if sel then imgui.PopStyleColor(1) end
    end
    local lg = st.lugar and N.lugar(st.lugar)
    if lg then T.suave(string.format('%s • custo médio %s', lg.desc, din(ctx, lg.custo))) end
    T.suave('Quando:')
    for _, t in ipairs(N.horarios(c)) do
      local sel = st.hora == t
      if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
      if imgui.Button(quando(ctx, t) .. '##hr' .. t) then st.hora = t end
      if sel then imgui.PopStyleColor(1) end
    end
    if st.lugar and st.hora and T.botaoPrimario('Confirmar') then
      local id, lug, hr = p.id, st.lugar, st.hora
      agir(ctx, function(cc) return N.marcar(cc, id, lug, hr) end)
      st.marcarId, st.lugar, st.hora = nil, nil, nil
    end
  end)
end

local function matches(ctx, st, c, ui)
  local N = ctx.NAM
  local n = 0
  for _, p in ipairs(c.namoro.pessoas) do
    if p.estado == 'match' or p.estado == 'pode_marcar' or p.estado == 'ficando' then
      n = n + 1
      imgui.PushIDStr('m' .. p.id)
      T.cartao('mt', 168, function()
        avatar(p, 54)
        imgui.SameLine(0, 10)
        imgui.BeginGroup()
        T.cor_txt(T.cor.texto, N.nomeCompleto(p) .. ', ' .. p.idade)
        T.suave(p.profissao .. ' • ' .. localDe(ctx, p))
        T.badges({ { ESTAGIO[p.estado] or p.estado, p.estado == 'ficando' and T.cor.verde or T.cor.destaque } })
        imgui.EndGroup()
        T.barra('Afinidade', math.max(0, p.afinidade) / 100, p.afinidade >= N.AFIN_FICANDO and T.cor.verde or T.cor.amarelo, tostring(math.floor(p.afinidade)))
        T.suave(N.nomesTracos(p))
        if T.botao('Conversar') then ui.pagina, ui.zapContato = 'zap', p.nome end
        local e = N.encontroDe(c, p.id)
        if e then
          imgui.SameLine()
          T.cor_txt(T.cor.verde, 'Encontro ' .. quando(ctx, e.inicio))
        elseif N.podeMarcar(p) then
          imgui.SameLine()
          if T.botaoPrimario('Marcar encontro') then st.marcarId = (st.marcarId ~= p.id) and p.id or nil; st.lugar, st.hora = nil, nil end
        end
      end)
      if st.marcarId == p.id then painelMarcar(ctx, st, c, p) end
      imgui.PopID()
    end
  end
  if n == 0 then
    imgui.Spacing()
    T.wrap('Nenhum match ainda. Curta perfis na aba Descobrir: seu carro, emprego e reputação aumentam as chances.')
  end
end

------------------------------------------------------------------------
local function encontros(ctx, st, c)
  local N = ctx.NAM
  T.titulo('Marcados', 1.0)
  local ag = N.agendados(c)
  if #ag == 0 then T.suave('Nenhum encontro marcado.') end
  for _, e in ipairs(ag) do
    local p = N.pessoa(c, e.pessoa)
    local lg = N.lugar(e.lugar)
    imgui.PushIDInt(e.id)
    T.cartao('enc', 112, function()
      T.cor_txt(T.cor.texto, string.format('%s • %s', p.nome, lg.nome))
      T.suave(quando(ctx, e.inicio) .. ' • custo médio ' .. din(ctx, lg.custo))
      T.suave('Busque ela em casa: ' .. localDe(ctx, p))
      if T.botaoPrimario('Localizar casa') then
        local im = N.casa(p)
        if im then ctx.gps(im.ex, im.ey, im.ez) end
      end
      imgui.SameLine()
      if T.botaoVermelho('Cancelar') then local id = e.id; agir(ctx, function(cc) return N.cancelar(cc, id) end) end
    end)
    imgui.PopID()
  end
  imgui.Separator()
  T.titulo('Histórico', 1.0)
  if #c.namoro.historico == 0 then T.suave('Sem encontros ainda.') end
  for i = 1, math.min(8, #c.namoro.historico) do
    local h = c.namoro.historico[i]
    T.suave(string.format('%s  %s', ctx.U.data(h.dia), h.texto))
  end
end

------------------------------------------------------------------------
local function perfil(ctx, st, c)
  local N = ctx.NAM
  local a, lista = N.appeal(c)
  T.titulo('Seu perfil', 1.0)
  T.barra('Seu apelo', a, a >= 0.55 and T.cor.verde or a >= 0.35 and T.cor.amarelo or T.cor.vermelho, string.format('%d%%', math.floor(a * 100)))
  T.suave('É o que elas veem: carro, emprego, moradia, reputação e CNH.')
  for _, x in ipairs(lista) do
    T.cor_txt(x[2] >= 0 and T.cor.verde or T.cor.vermelho, string.format('%s%d%%  %s', x[2] >= 0 and '+' or '', math.floor(x[2] * 100 + 0.5), x[1]))
  end
  imgui.Spacing()
  T.suave('Dica: cada pessoa tem 2 traços. Responda no tom que combina com ela e escolha lugares do gosto dela.')
end

------------------------------------------------------------------------
function M.desenhar(ctx, ui)
  local c = ctx.c()
  ctx.NAM.garantir(c)
  ui.tinder = ui.tinder or { aba = 'descobrir' }
  local st = ui.tinder
  for i, a in ipairs(ABAS) do
    if i > 1 then imgui.SameLine(0, 4) end
    local sel = st.aba == a[1]
    if sel then imgui.PushStyleColor(imgui.Col.Button, T.cor.destaque) end
    if imgui.Button(a[2] .. '##tab' .. a[1]) then st.aba = a[1] end
    if sel then imgui.PopStyleColor(1) end
  end
  imgui.Separator()
  if st.aba == 'descobrir' then descobrir(ctx, st, c)
  elseif st.aba == 'matches' then matches(ctx, st, c, ui)
  elseif st.aba == 'encontros' then encontros(ctx, st, c)
  else perfil(ctx, st, c) end
end

return M
