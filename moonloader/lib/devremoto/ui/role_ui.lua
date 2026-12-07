-- devremoto/ui/role_ui.lua - App "Rolê" (celular): o que dá para fazer nos lugares da cidade, horário, custo, efeitos e GPS.
-- ctx.LAZ = devremoto.atividades, ctx.NEC = devremoto.necessidades.

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local din = T.din

local NOMES_EF = { fome = 'fome', sono = 'sono', higiene = 'higiene', diversao = 'diversão', social = 'social', energia = 'energia' }
local ORDEM = { 'fome', 'sono', 'higiene', 'diversao', 'social', 'energia' }

local function efeitos(a)
  local l = {}
  for _, k in ipairs(ORDEM) do
    local v = a.efeitos[k]
    if v and v ~= 0 then l[#l + 1] = string.format('%s%d %s', v > 0 and '+' or '', v, NOMES_EF[k]) end
  end
  return table.concat(l, '  •  ')
end

function M.desenhar(ctx, ui)
  local c, LAZ, K = ctx.c(), ctx.LAZ, ctx.LAZ.K
  local dia, hora = ctx.U.relogio(c.agora)
  local fds = ctx.U.fimDeSemana(dia)
  T.titulo('Rolê', 1.1)
  T.suave(string.format('%s, %02d:%02d • %s', fds and 'Fim de semana' or 'Dia de semana', hora, c.agora % 60, 'o que tem para fazer agora'))
  imgui.Spacing()
  local ids = {}
  for id in pairs(K.zonas) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, zid in ipairs(ids) do
    local z = K.zonas[zid]
    imgui.PushIDStr('z' .. zid)
    T.cartao('zona', 74, function()
      T.cor_txt(T.cor.texto, z.nome)
      T.suave(string.format('%s • cerca de %d pessoas agora', z.cidade, LAZ.lotacao(zid, dia, hora)))
      if T.botao('Marcar no GPS') then ctx.gps(z.x, z.y, 5.0) end
    end)
    for _, a in ipairs(LAZ.daZona(zid)) do
      local ok, motivo = LAZ.disponivel(c, a)
      imgui.PushIDStr('a' .. a.id)
      T.cartao('atv', 92, function()
        T.cor_txt(ok and T.cor.texto or T.cor.suave, a.nome)
        T.suave(a.desc)
        T.suave(efeitos(a) .. (a.custo > 0 and ('  •  ' .. din(ctx, a.custo)) or '  •  grátis'))
        if ok then T.cor_txt(T.cor.verde, 'Aberto agora: vá até lá e aperte Y') else T.cor_txt(T.cor.amarelo, motivo) end
      end)
      imgui.PopID()
    end
    imgui.PopID()
    imgui.Spacing()
  end
end

return M
