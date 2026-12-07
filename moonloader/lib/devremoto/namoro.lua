-- devremoto/namoro.lua - Namoro (Fase 1): app de relacionamento (Tinder), match, conversa pelo Zap, encontros e afinidade.
-- Lógica pura; o mundo (buscar na porta, carro, cenas) fica em namoro_mundo.lua.
--
-- c.namoro = { gerado, pessoas = { perfil... }, ordem = { ids }, curtidas = { dia, n }, encontros = { ... }, proximo_enc, historico }
-- Perfil: { id, nome, sobrenome, idade, modelo, profissao, tracos = { t1, t2 }, casa (id do imóvel), exigente, bio, familia, nativa,
--           estado = 'novo'|'passou'|'curtida'|'match'|'pode_marcar'|'ficando'|'encerrado', afinidade, confianca, rodada,
--           encontros, ultimo_dia }
-- Encontro: { id, pessoa, lugar, inicio (minutos abs), estado = 'marcado'|'feito'|'perdido'|'cancelado', ativo, delta }

local C = require 'devremoto.carreira'
local B = require 'devremoto.banco'
local CL = require 'devremoto.celular_logica'
local CR = require 'devremoto.carros'
local K = require 'devremoto.namoro_catalogo'
local U = C.util

local M = {}
M.K = K
M.CURTIDAS_DIA = 12
M.MAX_AGENDADOS = 2
M.JANELA_ANTES = 25      -- minutos antes da hora marcada em que ela já está esperando
M.JANELA_DEPOIS = 45     -- tolerância: passou disso e você não veio, ela desiste
M.AFIN_FICANDO = 35

function M.novoEstado()
  return { gerado = false, pessoas = {}, ordem = {}, curtidas = { dia = 0, n = 0 }, encontros = {}, proximo_enc = 0, historico = {} }
end

------------------------------------------------------------------------
-- Geração dos perfis (uma vez por save)
------------------------------------------------------------------------
local function embaralhar(rng, lista)
  for i = #lista, 2, -1 do
    local j = U.sortearInt(rng, 1, i)
    lista[i], lista[j] = lista[j], lista[i]
  end
  return lista
end

local function gerar(c, rng)
  local IM = require 'devremoto.imoveis'
  local n = c.namoro
  local usadas = { im66 = true }
  for _, nv in ipairs(K.nativas) do usadas[nv.casa] = true end
  local livres = {}
  for _, im in ipairs(IM.CATALOGO) do
    if not usadas[im.id] and not im.mod then livres[#livres + 1] = im.id end
  end
  embaralhar(rng, livres)
  local ids = {}
  for _, nv in ipairs(K.nativas) do
    local p = U.copia(nv)
    p.nativa = true
    p.estado, p.afinidade, p.confianca, p.rodada, p.encontros, p.ultimo_dia = 'novo', 0, 50, 0, 0, 0
    n.pessoas[#n.pessoas + 1] = p
  end
  local nomes = embaralhar(rng, U.copia(K.nomes))
  local tracos = {}
  for k in pairs(K.tracos) do tracos[#tracos + 1] = k end
  table.sort(tracos)
  for i = 1, math.min(22, #nomes, #livres) do
    local t = U.copia(tracos)
    embaralhar(rng, t)
    local fam = U.copia(U.sortearItem(rng, K.familia_modelos))
    local p = {
      id = 'g' .. i, nome = nomes[i], sobrenome = U.sortearItem(rng, K.sobrenomes), idade = U.sortearInt(rng, 21, 38),
      modelo = U.sortearItem(rng, K.modelos_ped), profissao = U.sortearItem(rng, K.profissoes), tracos = { t[1], t[2] },
      casa = livres[i], exigente = U.sortearInt(rng, 5, 45) / 100, familia = fam, nativa = false,
      estado = 'novo', afinidade = 0, confianca = 50, rodada = 0, encontros = 0, ultimo_dia = 0,
    }
    p.bio = U.sortearItem(rng, K.bios[t[1]]) .. ' ' .. U.sortearItem(rng, K.bios[t[2]])
    n.pessoas[#n.pessoas + 1] = p
  end
  for _, p in ipairs(n.pessoas) do ids[#ids + 1] = p.id end
  n.ordem = embaralhar(rng, ids)
  n.gerado = true
end

function M.garantir(c, rng)
  if type(c.namoro) ~= 'table' then c.namoro = M.novoEstado() end
  U.preencher(c.namoro, M.novoEstado())
  if not c.namoro.gerado then gerar(c, rng or math.random) end
end

function M.pessoa(c, id)
  for _, p in ipairs(c.namoro.pessoas) do if p.id == id then return p end end
end

function M.nomeCompleto(p) return p.nome .. ' ' .. p.sobrenome end
function M.nomesTracos(p)
  local r = {}
  for _, t in ipairs(p.tracos) do r[#r + 1] = K.tracos[t].nome end
  return table.concat(r, ' • ')
end

function M.casa(p)
  local IM = require 'devremoto.imoveis'
  return IM.POR_ID[p.casa]
end

------------------------------------------------------------------------
-- Seu perfil no app: o que elas veem
------------------------------------------------------------------------
local function melhorCarro(c)
  local m = 0
  for _, car in ipairs(CR.ativos(c)) do if (car.preco or 0) > m then m = car.preco end end
  return m
end

local function faixaCarro(preco)
  if preco >= 400000 then return 4 elseif preco >= 250000 then return 3 elseif preco >= 150000 then return 2
  elseif preco >= 80000 then return 1 end
  return 0
end

-- retorna valor 0.05..0.90 e lista { { rotulo, valor } }
function M.appeal(c)
  local l = { { 'Base', 0.35 } }
  local emp = c.emprego
  if emp then l[#l + 1] = { 'Emprego (' .. C.nomeNivel(emp.nivel) .. ')', 0.03 + 0.03 * C.indiceNivel(emp.nivel) }
  else l[#l + 1] = { 'Sem emprego', -0.06 } end
  local preco = melhorCarro(c)
  local fc = faixaCarro(preco)
  l[#l + 1] = preco > 0 and { 'Carro', ({ [0] = 0.02, 0.06, 0.10, 0.14, 0.18 })[fc] } or { 'Sem carro', -0.05 }
  local IM = require 'devremoto.imoveis'
  local dill = IM.dill(c).modo
  local patrimonio = 0
  for _, m in ipairs(IM.meus(c)) do if m.modo == 'dono' then patrimonio = patrimonio + IM.valorAtual(c, m) end end
  if patrimonio >= 1000000 then l[#l + 1] = { 'Imóveis', 0.12 }
  elseif patrimonio >= 300000 then l[#l + 1] = { 'Imóveis', 0.07 }
  elseif patrimonio > 0 then l[#l + 1] = { 'Imóvel próprio', 0.03 }
  elseif dill ~= 'morando' and #IM.meus(c) == 0 then l[#l + 1] = { 'Sem moradia', -0.08 } end
  l[#l + 1] = { 'Reputação', (c.atributos.reputacao or 0) / 100 * 0.08 }
  local Doc = require 'devremoto.documentos'
  Doc.garantir(c)
  local cnhOk = Doc.cnhValida(c)
  l[#l + 1] = cnhOk and { 'CNH em dia', 0.03 } or { 'CNH irregular', -0.08 }
  local humor = require('devremoto.necessidades').humor(c)
  l[#l + 1] = { humor >= 55 and 'Bom humor' or 'Humor', (humor - 50) / 100 * 0.12 }
  local t = 0
  for _, x in ipairs(l) do t = t + x[2] end
  return U.clamp(t, 0.05, 0.90), l, fc
end

function M.chanceMatch(c, p)
  local a, _, fc = M.appeal(c)
  local ajuste = 0
  for _, t in ipairs(p.tracos) do
    if t == 'pratica' then ajuste = ajuste + (c.emprego and 0.08 or -0.12) end
    if t == 'festeira' and fc >= 3 then ajuste = ajuste + 0.08 end
  end
  return U.clamp(a + 0.20 - p.exigente + ajuste, 0.08, 0.92)
end

------------------------------------------------------------------------
-- Deck de pretendentes
------------------------------------------------------------------------
function M.proximo(c)
  for _, id in ipairs(c.namoro.ordem) do
    local p = M.pessoa(c, id)
    if p and p.estado == 'novo' then return p end
  end
end

function M.curtidasRestantes(c)
  local cu = c.namoro.curtidas
  if cu.dia ~= c.dia then cu.dia, cu.n = c.dia, 0 end
  return M.CURTIDAS_DIA - cu.n
end

function M.passar(c, id)
  local p = M.pessoa(c, id)
  if not p or p.estado ~= 'novo' then return false, 'Perfil indisponível.' end
  p.estado, p.passou_dia = 'passou', c.dia
  return true, 'Você passou.'
end

-- Curtir: pode dar match. Retorna ok, mensagem, deuMatch
function M.curtir(c, id, rng)
  rng = rng or math.random
  local p = M.pessoa(c, id)
  if not p or p.estado ~= 'novo' then return false, 'Perfil indisponível.' end
  if M.curtidasRestantes(c) <= 0 then return false, 'Acabaram suas curtidas de hoje. Volte amanhã!' end
  c.namoro.curtidas.n = c.namoro.curtidas.n + 1
  if rng() < M.chanceMatch(c, p) then
    M.iniciarConversa(c, p)
    return true, string.format('É um MATCH com %s! Ela mandou mensagem no Zap.', p.nome), true
  end
  p.estado, p.passou_dia = 'curtida', c.dia
  return true, 'Curtida enviada. Quem sabe ela curte de volta...', false
end

------------------------------------------------------------------------
-- Conversa (Zap)
------------------------------------------------------------------------
local PESO = { 2, 1 }
function M.scoreTom(p, tom)
  local s = 0
  for i, t in ipairs(p.tracos) do
    if K.tracos[t].tom == tom then s = s + PESO[i] end
  end
  return s
end

local DELTA_TOM = { [0] = -2, 4, 8, 12 }

local function opcoesTopico(p, topico)
  local r = {}
  for _, tom in ipairs(K.tons_ordem) do
    r[#r + 1] = { topico.opcoes[tom], 'nam_tom:' .. p.id .. ':' .. tom }
  end
  return r
end

function M.enviarTopico(c, p, prefixo)
  local t = K.topicos[p.rodada]
  if not t then return end
  local pergunta = t.pergunta:find('%%s') and t.pergunta:format(p.profissao:lower()) or t.pergunta
  CL.zap(c, p.nome, (prefixo and (prefixo .. ' ') or '') .. pergunta, opcoesTopico(p, t))
end

function M.iniciarConversa(c, p)
  p.estado, p.rodada, p.afinidade = 'match', 1, math.max(p.afinidade, 5)
  p.ultimo_dia = c.dia
  M.enviarTopico(c, p, 'Oi! Vi que demos match no Tinder :)')
end

-- Efeito do Zap: nam_tom:ID:tom
function M.responderTom(c, id, tom, rng)
  rng = rng or math.random
  local p = M.pessoa(c, id)
  if not p then return 'Conversa encerrada.' end
  local sc = M.scoreTom(p, tom)
  local delta = DELTA_TOM[sc] + U.sortearInt(rng, -1, 1)
  p.afinidade = U.clamp(p.afinidade + delta, -20, 100)
  p.ultimo_dia = c.dia
  local nivel = sc >= 2 and 'bom' or (sc == 1 and 'ok' or 'ruim')
  if p.estado == 'match' then
    local t = K.topicos[p.rodada]
    local fala = t and t.resposta[nivel] or ''
    if p.rodada < #K.topicos then
      p.rodada = p.rodada + 1
      local prox = K.topicos[p.rodada]
      local pergunta = prox.pergunta:find('%%s') and prox.pergunta:format(p.profissao:lower()) or prox.pergunta
      CL.zap(c, p.nome, fala .. ' ' .. pergunta, opcoesTopico(p, prox))
    else
      if p.afinidade >= 5 then
        p.estado, p.rodada = 'pode_marcar', 4
        CL.zap(c, p.nome, fala .. ' ' .. K.pos_conversa)
      else
        p.estado = 'encerrado'
        CL.zap(c, p.nome, fala .. ' Olha, acho que a gente não combina. Foi bom conversar! Boa sorte.')
      end
    end
  else
    -- mensagens espontâneas depois de conhecer: resposta curta
    local fala = ({ bom = 'Aaaah, você é fofo(a)! Adorei.', ok = 'Haha, tá bom então.', ruim = 'Hm... tá.' })[nivel]
    CL.zap(c, p.nome, fala)
  end
  return delta >= 0 and 'Ela gostou da sua resposta.' or 'Ela não pareceu curtir tanto.'
end

CL.ganchoNam = function(c, t, efeito)
  local id, tom = efeito:match('^nam_tom:([^:]+):(%a+)$')
  if id then return M.responderTom(c, id, tom) end
  return 'Mensagem enviada.'
end

------------------------------------------------------------------------
-- Marcar encontro
------------------------------------------------------------------------
function M.podeMarcar(p) return p.estado == 'pode_marcar' or p.estado == 'ficando' end

function M.encontroDe(c, pessoaId)
  for _, e in ipairs(c.namoro.encontros) do
    if e.pessoa == pessoaId and e.estado == 'marcado' then return e end
  end
end

function M.agendados(c)
  local r = {}
  for _, e in ipairs(c.namoro.encontros) do if e.estado == 'marcado' then r[#r + 1] = e end end
  return r
end

function M.lugar(id)
  for _, l in ipairs(K.lugares) do if l.id == id then return l end end
end

-- horários oferecidos: hoje à noite (se der tempo), amanhã ao meio-dia e à noite, depois de amanhã à noite
function M.horarios(c)
  local dia = math.floor(c.agora / 1440)
  local r = {}
  local function add(d, h) local t = d * 1440 + h * 60; if t >= c.agora + 90 then r[#r + 1] = t end end
  add(dia, 20); add(dia + 1, 12); add(dia + 1, 20); add(dia + 2, 20); add(dia + 3, 12)
  return r
end

function M.marcar(c, pessoaId, lugarId, inicio)
  local p = M.pessoa(c, pessoaId)
  if not p then return false, 'Pessoa não encontrada.' end
  if not M.podeMarcar(p) then return false, 'Converse mais com ela antes de marcar.' end
  if M.encontroDe(c, pessoaId) then return false, 'Você já tem um encontro marcado com ela.' end
  if #M.agendados(c) >= M.MAX_AGENDADOS then return false, 'Você já tem ' .. M.MAX_AGENDADOS .. ' encontros marcados.' end
  local lugar = M.lugar(lugarId)
  if not lugar then return false, 'Escolha um lugar.' end
  if inicio < c.agora + 60 then return false, 'Esse horário já passou ou está muito próximo.' end
  c.namoro.proximo_enc = c.namoro.proximo_enc + 1
  local e = { id = c.namoro.proximo_enc, pessoa = pessoaId, lugar = lugarId, inicio = inicio, estado = 'marcado' }
  table.insert(c.namoro.encontros, 1, e)
  while #c.namoro.encontros > 30 do table.remove(c.namoro.encontros) end
  local _, h, m = U.relogio(inicio)
  CL.zap(c, p.nome, string.format('Combinado! Te espero em casa às %02d:%02d. Vamos para: %s. Não se atrasa, hein!', h, m, lugar.nome))
  return true, string.format('Encontro marcado com %s.', p.nome)
end

function M.cancelar(c, encId)
  for _, e in ipairs(c.namoro.encontros) do
    if e.id == encId and e.estado == 'marcado' and not e.ativo then
      local p = M.pessoa(c, e.pessoa)
      e.estado = 'cancelado'
      local falta = e.inicio - c.agora
      local pen = falta >= 120 and 2 or 8
      if p then
        p.afinidade = U.clamp(p.afinidade - pen, -20, 100)
        CL.zap(c, p.nome, falta >= 120 and 'Ah, que pena! Mas tudo bem, a gente remarca.' or 'Poxa, em cima da hora? Não gostei nada...')
      end
      return true, 'Encontro cancelado.'
    end
  end
  return false, 'Encontro não encontrado.'
end

------------------------------------------------------------------------
-- Durante o encontro: custo, resultado
------------------------------------------------------------------------
function M.janela(e) return e.inicio - M.JANELA_ANTES, e.inicio + M.JANELA_DEPOIS end

-- encontro cuja janela está aberta agora (ou nil)
function M.encontroAberto(c)
  for _, e in ipairs(c.namoro.encontros) do
    if e.estado == 'marcado' then
      local a, b = M.janela(e)
      if c.agora >= a and c.agora <= b then return e end
    end
  end
end

function M.cobrar(c, e, carteira)
  local lugar = M.lugar(e.lugar)
  local ok, msg = B.pagar(c, lugar.custo, 'Encontro: ' .. lugar.nome, carteira, 'debito')
  e.pago = ok and true or false
  return ok, ok and string.format('Você pagou $%s.', U.dinheiro(lugar.custo)) or 'Você não tinha como pagar a conta! Que vergonha...'
end

-- res = { cenas = { tom1, tom2 }, atraso = minutos, voltou = bool }
function M.finalizar(c, encId, res)
  local e
  for _, x in ipairs(c.namoro.encontros) do if x.id == encId then e = x end end
  if not e or e.estado ~= 'marcado' then return nil end
  local p = M.pessoa(c, e.pessoa)
  local lugar = M.lugar(e.lugar)
  local d = 0
  local detalhes = {}
  -- lugar
  local sl = 0
  for i, t in ipairs(p.tracos) do
    for _, tp in ipairs(K.tracos[t].lugares) do if tp == lugar.tipo then sl = sl + PESO[i] break end end
  end
  d = d + ({ [0] = 0, 3, 6, 9 })[sl]
  detalhes[#detalhes + 1] = sl >= 2 and 'adorou o lugar' or (sl == 1 and 'gostou do lugar' or 'achou o lugar sem graça')
  -- cenas
  for _, tom in ipairs(res.cenas or {}) do
    d = d + ({ [0] = -2, 3, 6, 9 })[M.scoreTom(p, tom)]
  end
  -- pontualidade
  local atraso = res.atraso or 0
  local mult = 1
  for _, t in ipairs(p.tracos) do if t == 'pratica' then mult = 2 end end
  if atraso <= 5 then d = d + 3; detalhes[#detalhes + 1] = 'você foi pontual'
  elseif atraso > 15 then d = d - 5 * mult; detalhes[#detalhes + 1] = 'você se atrasou' end
  -- carro
  local preco = melhorCarro(c)
  for _, t in ipairs(p.tracos) do
    if K.tracos[t].carro then
      if faixaCarro(preco) >= 2 then d = d + 3; detalhes[#detalhes + 1] = 'curtiu seu carro'
      elseif preco < 60000 then d = d - 2; detalhes[#detalhes + 1] = 'torceu o nariz pro carro' end
      break
    end
  end
  if e.pago == false then d = d - 6; detalhes[#detalhes + 1] = 'a conta ficou sem pagar' end
  if res.voltou then d = d + 2 else d = d - 3; detalhes[#detalhes + 1] = 'ficou sem carona pra casa' end
  d = U.clamp(d, -15, 28)
  require('devremoto.necessidades').aplicar(c, { diversao = d >= 0 and 25 or 8, social = d >= 0 and 25 or 10 })
  p.afinidade = U.clamp(p.afinidade + d, -20, 100)
  p.confianca = U.clamp(p.confianca + (d > 0 and 3 or -3), 0, 100)
  p.encontros = p.encontros + 1
  p.ultimo_dia = c.dia
  e.estado, e.delta, e.ativo = 'feito', d, nil
  local msg
  if d >= 18 then msg = 'Foi uma noite incrível! Não paro de pensar. Quando a gente se vê de novo?'
  elseif d >= 8 then msg = 'Gostei muito de hoje! Vamos repetir.'
  elseif d >= 0 then msg = 'Foi legal, obrigada pela companhia.'
  else msg = 'Olha... achei que seria melhor. Vou pensar.' end
  if p.afinidade >= M.AFIN_FICANDO and p.estado ~= 'ficando' then
    p.estado = 'ficando'
    msg = msg .. ' (E acho que a gente está ficando, né? <3)'
  elseif p.afinidade < 0 and p.estado ~= 'ficando' then
    p.estado = 'encerrado'
    msg = msg .. ' Acho melhor a gente parar por aqui.'
  end
  CL.zap(c, p.nome, msg)
  table.insert(c.namoro.historico, 1, { dia = c.dia, texto = string.format('Encontro com %s: %s%d', p.nome, d >= 0 and '+' or '', d) })
  while #c.namoro.historico > 20 do table.remove(c.namoro.historico) end
  return d, table.concat(detalhes, ', '), p
end

-- passou a janela sem você aparecer (ou desistiu)
function M.faltou(c, e)
  local p = M.pessoa(c, e.pessoa)
  e.estado, e.ativo = 'perdido', nil
  if p then
    p.afinidade = U.clamp(p.afinidade - 12, -20, 100)
    p.confianca = U.clamp(p.confianca - 10, 0, 100)
    CL.zap(c, p.nome, 'Fiquei te esperando e você nem apareceu. Que decepção...')
    if p.afinidade < 0 and p.estado ~= 'ficando' then p.estado = 'encerrado' end
  end
end

------------------------------------------------------------------------
-- Tempo
------------------------------------------------------------------------
function M.tickMinuto(c)
  if not c.namoro then return end
  for _, e in ipairs(c.namoro.encontros) do
    if e.estado == 'marcado' and not e.ativo and c.agora > e.inicio + M.JANELA_DEPOIS then M.faltou(c, e) end
  end
end

local ESPONTANEAS = {
  'Oi! Estava pensando em você. Como foi seu dia?',
  'Ei, sumiu! Bora marcar alguma coisa essa semana?',
  'Acabei de ouvir uma música que me lembrou você :)',
}
function M.novoDia(c, rng)
  rng = rng or math.random
  if not c.namoro then return end
  local n = c.namoro
  for _, p in ipairs(n.pessoas) do
    if (p.estado == 'passou' or p.estado == 'curtida') and (p.passou_dia or 0) <= c.dia - 4 then p.estado = 'novo' end
    if p.estado == 'ficando' or p.estado == 'pode_marcar' then
      local semContato = c.dia - (p.ultimo_dia or c.dia)
      if semContato >= 6 then
        p.afinidade = U.clamp(p.afinidade - 3, -20, 100)
        p.ultimo_dia = c.dia - 3
      end
      if p.estado == 'ficando' and p.afinidade >= 20 and rng() < 0.30 and semContato >= 1 then
        local txt = U.sortearItem(rng, ESPONTANEAS)
        CL.zap(c, p.nome, txt, {
          { 'Também tava pensando em você <3', 'nam_tom:' .. p.id .. ':romantico' },
          { 'Haha, o dia foi corrido, mas melhorou agora!', 'nam_tom:' .. p.id .. ':descontraido' },
          { 'Tô ocupado, mas depois falo com você.', 'nam_tom:' .. p.id .. ':direto' },
        })
      end
    end
  end
end

-- Agenda do celular: encontros marcados
CL.agendaExtra = function(c)
  local itens = {}
  if not c.namoro then return itens end
  for _, e in ipairs(c.namoro.encontros) do
    if e.estado == 'marcado' then
      local p = M.pessoa(c, e.pessoa)
      local lugar = M.lugar(e.lugar)
      itens[#itens + 1] = { quando = e.inicio, texto = string.format('Encontro com %s: %s', p and p.nome or '?', lugar and lugar.nome or ''), acao = true }
    end
  end
  return itens
end

return M
