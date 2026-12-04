-- devremoto/loja_virtual.lua - DevShop: catálogo, estoque, pedidos, entrega, inventário e assinaturas.
-- Lógica pura. As posições (porta, estação) e o entregador ficam no script do jogo.
--
-- Tempo financeiro do mod: 1 dia de jogo = 1 mês (como o salário). Parcelas e mensalidades são diárias.
--
-- Pedido: { id, produto, nome, valor, pagamento, criado, separar, saida, limite, status, npc }
--   status: 'aprovado' -> 'separando' -> 'a_caminho' -> 'na_porta' -> 'retirado'

local C = require 'devremoto.carreira'
local B = require 'devremoto.banco'
local CL = require 'devremoto.celular_logica'
local U = C.util

local M = {}

-- Preços reais (R$, referência de mercado brasileiro). efeito:
--   { tipo = 'item' }                      vai para o inventário (ex.: notebook, TV)
--   { tipo = 'upgrade', id = ... }         ativa um upgrade do setup ao retirar
--   { tipo = 'consumivel', ... }           vai para o inventário para usar depois
--   { tipo = 'cafe', qtd = n }             soma cafés
--   { tipo = 'assinatura', id, mensal }    ativa uma assinatura (cobrança diária = mensal)
M.catalogo = {
  { id = 'notebook',   cat = 'Eletrônicos', nome = 'MacBook Pro 14" (chip M, 16 GB, SSD 512 GB)', preco = 17999, parcelas = 12,
    veiculo = 'van', ilus = 'notebook', foto = 'dr_notebook', caixa = 19903, efeito = { tipo = 'item' },
    desc = 'Sistema macOS. Monte no chão e trabalhe de qualquer lugar, ou coloque na mesa (aba Setup).' },
  { id = 'notebook_gamer', cat = 'Eletrônicos', nome = 'Notebook Gamer (RTX, 32 GB, teclado RGB)', preco = 8999, parcelas = 12,
    veiculo = 'van', ilus = 'notebook', foto = 'dr_notebook_g', caixa = 19903, efeito = { tipo = 'upgrade', id = 'notebook' },
    desc = 'Sistema Windows. +2 s para resolver as tarefas do trabalho. Coloque na mesa em Setup.' },
  { id = 'mesa_lisa',  cat = 'Casa', nome = 'Mesa de escritório (tampo de madeira, 1,40 m)', preco = 899, parcelas = 6,
    veiculo = 'van', ilus = 'cadeira', foto = 'dr_mesa', efeito = { tipo = 'upgrade', id = 'mesa_lisa' },
    desc = 'Mesa lisa para usar com notebook. Libera Notebook Gamer e MacBook na mesa (aba Setup).' },
  { id = 'monitor',    cat = 'Eletrônicos', nome = 'Monitor 27" QHD', preco = 1399, parcelas = 10,
    veiculo = 'van', ilus = 'monitor', efeito = { tipo = 'upgrade', id = 'monitor' },
    desc = 'Segunda tela: sequências das tarefas 1 letra menores.' },
  { id = 'tv',         cat = 'Casa', nome = 'Smart TV 50" 4K', preco = 2699, parcelas = 10,
    veiculo = 'van', ilus = 'tv', efeito = { tipo = 'item' }, desc = 'Para decorar a casa.' },
  { id = 'cadeira',    cat = 'Casa', nome = 'Cadeira ergonômica', preco = 1799, parcelas = 10,
    veiculo = 'van', ilus = 'cadeira', efeito = { tipo = 'upgrade', id = 'cadeira' },
    desc = 'Energia cai 30% mais devagar no trabalho.' },
  { id = 'cafeteira',  cat = 'Casa', nome = 'Cafeteira expresso', preco = 699, parcelas = 6,
    veiculo = 'moto', ilus = 'cafeteira', efeito = { tipo = 'upgrade', id = 'cafeteira' },
    desc = 'Cada café recupera 45 de energia.' },
  { id = 'roteador',   cat = 'Serviços', nome = 'Internet fibra 500 Mb (com roteador)', preco = 0, parcelas = 1,
    veiculo = 'moto', ilus = 'roteador', efeito = { tipo = 'assinatura', id = 'internet', mensal = 99 },
    desc = 'R$ 99/mês (cobrança diária no jogo). Internet quase nunca cai no trabalho.' },
  { id = 'powerbank',  cat = 'Acessórios', nome = 'Power bank 20.000 mAh', preco = 179, parcelas = 3,
    veiculo = 'moto', ilus = 'powerbank', efeito = { tipo = 'consumivel', bateria = 60, usos = 3 },
    desc = 'Recarrega o celular (+60%, 3 usos).' },
  { id = 'energetico', cat = 'Mercado', nome = 'Energético (pack com 6)', preco = 54, parcelas = 1,
    veiculo = 'moto', ilus = 'energetico', efeito = { tipo = 'consumivel', energia = 40, usos = 6 },
    desc = '+40 de energia por lata.' },
  { id = 'cafe',       cat = 'Mercado', nome = 'Café em cápsulas (10 un.)', preco = 39, parcelas = 1,
    veiculo = 'moto', ilus = 'cafe', efeito = { tipo = 'cafe', qtd = 10 }, desc = '+10 cafés.' },
}
local PROD = {}
for _, p in ipairs(M.catalogo) do PROD[p.id] = p end
M.PROD = PROD

M.categorias = { 'Eletrônicos', 'Casa', 'Serviços', 'Acessórios', 'Mercado' }
M.estoque_faixa = { 0, 8 }          -- estoque sorteado por dia (Mercado/Serviços: sempre disponível)
M.tempo_separar = 30                -- minutos de jogo
M.prazo_entrega = { 90, 240 }       -- minutos até sair para entrega
M.espera_entregador = 120           -- se o entregador não vier (você longe), a caixa fica na porta depois disso

local function lj(c) return c.loja end

------------------------------------------------------------------------
-- Setup da mesa: qual computador fica na mesa (um só, sem bagunça).
-- Para novos itens (mesa/cadeira gamer, outro PC): acrescente aqui e nos modelos do IDE.
--   comp = ID do modelo em cima da mesa (nil = o PC antigo, que já vem embutido na mesa do jogo)
------------------------------------------------------------------------
M.setups = {
  pc      = { nome = 'PC antigo (mesa de escritório)', so = 'windows', ilus = 'monitor',
              desc = 'O computador que já veio com a casa. Mesa de escritório do jogo.' },
  gamer   = { nome = 'Notebook Gamer', so = 'windows', comp = 19902, ilus = 'notebook',
              foto = 'dr_notebook_g',
              req = function(c)
                if not c.upgrades.notebook then return false, 'Compre o Notebook Gamer na DevShop.' end
                if not c.upgrades.mesa_lisa then return false, 'Compre a Mesa de escritório na DevShop.' end
                return true
              end,
              desc = 'Mesa lisa com o Notebook Gamer. Sistema estilo Windows.' },
  macbook = { nome = 'MacBook Pro', so = 'mac', comp = 19901, ilus = 'notebook',
              foto = 'dr_notebook',
              req = function(c)
                if (lj(c).inventario.notebook or 0) <= 0 then return false, 'Tenha um MacBook no inventário (compre na DevShop).' end
                if not c.upgrades.mesa_lisa then return false, 'Compre a Mesa de escritório na DevShop.' end
                return true
              end,
              desc = 'Mesa lisa com o MacBook. Sistema estilo macOS. O MacBook sai do inventário enquanto estiver na mesa.' },
}
M.ordem_setups = { 'pc', 'gamer', 'macbook' }

function M.setupAtual(c)
  local s = lj(c).setup
  return M.setups[s] and s or 'pc'
end

-- Troca o computador da mesa. O MacBook sai do inventário ao ir para a mesa e volta ao trocar.
function M.trocarSetup(c, id)
  local novo = M.setups[id]
  if not novo then return false, 'Setup inválido.' end
  local atual = M.setupAtual(c)
  if id == atual then return false, 'Esse já é o computador da mesa.' end
  if novo.req then
    local ok, motivo = novo.req(c)
    if not ok then return false, motivo end
  end
  local l = lj(c)
  if atual == 'macbook' then l.inventario.notebook = (l.inventario.notebook or 0) + 1 end
  if id == 'macbook' then
    l.inventario.notebook = l.inventario.notebook - 1
    if l.inventario.notebook <= 0 then l.inventario.notebook = nil end
  end
  l.setup = id
  return true, novo.nome .. ' agora está na mesa.' .. (atual == 'pc' and ' O PC antigo foi retirado.' or '')
end

function M.novoEstado()
  return { pedidos = {}, proximo = 0, estoque = {}, estoque_dia = 0, inventario = {}, assinaturas = {}, notebook = nil,
    setup = 'pc' }
end

function M.garantir(c)
  if type(c.loja) ~= 'table' then c.loja = M.novoEstado() end
  U.preencher(c.loja, M.novoEstado())
  -- quem já usava a mesa lisa antes de ela virar produto não perde o acesso
  if c.loja.setup ~= 'pc' and c.upgrades then c.upgrades.mesa_lisa = true end
  -- notebooks que não vieram de nenhuma compra (sobras do menu de teste): sem pedido de MacBook/Gamer entregue, saem do inventário
  local comprou = { notebook = 0, notebook_gamer = 0 }
  for _, pd in ipairs(c.loja.pedidos) do
    if pd.status == 'retirado' and comprou[pd.produto] then comprou[pd.produto] = comprou[pd.produto] + 1 end
  end
  if comprou.notebook == 0 and not c.loja.testado then
    c.loja.inventario.notebook = nil
    c.loja.notebook = nil
    if c.loja.setup == 'macbook' then c.loja.setup = 'pc' end
  end
  if comprou.notebook_gamer == 0 and not c.loja.testado and c.upgrades and c.upgrades.notebook then
    c.upgrades.notebook = nil
    if c.loja.setup == 'gamer' then c.loja.setup = 'pc' end
  end
end

local function sempreDisponivel(p) return p.cat == 'Mercado' or p.cat == 'Serviços' end

function M.garantirEstoque(c, rng)
  rng = rng or math.random
  local l = lj(c)
  if l.estoque_dia == c.dia then return end
  l.estoque_dia = c.dia
  for _, p in ipairs(M.catalogo) do
    l.estoque[p.id] = sempreDisponivel(p) and 99 or U.sortearInt(rng, M.estoque_faixa[1], M.estoque_faixa[2])
  end
end

function M.estoque(c, id) return lj(c).estoque[id] or 0 end

-- Já comprou (upgrade/assinatura ativos ou pedido em andamento)?
function M.jaTem(c, p)
  local ef = p.efeito
  if ef.tipo == 'upgrade' and c.upgrades[ef.id] then return true end
  if ef.tipo == 'assinatura' and (lj(c).assinaturas[ef.id] or {}).ativa then return true end
  for _, pd in ipairs(lj(c).pedidos) do
    if pd.produto == p.id and pd.status ~= 'retirado' and (ef.tipo == 'upgrade' or ef.tipo == 'assinatura') then return true end
  end
  return false
end

function M.parcelaTexto(p)
  if p.preco <= 0 then return 'Grátis (só a mensalidade)' end
  if p.parcelas > 1 then
    return string.format('ou %dx de $%s sem juros', p.parcelas, U.dinheiro(p.preco / p.parcelas))
  end
  return 'à vista'
end

-- pagamento: 'pix' | 'credito' | 'parcelado'; parcelas: 2..p.parcelas
function M.comprar(c, id, pagamento, parcelas, carteira, rng)
  rng = rng or math.random
  local p = PROD[id]
  if not p then return false, 'Produto inválido.' end
  M.garantirEstoque(c, rng)
  if M.estoque(c, id) <= 0 then return false, 'Sem estoque hoje. Volte amanhã.' end
  if M.jaTem(c, p) then return false, 'Você já tem (ou já comprou) este item.' end
  local desc = 'DevShop: ' .. p.nome
  local ok, msg = true, ''
  if p.preco > 0 then
    if pagamento == 'pix' then
      if B.saldoDisponivel(c, carteira) < p.preco then return false, 'Saldo insuficiente para o Pix.' end
      ok, msg = B.pagar(c, p.preco, desc, carteira, 'debito')
    elseif pagamento == 'parcelado' then
      parcelas = U.clamp(parcelas or p.parcelas, 2, math.max(2, p.parcelas))
      ok, msg = B.compraParcelada(c, p.preco, parcelas, desc)
    else
      ok, msg = B.compraParcelada(c, p.preco, 1, desc)
    end
    if not ok then return false, msg end
  end
  local l = lj(c)
  if not sempreDisponivel(p) then l.estoque[id] = l.estoque[id] - 1 end
  l.proximo = l.proximo + 1
  local saida = c.agora + M.tempo_separar + U.sortearInt(rng, M.prazo_entrega[1], M.prazo_entrega[2])
  table.insert(l.pedidos, 1, { id = l.proximo, produto = id, nome = p.nome, valor = p.preco, pagamento = pagamento,
    parcelas = parcelas, criado = c.agora, separar = c.agora + M.tempo_separar, saida = saida,
    limite = saida + M.espera_entregador, status = 'aprovado', veiculo = p.veiculo, caixa = p.caixa })
  while #l.pedidos > 30 do table.remove(l.pedidos) end
  CL.notificar(c, 'loja', 'DevShop', 'Pedido aprovado: ' .. p.nome)
  return true, string.format('Pedido #%d aprovado! Previsão de entrega: %s.', l.proximo, U.textoPrazo(saida - c.agora))
end

function M.buscarPedido(c, id)
  for _, pd in ipairs(lj(c).pedidos) do if pd.id == id then return pd end end
end

-- Pedido saindo para entrega que ainda não tem entregador (o script do jogo cria o NPC).
function M.proximoACaminho(c)
  for i = #lj(c).pedidos, 1, -1 do
    local pd = lj(c).pedidos[i]
    if pd.status == 'a_caminho' and not pd.npc then return pd end
  end
end

function M.pedidosNaPorta(c)
  local r = {}
  for _, pd in ipairs(lj(c).pedidos) do if pd.status == 'na_porta' then r[#r + 1] = pd end end
  return r
end

function M.marcarNaPorta(c, id)
  local pd = M.buscarPedido(c, id)
  if pd and (pd.status == 'a_caminho' or pd.status == 'separando' or pd.status == 'aprovado') then
    pd.status = 'na_porta'
    CL.notificar(c, 'loja', 'DevShop', 'Entregue! Sua encomenda está na porta: ' .. pd.nome)
  end
end

-- Aplica o produto ao retirar a caixa. Retorna mensagem.
function M.retirar(c, id)
  local pd = M.buscarPedido(c, id)
  if not pd or pd.status ~= 'na_porta' then return false, 'Encomenda não encontrada.' end
  local p = PROD[pd.produto]
  pd.status = 'retirado'
  local ef = p.efeito
  local l = lj(c)
  if ef.tipo == 'upgrade' then
    c.upgrades[ef.id] = true
  elseif ef.tipo == 'assinatura' then
    l.assinaturas[ef.id] = { ativa = true, mensal = ef.mensal, desde = c.dia }
    if ef.id == 'internet' then c.upgrades.internet = true end
  elseif ef.tipo == 'cafe' then
    c.inventario.cafe = (c.inventario.cafe or 0) + ef.qtd
  else
    l.inventario[p.id] = (l.inventario[p.id] or 0) + (ef.usos or 1)
  end
  C.historico(c, 'Recebeu: ' .. p.nome)
  local dica = ''
  if p.id == 'notebook' or p.id == 'notebook_gamer' or p.id == 'mesa_lisa' then dica = ' Para usar na mesa: DevShop > Setup.' end
  return true, 'Você pegou: ' .. p.nome .. '.' .. dica
end

-- Usa um consumível do inventário.
function M.usar(c, id)
  local l = lj(c)
  local p = PROD[id]
  if not p or (l.inventario[id] or 0) <= 0 then return false, 'Você não tem este item.' end
  local ef = p.efeito
  if ef.tipo ~= 'consumivel' then return false, 'Este item não é usável assim.' end
  if ef.energia then
    if c.atributos.energia >= 100 then return false, 'Energia já está cheia.' end
    C.ajustarEnergia(c, ef.energia)
  end
  if ef.bateria then
    if c.celular.bateria >= 100 then return false, 'Bateria já está cheia.' end
    c.celular.bateria = math.min(100, c.celular.bateria + ef.bateria)
  end
  l.inventario[id] = l.inventario[id] - 1
  if l.inventario[id] <= 0 then l.inventario[id] = nil end
  return true, string.format('Usou %s (restam %d).', p.nome, l.inventario[id] or 0)
end

-- Vende 1 unidade (ou 1 uso) do inventário de volta para a loja: paga 55% do preço.
M.REVENDA = 0.55
function M.valorRevenda(p, qtd)
  local usos = (p.efeito and p.efeito.usos) or 1
  return math.floor(p.preco * M.REVENDA / usos)
end
function M.venderItem(c, id)
  local l = lj(c)
  local p = PROD[id]
  if not p or (l.inventario[id] or 0) <= 0 then return false, 'Você não tem este item.' end
  if p.preco <= 0 then return false, 'Este item não tem valor de revenda.' end
  local v = M.valorRevenda(p)
  l.inventario[id] = l.inventario[id] - 1
  if l.inventario[id] <= 0 then l.inventario[id] = nil end
  c.banco.saldo = c.banco.saldo + v
  B.extrato(c, v, 'Venda: ' .. p.nome, 'entrada')
  return true, string.format('Vendeu %s por $%s.', p.nome, U.dinheiro(v))
end

------------------------------------------------------------------------
-- Notebook portátil: colocar e guardar (posição vem do jogo)
------------------------------------------------------------------------
function M.colocarNotebook(c, x, y, z, heading, interior)
  local l = lj(c)
  if (l.inventario.notebook or 0) <= 0 then return false, 'Você não tem um notebook no inventário.' end
  if l.notebook then return false, 'Seu notebook já está montado em outro lugar.' end
  l.inventario.notebook = l.inventario.notebook - 1
  if l.inventario.notebook <= 0 then l.inventario.notebook = nil end
  l.notebook = { x = x, y = y, z = z, heading = heading, interior = interior }
  return true, 'Notebook colocado. Chegue perto e aperte Y para usar.'
end

function M.guardarNotebook(c)
  local l = lj(c)
  if not l.notebook then return false, 'Nenhum notebook montado.' end
  l.notebook = nil
  l.inventario.notebook = (l.inventario.notebook or 0) + 1
  return true, 'Notebook guardado no inventário.'
end

------------------------------------------------------------------------
-- Tempo
------------------------------------------------------------------------
local NOMES_STATUS = { aprovado = 'Pagamento aprovado', separando = 'Separando no estoque', a_caminho = 'Saiu para entrega',
  na_porta = 'Entregue na porta', retirado = 'Retirado' }
function M.nomeStatus(s) return NOMES_STATUS[s] or s end
M.ordemStatus = { 'aprovado', 'separando', 'a_caminho', 'na_porta', 'retirado' }

function M.tick(c)
  for _, pd in ipairs(lj(c).pedidos) do
    if pd.status == 'aprovado' and c.agora >= pd.separar then
      pd.status = 'separando'
    end
    if pd.status == 'separando' and c.agora >= pd.saida then
      pd.status = 'a_caminho'
      CL.notificar(c, 'loja', 'DevShop', 'Saiu para entrega: ' .. pd.nome)
    end
    if pd.status == 'a_caminho' and c.agora >= pd.limite then
      M.marcarNaPorta(c, pd.id)   -- você não estava por perto: o entregador deixou na porta
    end
  end
end

-- Mensalidades (1 dia de jogo = 1 mês). Retorna eventos.
function M.novoDia(c, rng)
  local eventos = {}
  local l = lj(c)
  for id, a in pairs(l.assinaturas) do
    if a.ativa and C.diaDeConta(c) then
      local ok = B.pagar(c, a.mensal, 'Mensalidade: ' .. id, 0, 'debito')
      if not ok then
        a.ativa = false
        if id == 'internet' then c.upgrades.internet = false end
        eventos[#eventos + 1] = 'Assinatura ' .. id .. ' cancelada: saldo insuficiente na conta.'
        CL.notificar(c, 'loja', 'DevShop', 'Assinatura cancelada por falta de saldo: ' .. id)
      end
    end
  end
  M.garantirEstoque(c, rng)
  return eventos
end

return M
