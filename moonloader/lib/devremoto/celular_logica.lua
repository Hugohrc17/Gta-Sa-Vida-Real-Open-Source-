-- devremoto/celular_logica.lua - Lógica do DevPhone: bateria, Zap (mensagens), ligações, locais/GPS,
-- corridas, delivery (Rango), agenda e ações por telefone. Sem funções do jogo.

local C = require 'devremoto.carreira'
local Email = require 'devremoto.email'
local D, U = C.dados, C.util

local M = {}

M.wallpapers = {
  { nome = 'Aurora',    a = { 0.20, 0.10, 0.45 }, b = { 0.05, 0.35, 0.55 } },
  { nome = 'Pôr do sol',a = { 0.55, 0.20, 0.25 }, b = { 0.95, 0.55, 0.20 } },
  { nome = 'Oceano',    a = { 0.02, 0.15, 0.35 }, b = { 0.05, 0.55, 0.60 } },
  { nome = 'Floresta',  a = { 0.04, 0.20, 0.12 }, b = { 0.25, 0.50, 0.20 } },
  { nome = 'Grafite',   a = { 0.08, 0.08, 0.10 }, b = { 0.25, 0.27, 0.32 } },
  { nome = 'Neon',      a = { 0.35, 0.02, 0.40 }, b = { 0.02, 0.30, 0.55 } },
}

M.cardapio = {
  { id = 'burger', nome = 'X-Tudo + fritas',   preco = 32, vida = 35, energia = 15, fome = 45, tempo = 20 },
  { id = 'pizza',  nome = 'Pizza grande',      preco = 55, vida = 60, energia = 20, fome = 70, diversao = 5, tempo = 30 },
  { id = 'acai',   nome = 'Açaí 500 ml',       preco = 24, vida = 15, energia = 30, fome = 25, tempo = 15 },
  { id = 'marmita',nome = 'Marmita fitness',   preco = 28, vida = 45, energia = 25, fome = 60, tempo = 25 },
  { id = 'cafe',   nome = 'Café (pacote c/ 5)',preco = 70, cafe = 5, tempo = 15 },
  { id = 'energ',  nome = 'Energético',        preco = 12, energia = 40, fome = 5, tempo = 10 },
}

M.bateria_gasto_aberto = 0.18   -- % por minuto de jogo com o celular aberto
M.bateria_gasto_fechado = 1/110 -- % por minuto com o celular fechado
M.bateria_carga = 2.0           -- % por minuto carregando no PC
M.corrida_base = 15
M.corrida_por_metro = 0.06
M.corrida_espera_min = 8
M.chance_ligacao_recrutador = 0.35
M.chance_golpe_zap_dia = 0.15

function M.novoEstado()
  return {
    bateria = 100, wallpaper = 1, som = true, economia = false,
    locais = {}, zap = {}, recentes = {}, pedidos = {}, notifs = {},
    marca_hist = '', marca_extrato = '',
    bomdia_dia = 0, chefe_ligou_dia = 0, aumento_dia = -99, golpe_zap_dia = 0,
    corrida = nil,
  }
end

local function cel(c) return c.celular end

function M.garantir(c)
  if type(c.celular) ~= 'table' then c.celular = M.novoEstado() end
  U.preencher(c.celular, M.novoEstado())
end

function M.notificar(c, app, titulo, texto)
  table.insert(cel(c).notifs, 1, { app = app, titulo = titulo, texto = texto, quando = c.agora })
  while #cel(c).notifs > 12 do table.remove(cel(c).notifs) end
  c._notif_cel = c._notif_cel or {}
  table.insert(c._notif_cel, { app = app, titulo = titulo, texto = texto })
end

function M.pegarNotificacoes(c)
  local n = c._notif_cel or {}
  c._notif_cel = {}
  return n
end

------------------------------------------------------------------------
-- Zap (mensagens)
------------------------------------------------------------------------
local function thread(c, contato)
  for i, t in ipairs(cel(c).zap) do
    if t.contato == contato then return t, i end
  end
  local t = { contato = contato, msgs = {}, nao_lidas = 0 }
  table.insert(cel(c).zap, 1, t)
  return t, 1
end

-- respostas: { {texto, efeito} } ; efeito: string interpretada em M.responderZap
function M.zap(c, contato, texto, respostas)
  local t, i = thread(c, contato)
  table.insert(t.msgs, { de = 'eles', texto = texto, quando = c.agora })
  while #t.msgs > 30 do table.remove(t.msgs, 1) end
  t.nao_lidas = t.nao_lidas + 1
  t.respostas = respostas
  table.remove(cel(c).zap, i)
  table.insert(cel(c).zap, 1, t)
  M.notificar(c, 'zap', contato, texto)
  return t
end

function M.zapNaoLidas(c)
  local n = 0
  for _, t in ipairs(cel(c).zap) do n = n + t.nao_lidas end
  return n
end

-- Retorna mensagem de resultado e (opcional) custo a debitar da carteira/conta.
function M.responderZap(c, contato, idx)
  local t = thread(c, contato)
  local r = t.respostas and t.respostas[idx]
  if not r then return nil end
  table.insert(t.msgs, { de = 'eu', texto = r[1], quando = c.agora })
  t.respostas = nil
  local efeito = r[2]
  if efeito == 'chefe_ok' and c.emprego then
    C.ajustarSatisfacao(c, 1)
    return 'O chefe curtiu sua mensagem.'
  elseif efeito == 'chefe_falta' and c.emprego then
    c.falta_avisada = c.dia
    table.insert(t.msgs, { de = 'eles', texto = 'Ok, obrigado por avisar. Melhoras!', quando = c.agora })
    return 'Falta avisada: hoje não conta como falta.'
  elseif efeito == 'golpe_pix' then
    local valor = t.golpe_valor or 500
    table.insert(t.msgs, { de = 'eles', texto = 'Obrigadooo! Te amo! <3', quando = c.agora })
    c.golpe_revelar = { quando = c.agora + 60, empresa = 'falso parente', taxa = valor,
      texto = string.format('O pix de $%s foi para um golpista que fingiu ser alguém conhecido.\n\n'
        .. 'Dica: desconfie de número novo pedindo dinheiro com urgência. Ligue para a pessoa antes de pagar.', U.dinheiro(valor)) }
    return 'Pix enviado...', valor
  elseif efeito == 'golpe_bloquear' then
    table.insert(t.msgs, { de = 'eles', texto = '(contato bloqueado)', quando = c.agora })
    return 'Contato bloqueado. Boa! Era golpe.'
  elseif type(efeito) == 'string' and efeito:sub(1, 4) == 'arq_' and M.ganchoArq then
    return M.ganchoArq(c, t, efeito)
  elseif type(efeito) == 'string' and efeito:sub(1, 4) == 'nam_' and M.ganchoNam then
    return M.ganchoNam(c, t, efeito)
  end
  return 'Mensagem enviada.'
end

local REACOES = {
  { 'Contratado:',     'Mãe', 'Filho(a), fiquei sabendo do emprego novo! Que orgulho! <3' },
  { 'Promovido',       'Mãe', 'PROMOVIDO?? Vou contar pra família toda!' },
  { 'Layoff',          'Mãe', 'Calma, isso acontece. Vai dar tudo certo. Quer vir almoçar aqui?' },
  { 'Demitido',        'Mãe', 'Não fica assim. Você vai achar algo melhor, tenho certeza.' },
  { 'Pediu demissão',  'Mãe', 'Saiu do emprego? Espero que tenha algo melhor em vista, hein!' },
  { 'Concluiu curso',  'Mãe', 'Falando inglês agora? Chique!' },
  { 'Caiu num golpe',  'Ipê Bank', 'Alerta: identificamos uma transação suspeita na sua conta.' },
  { 'Freela entregue', 'Cliente', 'Ficou top demais! Pagamento feito, obrigado!' },
  { 'Avaliação: EXCELENTE', 'Mãe', 'Seu chefe te elogiou? Eu sempre soube!' },
  { 'Conta Ipê Bank',  'Ipê Bank', 'Sua conta mudou de nível. Confira os novos benefícios no app.' },
}

-- Reage a novos eventos do histórico e a créditos de salário no extrato do banco.
local function processarEventos(c)
  local cc = cel(c)
  local novos = {}
  for _, h in ipairs(c.historico) do
    local chave = h.dia .. '|' .. h.texto
    if chave == cc.marca_hist then break end
    novos[#novos + 1] = h
  end
  if c.historico[1] then cc.marca_hist = c.historico[1].dia .. '|' .. c.historico[1].texto end
  for i = #novos, 1, -1 do
    local txt = novos[i].texto
    for _, r in ipairs(REACOES) do
      if txt:find(r[1], 1, true) then M.zap(c, r[2], r[3]) break end
    end
  end
  if c.banco then
    local novosE = {}
    for _, e in ipairs(c.banco.extrato) do
      local chave = e.dia .. '|' .. e.desc .. '|' .. e.valor
      if chave == cc.marca_extrato then break end
      novosE[#novosE + 1] = e
    end
    if c.banco.extrato[1] then
      local e = c.banco.extrato[1]
      cc.marca_extrato = e.dia .. '|' .. e.desc .. '|' .. e.valor
    end
    for i = #novosE, 1, -1 do
      local e = novosE[i]
      if e.valor > 0 and (e.desc:find('Salário', 1, true) or e.desc:find('13º', 1, true) or e.desc:find('Freela', 1, true)) then
        M.notificar(c, 'banco', 'Ipê Bank', string.format('Pix recebido: $%s - %s', U.dinheiro(e.valor), e.desc))
      end
    end
  end
end

------------------------------------------------------------------------
-- Ligações
------------------------------------------------------------------------
-- Chamado quando chega um e-mail. Pode virar uma ligação do recrutador.
function M.talvezLigar(c, notif, rng)
  rng = rng or math.random
  if c._chamada or notif.tipo ~= 'oferta' then return end
  if cel(c).bateria <= 0 or rng() >= M.chance_ligacao_recrutador then return end
  local m = Email.buscar(c, notif.id)
  if not m or not m.dados or not m.dados.proposta then return end
  local nome = (m.de:match('^([^@]+)') or 'recrutador'):gsub('%.', ' '):gsub('(%a)([%w]*)', function(a, b) return a:upper() .. b end)
  c._chamada = { tipo = 'recrutador', nome = nome, empresa = m.dados.proposta.empresa, email = m.id, toques = 0 }
  return c._chamada
end

function M.ligacaoChefe(c)
  if c._chamada or not c.emprego or cel(c).bateria <= 0 then return end
  c._chamada = { tipo = 'chefe', nome = 'Chefe - ' .. c.emprego.empresa, toques = 0 }
  return c._chamada
end

function M.registrarRecente(c, nome, tipo)
  table.insert(cel(c).recentes, 1, { nome = nome, tipo = tipo, quando = c.agora })
  while #cel(c).recentes > 15 do table.remove(cel(c).recentes) end
end

-- Roteiros das ligações: { fala, opcoes = { {texto, acao} } }
function M.roteiro(c, ch)
  if ch.tipo == 'recrutador' then
    local m = Email.buscar(c, ch.email)
    local p = m and m.dados and m.dados.proposta
    if not p then return { fala = 'Alô? ... A ligação caiu.', opcoes = { { 'Desligar', 'fim' } } } end
    return { fala = string.format('Oi! Aqui é %s, da %s. Tenho uma vaga de Dev %s %s pagando %s. %s Topa conversar?',
      ch.nome, p.empresa, p.area, C.nomeNivel(p.nivel), C.textoSalario(p),
      p.jornada < 8 and ('E a jornada é de só ' .. p.jornada .. 'h!') or ''),
      opcoes = { { 'Manda os detalhes por e-mail!', 'abrir_email' }, { 'Agradeço, mas não tenho interesse', 'recusar' } } }
  elseif ch.tipo == 'chefe' then
    return { fala = 'Oi, tudo bem? Então... precisamos conversar. Seu desempenho caiu bastante e a diretoria está de olho.',
      opcoes = { { 'Entendo. Vou melhorar, prometo.', 'chefe_melhorar' }, { 'Estou sobrecarregado, preciso de ajuda.', 'chefe_ajuda' },
        { 'Desligar na cara', 'chefe_desligar' } } }
  elseif ch.tipo == 'mae' then
    local falas = { 'Oi, filho(a)! Tá se alimentando direito?', 'Liguei só pra saber se tá tudo bem. Tá trabalhando muito?',
      'Domingo tem almoço aqui, hein! Não vai faltar!', 'Viu que o primo passou na faculdade? Você é minha inspiração!' }
    return { fala = U.sortearItem(math.random, falas), opcoes = { { 'Tudo ótimo, mãe! Beijo!', 'fim' } } }
  elseif ch.tipo == 'chefe_saida' then
    local emp = c.emprego
    if not emp then return { fala = 'Número fora de área.', opcoes = { { 'Desligar', 'fim' } } } end
    local ops = { { 'Quero pedir um aumento.', 'aumento' }, { 'Vou precisar faltar hoje.', 'avisar_falta' }, { 'Nada não, foi engano.', 'fim' } }
    return { fala = 'Oi! Pode falar, o que houve?', opcoes = ops }
  end
  return { fala = '...', opcoes = { { 'Desligar', 'fim' } } }
end

-- Pedido de aumento por telefone. Retorna ok, chance, mensagem.
function M.pedirAumento(c, rng)
  rng = rng or math.random
  local emp = c.emprego
  if not emp then return false, 0, 'Você não está empregado.' end
  if c.dia - cel(c).aumento_dia < 7 then return false, 0, 'Você pediu aumento há pouco tempo. Espere uns dias.' end
  cel(c).aumento_dia = c.dia
  local meses = C.mesesNaEmpresa(emp)
  local chance = U.clamp((emp.satisfacao - 50) / 60 + math.min(meses, 12) * 0.02, 0.05, 0.80)
  if meses < 2 then chance = 0.05 end
  if rng() < chance then
    local pct = U.sortearInt(rng, 5, 12)
    local antigo = emp.salario
    emp.salario = U.arredondar(emp.salario * (1 + pct / 100), 50)
    C.historico(c, string.format('Conseguiu aumento de %d%% na %s', pct, emp.empresa))
    return true, chance, string.format('O chefe aprovou! Aumento de %d%%: %s -> %s.', pct, U.dinheiro(antigo), U.dinheiro(emp.salario))
  end
  C.ajustarSatisfacao(c, -2)
  return false, chance, 'O chefe disse que agora não dá. Melhore seus números e tente de novo.'
end

------------------------------------------------------------------------
-- Locais, corridas e delivery
------------------------------------------------------------------------
function M.salvarLocal(c, x, y, z, interior)
  local l = cel(c).locais
  if #l >= 10 then return false, 'Máximo de 10 locais salvos.' end
  local n = #l + 1
  table.insert(l, { nome = 'Local ' .. n .. ' (dia ' .. c.dia .. ')', x = x, y = y, z = z, interior = interior or 0 })
  return true, 'Local salvo.'
end

function M.removerLocal(c, i)
  table.remove(cel(c).locais, i)
end

function M.precoCorrida(c, dist, desconto)
  return math.floor((M.corrida_base + dist * M.corrida_por_metro) * (1 - (desconto or 0)) + 0.5)
end

function M.pedirCorrida(c, destino, preco)
  if cel(c).corrida then return false, 'Você já tem uma corrida a caminho.' end
  cel(c).corrida = { destino = destino, preco = preco, chega = c.agora + M.corrida_espera_min }
  return true, string.format('Motorista a caminho! Chega em %d min.', M.corrida_espera_min)
end

function M.cancelarCorrida(c)
  cel(c).corrida = nil
  return true, 'Corrida cancelada.'
end

function M.pedirComida(c, id)
  for _, item in ipairs(M.cardapio) do
    if item.id == id then
      table.insert(cel(c).pedidos, { id = id, nome = item.nome, chega = c.agora + item.tempo })
      return true, string.format('Pedido feito: %s. Chega em %d min.', item.nome, item.tempo), item.preco
    end
  end
  return false, 'Item inválido.', 0
end

------------------------------------------------------------------------
-- Agenda
------------------------------------------------------------------------
function M.agenda(c)
  local P = require 'devremoto.processo'
  local itens = {}
  for _, cd in ipairs(c.candidaturas) do
    itens[#itens + 1] = { quando = cd.prazo, texto = string.format('%s: %s', cd.vaga.empresa, P.nomeEtapa(cd.etapa)),
      acao = (cd.etapa == 'teste' or cd.etapa == 'entrevista') }
  end
  for _, m in ipairs(c.email.mensagens) do
    if m.expira and not m.resolvido and not Email.expirado(c, m) and (m.tipo == 'oferta' or m.tipo == 'proposta') then
      itens[#itens + 1] = { quando = m.expira, texto = 'Proposta expira: ' .. (m.dados.proposta.empresa or ''), acao = true }
    end
  end
  for _, p in ipairs(cel(c).pedidos) do itens[#itens + 1] = { quando = p.chega, texto = 'Entrega: ' .. p.nome } end
  if cel(c).corrida then itens[#itens + 1] = { quando = cel(c).corrida.chega, texto = 'Motorista chegando' } end
  if c.banco and c.banco.cartao.vence > 0 then
    itens[#itens + 1] = { quando = c.banco.cartao.vence * 1440, texto = 'Vencimento da fatura do cartão', acao = true }
  end
  if M.agendaExtra then for _, it in ipairs(M.agendaExtra(c)) do itens[#itens + 1] = it end end
  table.sort(itens, function(a, b2) return a.quando < b2.quando end)
  return itens
end

------------------------------------------------------------------------
-- Tick por minuto. info = { aberto = bool, carregando = bool }
-- Retorna { comida = {itens chegaram}, corrida = destino|nil, ligar_chefe = bool }
------------------------------------------------------------------------
function M.tick(c, info, rng)
  rng = rng or math.random
  local cc = cel(c)
  local r = { comida = {} }
  -- bateria
  if info.carregando then
    cc.bateria = math.min(100, cc.bateria + M.bateria_carga)
  else
    local gasto = info.aberto and M.bateria_gasto_aberto or M.bateria_gasto_fechado
    if cc.economia then gasto = gasto * 0.6 end
    local antes = cc.bateria
    cc.bateria = math.max(0, cc.bateria - gasto)
    if antes > 20 and cc.bateria <= 20 then M.notificar(c, 'ajustes', 'Bateria fraca', '20% restantes. Carregue no PC ou no carro.') end
  end
  -- entregas
  for i = #cc.pedidos, 1, -1 do
    local p = cc.pedidos[i]
    if c.agora >= p.chega then
      table.remove(cc.pedidos, i)
      for _, item in ipairs(M.cardapio) do
        if item.id == p.id then
          if item.energia then C.ajustarEnergia(c, item.energia) end
          require('devremoto.necessidades').aplicar(c, { fome = item.fome, diversao = item.diversao })
          if item.cafe then c.inventario.cafe = (c.inventario.cafe or 0) + item.cafe end
          r.comida[#r.comida + 1] = item
          M.notificar(c, 'rango', 'Rango', 'Seu pedido chegou: ' .. item.nome)
        end
      end
    end
  end
  -- corrida
  if cc.corrida and c.agora >= cc.corrida.chega then
    r.corrida = cc.corrida
    cc.corrida = nil
  end
  local _, hora = U.relogio(c.agora)
  -- bom dia do chefe
  if c.emprego and hora == 9 and cc.bomdia_dia ~= c.dia then
    cc.bomdia_dia = c.dia
    if c.minutos_hoje == 0 then
      M.zap(c, 'Chefe', 'Bom dia! Vai entrar hoje? Temos umas demandas pra você.',
        { { 'Bom dia! Já já entro!', 'chefe_ok' }, { 'Hoje não vou conseguir, estou doente.', 'chefe_falta' } })
    end
  end
  -- golpe pelo Zap
  if hora == 14 and cc.golpe_zap_dia ~= c.dia then
    cc.golpe_zap_dia = c.dia
    if rng() < M.chance_golpe_zap_dia then
      local valor = U.arredondar(U.sortearInt(rng, 200, 900), 50)
      local t = M.zap(c, '+55 11 9' .. U.sortearInt(rng, 1000, 9999) .. '-' .. U.sortearInt(rng, 1000, 9999),
        string.format('Oi, sou eu! Troquei de número. Tô num aperto, consegue me fazer um pix de $%s? Devolvo amanhã!', U.dinheiro(valor)),
        { { 'Claro, mandando o pix!', 'golpe_pix' }, { 'Quem é? Vou bloquear.', 'golpe_bloquear' } })
      t.golpe_valor = valor
    end
  end
  -- chefe liga se o desempenho estiver ruim
  if c.emprego and c.emprego.satisfacao < 30 and cc.chefe_ligou_dia < c.dia - 1 and hora >= 10 and hora <= 18 then
    cc.chefe_ligou_dia = c.dia
    r.ligar_chefe = true
  end
  processarEventos(c)
  return r
end

-- Calculadora (operações simples, sem eval).
function M.calcular(a, op, b2)
  if op == '+' then return a + b2 elseif op == '-' then return a - b2
  elseif op == 'x' then return a * b2 elseif op == '/' then return b2 ~= 0 and a / b2 or 0 end
  return b2
end

return M
