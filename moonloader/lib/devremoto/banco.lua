-- devremoto/banco.lua - Ipê Bank: conta, níveis, cartão de crédito, empréstimo, score, caixinhas e investimentos.
-- Lógica pura. "Carteira" = dinheiro do GTA (o script do jogo mexe nela). "Conta" = saldo no banco.
-- O script do jogo transfere entre conta e carteira com c._carteira_delta (positivo = entra na carteira).

local C = require 'devremoto.carreira'
local Email = require 'devremoto.email'
local U = C.util

local B = {}

------------------------------------------------------------------------
-- Tabelas
------------------------------------------------------------------------
B.niveis = {
  { id = 'basica',   nome = 'Básica',   patrimonio = 0,       limite = 500,    cashback = 0.000, rende_conta = 0.0002, desconto = 0.00 },
  { id = 'gold',     nome = 'Gold',     patrimonio = 15000,   limite = 3000,   cashback = 0.005, rende_conta = 0.0003, desconto = 0.05 },
  { id = 'platinum', nome = 'Platinum', patrimonio = 75000,   limite = 12000,  cashback = 0.010, rende_conta = 0.0004, desconto = 0.10 },
  { id = 'black',    nome = 'Black',    patrimonio = 300000,  limite = 40000,  cashback = 0.015, rende_conta = 0.0005, desconto = 0.20 },
  { id = 'infinite', nome = 'Infinite', patrimonio = 1500000, limite = 150000, cashback = 0.020, rende_conta = 0.0006, desconto = 0.35 },
}
local NIVEL = {}
for i, n in ipairs(B.niveis) do NIVEL[n.id] = i end

B.renda_fixa = {
  { id = 'poupanca', nome = 'Poupança',           taxa = 0.0004, carencia = 0, nivel = 'basica',
    desc = 'Rende pouco, mas é segura e sem prazo.' },
  { id = 'cdb',      nome = 'CDB Liquidez Diária', taxa = 0.0008, carencia = 0, nivel = 'basica',
    desc = 'Rende mais que a poupança e você resgata quando quiser.' },
  { id = 'tesouro',  nome = 'Tesouro Prefixado',   taxa = 0.0012, carencia = 5, nivel = 'gold',
    desc = 'Rende bem, mas se resgatar antes de 5 dias perde o rendimento.' },
  { id = 'fundo',    nome = 'Fundo Black Premium', taxa = 0.0018, carencia = 3, nivel = 'black',
    desc = 'Exclusivo Black+. Rende muito, com pequenas oscilações.', vol = 0.004 },
}

-- Ações e cripto fictícias. vol/drift são diários (convertidos para hora no tick).
B.ativos = {
  { id = 'CAPV3', nome = 'Capivara Labs',  tipo = 'acao',   preco = 32.50,  vol = 0.030, drift = 0.0008, nivel = 'gold' },
  { id = 'BOTO3', nome = 'Boto Bank',      tipo = 'acao',   preco = 18.20,  vol = 0.022, drift = 0.0006, nivel = 'gold' },
  { id = 'CAJU3', nome = 'Caju Pay',       tipo = 'acao',   preco = 11.80,  vol = 0.040, drift = 0.0010, nivel = 'gold' },
  { id = 'SABI3', nome = 'Sabiá Games',    tipo = 'acao',   preco = 47.00,  vol = 0.050, drift = 0.0009, nivel = 'gold' },
  { id = 'MAND3', nome = 'Mandacaru Cloud',tipo = 'acao',   preco = 64.10,  vol = 0.028, drift = 0.0007, nivel = 'gold' },
  { id = 'CAPI',  nome = 'CapiCoin',       tipo = 'cripto', preco = 950.0,  vol = 0.100, drift = 0.0015, nivel = 'platinum' },
  { id = 'DEVC',  nome = 'DevCoin',        tipo = 'cripto', preco = 120.0,  vol = 0.140, drift = 0.0010, nivel = 'platinum' },
}
local ATIVO = {}
for _, a in ipairs(B.ativos) do ATIVO[a.id] = a end
B.ATIVO = ATIVO

B.caixinhas_modelo = { 'Reserva de emergência', 'Casa própria', 'Carro novo', 'Viagem', 'Setup dos sonhos', 'Fazenda' }
B.caixinha_taxa = 0.0008

B.fatura_ciclo_dias = 7
B.fatura_prazo_dias = 3
B.juros_rotativo = 0.12
B.emprestimo_parcelas = 10
B.historico_precos = 48
B.chance_noticia_dia = 0.35

------------------------------------------------------------------------
-- Estado
------------------------------------------------------------------------
function B.novoEstado()
  local mercado = {}
  for _, a in ipairs(B.ativos) do mercado[a.id] = { preco = a.preco, hist = { a.preco }, abertura = a.preco } end
  return {
    saldo = 0,
    nivel = 'basica',
    score = 500,
    salario_na_conta = true,
    usar_credito = false,
    debito_automatico = true,
    ocultar_saldo = false,
    cartao = { aberta = 0, fechada = 0, vence = 0, fecha = 0, atraso = 0, compras = {} },
    emprestimo = nil,
    renda_fixa = {},     -- { {id, produto, valor, desde_dia} }
    carteira_rv = {},    -- [ticker] = { qtd, custo }
    mercado = mercado,
    caixinhas = {},      -- { {nome, valor, meta} }
    parcelamentos = {},  -- { {desc, parcela, restantes, total, n} } compras parceladas no cartão
    noticias = {},
    extrato = {},
    proximo_id = 0,
  }
end

local function b(c) return c.banco end

function B.extrato(c, valor, desc, cat)
  table.insert(b(c).extrato, 1, { dia = c.dia, valor = math.floor(valor * 100 + 0.5) / 100, desc = desc, cat = cat or 'conta' })
  while #b(c).extrato > 60 do table.remove(b(c).extrato) end
end

function B.nivelDef(c) return B.niveis[NIVEL[b(c).nivel] or 1] end
function B.indiceNivel(id) return NIVEL[id] or 1 end
function B.liberado(c, nivelMin) return NIVEL[b(c).nivel] >= (NIVEL[nivelMin] or 1) end

------------------------------------------------------------------------
-- Patrimônio e nível
------------------------------------------------------------------------
function B.valorRendaFixa(c)
  local t = 0
  for _, p in ipairs(b(c).renda_fixa) do t = t + p.valor end
  return t
end

function B.valorRV(c, tipo)
  local t = 0
  for tk, pos in pairs(b(c).carteira_rv) do
    if not tipo or ATIVO[tk].tipo == tipo then t = t + pos.qtd * b(c).mercado[tk].preco end
  end
  return t
end

function B.valorCaixinhas(c)
  local t = 0
  for _, cx in ipairs(b(c).caixinhas) do t = t + cx.valor end
  return t
end

function B.dividas(c)
  local cb = b(c)
  local d = cb.cartao.aberta + cb.cartao.fechada + B.parcelasFuturas(c)
  if cb.emprestimo then d = d + cb.emprestimo.restante end
  return d
end

function B.patrimonio(c, carteira)
  return b(c).saldo + B.valorRendaFixa(c) + B.valorRV(c) + B.valorCaixinhas(c) + (carteira or 0) - B.dividas(c)
end

-- Atualiza o nível (sobe ao bater o patrimônio; só cai abaixo de 60% do piso). Retorna mensagem se mudou.
function B.atualizarNivel(c, carteira)
  local cb = b(c)
  local pat = B.patrimonio(c, carteira)
  local atual = NIVEL[cb.nivel]
  local novo = atual
  for i, n in ipairs(B.niveis) do
    if pat >= n.patrimonio and i > novo then novo = i end
  end
  -- o nível conquistado nunca é perdido (conta e cartão não são rebaixados quando o saldo baixa)
  if novo ~= atual then
    cb.nivel = B.niveis[novo].id
    local n = B.niveis[novo]
    local txt
    if novo > atual then
      txt = string.format('Parabéns! Sua conta agora é %s. Limite de até $%s, cashback de %.1f%% e novos investimentos.',
        n.nome, U.dinheiro(B.limiteCartao(c)), n.cashback * 100)
    else
      txt = string.format('Sua conta voltou para %s porque o patrimônio caiu.', n.nome)
    end
    Email.enviar(c, { de = 'conta@ipebank.com.br', tipo = 'info', assunto = 'Ipê Bank: conta ' .. n.nome, corpo = txt })
    C.historico(c, 'Conta Ipê Bank: ' .. n.nome)
    return txt, novo > atual
  end
end

function B.proximoNivel(c, carteira)
  local i = NIVEL[b(c).nivel]
  local prox = B.niveis[i + 1]
  if not prox then return nil, 1 end
  local pat = B.patrimonio(c, carteira)
  return prox, U.clamp(pat / prox.patrimonio, 0, 1)
end

------------------------------------------------------------------------
-- Conta corrente
------------------------------------------------------------------------
-- carteira -> conta
function B.depositar(c, valor, carteira)
  valor = math.floor(valor)
  if valor <= 0 then return false, 'Valor inválido.' end
  if valor > carteira then return false, 'Você não tem esse dinheiro na mão.' end
  b(c).saldo = b(c).saldo + valor
  c._carteira_delta = (c._carteira_delta or 0) - valor
  B.extrato(c, valor, 'Depósito', 'conta')
  return true, string.format('Depositado $%s na conta.', U.dinheiro(valor))
end

-- conta -> carteira
function B.sacar(c, valor)
  valor = math.floor(valor)
  local cb = b(c)
  if valor <= 0 then return false, 'Valor inválido.' end
  if valor > cb.saldo then return false, 'Saldo insuficiente na conta.' end
  cb.saldo = cb.saldo - valor
  c._carteira_delta = (c._carteira_delta or 0) + valor
  B.extrato(c, -valor, 'Saque', 'conta')
  return true, string.format('Sacado $%s para a carteira.', U.dinheiro(valor))
end

function B.pegarDeltaCarteira(c)
  local v = c._carteira_delta or 0
  c._carteira_delta = 0
  return v
end

------------------------------------------------------------------------
-- Cartão de crédito
------------------------------------------------------------------------
function B.limiteCartao(c)
  local n = B.nivelDef(c)
  local fator = 0.5 + b(c).score / 1000   -- score 0..1000 -> 0.5x..1.5x
  return math.floor(n.limite * fator / 50) * 50
end

function B.parcelasFuturas(c)
  local t = 0
  for _, pl in ipairs(b(c).parcelamentos or {}) do t = t + pl.parcela * pl.restantes end
  return t
end

function B.limiteDisponivel(c)
  local cb = b(c)
  return math.max(0, B.limiteCartao(c) - cb.cartao.aberta - cb.cartao.fechada - B.parcelasFuturas(c))
end

-- Compra no crédito em n parcelas (n = 1: à vista). A 1ª parcela entra na fatura agora; as outras,
-- uma por dia de jogo (1 dia = 1 mês). O limite total fica reservado.
function B.compraParcelada(c, total, n, desc)
  local cb = b(c)
  total = math.floor(total + 0.5)
  n = math.max(1, math.floor(n or 1))
  if B.limiteDisponivel(c) < total then
    return false, string.format('Limite insuficiente no cartão (disponível $%s).', U.dinheiro(B.limiteDisponivel(c)))
  end
  if n == 1 then return B.pagar(c, total, desc, 0, 'credito') end
  local parcela = math.floor(total / n * 100 + 0.5) / 100
  cb.cartao.aberta = cb.cartao.aberta + parcela
  if cb.cartao.fecha == 0 then cb.cartao.fecha = c.dia + B.fatura_ciclo_dias end
  table.insert(cb.cartao.compras, 1, { dia = c.dia, valor = parcela, desc = string.format('%s (1/%d)', desc, n) })
  while #cb.cartao.compras > 30 do table.remove(cb.cartao.compras) end
  table.insert(cb.parcelamentos, { desc = desc, parcela = parcela, restantes = n - 1, total = total, n = n })
  local cash = total * B.nivelDef(c).cashback
  if cash >= 0.01 then
    cb.saldo = cb.saldo + cash
    B.extrato(c, cash, 'Cashback: ' .. desc, 'entrada')
  end
  return true, string.format('Parcelado em %dx de $%s no cartão.', n, U.dinheiro(parcela))
end

-- Paga uma compra. meio: 'credito' | 'debito'. Débito usa a conta e depois a carteira.
-- Retorna ok, mensagem. Para débito com carteira, usa c._carteira_delta.
function B.pagar(c, valor, desc, carteira, meio)
  local cb = b(c)
  valor = math.floor(valor + 0.5)
  if valor <= 0 then return true, '' end
  meio = meio or (cb.usar_credito and 'credito' or 'debito')
  if meio == 'credito' then
    if B.limiteDisponivel(c) < valor then
      return B.pagar(c, valor, desc, carteira, 'debito')
    end
    cb.cartao.aberta = cb.cartao.aberta + valor
    table.insert(cb.cartao.compras, 1, { dia = c.dia, valor = valor, desc = desc })
    while #cb.cartao.compras > 30 do table.remove(cb.cartao.compras) end
    if cb.cartao.fecha == 0 then cb.cartao.fecha = c.dia + B.fatura_ciclo_dias end
    local cash = valor * B.nivelDef(c).cashback
    if cash >= 0.01 then
      cb.saldo = cb.saldo + cash
      B.extrato(c, cash, 'Cashback: ' .. desc, 'entrada')
    end
    return true, 'Pago no crédito.'
  end
  local daConta = math.min(cb.saldo, valor)
  local daCarteira = valor - daConta
  if daCarteira > (carteira or 0) then return false, 'Saldo insuficiente.' end
  cb.saldo = cb.saldo - daConta
  if daConta > 0 then B.extrato(c, -daConta, desc, 'compra') end
  if daCarteira > 0 then c._carteira_delta = (c._carteira_delta or 0) - daCarteira end
  return true, 'Pago no débito.'
end

function B.saldoDisponivel(c, carteira) return b(c).saldo + (carteira or 0) end

function B.pagarFatura(c, valor)
  local cb = b(c)
  local devido = cb.cartao.fechada + cb.cartao.aberta
  valor = math.min(math.floor(valor), devido)
  if valor <= 0 then return false, 'Nada a pagar.' end
  if valor > cb.saldo then return false, 'Saldo insuficiente na conta.' end
  cb.saldo = cb.saldo - valor
  local doFechado = math.min(valor, cb.cartao.fechada)
  cb.cartao.fechada = cb.cartao.fechada - doFechado
  cb.cartao.aberta = cb.cartao.aberta - (valor - doFechado)
  B.extrato(c, -valor, 'Pagamento de fatura', 'cartao')
  if cb.cartao.fechada <= 0 and cb.cartao.vence > 0 then
    cb.cartao.vence = 0
    if cb.cartao.atraso == 0 then cb.score = math.min(1000, cb.score + 15) end
    cb.cartao.atraso = 0
  end
  return true, string.format('Fatura paga: $%s.', U.dinheiro(valor))
end

------------------------------------------------------------------------
-- Empréstimo
------------------------------------------------------------------------
function B.taxaEmprestimo(c)
  return U.clamp(0.30 - b(c).score / 1000 * 0.25, 0.05, 0.30)  -- score 1000 -> 5%, score 0 -> 30%
end

function B.limiteEmprestimo(c)
  return math.floor(B.limiteCartao(c) * 2.5 / 100) * 100
end

function B.contratarEmprestimo(c, valor)
  local cb = b(c)
  if cb.emprestimo then return false, 'Você já tem um empréstimo ativo.' end
  valor = math.floor(valor)
  if valor <= 0 or valor > B.limiteEmprestimo(c) then return false, 'Valor fora do limite.' end
  local taxa = B.taxaEmprestimo(c)
  local total = math.floor(valor * (1 + taxa))
  cb.emprestimo = { valor = valor, total = total, restante = total, parcela = math.ceil(total / B.emprestimo_parcelas),
    pagas = 0, atrasadas = 0 }
  cb.saldo = cb.saldo + valor
  B.extrato(c, valor, 'Empréstimo contratado', 'entrada')
  return true, string.format('Empréstimo de $%s aprovado. Você vai pagar %d parcelas mensais de $%s (juros %d%%).',
    U.dinheiro(valor), B.emprestimo_parcelas, U.dinheiro(cb.emprestimo.parcela), math.floor(taxa * 100 + 0.5))
end

function B.quitarEmprestimo(c)
  local cb = b(c)
  local e = cb.emprestimo
  if not e then return false, 'Sem empréstimo.' end
  local desconto = math.floor(e.restante * 0.05)
  local valor = e.restante - desconto
  if cb.saldo < valor then return false, 'Saldo insuficiente para quitar.' end
  cb.saldo = cb.saldo - valor
  cb.emprestimo = nil
  cb.score = math.min(1000, cb.score + 30)
  B.extrato(c, -valor, 'Quitação de empréstimo', 'emprestimo')
  return true, string.format('Empréstimo quitado com desconto de $%s.', U.dinheiro(desconto))
end

------------------------------------------------------------------------
-- Renda fixa
------------------------------------------------------------------------
local function produtoRF(id)
  for _, p in ipairs(B.renda_fixa) do if p.id == id then return p end end
end
B.produtoRF = produtoRF

function B.aplicarRF(c, id, valor)
  local cb = b(c)
  local p = produtoRF(id)
  if not p then return false, 'Produto inválido.' end
  if not B.liberado(c, p.nivel) then return false, 'Disponível a partir da conta ' .. B.niveis[NIVEL[p.nivel]].nome .. '.' end
  valor = math.floor(valor)
  if valor <= 0 or valor > cb.saldo then return false, 'Saldo insuficiente na conta.' end
  cb.saldo = cb.saldo - valor
  cb.proximo_id = cb.proximo_id + 1
  table.insert(cb.renda_fixa, { id = cb.proximo_id, produto = id, valor = valor, aplicado = valor, desde_dia = c.dia })
  B.extrato(c, -valor, 'Aplicação: ' .. p.nome, 'invest')
  return true, string.format('Aplicado $%s em %s.', U.dinheiro(valor), p.nome)
end

function B.resgatarRF(c, posId)
  local cb = b(c)
  for i, pos in ipairs(cb.renda_fixa) do
    if pos.id == posId then
      local p = produtoRF(pos.produto)
      local valor = pos.valor
      local txt = ''
      if c.dia - pos.desde_dia < p.carencia then
        valor = math.min(valor, pos.aplicado)
        txt = ' (resgate antes da carência: sem rendimento)'
      end
      table.remove(cb.renda_fixa, i)
      cb.saldo = cb.saldo + valor
      B.extrato(c, valor, 'Resgate: ' .. p.nome, 'invest')
      return true, string.format('Resgatado $%s%s.', U.dinheiro(valor), txt)
    end
  end
  return false, 'Aplicação não encontrada.'
end

------------------------------------------------------------------------
-- Renda variável
------------------------------------------------------------------------
local function normal(rng)
  local u1 = math.max(1e-9, rng())
  local u2 = rng()
  return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

function B.comprarRV(c, tk, valor)
  local cb = b(c)
  local a = ATIVO[tk]
  if not a then return false, 'Ativo inválido.' end
  if not B.liberado(c, a.nivel) then return false, 'Disponível a partir da conta ' .. B.niveis[NIVEL[a.nivel]].nome .. '.' end
  valor = math.floor(valor)
  if valor <= 0 or valor > cb.saldo then return false, 'Saldo insuficiente na conta.' end
  local preco = cb.mercado[tk].preco
  local qtd = valor / preco
  cb.saldo = cb.saldo - valor
  local pos = cb.carteira_rv[tk] or { qtd = 0, custo = 0 }
  pos.qtd = pos.qtd + qtd
  pos.custo = pos.custo + valor
  cb.carteira_rv[tk] = pos
  B.extrato(c, -valor, 'Compra ' .. tk, 'invest')
  return true, string.format('Comprou $%s em %s (%.4f a $%.2f).', U.dinheiro(valor), tk, qtd, preco)
end

-- fracao 0..1 da posição
function B.venderRV(c, tk, fracao)
  local cb = b(c)
  local pos = cb.carteira_rv[tk]
  if not pos or pos.qtd <= 0 then return false, 'Você não tem ' .. tk .. '.' end
  fracao = U.clamp(fracao, 0, 1)
  local qtd = pos.qtd * fracao
  local valor = qtd * cb.mercado[tk].preco
  local custo = pos.custo * fracao
  pos.qtd = pos.qtd - qtd
  pos.custo = pos.custo - custo
  if pos.qtd < 1e-6 then cb.carteira_rv[tk] = nil end
  cb.saldo = cb.saldo + valor
  local lucro = valor - custo
  B.extrato(c, valor, string.format('Venda %s (%s$%s)', tk, lucro >= 0 and '+' or '-', U.dinheiro(math.abs(lucro))), 'invest')
  return true, string.format('Vendeu %s por $%s. %s de $%s.', tk, U.dinheiro(valor), lucro >= 0 and 'Lucro' or 'Prejuízo',
    U.dinheiro(math.abs(lucro))), lucro
end

function B.variacaoDia(c, tk)
  local m = b(c).mercado[tk]
  return (m.preco - m.abertura) / m.abertura
end

local NOTICIAS_BOAS = { '%s anuncia lucro recorde', '%s fecha contrato bilionário', '%s é eleita melhor empresa para trabalhar',
  'Investidores apostam alto em %s' }
local NOTICIAS_RUINS = { '%s anuncia layoff em massa', 'Vazamento de dados atinge %s', '%s decepciona no trimestre',
  'Fundador da %s deixa a empresa' }

-- Chamado a cada hora de jogo.
function B.tickHora(c, rng)
  rng = rng or math.random
  local cb = b(c)
  for _, a in ipairs(B.ativos) do
    local m = cb.mercado[a.id]
    local volH = a.vol / math.sqrt(24)
    local ret = a.drift / 24 + volH * normal(rng)
    m.preco = math.max(0.01, m.preco * (1 + ret))
    table.insert(m.hist, m.preco)
    while #m.hist > B.historico_precos do table.remove(m.hist, 1) end
  end
  -- fundo Black oscila um pouco por hora
  for _, pos in ipairs(cb.renda_fixa) do
    local p = produtoRF(pos.produto)
    if p.vol then pos.valor = pos.valor * (1 + p.vol / math.sqrt(24) * normal(rng) * 0.3) end
  end
end

-- Chamado na virada do dia. Retorna lista de eventos (textos).
function B.novoDia(c, rng)
  rng = rng or math.random
  local cb = b(c)
  local eventos = {}
  -- rendimentos (mensais)
  local rendeu = 0
  local mensal = C.diaDeConta(c)
  local K = C.dados.dias_por_mes                      -- rendimento mensal = taxa diária x dias do mês
  local taxaConta = B.nivelDef(c).rende_conta * K
  if mensal and cb.saldo > 0 then
    local r = cb.saldo * taxaConta
    cb.saldo = cb.saldo + r
    rendeu = rendeu + r
  end
  for _, pos in ipairs(mensal and cb.renda_fixa or {}) do
    local r = pos.valor * produtoRF(pos.produto).taxa * K
    pos.valor = pos.valor + r
    rendeu = rendeu + r
  end
  for _, cx in ipairs(mensal and cb.caixinhas or {}) do
    local r = cx.valor * B.caixinha_taxa * K
    cx.valor = cx.valor + r
    rendeu = rendeu + r
  end
  if rendeu >= 0.01 then B.extrato(c, rendeu, 'Rendimentos do mês', 'entrada') end
  -- abertura do mercado
  for _, a in ipairs(B.ativos) do cb.mercado[a.id].abertura = cb.mercado[a.id].preco end
  -- notícia
  if rng() < B.chance_noticia_dia then
    local a = B.ativos[U.sortearInt(rng, 1, #B.ativos)]
    local boa = rng() < 0.5
    local mag = 0.06 + rng() * 0.14
    local m = cb.mercado[a.id]
    m.preco = m.preco * (boa and (1 + mag) or (1 - mag))
    local modelo = U.sortearItem(rng, boa and NOTICIAS_BOAS or NOTICIAS_RUINS)
    local titulo = string.format(modelo, a.nome)
    table.insert(cb.noticias, 1, { dia = c.dia, texto = string.format('%s: %s%d%%', titulo, boa and '+' or '-', math.floor(mag * 100)),
      tk = a.id, boa = boa })
    while #cb.noticias > 10 do table.remove(cb.noticias) end
    eventos[#eventos + 1] = string.format('Mercado: %s (%s %s%d%%)', titulo, a.id, boa and '+' or '-', math.floor(mag * 100))
  end
  -- parcelas do dia entram na fatura
  for i = #cb.parcelamentos, 1, -1 do
    local pl = cb.parcelamentos[i]
    if mensal then
      if pl.restantes > 0 then
        cb.cartao.aberta = cb.cartao.aberta + pl.parcela
        pl.restantes = pl.restantes - 1
        table.insert(cb.cartao.compras, 1, { dia = c.dia, valor = pl.parcela,
          desc = string.format('%s (%d/%d)', pl.desc, pl.n - pl.restantes, pl.n) })
        while #cb.cartao.compras > 30 do table.remove(cb.cartao.compras) end
        if cb.cartao.fecha == 0 then cb.cartao.fecha = c.dia + B.fatura_ciclo_dias end
      end
      if pl.restantes <= 0 then table.remove(cb.parcelamentos, i) end
    end
  end
  -- fatura: fecha / vence
  local ct = cb.cartao
  if ct.fecha > 0 and c.dia >= ct.fecha then
    ct.fechada = ct.fechada + ct.aberta
    ct.aberta = 0
    ct.fecha = c.dia + B.fatura_ciclo_dias
    if ct.fechada > 0 and ct.vence == 0 then
      ct.vence = c.dia + B.fatura_prazo_dias
      Email.enviar(c, { de = 'cartao@ipebank.com.br', tipo = 'info', assunto = 'Sua fatura fechou',
        corpo = string.format('Fatura de $%s. Vencimento: dia %d.', U.dinheiro(ct.fechada), ct.vence) })
    end
  end
  if ct.vence > 0 and c.dia >= ct.vence and ct.fechada > 0 then
    if cb.debito_automatico and cb.saldo >= ct.fechada then
      B.pagarFatura(c, ct.fechada)
      eventos[#eventos + 1] = 'Fatura paga no débito automático.'
    else
      local juros = ct.fechada * B.juros_rotativo
      ct.fechada = ct.fechada + juros
      ct.atraso = ct.atraso + 1
      ct.vence = c.dia + B.fatura_prazo_dias
      cb.score = math.max(0, cb.score - 80)
      B.extrato(c, -juros, 'Juros do rotativo', 'cartao')
      eventos[#eventos + 1] = string.format('Fatura atrasada! Juros de $%s e score caiu.', U.dinheiro(juros))
    end
  end
  -- empréstimo: parcela mensal
  local e = cb.emprestimo
  if e and mensal then
    local parcela = math.min(e.parcela, e.restante)
    if cb.saldo >= parcela then
      cb.saldo = cb.saldo - parcela
      e.restante = e.restante - parcela
      e.pagas = e.pagas + 1
      cb.score = math.min(1000, cb.score + 5)
      B.extrato(c, -parcela, string.format('Parcela %d do empréstimo', e.pagas), 'emprestimo')
      if e.restante <= 0 then
        cb.emprestimo = nil
        eventos[#eventos + 1] = 'Empréstimo quitado!'
      end
    else
      local multa = math.floor(parcela * 0.02 + 0.5)
      e.restante = e.restante + multa
      e.atrasadas = e.atrasadas + 1
      cb.score = math.max(0, cb.score - 30)
      eventos[#eventos + 1] = 'Parcela do empréstimo atrasada (saldo insuficiente). Score caiu.'
    end
  end
  -- score sobe todo mês de quem está em dia: sem atraso (+10), saldo na conta (+8 acima de 10 mil, +15 acima de 100 mil) e renda (+5)
  if mensal then
    local ganho = 0
    local emDia = ct.atraso == 0 and (not cb.emprestimo or cb.emprestimo.atrasadas == 0)
    if emDia then ganho = ganho + 10 end
    if cb.saldo >= 100000 then ganho = ganho + 15 elseif cb.saldo >= 10000 then ganho = ganho + 8 end
    if c.emprego then ganho = ganho + 5 end
    if emDia and ganho > 0 then cb.score = math.min(1000, cb.score + ganho) end
  end
  return eventos
end

------------------------------------------------------------------------
-- Caixinhas
------------------------------------------------------------------------
function B.criarCaixinha(c, nome, meta)
  local cb = b(c)
  if #cb.caixinhas >= 6 then return false, 'Máximo de 6 caixinhas.' end
  for _, cx in ipairs(cb.caixinhas) do if cx.nome == nome then return false, 'Já existe essa caixinha.' end end
  table.insert(cb.caixinhas, { nome = nome, valor = 0, meta = meta or 0 })
  return true, 'Caixinha "' .. nome .. '" criada.'
end

function B.moverCaixinha(c, idx, valor)
  local cb = b(c)
  local cx = cb.caixinhas[idx]
  if not cx then return false, 'Caixinha inválida.' end
  valor = math.floor(valor)
  if valor > 0 then
    if valor > cb.saldo then return false, 'Saldo insuficiente.' end
    cb.saldo, cx.valor = cb.saldo - valor, cx.valor + valor
    B.extrato(c, -valor, 'Guardado: ' .. cx.nome, 'invest')
    return true, string.format('Guardou $%s em %s.', U.dinheiro(valor), cx.nome)
  elseif valor < 0 then
    valor = math.min(-valor, math.floor(cx.valor))
    cb.saldo, cx.valor = cb.saldo + valor, cx.valor - valor
    B.extrato(c, valor, 'Resgatado: ' .. cx.nome, 'invest')
    return true, string.format('Resgatou $%s de %s.', U.dinheiro(valor), cx.nome)
  end
  return false, 'Valor inválido.'
end

function B.removerCaixinha(c, idx)
  local cb = b(c)
  local cx = cb.caixinhas[idx]
  if not cx then return false, '' end
  cb.saldo = cb.saldo + cx.valor
  if cx.valor > 0 then B.extrato(c, cx.valor, 'Caixinha encerrada: ' .. cx.nome, 'invest') end
  table.remove(cb.caixinhas, idx)
  return true, 'Caixinha encerrada.'
end

function B.garantir(c)
  if type(c.banco) ~= 'table' then c.banco = B.novoEstado() end
  U.preencher(c.banco, B.novoEstado())
  for _, a in ipairs(B.ativos) do
    if not c.banco.mercado[a.id] then c.banco.mercado[a.id] = { preco = a.preco, hist = { a.preco }, abertura = a.preco } end
  end
end

return B
