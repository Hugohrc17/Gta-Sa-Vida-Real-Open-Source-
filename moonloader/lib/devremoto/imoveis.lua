-- devremoto/imoveis.lua - Imóveis: anúncios de venda e aluguel (estilo OLX), visitas, compra à vista ou financiada,
-- aluguel com caução, IPTU, condomínio, negociação de dívida e venda. Lógica pura; o mundo (portas, teleporte) fica em imoveis_mundo.lua.
--
-- Tempo: 1 mês financeiro = C.dados.dias_por_mes dias de jogo; 1 ano = 12 meses (como o IPVA dos carros).
-- c.imoveis = { lista = { { id, modo = 'dono'|'alugado', nome, preco, comprado, financ, aluguel, condominio, caucao,
--                           iptu_ate, atrasos, cond_divida } },
--               visitas = { { id, inicio, fim, avisou, terminou } } }   (tempos em minutos absolutos: c.agora)

local C = require 'devremoto.carreira'
local B = require 'devremoto.banco'
local Email = require 'devremoto.email'
local CL = require 'devremoto.celular_logica'
local K = require 'devremoto.imoveis_catalogo'
local U = C.util

local M = {}

M.CATALOGO = K
M.POR_ID = {}
for _, im in ipairs(K) do M.POR_ID[im.id] = im end

M.MES = C.dados.dias_por_mes
M.ANO = 12 * M.MES
M.ENTRADA_MIN = 0.20
M.PRAZOS = { 120, 240, 360 }              -- meses de financiamento
M.IPTU_TAXA = 0.007                       -- do valor do imóvel, por ano
M.IPTU_DESCONTO = 0.05                    -- cota única antes de vencer
M.ALUGUEL_TAXA = 0.0055                   -- do valor do imóvel, por mês
M.CONDOMINIO_APTO = 0.0007                -- do valor do imóvel, por mês (só apartamento)
M.CAUCAO_MESES = 2
M.REVENDA = 0.94                          -- venda: comissão do corretor e custos
M.VALORIZACAO = 0.004                     -- ao mês (teto de +60%)
M.ATRASOS_MAX = 3
M.IPTU_LEILAO_MESES = 6                   -- IPTU vencido há tanto tempo: a prefeitura leiloa o imóvel
M.MAX_VISITAS = 3
M.VISITA_MIN = 120                        -- duração da visita (minutos de jogo)
M.VISITA_ANTECEDENCIA = 30                -- o corretor precisa de 30 min para chegar
M.VISITA_LIMITE = 3 * 1440                -- só agenda até 3 dias à frente
M.MULTA_RESCISAO_MESES = 6                -- sair antes disso custa 1 aluguel

-- Arquiteta: reforma contratada pelo Zap. Etapas: conversa (estilo) -> escopo -> orcamento -> obra (2 dias) -> cobrar -> (pronta)
M.ARQ = {
  nome = 'Arq. Lívia Monteiro',
  dias_obra = 2,
  custo_m2 = { basico = 900, medio = 1800, luxo = 3800 },
  valoriza = { basico = 0.08, medio = 0.18, luxo = 0.35 },
  estilos = { basico = 'básico e funcional', medio = 'confortável', luxo = 'luxuoso' },
  escopo = { acabamento = { rot = 'Só acabamento e pintura', f = 0.6 }, completo = { rot = 'Móveis e decoração completos', f = 1.0 },
             total = { rot = 'Reforma total (piso, revestimento e móveis)', f = 1.5 } },
}

function M.novoEstado() return { lista = {}, visitas = {}, dillimore = { modo = 'morando' }, extras = {}, ajustes = {} } end

-- Casas extras marcadas pelo jogador no mapa (cheat DEVCASA): condomínios de alto padrão, por exemplo em Juniper Hollow.
-- Usam o interior de uma casa grande do jogo e ficam sempre anunciadas (venda e aluguel). Ficam gravadas no save (c.imoveis.extras).
M.DONOS_INTERIOR = { 'SFHSB1', 'SFHSB3', 'SFHSM1', 'SFHSM2' }   -- mansão, sobrado de alto padrão e duas casas de médio porte
M.PREMIO_ALTO_PADRAO = 1.4
local function registrarExtra(def)
  if M.POR_ID[def.id] then return end
  table.insert(K, def)
  M.POR_ID[def.id] = def
end
local function doador(nome)
  for _, im in ipairs(K) do if im.nativo == nome and not im.extra then return im end end
end
-- Fazendas, sítios e chácaras do mapa (imoveis_fazendas.lua, gerado por tools/gerar_fazendas.py). Reaproveitam o interior de uma casa
-- do catálogo e ficam sempre anunciadas. A porta gerada é uma estimativa: o cheat DEVFAZENDA (de pé na frente da porta de verdade,
-- virado para ela) corrige a porta da fazenda mais próxima e grava no save (c.imoveis.ajustes).
M.FAZENDAS = {}
for _, f in ipairs(require 'devremoto.imoveis_fazendas') do
  local d = f.doador and doador(f.doador)
  if (d or f.caminhavel) and not M.POR_ID[f.id] then
    local def = U.copia(f)
    if d then
      def.quartos, def.area, def.nativo, def.interior = d.quartos, d.area, d.nativo, d.interior
      def.ix, def.iy, def.iz, def.ia, def.px, def.py, def.pz = d.ix, d.iy, d.iz, d.ia, d.px, d.py, d.pz
    else
      def.mod = true        -- casa de mod que se entra a pé: o "interior" fica no próprio mapa (interior 0), sem entrada nativa para ligar/desligar
    end
    def.extra, def.sempre = true, true
    registrarExtra(def)
    M.FAZENDAS[#M.FAZENDAS + 1] = def
  end
end
local function aplicarAjuste(def, a)
  for _, k in ipairs({ 'ex', 'ey', 'ez', 'ea', 'sx', 'sy', 'sz', 'sa' }) do def[k] = a[k] end
end
function M.ajustarFazenda(c, x, y, z, h)
  local melhor, dm = nil, 150 ^ 2
  for _, f in ipairs(M.FAZENDAS) do
    local d = (f.ex - x) ^ 2 + (f.ey - y) ^ 2
    if d < dm then melhor, dm = f, d end
  end
  if not melhor then return nil end
  local rad = math.rad(h)
  local a = { ex = x - math.sin(rad) * 1.5, ey = y + math.cos(rad) * 1.5, ez = z + 0.5, ea = ((h + 180) % 360) - 180,
              sx = x, sy = y, sz = z, sa = ((h + 360) % 360) - 180 }
  c.imoveis.ajustes[melhor.id] = a
  aplicarAjuste(melhor, a)
  return melhor
end

function M.novaCasaExtra(c, x, y, z, h, bairro, cidade)
  local lista = c.imoveis.extras
  local n = #lista + 1
  local d = doador(M.DONOS_INTERIOR[(n - 1) % #M.DONOS_INTERIOR + 1])
  if not d then return nil end
  bairro, cidade = bairro or 'Juniper Hollow', cidade or 'San Fierro'
  local nb = 1
  for _, e in ipairs(lista) do if e.bairro == bairro then nb = nb + 1 end end
  local rad = math.rad(h or 0)
  local gz = z - 1.0
  local sa = ((h + 180 + 180) % 360) - 180
  local ea = ((h + 180) % 360) - 180
  local preco = math.floor(d.area * 9500 * M.PREMIO_ALTO_PADRAO / 5000 + 0.5) * 5000
  local def = {
    id = 'im' .. (100 + n), nome = string.format('%s %d do condomínio %s (alto padrão)', d.tipo == 'mansao' and 'Mansão' or 'Casa', nb, bairro),
    rotulo = d.tipo == 'mansao' and 'Mansão de alto padrão' or 'Casa de alto padrão', bairro = bairro, cidade = cidade, tipo = d.tipo,
    quartos = d.quartos, area = d.area, preco = preco, nativo = d.nativo, interior = d.interior,
    ex = x - math.sin(rad) * 1.5, ey = y + math.cos(rad) * 1.5, ez = gz, ea = ea,
    sx = x, sy = y, sz = gz, sa = sa,
    ix = d.ix, iy = d.iy, iz = d.iz, ia = d.ia, px = d.px, py = d.py, pz = d.pz, extra = true, sempre = true,
  }
  table.insert(lista, { id = def.id, nome = def.nome, rotulo = def.rotulo, bairro = bairro, cidade = cidade, tipo = def.tipo, quartos = def.quartos,
    area = def.area, preco = def.preco, nativo = def.nativo, interior = def.interior, ex = def.ex, ey = def.ey, ez = def.ez, ea = def.ea,
    sx = def.sx, sy = def.sy, sz = def.sz, sa = def.sa, ix = def.ix, iy = def.iy, iz = def.iz, ia = def.ia, px = def.px, py = def.py, pz = def.pz,
    extra = true, sempre = true })
  registrarExtra(def)
  return def
end
-- remove a última casa extra marcada (só se ninguém é dono dela)
function M.removerUltimaExtra(c)
  local lista = c.imoveis.extras
  local ult = lista[#lista]
  if not ult then return false, 'Não há casas extras marcadas.' end
  if M.achar(c, ult.id) then return false, 'Você já é dono/inquilino dessa casa.' end
  table.remove(lista)
  for i, im in ipairs(K) do if im.id == ult.id then table.remove(K, i) break end end
  M.POR_ID[ult.id] = nil
  return true, 'Casa ' .. ult.nome .. ' removida.'
end

function M.garantir(c)
  if type(c.imoveis) ~= 'table' then c.imoveis = M.novoEstado() end
  U.preencher(c.imoveis, M.novoEstado())
  for _, def in ipairs(c.imoveis.extras) do registrarExtra(U.copia(def)) end
  for id, a in pairs(c.imoveis.ajustes) do if M.POR_ID[id] then aplicarAjuste(M.POR_ID[id], a) end end
end

local function est(c) return c.imoveis end

-- Casa de Dillimore (cedida pela família): pode ser vendida ou alugada, desde que haja outro imóvel para morar.
M.DILL = { preco = 90000, aluguel_taxa = 0.009 }
function M.dill(c) return est(c).dillimore end
function M.dillAluguel() return math.floor(M.DILL.preco * M.DILL.aluguel_taxa / 10) * 10 end
function M.dillVenda() return math.floor(M.DILL.preco * M.REVENDA) end
local function dillPodeSair(c)
  if #est(c).lista == 0 then return false, 'Você precisa de outro imóvel (comprado ou alugado) para morar antes de vender ou alugar esta casa.' end
  return true
end
function M.dillVender(c)
  local d = M.dill(c)
  if d.modo == 'vendida' then return false, 'A casa de Dillimore já foi vendida.' end
  local ok, msg = dillPodeSair(c); if not ok then return false, msg end
  local v = M.dillVenda()
  c.banco.saldo = c.banco.saldo + v
  B.extrato(c, v, 'Venda da casa de Dillimore', 'entrada')
  d.modo = 'vendida'
  C.historico(c, 'Vendeu a casa de Dillimore')
  return true, string.format('Casa de Dillimore vendida por $%s.', U.dinheiro(v))
end
function M.dillAlugar(c)
  local d = M.dill(c)
  if d.modo ~= 'morando' then return false, d.modo == 'alugada' and 'A casa já está alugada.' or 'A casa foi vendida.' end
  local ok, msg = dillPodeSair(c); if not ok then return false, msg end
  d.modo = 'alugada'
  C.historico(c, 'Alugou a casa de Dillimore')
  return true, string.format('Casa alugada! Você recebe $%s por mês.', U.dinheiro(M.dillAluguel()))
end
function M.dillRetomar(c)
  local d = M.dill(c)
  if d.modo ~= 'alugada' then return false, 'A casa não está alugada.' end
  d.modo = 'morando'
  C.historico(c, 'Retomou a casa de Dillimore')
  return true, 'O inquilino saiu e a casa voltou a ser sua moradia.'
end

-- Imóvel onde o jogador mora agora: o mais recente que comprou/alugou, desde que a casa de Dillimore não seja mais a moradia.
-- Retorna a entrada do catálogo (porta em ex, ey, ez, ea) ou nil (continua em Dillimore).
function M.moradia(c)
  if M.dill(c).modo == 'morando' then return nil end
  local l = est(c).lista
  for i = #l, 1, -1 do
    local im = M.POR_ID[l[i].id]
    if im then return im end
  end
end

function M.achar(c, id)
  for _, m in ipairs(est(c).lista) do if m.id == id then return m end end
end

function M.meus(c) return est(c).lista end

function M.mesesDeUso(c, m) return math.max(0, math.floor((c.dia - m.comprado) / M.MES)) end

-- Valor de mercado hoje (só faz sentido para quem é dono).
function M.valorAtual(c, m)
  local v = m.preco * math.min(1.6, 1 + M.VALORIZACAO * M.mesesDeUso(c, m))
  if m.estilo then v = v * (1 + M.ARQ.valoriza[m.estilo]) end      -- reforma valoriza o imóvel
  return math.floor(v)
end

function M.saldoDevedor(m)
  if not m.financ then return 0 end
  return math.ceil(m.financ.parcela * m.financ.restantes)
end

------------------------------------------------------------------------
-- Anúncios: sorteio determinístico por imóvel e por "época" (2 meses), então a vitrine muda sozinha e não precisa ser salva.
------------------------------------------------------------------------
local function aleat(im, epoca, k)
  local n = tonumber(im.id:sub(3)) or 1
  local x = (n * 7919 + epoca * 104729 + k * 1299709) % 2147483647
  for _ = 1, 3 do x = (x * 48271) % 2147483647 end
  return x / 2147483647
end

local ANUNCIANTES = { 'Marta Lopes Imóveis', 'Corretor Silvio', 'Proprietário direto', 'Imobiliária Pacheco', 'Casa Fácil Imóveis',
  'Dra. Helena (herdeira)', 'Cardoso & Filhos', 'Imob. Golden Key', 'Seu João (dono)', 'Vila Nova Negócios' }
local DESTAQUES = { 'Reformada e pronta para morar', 'Ótima localização', 'Aceita financiamento', 'Escritura em dia',
  'Silenciosa e arejada', 'Perto de comércio e transporte', 'Oportunidade! Preço abaixo do mercado', 'Pouco uso, bem conservada' }

function M.epoca(c) return math.floor(c.dia / (2 * M.MES)) end

local function arred(v, p) return math.floor(v / p + 0.5) * p end

local function montarAnuncio(c, im)
  local ep = M.epoca(c)
  if not im.sempre and aleat(im, ep, 2) > 0.72 then return nil end   -- nem todo imóvel está anunciado (as casas de alto padrão sempre estão)
  local r = aleat(im, ep, 1)
  local venda = im.sempre or r < 0.80
  local aluguel = im.sempre or r >= 0.45
  local urgente = aleat(im, ep, 5) < 0.18
  local preco = arred(im.preco * (0.88 + 0.27 * aleat(im, ep, 3)) * (urgente and 0.93 or 1), 1000)
  local a = {
    im = im, id = im.id, venda = venda, aluguel = aluguel, urgente = urgente,
    preco = preco,
    aluguelMes = arred(preco * M.ALUGUEL_TAXA * (0.9 + 0.2 * aleat(im, ep, 4)), 10),
    condominio = im.tipo == 'apto' and arred(preco * M.CONDOMINIO_APTO, 10) or 0,
    anunciante = ANUNCIANTES[1 + math.floor(aleat(im, ep, 6) * #ANUNCIANTES)],
    destaque = DESTAQUES[1 + math.floor(aleat(im, ep, 7) * #DESTAQUES)],
  }
  a.iptuAno = math.max(600, math.ceil(preco * M.IPTU_TAXA))
  return a
end

function M.anuncio(c, id)
  local im = M.POR_ID[id]
  if not im or M.achar(c, id) then return nil end
  return montarAnuncio(c, im)
end

-- filtro = { oferta = 'venda'|'aluguel'|nil, cidade, tipo, max, ordem = 'preco'|'preco_desc'|'area' }
function M.anuncios(c, filtro)
  filtro = filtro or {}
  local r = {}
  for _, im in ipairs(K) do
    if not M.achar(c, im.id) then
      local a = montarAnuncio(c, im)
      if a then
        local ok = true
        if filtro.oferta == 'venda' and not a.venda then ok = false end
        if filtro.oferta == 'aluguel' and not a.aluguel then ok = false end
        if filtro.cidade and filtro.cidade ~= '' and im.cidade ~= filtro.cidade then ok = false end
        if filtro.tipo and filtro.tipo ~= '' and im.tipo ~= filtro.tipo then ok = false end
        if filtro.max and filtro.max > 0 then
          local v = (filtro.oferta == 'aluguel') and a.aluguelMes or a.preco
          if v > filtro.max then ok = false end
        end
        if ok then r[#r + 1] = a end
      end
    end
  end
  local o = filtro.ordem or 'preco'
  table.sort(r, function(x, y)
    if o == 'preco_desc' then return x.preco > y.preco end
    if o == 'area' then return x.im.area > y.im.area end
    return x.preco < y.preco
  end)
  return r
end

M.CIDADES = {}
do
  local vistos = {}
  for _, im in ipairs(K) do
    if not vistos[im.cidade] then vistos[im.cidade] = true; M.CIDADES[#M.CIDADES + 1] = im.cidade end
  end
  table.sort(M.CIDADES)
end

------------------------------------------------------------------------
-- Financiamento (tabela Price)
------------------------------------------------------------------------
function M.taxaMensal(c) return 0.008 + (1000 - c.banco.score) / 1000 * 0.006 end   -- 0,8% (score 1000) a 1,4% ao mês

function M.simularFinanciamento(c, preco, entrada, n)
  local fin = preco - entrada
  local tm = M.taxaMensal(c)
  local parcela = fin * tm / (1 - (1 + tm) ^ -n)
  return math.ceil(parcela), math.ceil(parcela * n) + entrada, tm
end

------------------------------------------------------------------------
-- Compra e aluguel
------------------------------------------------------------------------
local function registrar(c, a, modo, extra)
  local m = { id = a.id, modo = modo, nome = a.im.nome, preco = a.preco, comprado = c.dia, atrasos = 0, cond_divida = 0 }
  for k, v in pairs(extra or {}) do m[k] = v end
  table.insert(est(c).lista, m)
  -- a visita deste imóvel deixa de fazer sentido
  local v = est(c).visitas
  for i = #v, 1, -1 do if v[i].id == a.id then table.remove(v, i) end end
  return m
end

-- pagamento: 'pix' | 'financiado'. opcoes = { entrada = $, parcelas = meses }
function M.comprar(c, id, pagamento, opcoes, carteira)
  opcoes = opcoes or {}
  local a = M.anuncio(c, id)
  if not a or not a.venda then return false, 'Este imóvel não está à venda.' end
  local desc = 'Compra do imóvel: ' .. a.im.nome
  local financ
  if pagamento == 'pix' then
    if B.saldoDisponivel(c, carteira) < a.preco then return false, 'Saldo insuficiente para pagar à vista.' end
    local ok, msg = B.pagar(c, a.preco, desc, carteira, 'debito')
    if not ok then return false, msg end
  elseif pagamento == 'financiado' then
    local entrada = math.floor(opcoes.entrada or a.preco * M.ENTRADA_MIN)
    if entrada < a.preco * M.ENTRADA_MIN - 1 then
      return false, string.format('Entrada mínima: $%s (20%%).', U.dinheiro(math.ceil(a.preco * M.ENTRADA_MIN)))
    end
    local n = opcoes.parcelas or 240
    if B.saldoDisponivel(c, carteira) < entrada then return false, 'Saldo insuficiente para a entrada.' end
    local parcela = M.simularFinanciamento(c, a.preco, entrada, n)
    local renda = c.emprego and C.liquidoMensal(c.emprego) or 0
    if parcela > renda * 0.35 then
      return false, string.format('Crédito negado: a parcela de $%s passa de 35%% da sua renda. Aumente a entrada ou o prazo.', U.dinheiro(parcela))
    end
    if c.banco.score < 350 then return false, 'Crédito negado: score baixo no Ipê Bank.' end
    local ok, msg = B.pagar(c, entrada, desc .. ' (entrada)', carteira, 'debito')
    if not ok then return false, msg end
    financ = { parcela = parcela, restantes = n, atrasos = 0 }
  else
    return false, 'Forma de pagamento inválida.'
  end
  local m = registrar(c, a, 'dono', { financ = financ, condominio = a.condominio, iptu_ate = c.dia + M.ANO })
  C.historico(c, 'Comprou o imóvel: ' .. a.im.nome)
  Email.enviar(c, { de = 'escritura@cartorio.com.br', tipo = 'info', assunto = 'Escritura registrada: ' .. a.im.nome,
    corpo = string.format('Parabéns pela compra de %s (%s, %s).\nValor: $%s. Pagamento: %s.\nIPTU anual: cerca de $%s — pague em cota única, com %d%% de desconto, antes de vencer.\n%s',
      a.im.nome, a.im.bairro, a.im.cidade, U.dinheiro(a.preco),
      financ and string.format('financiado em %dx de $%s', financ.restantes, U.dinheiro(financ.parcela)) or 'à vista',
      U.dinheiro(a.iptuAno), M.IPTU_DESCONTO * 100,
      a.condominio > 0 and ('Condomínio: $' .. U.dinheiro(a.condominio) .. ' por mês.') or '') })
  return true, string.format('Parabéns! %s é seu.', a.im.nome), m
end

function M.alugar(c, id, carteira)
  local a = M.anuncio(c, id)
  if not a or not a.aluguel then return false, 'Este imóvel não está para alugar.' end
  local caucao = a.aluguelMes * M.CAUCAO_MESES
  local total = caucao + a.aluguelMes
  if B.saldoDisponivel(c, carteira) < total then
    return false, string.format('Para fechar o contrato: caução de %d aluguéis + o 1º aluguel = $%s.', M.CAUCAO_MESES, U.dinheiro(total))
  end
  local ok, msg = B.pagar(c, total, 'Aluguel (caução + 1º mês): ' .. a.im.nome, carteira, 'debito')
  if not ok then return false, msg end
  local m = registrar(c, a, 'alugado', { aluguel = a.aluguelMes, condominio = a.condominio, caucao = caucao })
  C.historico(c, 'Alugou o imóvel: ' .. a.im.nome)
  return true, string.format('Contrato assinado: %s. Aluguel de $%s por mês (vence todo dia de conta).', a.im.nome, U.dinheiro(a.aluguelMes + a.condominio)), m
end

-- Sair do imóvel alugado: devolve a caução (menos 1 aluguel de multa se for antes de 6 meses).
function M.rescindir(c, id)
  local m = M.achar(c, id)
  if not m or m.modo ~= 'alugado' then return false, 'Contrato de aluguel não encontrado.' end
  local multa = M.mesesDeUso(c, m) < M.MULTA_RESCISAO_MESES and m.aluguel or 0
  local volta = math.max(0, (m.caucao or 0) - multa)
  if volta > 0 then
    c.banco.saldo = c.banco.saldo + volta
    B.extrato(c, volta, 'Caução devolvida: ' .. m.nome, 'entrada')
  end
  for i, x in ipairs(est(c).lista) do if x.id == id then table.remove(est(c).lista, i) break end end
  C.historico(c, 'Deixou o imóvel alugado: ' .. m.nome)
  return true, string.format('Contrato encerrado. Caução devolvida: $%s%s.', U.dinheiro(volta), multa > 0 and ' (multa de 1 aluguel por rescisão antecipada)' or '')
end

------------------------------------------------------------------------
-- Dono: IPTU, quitar, negociar, vender
------------------------------------------------------------------------
function M.iptuValor(c, m)
  local base = math.max(600, M.valorAtual(c, m) * M.IPTU_TAXA)
  if c.dia <= m.iptu_ate then return math.ceil(base * (1 - M.IPTU_DESCONTO)), string.format('cota única com %d%% de desconto', M.IPTU_DESCONTO * 100) end
  local atraso = c.dia - m.iptu_ate
  return math.ceil(base * (1 + 0.02 + 0.005 * atraso)), string.format('em atraso há %d dia(s): multa de 2%% + juros', atraso)
end

function M.iptuEmDia(c, m) return m.modo ~= 'dono' or c.dia <= m.iptu_ate end

function M.pagarIptu(c, id, carteira, meio)
  local m = M.achar(c, id)
  if not m or m.modo ~= 'dono' then return false, 'IPTU é do proprietário.' end
  if m.iptu_ate - c.dia > 2 * M.MES then return false, 'O IPTU do próximo ano só abre 2 meses antes de vencer.' end
  local valor = M.iptuValor(c, m)
  local ok, msg = B.pagar(c, valor, 'IPTU ' .. m.nome, carteira, meio or 'debito')
  if not ok then return false, msg end
  m.iptu_ate = math.max(m.iptu_ate, c.dia) + M.ANO
  return true, string.format('IPTU pago: $%s.', U.dinheiro(valor))
end

function M.quitar(c, id, carteira)
  local m = M.achar(c, id)
  if not m or not m.financ then return false, 'Sem financiamento.' end
  local valor = M.saldoDevedor(m)
  if c.banco.saldo < valor then return false, 'Saldo insuficiente na conta para quitar.' end
  c.banco.saldo = c.banco.saldo - valor
  B.extrato(c, -valor, 'Quitação do financiamento: ' .. m.nome, 'compra')
  m.financ = nil
  c.banco.score = math.min(1000, c.banco.score + 30)
  return true, 'Financiamento quitado.'
end

M.NEGOCIAR_EXTRA = 60
function M.opcaoNegociar(c, m)
  if not m or not m.financ then return nil, 'Este imóvel não tem financiamento.' end
  if m.renegociado then return nil, 'Este financiamento já foi renegociado uma vez.' end
  local f = m.financ
  local n = math.min(480, f.restantes + M.NEGOCIAR_EXTRA)
  local t0 = M.taxaMensal(c)
  local saldo = f.parcela * (1 - (1 + t0) ^ -f.restantes) / t0
  local tm = t0 + 0.002
  local parcela = math.ceil(saldo * tm / (1 - (1 + tm) ^ -n))
  return { parcelas = n, parcela = parcela, entrada = f.parcela, juros = tm }
end

function M.negociar(c, id, carteira)
  local m = M.achar(c, id)
  local op, msg = M.opcaoNegociar(c, m)
  if not op then return false, msg end
  local ok, mm = B.pagar(c, op.entrada, 'Entrada do acordo: ' .. m.nome, carteira, 'debito')
  if not ok then return false, 'Para fechar o acordo é preciso pagar 1 parcela de entrada ($' .. U.dinheiro(op.entrada) .. '). ' .. mm end
  m.financ = { parcela = op.parcela, restantes = op.parcelas, atrasos = 0 }
  m.renegociado = true
  c.banco.score = math.max(0, c.banco.score - 20)
  C.historico(c, 'Renegociou o financiamento: ' .. m.nome)
  return true, string.format('Acordo fechado: %dx de $%s (juros %.2f%% ao mês). Atrasos zerados.', op.parcelas, U.dinheiro(op.parcela), op.juros * 100)
end

function M.vender(c, id)
  local m = M.achar(c, id)
  if not m or m.modo ~= 'dono' then return false, 'Imóvel não encontrado.' end
  if m.reforma and m.reforma.etapa ~= 'pronta' then return false, 'Há uma reforma em andamento ou a pagar neste imóvel.' end
  if not M.iptuEmDia(c, m) then return false, 'Há IPTU vencido: pague antes de vender (o cartório exige a certidão negativa).' end
  local oferta = math.floor(M.valorAtual(c, m) * M.REVENDA)
  local divida = M.saldoDevedor(m)
  if divida > oferta then
    return false, string.format('O saldo devedor ($%s) é maior que a oferta ($%s). Quite antes de vender.', U.dinheiro(divida), U.dinheiro(oferta))
  end
  local liquido = oferta - divida
  c.banco.saldo = c.banco.saldo + liquido
  B.extrato(c, liquido, 'Venda do imóvel: ' .. m.nome .. (divida > 0 and ' (quitou o financiamento)' or ''), 'entrada')
  for i, x in ipairs(est(c).lista) do if x.id == id then table.remove(est(c).lista, i) break end end
  C.historico(c, 'Vendeu o imóvel: ' .. m.nome)
  return true, string.format('Vendido por $%s.%s', U.dinheiro(liquido), divida > 0 and ' O financiamento foi quitado.' or ''), m
end

------------------------------------------------------------------------
-- Visitas
------------------------------------------------------------------------
function M.visitas(c) return est(c).visitas end

function M.visitaDe(c, id)
  for _, v in ipairs(est(c).visitas) do if v.id == id then return v end end
end

-- Horários que o corretor oferece (só pelo anúncio): { { rotulo, inicio } }
function M.horariosVisita(c)
  local r = {}
  r[#r + 1] = { rotulo = 'Em 1 hora', inicio = c.agora + 60 }
  local dia0 = math.floor(c.agora / 1440)
  for d = 0, 2 do
    for _, h in ipairs({ 9, 12, 15, 18, 21 }) do
      local t = (dia0 + d) * 1440 + h * 60
      if t >= c.agora + M.VISITA_ANTECEDENCIA + 30 and t <= c.agora + M.VISITA_LIMITE then
        r[#r + 1] = { rotulo = string.format('%s às %02dh', d == 0 and 'Hoje' or d == 1 and 'Amanhã' or 'Depois de amanhã', h), inicio = t }
      end
    end
  end
  return r
end

function M.agendarVisita(c, id, inicio)
  local a = M.anuncio(c, id)
  if not a then return false, 'Este imóvel não está mais anunciado.' end
  if M.visitaDe(c, id) then return false, 'Você já tem uma visita marcada neste imóvel.' end
  if #est(c).visitas >= M.MAX_VISITAS then return false, string.format('Você já tem %d visitas marcadas. Cancele ou espere uma.', M.MAX_VISITAS) end
  if inicio < c.agora + M.VISITA_ANTECEDENCIA then return false, 'O corretor precisa de pelo menos 30 minutos.' end
  if inicio > c.agora + M.VISITA_LIMITE then return false, 'Só dá para marcar até 3 dias à frente.' end
  table.insert(est(c).visitas, { id = id, inicio = inicio, fim = inicio + M.VISITA_MIN, avisou = false, terminou = false })
  return true, string.format('Visita marcada: %s. O corretor te espera na porta por %d horas.', a.im.nome, M.VISITA_MIN / 60)
end

function M.cancelarVisita(c, id)
  local v = est(c).visitas
  for i = #v, 1, -1 do if v[i].id == id then table.remove(v, i) return true, 'Visita cancelada.' end end
  return false, 'Visita não encontrada.'
end

-- 'morador' (dono/inquilino) | 'visita' (dentro do horário) | nil
function M.acesso(c, id)
  local m = M.achar(c, id)
  if m then
    if m.reforma and m.reforma.etapa == 'obra' then return nil end     -- em obra: ninguém entra
    return 'morador'
  end
  local v = M.visitaDe(c, id)
  if v and c.agora >= v.inicio and c.agora < v.fim then return 'visita' end
  return nil
end

-- Chamado a cada segundo pelo mundo. Devolve eventos { tipo = 'inicio'|'fim', id, texto }.
function M.tickVisitas(c)
  local ev = {}
  local v = est(c).visitas
  for i = #v, 1, -1 do
    local x = v[i]
    local im = M.POR_ID[x.id]
    local nome = im and im.nome or x.id
    if not x.avisou and c.agora >= x.inicio and c.agora < x.fim then
      x.avisou = true
      ev[#ev + 1] = { tipo = 'inicio', id = x.id, texto = 'O corretor chegou: ' .. nome .. '. A visita já pode começar.' }
    elseif c.agora >= x.fim then
      ev[#ev + 1] = { tipo = 'fim', id = x.id, texto = 'A visita ao ' .. nome .. ' terminou.' }
      table.remove(v, i)
    end
  end
  return ev
end

------------------------------------------------------------------------
-- Contas do mês, avisos e consequências
------------------------------------------------------------------------
function M.devidoNoMes(c)
  local t = 0
  for _, m in ipairs(est(c).lista) do
    if m.financ then t = t + m.financ.parcela end
    if m.modo == 'alugado' then t = t + (m.aluguel or 0) end
    t = t + (m.condominio or 0) + (m.cond_divida or 0)
  end
  return t
end

-- 1 dia antes do vencimento: avisa se o saldo não cobre.
function M.avisarVencimento(c, CL)
  local r = {}
  if C.diasParaConta(c) ~= 1 then return r end
  local devido = M.devidoNoMes(c)
  if devido > 0 and c.banco.saldo < devido then
    local txt = string.format('Amanhã vencem as contas dos imóveis ($%s) e o saldo não cobre. Deposite ou negocie no app Imóveis.', U.dinheiro(devido))
    r[#r + 1] = txt
    if CL then CL.notificar(c, 'banco', 'Ipê Bank: contas dos imóveis amanhã', txt) end
  end
  return r
end

local function remover(c, m)
  for i, x in ipairs(est(c).lista) do if x == m then table.remove(est(c).lista, i) break end end
end

-- Dia de conta (1x por mês): parcela, aluguel, condomínio. Retorna eventos.
function M.novoMes(c)
  local ev = {}
  if M.dill(c).modo == 'alugada' then
    local v = M.dillAluguel()
    c.banco.saldo = c.banco.saldo + v
    B.extrato(c, v, 'Aluguel recebido: casa de Dillimore', 'entrada')
    ev[#ev + 1] = string.format('Aluguel da casa de Dillimore recebido: $%s.', U.dinheiro(v))
  end
  local l = est(c).lista
  for i = #l, 1, -1 do
    local m = l[i]
    local perdeu = false
    local devido = (m.condominio or 0) + (m.cond_divida or 0)
    if m.modo == 'alugado' then devido = devido + (m.aluguel or 0) end
    if m.financ then devido = devido + m.financ.parcela end
    if devido > 0 then
      if c.banco.saldo >= devido then
        c.banco.saldo = c.banco.saldo - devido
        B.extrato(c, -devido, string.format('%s: %s', m.modo == 'alugado' and 'Aluguel e condomínio' or 'Imóvel (parcela/condomínio)', m.nome), 'compra')
        m.cond_divida = 0
        m.atrasos = 0
        if m.financ then
          m.financ.restantes = m.financ.restantes - 1
          if m.financ.restantes <= 0 then
            m.financ = nil
            c.banco.score = math.min(1000, c.banco.score + 40)
            ev[#ev + 1] = 'Financiamento do imóvel ' .. m.nome .. ' quitado! A casa é sua de vez.'
          end
        end
      else
        m.atrasos = (m.atrasos or 0) + 1
        c.banco.score = math.max(0, c.banco.score - 40)
        m.cond_divida = math.ceil(((m.cond_divida or 0) + (m.condominio or 0)) * 1.02)
        ev[#ev + 1] = string.format('Conta do imóvel %s atrasada (%d/%d)! %s', m.nome, m.atrasos, M.ATRASOS_MAX,
          m.modo == 'alugado' and 'Depois de 3 atrasos você é despejado.' or 'Depois de 3 atrasos o banco retoma o imóvel.')
        if m.atrasos >= M.ATRASOS_MAX then
          perdeu = true
          if m.modo == 'alugado' then
            ev[#ev + 1] = 'Você foi despejado de ' .. m.nome .. ' (a caução ficou com o proprietário).'
            Email.enviar(c, { de = 'juridico@imobiliaria.com.br', tipo = 'info', assunto = 'Ação de despejo: ' .. m.nome,
              corpo = 'Após ' .. M.ATRASOS_MAX .. ' aluguéis em atraso, o contrato foi rescindido e a caução retida.' })
          else
            ev[#ev + 1] = 'O banco retomou o imóvel ' .. m.nome .. ' por falta de pagamento.'
            Email.enviar(c, { de = 'cobranca@banco.com.br', tipo = 'info', assunto = 'Imóvel retomado: ' .. m.nome,
              corpo = 'Após ' .. M.ATRASOS_MAX .. ' parcelas em atraso, o imóvel foi retomado e levado a leilão.' })
          end
          C.historico(c, 'Perdeu o imóvel: ' .. m.nome)
        end
      end
    end
    if perdeu then remover(c, m) end
  end
  return ev
end

-- Todo dia: avisos de IPTU, leilão por IPTU, visitas vencidas.
function M.novoDia(c)
  local ev = {}
  local l = est(c).lista
  for i = #l, 1, -1 do
    local m = l[i]
    if m.modo == 'dono' then
      if c.dia == m.iptu_ate - 2 * M.MES then
        ev[#ev + 1] = string.format('IPTU do imóvel %s vence em 2 meses: já dá para pagar no app Imóveis.', m.nome)
      elseif c.dia == m.iptu_ate + 1 then
        ev[#ev + 1] = string.format('IPTU do imóvel %s VENCEU: multa de 2%% + juros. Depois de %d meses a prefeitura leiloa o imóvel.', m.nome, M.IPTU_LEILAO_MESES)
        c.banco.score = math.max(0, c.banco.score - 30)
      elseif c.dia > m.iptu_ate + M.IPTU_LEILAO_MESES * M.MES then
        ev[#ev + 1] = 'A prefeitura levou a leilão o imóvel ' .. m.nome .. ' por IPTU atrasado.'
        Email.enviar(c, { de = 'divida.ativa@prefeitura.gov.br', tipo = 'info', assunto = 'Leilão por dívida ativa: ' .. m.nome,
          corpo = 'O IPTU está vencido há mais de ' .. M.IPTU_LEILAO_MESES .. ' meses. O imóvel foi levado a leilão.' })
        C.historico(c, 'Imóvel leiloado por IPTU: ' .. m.nome)
        table.remove(l, i)
      end
    end
  end
  return ev
end

function M.resumo(c)
  local n, valor, divida = 0, 0, 0
  for _, m in ipairs(est(c).lista) do
    n = n + 1
    if m.modo == 'dono' then valor = valor + M.valorAtual(c, m) end
    divida = divida + M.saldoDevedor(m)
  end
  return n, valor, divida
end

------------------------------------------------------------------------
-- Arquiteta (reforma): conversa pelo Zap, orçamento, obra de 2 dias, cobrança ao final
------------------------------------------------------------------------
local ETAPAS_ATIVAS = { estilo = true, escopo = true, orcamento = true, obra = true, cobrar = true }

function M.reformaAtiva(c)
  for _, m in ipairs(est(c).lista) do
    if m.reforma and ETAPAS_ATIVAS[m.reforma.etapa] then return m end
  end
end

function M.emObra(c, id)
  local m = M.achar(c, id)
  return m and m.reforma and m.reforma.etapa == 'obra' and m.reforma.fim or nil
end

function M.orcamentoReforma(im, estilo, escopo)
  local base = M.ARQ.custo_m2[estilo] * im.area * M.ARQ.escopo[escopo].f
  return math.floor(base / 100 + 0.5) * 100
end

function M.contratarArquiteto(c, id)
  local m = M.achar(c, id)
  if not m or m.modo ~= 'dono' then return false, 'Só o proprietário pode reformar o imóvel.' end
  if M.reformaAtiva(c) then return false, 'Você já tem uma reforma em andamento. Termine uma antes de começar outra.' end
  local im = M.POR_ID[id]
  m.reforma = { etapa = 'estilo' }
  CL.zap(c, M.ARQ.nome, string.format('Oi! Aqui é a Lívia, arquiteta. Soube que você quer reformar %s (%d m²). Que estilo você imagina para o interior?', m.nome, im.area), {
    { 'Mais básico e funcional', 'arq_estilo_basico' }, { 'Confortável, bem equilibrado', 'arq_estilo_medio' }, { 'Luxuoso, sem economizar', 'arq_estilo_luxo' } })
  return true, 'A arquiteta vai te chamar no Zap.'
end

-- Respostas do Zap com efeito 'arq_*'
CL.ganchoArq = function(c, t, efeito)
  local m = M.reformaAtiva(c)
  if not m then return 'Mensagem enviada.' end
  local r, im = m.reforma, M.POR_ID[m.id]
  local nome = M.ARQ.nome
  local estilo = efeito:match('^arq_estilo_(%a+)$')
  local escopo = efeito:match('^arq_escopo_(%a+)$')
  if estilo and r.etapa == 'estilo' and M.ARQ.estilos[estilo] then
    r.estilo, r.etapa = estilo, 'escopo'
    CL.zap(c, nome, string.format('Ótimo, um interior %s! E o tamanho da intervenção?', M.ARQ.estilos[estilo]), {
      { M.ARQ.escopo.acabamento.rot, 'arq_escopo_acabamento' }, { M.ARQ.escopo.completo.rot, 'arq_escopo_completo' },
      { M.ARQ.escopo.total.rot, 'arq_escopo_total' } })
  elseif escopo and r.etapa == 'escopo' and M.ARQ.escopo[escopo] then
    r.escopo, r.etapa = escopo, 'orcamento'
    r.orcamento = M.orcamentoReforma(im, r.estilo, escopo)
    CL.zap(c, nome, string.format('Fiz as contas: %s, estilo %s, em %d m². Orçamento de $%s. A obra leva %d dias e o imóvel fica fechado nesse período. O pagamento é no fim, quando eu entregar. Fechamos?',
      M.ARQ.escopo[escopo].rot, M.ARQ.estilos[r.estilo], im.area, U.dinheiro(r.orcamento), M.ARQ.dias_obra), {
      { 'Fechado, pode começar!', 'arq_fechar' }, { 'Está caro, deixa para lá', 'arq_recusar' } })
  elseif efeito == 'arq_fechar' and r.etapa == 'orcamento' then
    r.etapa, r.inicio, r.fim = 'obra', c.agora, c.agora + M.ARQ.dias_obra * 1440
    C.historico(c, 'Contratou a reforma de ' .. m.nome)
    CL.zap(c, nome, string.format('Combinado! Começo agora. Em %d dias eu te aviso. Enquanto isso o imóvel fica fechado.', M.ARQ.dias_obra), nil)
  elseif efeito == 'arq_recusar' and r.etapa == 'orcamento' then
    m.reforma = nil
    CL.zap(c, nome, 'Sem problemas! Se mudar de ideia, é só me chamar de novo pelo app Imóveis.', nil)
  elseif efeito == 'arq_depois' and r.etapa == 'cobrar' then
    CL.zap(c, nome, 'Tudo bem. Você paga pelo app Imóveis, em Meus imóveis, quando puder.', nil)
  end
  return 'Mensagem enviada.'
end

-- Chamado a cada minuto: termina a obra e cobra.
function M.tickObras(c)
  for _, m in ipairs(est(c).lista) do
    local r = m.reforma
    if r and r.etapa == 'obra' and c.agora >= r.fim then
      r.etapa = 'cobrar'
      CL.zap(c, M.ARQ.nome, string.format('A obra de %s terminou e ficou linda! O valor combinado é $%s. Você já pode entrar; pague pelo app Imóveis.', m.nome, U.dinheiro(r.orcamento)), {
        { 'Vou pagar agora', 'arq_depois' }, { 'Pago mais tarde', 'arq_depois' } })
    end
  end
end

function M.pagarArquiteto(c, id, carteira)
  local m = M.achar(c, id)
  if not m or not m.reforma or m.reforma.etapa ~= 'cobrar' then return false, 'Não há cobrança da arquiteta.' end
  local r = m.reforma
  local ok, msg = B.pagar(c, r.orcamento, 'Reforma: ' .. m.nome, carteira, 'debito')
  if not ok then return false, 'Saldo insuficiente para pagar a arquiteta ($' .. U.dinheiro(r.orcamento) .. ').' end
  m.estilo, m.escopo = r.estilo, r.escopo
  r.etapa = 'pronta'
  C.historico(c, 'Reformou ' .. m.nome .. ' (' .. M.ARQ.estilos[r.estilo] .. ')')
  CL.zap(c, M.ARQ.nome, 'Pagamento recebido, obrigada! Aproveite a casa nova.', nil)
  return true, string.format('Reforma paga: $%s. O imóvel valorizou %d%%.', U.dinheiro(r.orcamento), M.ARQ.valoriza[r.estilo] * 100)
end


return M
