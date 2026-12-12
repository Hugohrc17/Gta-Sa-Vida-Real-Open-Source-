-- vidareal/compra_carro.lua - Compra de carros do catálogo do GTA 5 (mesmas regras de pagamento do SA).
-- O carro novo chega na frente do jogador quando ele está a pé, do lado de fora (vidareal/garagem.lua).

local B = require 'devremoto.banco'
local C = require 'devremoto.carreira'
local CR = require 'devremoto.carros'
local Doc = require 'devremoto.documentos'
local Email = require 'devremoto.email'
local GAR = require 'vidareal.garagem'
local U = C.util

local M = {}

-- pagamento: 'pix' | 'credito' | 'financiado'; opcoes = { parcelas, seguro }
function M.comprar(c, def, pagamento, opcoes)
  opcoes = opcoes or {}
  if #CR.ativos(c) >= CR.max_carros then return false, string.format('Sua garagem comporta %d carros. Venda um antes.', CR.max_carros) end
  local desc = 'Concessionária: ' .. def.nome
  local financ
  if pagamento == 'pix' then
    if c.banco.saldo < def.preco then return false, 'Saldo insuficiente para pagar à vista.' end
    local ok, msg = B.pagar(c, def.preco, desc, 0, 'debito')
    if not ok then return false, msg end
  elseif pagamento == 'credito' then
    if B.limiteDisponivel(c) < def.preco then
      return false, string.format('Limite do cartão insuficiente (disponível $%s).', U.dinheiro(B.limiteDisponivel(c)))
    end
    local ok, msg = B.compraParcelada(c, def.preco, math.min(12, opcoes.parcelas or 1), desc)
    if not ok then return false, msg end
  elseif pagamento == 'financiado' then
    local entrada = math.floor(opcoes.entrada or def.preco * CR.entrada_minima)
    local n = opcoes.parcelas or 36
    if c.banco.saldo < entrada then return false, 'Saldo insuficiente para a entrada.' end
    local parcela = CR.simularFinanciamento(c, def.preco, entrada, n)
    local renda = c.emprego and C.liquidoMensal(c.emprego) or 0
    local sobra = math.max(0, c.banco.saldo - entrada)
    if parcela > math.max(renda * 0.45, sobra * 0.25) then
      return false, string.format('Crédito negado: a parcela de $%s não cabe na sua renda. Tente mais parcelas ou outro carro.', U.dinheiro(parcela))
    end
    local ok, msg = B.pagar(c, entrada, desc .. ' (entrada)', 0, 'debito')
    if not ok then return false, msg end
    financ = { parcela = parcela, restantes = n, atrasos = 0 }
  else
    return false, 'Forma de pagamento inválida.'
  end
  local l = c.garagem
  l.proximo = l.proximo + 1
  local modelo = MISC.GET_HASH_KEY(def.spawn)
  local car = { id = l.proximo, tipo = 'g5_' .. def.spawn, modelo = modelo, nome = def.nome, placa = nil, cor1 = 0, cor2 = 0,
    preco = def.preco, comprado = c.dia, km = 0, estado = 100, combustivel = 60, seguro = opcoes.seguro and true or false,
    financ = financ, pos = nil, perdido = false, loja = 'pdm', gta5 = { modelo = modelo, entrega = true } }
  car.placa = GAR.placaUnica(c, car)
  Doc.carroNovo(c, car)
  table.insert(l.lista, car)
  C.historico(c, 'Comprou o ' .. def.nome .. ' (placa ' .. car.placa .. ')')
  Email.enviar(c, { de = 'vendas@premiumdeluxe.com', tipo = 'info', assunto = 'Parabéns pelo seu ' .. def.nome .. '!',
    corpo = string.format('Seu %s, placa %s, está pronto.\nPagamento: %s.\nSeguro: %s.\n\nO IPVA e o licenciamento ficam por sua conta. '
      .. 'O carro chega na sua frente assim que você sair para a rua.', def.nome, car.placa,
      pagamento == 'pix' and 'à vista' or pagamento == 'credito' and 'no cartão' or string.format('financiado em %dx de $%s', financ.restantes, U.dinheiro(financ.parcela)),
      car.seguro and 'contratado' or 'não contratado') })
  return true, string.format('%s comprado! Ele chega assim que você estiver na rua.', def.nome), car
end

return M
