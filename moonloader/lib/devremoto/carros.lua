-- devremoto/carros.lua - Garagem: compra (Pix, crédito, financiamento), seguro, depreciação, revenda e perda total.
-- Lógica pura. O script do jogo cuida de criar/remover os veículos e de salvar posição.
-- Tempo: 1 dia de jogo = 1 mês. Parcelas e seguro são cobrados da conta (Ipê Bank) a cada dia.
--
-- Carro da garagem: { id, tipo (id do catálogo), modelo, nome, placa, cor1, cor2, preco, comprado (dia), km, estado (0-100),
--                     combustivel (0-100), seguro (bool), financ = { parcela, restantes, atrasos } | nil,
--                     pos = { x, y, z, h, interior } | nil, perdido = bool }

local C = require 'devremoto.carreira'
local B = require 'devremoto.banco'
local Email = require 'devremoto.email'
local K = require 'devremoto.carros_catalogo'
local Doc = require 'devremoto.documentos'
local U = C.util

local M = { catalogo = K }

local POR_ID = {}
for _, car in ipairs(K.carros) do POR_ID[car.id] = car end
M.POR_ID = POR_ID

M.max_carros = 6
M.ATRASOS_MAX = 3                -- parcelas (meses) seguidas em atraso até o banco retomar o carro
M.entrada_minima = 0.20
M.parcelas_opcoes = { 12, 24, 36, 48, 60 }
M.seguro_taxa = 0.005            -- do preço, por mês (dia de jogo)
M.indenizacao = 0.90             -- do valor atual, com seguro
M.revenda = 0.88                 -- do valor atual, pago pela concessionária

function M.novoEstado() return { lista = {}, proximo = 0 } end

function M.garantir(c)
  if type(c.garagem) ~= 'table' then c.garagem = M.novoEstado() end
  U.preencher(c.garagem, M.novoEstado())
  -- o Creta foi trocado do modelo Stratum (561) para o Blista Compact (496): leva os carros já comprados
  for _, car in ipairs(c.garagem.lista) do
    if car.tipo == 'stratum' and car.nome == 'Hyundai Creta' then
      car.tipo, car.modelo = 'blistac', 496
    end
  end
end

local function g(c) return c.garagem end

------------------------------------------------------------------------
-- Consulta
------------------------------------------------------------------------
function M.carrosDaLoja(loja)
  local r = {}
  for _, car in ipairs(K.carros) do
    for _, l in ipairs(car.conc) do
      if l == loja then r[#r + 1] = car break end
    end
  end
  return r
end

-- Concessionária cuja zona contém (x, y); nil se nenhuma.
function M.lojaPerto(x, y)
  for id, l in pairs(K.concessionarias) do
    if (x - l.x) ^ 2 + (y - l.y) ^ 2 <= l.raio ^ 2 then return id, l end
  end
end

function M.placaNova(rng)
  rng = rng or math.random
  local L = 'ABCDEFGHJKLMNPRSTUVWXYZ'
  local function letra() local k = U.sortearInt(rng, 1, #L) return L:sub(k, k) end
  return string.format('%s%s%s%d%s%d%d', letra(), letra(), letra(), U.sortearInt(rng, 0, 9), letra(),
    U.sortearInt(rng, 0, 9), U.sortearInt(rng, 0, 9))
end

function M.mesesDeUso(c, car) return math.max(0, math.floor((c.dia - car.comprado) / C.dados.dias_por_mes)) end

-- Valor de mercado hoje: deprecia 1,2% ao mês (piso 35%) e pelo estado do carro.
function M.valorAtual(c, car)
  local dep = math.max(0.35, 1 - 0.012 * M.mesesDeUso(c, car))
  return math.floor(car.preco * dep * (0.6 + 0.4 * (car.estado or 100) / 100))
end

function M.saldoDevedor(car)
  if not car.financ then return 0 end
  return math.ceil(car.financ.parcela * car.financ.restantes)
end

function M.taxaMensal(c)
  return 0.015 + (1000 - c.banco.score) / 1000 * 0.02    -- 1,5% (score 1000) a 3,5% (score 0) ao mês
end

-- Simula o financiamento: retorna parcela e total pago.
function M.simularFinanciamento(c, preco, entrada, n)
  local fin = preco - entrada
  local tm = M.taxaMensal(c)
  local parcela = fin * tm / (1 - (1 + tm) ^ -n)       -- tabela Price
  return math.ceil(parcela), math.ceil(parcela * n) + entrada, tm
end

function M.achar(c, id)
  for _, car in ipairs(g(c).lista) do if car.id == id then return car end end
end

function M.ativos(c)
  local r = {}
  for _, car in ipairs(g(c).lista) do if not car.perdido then r[#r + 1] = car end end
  return r
end

------------------------------------------------------------------------
-- Compra
------------------------------------------------------------------------
-- pagamento: 'pix' | 'credito' | 'financiado'. opcoes = { entrada = $, parcelas = n, seguro = bool }
-- Retorna ok, mensagem, carro. A posição de entrega é definida pelo script do jogo (car.pos).
function M.comprar(c, tipoId, loja, pagamento, opcoes, carteira, rng)
  rng = rng or math.random
  opcoes = opcoes or {}
  local def = POR_ID[tipoId]
  if not def then return false, 'Carro inválido.' end
  if #M.ativos(c) >= M.max_carros then return false, string.format('Sua garagem comporta %d carros. Venda um antes.', M.max_carros) end
  local desc = 'Concessionária: ' .. def.nome
  local financ
  if pagamento == 'pix' then
    if B.saldoDisponivel(c, carteira) < def.preco then return false, 'Saldo insuficiente para pagar à vista.' end
    local ok, msg = B.pagar(c, def.preco, desc, carteira, 'debito')
    if not ok then return false, msg end
  elseif pagamento == 'credito' then
    if B.limiteDisponivel(c) < def.preco then
      return false, string.format('Limite do cartão insuficiente (disponível $%s).', U.dinheiro(B.limiteDisponivel(c)))
    end
    local ok, msg = B.compraParcelada(c, def.preco, math.min(12, opcoes.parcelas or 1), desc)
    if not ok then return false, msg end
  elseif pagamento == 'financiado' then
    local entrada = math.floor(opcoes.entrada or def.preco * M.entrada_minima)
    if entrada < def.preco * M.entrada_minima - 1 then
      return false, string.format('Entrada mínima: $%s (20%%).', U.dinheiro(math.ceil(def.preco * M.entrada_minima)))
    end
    local n = opcoes.parcelas or 36
    if B.saldoDisponivel(c, carteira) < entrada then return false, 'Saldo insuficiente para a entrada.' end
    local parcela = M.simularFinanciamento(c, def.preco, entrada, n)
    -- a renda mensal precisa comportar a parcela (a conta e o salário líquido contam)
    local renda = c.emprego and C.liquidoMensal(c.emprego) or 0
    local sobra = math.max(0, c.banco.saldo + (carteira or 0) - entrada)      -- o que resta depois da entrada
    if parcela > math.max(renda * 0.45, sobra * 0.25) then
      return false, string.format('Crédito negado: a parcela de $%s não cabe na sua renda. Aumente a entrada ou o prazo.',
        U.dinheiro(parcela))
    end
    local ok, msg = B.pagar(c, entrada, desc .. ' (entrada)', carteira, 'debito')
    if not ok then return false, msg end
    financ = { parcela = parcela, restantes = n, atrasos = 0 }
  else
    return false, 'Forma de pagamento inválida.'
  end
  local l = g(c)
  l.proximo = l.proximo + 1
  local carro = { id = l.proximo, tipo = def.id, modelo = def.modelo, nome = def.nome, placa = M.placaNova(rng),
    cor1 = opcoes.cor1 or K.cores[U.sortearInt(rng, 1, #K.cores)], cor2 = opcoes.cor1 or K.cores[U.sortearInt(rng, 1, #K.cores)],
    preco = def.preco, comprado = c.dia, km = 0, estado = 100, combustivel = 60, seguro = opcoes.seguro and true or false,
    financ = financ, pos = nil, perdido = false, loja = loja }
  Doc.carroNovo(c, carro)                                     -- sai emplacado, com IPVA e licenciamento em dia por 1 ano
  table.insert(l.lista, carro)
  C.historico(c, 'Comprou o ' .. def.nome .. ' (placa ' .. carro.placa .. ')')
  Email.enviar(c, { de = 'vendas@' .. (loja or 'concessionaria') .. '.com.br', tipo = 'info',
    assunto = 'Parabéns pelo seu ' .. def.nome .. '!',
    corpo = string.format('Seu %s, placa %s, está pronto.\nPagamento: %s.%s\nSeguro: %s.\n\nO IPVA e o licenciamento ficam por sua conta.',
      def.nome, carro.placa, pagamento == 'pix' and 'à vista' or pagamento == 'credito' and 'no cartão' or
      string.format('financiado em %dx de $%s', financ.restantes, U.dinheiro(financ.parcela)),
      '', carro.seguro and 'contratado' or 'não contratado') })
  return true, string.format('Parabéns! %s comprado. Placa %s.', def.nome, carro.placa), carro
end

------------------------------------------------------------------------
-- Compra online: retirada na loja (carro pronto na frente da loja) ou frete (caminhão cegonha, chega em 1 dia de jogo)
------------------------------------------------------------------------
M.FRETE = 450
M.PRAZO_FRETE = 1440            -- minutos de jogo (1 dia)

-- entrega = { modo = 'retirada' } | { modo = 'frete', dest = { x, y, z, h } }
-- Retorna ok, mensagem, carro.
function M.comprarOnline(c, tipoId, loja, pagamento, opcoes, carteira, entrega, rng)
  local def = POR_ID[tipoId]
  if not def then return false, 'Carro inválido.' end
  local lj = K.concessionarias[loja]
  local naLoja = false
  for _, l in ipairs(def.conc) do if l == loja then naLoja = true end end
  if not lj or not naLoja then return false, 'Este carro não é vendido por essa concessionária.' end
  entrega = entrega or { modo = 'retirada' }
  if def.soRetirada and entrega.modo ~= 'retirada' then return false, def.nome .. ' só pode ser retirado na loja.' end
  local frete = 0
  if entrega.modo == 'frete' then
    if type(entrega.dest) ~= 'table' or not entrega.dest.x then return false, 'Escolha onde o carro deve ser entregue.' end
    frete = M.FRETE
    local previa = pagamento == 'pix' and def.preco or pagamento == 'financiado' and math.floor((opcoes or {}).entrada or def.preco * M.entrada_minima) or 0
    if B.saldoDisponivel(c, carteira) < frete + previa then return false, 'Saldo insuficiente para o pagamento e o frete ($' .. U.dinheiro(frete) .. ').' end
  elseif entrega.modo ~= 'retirada' then
    return false, 'Forma de entrega inválida.'
  end
  local ok, msg, car = M.comprar(c, tipoId, loja, pagamento, opcoes, carteira, rng)
  if not ok then return false, msg end
  if frete > 0 then
    local okf, msgf = B.pagar(c, frete, 'Frete (cegonha): ' .. def.nome, carteira, 'debito')
    if not okf then   -- não deveria acontecer (saldo conferido); desfaz o pedido
      M.vender(c, car.id)
      return false, 'Não foi possível pagar o frete: ' .. tostring(msgf)
    end
    car.entrega = { modo = 'frete', estado = 'aguardando', chega = c.agora + M.PRAZO_FRETE, dest = U.copia(entrega.dest), loja = loja }
    car.pos = nil
    Email.enviar(c, { de = 'entregas@' .. loja .. '.com.br', tipo = 'info', assunto = 'Pedido confirmado: ' .. def.nome,
      corpo = string.format('Seu %s (placa %s) sai hoje de %s por caminhão cegonha e chega em 1 dia. Frete: $%s.' .. string.char(10)
        .. 'Quando o caminhão chegar, vá até ele e descarregue o carro.', def.nome, car.placa, lj.nome, U.dinheiro(frete)) })
    return true, string.format('%s comprado! Chega por frete em 1 dia (frete $%s).', def.nome, U.dinheiro(frete)), car
  end
  car.entrega = nil
  car.pos = { x = lj.x, y = lj.y, chao = true, h = 0.0, interior = 0 }       -- pronto na frente da loja (z é calculado ao criar)
  return true, string.format('%s comprado! Ele está pronto na frente da %s.', def.nome, lj.nome), car
end

-- Frete que chegou: o caminhão fica no destino à espera do jogador. Retorna lista de carros que chegaram agora.
function M.processarEntregas(c)
  local r = {}
  for _, car in ipairs(g(c).lista) do
    local e = car.entrega
    if e and e.estado == 'aguardando' and c.agora >= e.chega then
      e.estado = 'no_local'
      car.pos = { x = e.dest.x, y = e.dest.y, z = e.dest.z, h = e.dest.h or 0.0, interior = 0 }
      Email.enviar(c, { de = 'entregas@' .. (e.loja or 'concessionaria') .. '.com.br', tipo = 'info',
        assunto = 'Seu ' .. car.nome .. ' chegou!',
        corpo = 'O caminhão cegonha chegou ao endereço combinado. Vá até ele e descarregue o carro.' })
      r[#r + 1] = car
    end
  end
  return r
end

function M.descarregado(car) car.entrega = nil end

function M.descricaoEntrega(c, car)
  local e = car.entrega
  if not e then return nil end
  if e.estado == 'aguardando' then
    return string.format('Frete a caminho: chega em %d min de jogo', math.max(0, e.chega - c.agora))
  end
  return 'O caminhão chegou: descarregue o carro no endereço'
end

------------------------------------------------------------------------
-- Seguro, venda e perda
------------------------------------------------------------------------
-- Registra na garagem um carro que o jogador já tem (do jogo ou de mod). Sem financiamento; valor pelo catálogo
-- (se o modelo estiver nele) ou estimado. Cobra a taxa de emplacamento da carteira/conta.
M.taxa_emplacamento = 500
M.preco_padrao = 90000

function M.registrar(c, modelo, estado, cor1, cor2, pos, carteira, rng)
  if #M.ativos(c) >= M.max_carros then return false, string.format('Sua garagem comporta %d carros. Venda um antes.', M.max_carros) end
  for _, car in ipairs(g(c).lista) do
    if car.modelo == modelo and car.pos and pos and (car.pos.x - pos.x) ^ 2 + (car.pos.y - pos.y) ^ 2 < 4 then
      return false, 'Este carro já está registrado.'
    end
  end
  local def
  for _, d in ipairs(K.carros) do if d.modelo == modelo then def = d end end
  local ok, msg = B.pagar(c, M.taxa_emplacamento, 'Emplacamento (registro do veículo)', carteira, 'debito')
  if not ok then return false, 'Para registrar é preciso pagar o emplacamento de $' .. U.dinheiro(M.taxa_emplacamento) .. '. ' .. msg end
  local l = g(c)
  l.proximo = l.proximo + 1
  local carro = { id = l.proximo, tipo = def and def.id or ('modelo' .. modelo), modelo = modelo,
    nome = def and def.nome or ('Veículo ' .. modelo), placa = M.placaNova(rng), cor1 = cor1 or 0, cor2 = cor2 or 0,
    preco = def and def.preco or M.preco_padrao, comprado = c.dia, km = 0, estado = estado or 100, combustivel = 60,
    seguro = false, financ = nil, pos = pos, perdido = false, registrado = true }
  table.insert(l.lista, carro)
  Doc.garantirCarro(c, carro)                                 -- carro já em circulação: 3 meses (dias) para regularizar
  C.historico(c, 'Registrou o ' .. carro.nome .. ' (placa ' .. carro.placa .. ')')
  return true, string.format('%s registrado! Placa %s.%s', carro.nome, carro.placa,
    def and '' or ' O valor foi estimado em $' .. U.dinheiro(carro.preco) .. ' (modelo fora do catálogo).'), carro
end

-- Pintura: o jogador escolhe uma cor da paleta (K.paleta). Cobra a pintura do dia.
M.PINTURA = 1200
function M.pintar(c, id, cor, carteira)
  local car = M.achar(c, id)
  if not car or car.perdido then return false, 'Carro não encontrado.' end
  local ok = false
  for _, p in ipairs(K.paleta) do if p[1] == cor then ok = true end end
  if not ok then return false, 'Cor inválida.' end
  if car.cor1 == cor and car.cor2 == cor then return false, 'O carro já está nessa cor.' end
  local pago, msg = B.pagar(c, M.PINTURA, 'Pintura: ' .. car.nome, carteira, 'debito')
  if not pago then return false, msg end
  car.cor1, car.cor2 = cor, cor
  return true, 'Pintura concluída!', car
end

function M.alternarSeguro(c, id)
  local car = M.achar(c, id)
  if not car or car.perdido then return false, 'Carro não encontrado.' end
  car.seguro = not car.seguro
  return true, car.seguro and string.format('Seguro contratado: $%s por mês.', U.dinheiro(car.preco * M.seguro_taxa))
    or 'Seguro cancelado. Cuidado com roubo e acidentes.'
end

-- Venda à concessionária: o saldo devedor sai do valor da venda.
function M.vender(c, id)
  local car = M.achar(c, id)
  if not car or car.perdido then return false, 'Carro não encontrado.' end
  local oferta = math.floor(M.valorAtual(c, car) * M.revenda)
  local divida = M.saldoDevedor(car)
  if divida > oferta then
    return false, string.format('O saldo devedor ($%s) é maior que a oferta ($%s). Quite antes de vender.',
      U.dinheiro(divida), U.dinheiro(oferta))
  end
  local liquido = oferta - divida
  c.banco.saldo = c.banco.saldo + liquido
  B.extrato(c, liquido, 'Venda do ' .. car.nome .. (divida > 0 and ' (quitou o financiamento)' or ''), 'entrada')
  for i, x in ipairs(g(c).lista) do if x.id == id then table.remove(g(c).lista, i) break end end
  C.historico(c, 'Vendeu o ' .. car.nome)
  return true, string.format('Vendido por $%s.%s', U.dinheiro(liquido), divida > 0 and ' O financiamento foi quitado.' or ''), car
end

function M.quitar(c, id)
  local car = M.achar(c, id)
  if not car or not car.financ then return false, 'Sem financiamento.' end
  local valor = M.saldoDevedor(car)
  if c.banco.saldo < valor then return false, 'Saldo insuficiente na conta para quitar.' end
  c.banco.saldo = c.banco.saldo - valor
  B.extrato(c, -valor, 'Quitação do financiamento: ' .. car.nome, 'compra')
  car.financ = nil
  c.banco.score = math.min(1000, c.banco.score + 20)
  return true, 'Financiamento quitado.'
end

-- Carro destruído/roubado. Com seguro: indenização; sem: prejuízo (o financiamento continua!).
function M.perdaTotal(c, id)
  local car = M.achar(c, id)
  if not car or car.perdido then return nil end
  car.perdido = true
  car.pos = nil
  local texto
  if car.seguro then
    local valor = math.floor(M.valorAtual(c, car) * M.indenizacao)
    c.banco.saldo = c.banco.saldo + valor
    B.extrato(c, valor, 'Indenização do seguro: ' .. car.nome, 'entrada')
    texto = string.format('Seu %s foi perda total. O seguro pagou $%s.', car.nome, U.dinheiro(valor))
  else
    texto = string.format('Seu %s foi perda total e você NÃO tinha seguro.%s', car.nome,
      car.financ and ' O financiamento continua sendo cobrado!' or '')
  end
  C.historico(c, 'Perda total: ' .. car.nome)
  Email.enviar(c, { de = 'sinistros@seguradora.com.br', tipo = 'info', assunto = 'Aviso de sinistro: ' .. car.nome, corpo = texto })
  return texto
end

function M.limparPerdidos(c)
  local l = g(c).lista
  for i = #l, 1, -1 do
    if l[i].perdido and not l[i].financ then table.remove(l, i) end
  end
end

------------------------------------------------------------------------
-- Virada do dia: parcelas, seguro, depreciação (km já entra pelo script)
------------------------------------------------------------------------
-- Aviso diário (1 dia antes do vencimento das contas): notifica no celular e por e-mail se o saldo não cobre as parcelas.
-- Retorna lista de textos (viram toasts).
function M.avisarVencimento(c, CL)
  local r = {}
  if C.diasParaConta(c) ~= 1 then return r end
  for _, car in ipairs(g(c).lista) do
    if car.financ and not car.perdido then
      local f = car.financ
      local devido = f.parcela + (car.seguro and car.preco * M.seguro_taxa or 0)
      if c.banco.saldo < devido then
        local txt = string.format('Amanhã vence a parcela do %s ($%s) e o saldo não cobre. Deposite ou negocie em Meu Carro.', car.nome, U.dinheiro(devido))
        r[#r + 1] = txt
        if CL then CL.notificar(c, 'banco', 'Ipê Bank: parcela amanhã', txt) end
      end
    end
  end
  return r
end

-- Negociação de dívida: com parcela(s) em atraso ou prestes a vencer, refinancia o saldo devedor em mais parcelas
-- (parcela menor, juros maiores). Paga 1 parcela de entrada do acordo; zera os atrasos. Uma vez por carro.
M.NEGOCIAR_EXTRA = 12
function M.opcaoNegociar(c, car)
  if not car or not car.financ or car.perdido then return nil, 'Este carro não tem financiamento.' end
  if car.renegociado then return nil, 'Este financiamento já foi renegociado uma vez.' end
  local f = car.financ
  local n = math.min(72, f.restantes + M.NEGOCIAR_EXTRA)
  local t0 = M.taxaMensal(c)
  local saldo = f.parcela * (1 - (1 + t0) ^ -f.restantes) / t0      -- principal que ainda falta (valor presente das parcelas)
  local tm = t0 + 0.005
  local parcela = math.ceil(saldo * tm / (1 - (1 + tm) ^ -n))
  return { parcelas = n, parcela = parcela, entrada = f.parcela, juros = tm }
end

function M.negociar(c, id, carteira)
  local car = M.achar(c, id)
  local op, msg = M.opcaoNegociar(c, car)
  if not op then return false, msg end
  local ok, m = B.pagar(c, op.entrada, 'Entrada do acordo: ' .. car.nome, carteira, 'debito')
  if not ok then return false, 'Para fechar o acordo é preciso pagar 1 parcela de entrada ($' .. U.dinheiro(op.entrada) .. '). ' .. m end
  car.financ = { parcela = op.parcela, restantes = op.parcelas, atrasos = 0 }
  car.renegociado = true
  c.banco.score = math.max(0, c.banco.score - 20)
  C.historico(c, 'Renegociou o financiamento do ' .. car.nome)
  return true, string.format('Acordo fechado: %dx de $%s (juros %.1f%% ao mês). Atrasos zerados.', op.parcelas, U.dinheiro(op.parcela), op.juros * 100)
end

function M.novoDia(c)
  local eventos = {}
  local l = g(c).lista
  for i = #l, 1, -1 do
    local car = l[i]
    if car.financ then
      local f = car.financ
      if c.banco.saldo >= f.parcela then
        c.banco.saldo = c.banco.saldo - f.parcela
        B.extrato(c, -f.parcela, string.format('Parcela do %s (%d restantes)', car.nome, f.restantes - 1), 'compra')
        f.restantes = f.restantes - 1
        f.atrasos = 0
        if f.restantes <= 0 then
          car.financ = nil
          c.banco.score = math.min(1000, c.banco.score + 25)
          eventos[#eventos + 1] = 'Financiamento do ' .. car.nome .. ' quitado!'
        end
      else
        f.atrasos = f.atrasos + 1
        c.banco.score = math.max(0, c.banco.score - 40)
        eventos[#eventos + 1] = string.format('Parcela do %s atrasada (%d/%d)! Deposite saldo ou o banco retoma o carro.', car.nome, f.atrasos, M.ATRASOS_MAX)
        if f.atrasos >= M.ATRASOS_MAX then
          eventos[#eventos + 1] = 'O banco retomou o ' .. car.nome .. ' por falta de pagamento.'
          C.historico(c, 'Carro retomado pelo banco: ' .. car.nome)
          Email.enviar(c, { de = 'cobranca@banco.com.br', tipo = 'info', assunto = 'Veículo retomado',
            corpo = 'Após ' .. M.ATRASOS_MAX .. ' parcelas atrasadas, o ' .. car.nome .. ' foi retomado.' })
          car.perdido, car.financ, car.pos = true, nil, nil
        end
      end
    end
    if car.seguro and not car.perdido then
      local custo = car.preco * M.seguro_taxa
      if c.banco.saldo >= custo then
        c.banco.saldo = c.banco.saldo - custo
        B.extrato(c, -custo, 'Seguro do ' .. car.nome, 'compra')
      else
        car.seguro = false
        eventos[#eventos + 1] = 'Seguro do ' .. car.nome .. ' cancelado por falta de saldo.'
      end
    end
  end
  -- aviso antecipado: o saldo de hoje não cobre a próxima parcela
  for _, car in ipairs(l) do
    if car.financ and not car.perdido and c.banco.saldo < car.financ.parcela + (car.seguro and car.preco * M.seguro_taxa or 0) then
      eventos[#eventos + 1] = string.format('ATENÇÃO: saldo insuficiente para a próxima parcela do %s ($%s). Depois de %d atrasos o banco retoma o carro.',
        car.nome, U.dinheiro(car.financ.parcela), M.ATRASOS_MAX)
    end
  end
  M.limparPerdidos(c)
  return eventos
end

return M
