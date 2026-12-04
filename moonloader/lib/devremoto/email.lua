-- devremoto/email.lua - Caixa de entrada do DevOS.
--
-- Mensagem: { id, de, assunto, corpo, quando (agora), lido, tipo, dados, expira (agora|nil),
--             roleta = { chance, aprovado, visto } | nil, resolvido = bool }
-- Tipos: 'info', 'candidatura', 'triagem', 'teste', 'entrevista', 'resultado', 'proposta',
--        'oferta', 'golpe', 'avaliacao', 'demissao', 'pagamento'

local M = {}
local LIMITE = 40

function M.enviar(c, msg)
  local cx = c.email
  cx.proximo_id = (cx.proximo_id or 0) + 1
  msg.id = cx.proximo_id
  msg.quando = c.agora
  msg.lido = false
  table.insert(cx.mensagens, 1, msg)
  -- descarta as mais antigas já resolvidas/lidas se passar do limite
  local i = #cx.mensagens
  while #cx.mensagens > LIMITE and i > 0 do
    local m = cx.mensagens[i]
    if m.lido and (m.resolvido or not m.expira) then table.remove(cx.mensagens, i) end
    i = i - 1
  end
  c._notificacoes = c._notificacoes or {}
  table.insert(c._notificacoes, { de = msg.de, assunto = msg.assunto, tipo = msg.tipo, id = msg.id })
  return msg
end

function M.buscar(c, id)
  for _, m in ipairs(c.email.mensagens) do
    if m.id == id then return m end
  end
end

function M.naoLidos(c)
  local n = 0
  for _, m in ipairs(c.email.mensagens) do
    if not m.lido then n = n + 1 end
  end
  return n
end

function M.remover(c, id)
  for i, m in ipairs(c.email.mensagens) do
    if m.id == id then table.remove(c.email.mensagens, i) return true end
  end
  return false
end

function M.expirado(c, m)
  return m.expira ~= nil and not m.resolvido and c.agora >= m.expira
end

-- Retorna e limpa notificações pendentes (para toasts e celular).
function M.pegarNotificacoes(c)
  local n = c._notificacoes or {}
  c._notificacoes = {}
  return n
end

return M
