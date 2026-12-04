-- devremoto/documentos.lua - Documentos e trânsito: CNH (autoescola, prova teórica e prática), IPVA, licenciamento,
-- multas, pontos, suspensão e apreensão do carro. Lógica pura; o script do jogo só avisa quando o jogador dirige.
--
-- Tempo: 1 dia de jogo = 1 mês; 12 dias = 1 ano. Valores em R$ (no jogo R$ 1 = $1), baseados no que se paga hoje em SP.
--
-- c.docs = { nome, cnh = { numero, categoria, emitida, validade, status = 'ok'|'suspensa', suspensa_ate } | nil,
--            processo = { etapa = 'teorica'|'pratica', liberada = dia, aulas, tent_teorica, tent_pratica } | nil,
--            pontos = { { dia, pts } }, multas = { { id, carro, placa, desc, valor, pts, dia, desc_ate, vence, paga, recorreu } },
--            proxima_multa, fiscal_ate }
-- carro.docs = { ipva_ate, lic_ate }   (regular enquanto c.dia <= data)   carro.apreendido, carro.apreendido_dia

local C = require 'devremoto.carreira'
local B = require 'devremoto.banco'
local Email = require 'devremoto.email'
local U = C.util

local M = {}

M.MES = C.dados.dias_por_mes        -- dias de jogo em 1 mês financeiro
M.ANO = 12 * M.MES               -- dias de jogo em 1 ano
M.LIMITE_KMH = 80                -- limite de velocidade do jogo (via urbana)
-- Radares fixos (x, y aproximados; o jogo ajusta para a pista mais próxima). Só multam quem passa por eles acima do limite.
M.RAIO_RADAR = 28
M.RADARES = {
  { -1800, 880 }, { -2290, -110 }, { -1660, 1190 }, { -2020, -200 }, { -2640, 600 },
  { 2495, -1640 }, { 1950, -1780 }, { 1530, -1695 }, { 1340, -740 }, { 1000, -1360 }, { 2150, -1170 },
  { 700, -540 }, { -200, -120 },
  { 2030, 1290 }, { 2200, 1700 }, { 1450, 2200 },
}
M.CHANCE_RADAR = 0.008           -- por segundo acima do limite (+10%)
M.CHANCE_BLITZ = 0.0015          -- por segundo dirigindo irregular
M.COOLDOWN_FISCAL = 120          -- minutos de jogo entre duas autuações
M.PONTOS_LIMITE = 20
M.IPVA_TAXA = 0.04               -- do valor do carro, por ano
M.IPVA_DESCONTO = 0.03           -- à vista, antes de vencer
M.LICENCIAMENTO = 191
M.CNH = { matricula = 1900, exames = 330, taxas = 200, aula = 110, max_aulas = 20, reteorica = 120, repratica = 150,
          renovacao = 270, medico = 180, validade_anos = 10 }
M.MULTA = { desconto = 0.40, atraso = 0.10, dias_desconto = 2, dias_vencer = 5 }
M.PATIO = { base = 1100, diaria = 120 }
M.PROVA = { questoes = 10, minimo = 7 }

M.TIPOS = {
  radar_media    = { desc = 'Excesso de velocidade (até 20%)', valor = 130.16, pts = 4 },
  radar_grave    = { desc = 'Excesso de velocidade (20% a 50%)', valor = 195.23, pts = 5 },
  radar_gravissima = { desc = 'Excesso de velocidade (mais de 50%)', valor = 880.41, pts = 7, suspende = true },
  sem_cnh        = { desc = 'Dirigir sem habilitação', valor = 880.41, pts = 0, apreende = true },
  suspensa       = { desc = 'Dirigir com a CNH suspensa', valor = 880.41, pts = 7, apreende = true },
  vencida        = { desc = 'Dirigir com a CNH vencida', valor = 293.47, pts = 7, apreende = true },
  licenciamento  = { desc = 'Licenciamento atrasado', valor = 195.23, pts = 5, apreende = true },
}

function M.garantir(c)
  c.docs = c.docs or {}
  local d = c.docs
  d.nome = d.nome or 'Carl Johnson'
  d.pontos = d.pontos or {}
  d.multas = d.multas or {}
  d.proxima_multa = d.proxima_multa or 0
  d.fiscal_ate = d.fiscal_ate or 0
end

------------------------------------------------------------------------
-- Pagamento (uma função só: conta, depois dinheiro; ou crédito)
------------------------------------------------------------------------
local function pagar(c, valor, desc, carteira, meio)
  return B.pagar(c, valor, desc, carteira, meio or 'debito')
end

------------------------------------------------------------------------
-- CNH
------------------------------------------------------------------------
function M.cnhValida(c)
  local h = c.docs and c.docs.cnh
  if not h then return false, 'sem_cnh' end
  if h.status == 'suspensa' then return false, 'suspensa' end
  if c.dia > h.validade then return false, 'vencida' end
  return true
end

local MOTIVOS = { sem_cnh = 'Você não tem CNH.', suspensa = 'Sua CNH está suspensa.', vencida = 'Sua CNH está vencida.' }
function M.motivoCnh(motivo) return MOTIVOS[motivo] end

function M.pontos(c)
  local total = 0
  for _, p in ipairs(c.docs.pontos) do
    if p.dia > c.dia - M.ANO then total = total + p.pts end
  end
  return total
end

function M.custoMatricula() return M.CNH.matricula + M.CNH.exames + M.CNH.taxas end

function M.matricular(c, carteira, meio)
  M.garantir(c)
  local d = c.docs
  if d.cnh then return false, 'Você já tem CNH.' end
  if d.processo then return false, 'Você já está matriculado na autoescola.' end
  local ok, msg = pagar(c, M.custoMatricula(), 'Autoescola: matrícula, exames e taxas', carteira, meio)
  if not ok then return false, msg end
  d.processo = { etapa = 'teorica', liberada = c.dia + 1, aulas = 0, tent_teorica = 0, tent_pratica = 0 }
  C.historico(c, 'Matriculou-se na autoescola')
  return true, 'Matrícula feita! As aulas teóricas levam 1 dia (mês de jogo). Depois você faz a prova teórica.'
end

-- Banco de questões (estilo prova do Detran). opcoes[correta] é a certa.
M.QUESTOES = {
  { 'Num cruzamento sem sinalização, quem tem a preferência?', { 'Quem vem pela direita', 'Quem vem pela esquerda', 'O veículo mais rápido' }, 1 },
  { 'Em via local, o limite máximo de velocidade é de:', { '20 km/h', '30 km/h', '50 km/h' }, 2 },
  { 'A placa vermelha de formato octogonal (R-1) significa:', { 'Dê a preferência', 'Pare', 'Proibido estacionar' }, 2 },
  { 'O semáforo com luz amarela piscante indica:', { 'Pare imediatamente', 'Atenção, redobre o cuidado', 'Via livre, acelere' }, 2 },
  { 'O uso do cinto de segurança é obrigatório para:', { 'Apenas o motorista', 'Motorista e passageiro da frente', 'Todos os ocupantes do veículo' }, 3 },
  { 'Ultrapassar em faixa dupla contínua amarela é:', { 'Permitido com buzina', 'Proibido', 'Permitido à noite' }, 2 },
  { 'Dirigir sob efeito de álcool é:', { 'Tolerado em pequenas doses', 'Infração gravíssima, com suspensão da CNH', 'Permitido depois de comer' }, 2 },
  { 'A distância de segurança entre veículos deve permitir:', { 'Frear sem colidir com o da frente', 'Ultrapassar mais fácil', 'Usar o celular com calma' }, 1 },
  { 'Usar o celular com a mão enquanto dirige é:', { 'Permitido parado no semáforo', 'Infração de trânsito', 'Permitido se for rápido' }, 2 },
  { 'Diante da faixa de pedestres, com pedestre atravessando, o condutor deve:', { 'Buzinar e passar', 'Dar preferência ao pedestre', 'Acelerar para passar antes' }, 2 },
  { 'Pneus carecas aumentam o risco de:', { 'Aquaplanagem e derrapagem', 'Economia de combustível', 'Barulho no painel' }, 1 },
  { 'Avançar o sinal vermelho é infração:', { 'Leve', 'Média', 'Gravíssima' }, 3 },
  { 'A CNH categoria B permite conduzir veículos de até:', { '8 lugares e 3.500 kg de peso bruto', '20 lugares', 'Qualquer caminhão' }, 1 },
  { 'A suspensão do direito de dirigir ocorre ao somar:', { '5 pontos em 12 meses', '10 pontos em 12 meses', '20 pontos em 12 meses (sem gravíssima)' }, 3 },
  { 'Ao ouvir a sirene de uma ambulância, você deve:', { 'Acelerar', 'Dar passagem, sinalizando e encostando', 'Manter a faixa e a velocidade' }, 2 },
  { 'É proibido estacionar:', { 'Em frente a saída de garagem', 'Em vaga demarcada', 'Em local permitido por placa' }, 1 },
  { 'Fumaça preta saindo do escapamento indica:', { 'Motor regulado', 'Necessidade de manutenção do motor', 'Combustível de qualidade' }, 2 },
  { 'Em uma rotatória, tem preferência:', { 'Quem vai entrar', 'Quem já está circulando nela', 'O veículo maior' }, 2 },
  { 'A seta deve ser acionada:', { 'Com antecedência, antes da manobra', 'Só depois de virar', 'Apenas à noite' }, 1 },
  { 'Ao estacionar em ladeira, o correto é:', { 'Deixar só o freio de mão', 'Usar freio de estacionamento e engatar marcha', 'Deixar o carro em ponto morto' }, 2 },
  { 'Uma criança de 5 anos deve viajar:', { 'No colo do adulto', 'No banco traseiro, em cadeirinha adequada', 'No banco da frente sem cinto' }, 2 },
  { 'Em acidente com vítimas, você deve:', { 'Sinalizar, chamar socorro e não mover feridos sem necessidade', 'Retirar todos do carro rapidamente', 'Sair do local' }, 1 },
  { 'Ao passar por uma lombada, o condutor deve:', { 'Manter a velocidade', 'Reduzir a velocidade', 'Frear apenas dentro dela' }, 2 },
  { 'A buzina deve ser usada:', { 'Para chamar atenção em qualquer situação', 'Apenas para advertir sobre perigo, de forma breve', 'Sempre ao ultrapassar na cidade' }, 2 },
  { 'Qual a distância mínima para estacionar antes de uma esquina?', { '5 metros do bordo do alinhamento', '1 metro', 'Não há distância mínima' }, 1 },
  { 'O farol baixo deve ficar aceso:', { 'Somente em túneis', 'De dia ou de noite nas rodovias', 'Apenas com chuva forte' }, 2 },
  { 'Ao ser parado em uma blitz, o condutor deve:', { 'Fugir', 'Parar e apresentar os documentos', 'Ignorar os agentes' }, 2 },
  { 'Ao ver o semáforo verde, mas o cruzamento está bloqueado:', { 'Entre mesmo assim', 'Aguarde para não obstruir a via', 'Buzine até liberar' }, 2 },
  { 'O licenciamento anual do veículo é:', { 'Opcional', 'Obrigatório para circular legalmente', 'Só para carros novos' }, 2 },
  { 'Quando a visibilidade está ruim por neblina, deve-se:', { 'Usar luz alta', 'Reduzir a velocidade e usar farol baixo/neblina', 'Acelerar para sair logo' }, 2 },
}

-- sorteia `n` questões distintas, devolve lista de índices
function M.sortearProva(rng, n)
  rng = rng or math.random
  n = n or M.PROVA.questoes
  local idx = {}
  for i = 1, #M.QUESTOES do idx[i] = i end
  for i = #idx, 2, -1 do
    local j = U.sortearInt(rng, 1, i)
    idx[i], idx[j] = idx[j], idx[i]
  end
  local r = {}
  for i = 1, math.min(n, #idx) do r[i] = idx[i] end
  return r
end

-- paga a reaplicação (da 2ª tentativa em diante) ao iniciar a prova teórica
function M.iniciarTeorica(c, carteira, meio)
  M.garantir(c)
  local pr = c.docs.processo
  if not pr or pr.etapa ~= 'teorica' then return false, 'Você não está na etapa da prova teórica.' end
  if c.dia < pr.liberada then return false, 'As aulas teóricas ainda não terminaram. Volte no próximo dia.' end
  if pr.tent_teorica >= 1 then
    local ok, msg = pagar(c, M.CNH.reteorica, 'Taxa de reaplicação da prova teórica', carteira, meio)
    if not ok then return false, msg end
  end
  return true
end

function M.resultadoTeorica(c, acertos, total)
  local pr = c.docs.processo
  if not pr or pr.etapa ~= 'teorica' then return false, 'Prova teórica indisponível.' end
  pr.tent_teorica = pr.tent_teorica + 1
  if acertos >= M.PROVA.minimo then
    pr.etapa = 'pratica'
    return true, string.format('Aprovado na prova teórica: %d de %d! Agora vêm as aulas e a prova prática.', acertos, total)
  end
  return false, string.format('Reprovado: %d de %d (mínimo %d). Você pode refazer pagando a taxa de $%d.', acertos, total,
    M.PROVA.minimo, M.CNH.reteorica)
end

function M.comprarAulas(c, n, carteira, meio)
  M.garantir(c)
  local pr = c.docs.processo
  if not pr or pr.etapa ~= 'pratica' then return false, 'As aulas práticas só começam depois da prova teórica.' end
  n = math.floor(n or 1)
  if pr.aulas + n > M.CNH.max_aulas then n = M.CNH.max_aulas - pr.aulas end
  if n <= 0 then return false, 'Você já fez todas as aulas disponíveis.' end
  local ok, msg = pagar(c, n * M.CNH.aula, string.format('Autoescola: %d aula(s) prática(s)', n), carteira, meio)
  if not ok then return false, msg end
  pr.aulas = pr.aulas + n
  return true, string.format('%d aula(s) feita(s). Total: %d.', n, pr.aulas)
end

function M.chancePratica(c)
  local pr = c.docs.processo
  return math.min(0.95, 0.30 + 0.035 * (pr and pr.aulas or 0))
end

local function numeroCnh(rng)
  local s = ''
  for _ = 1, 11 do s = s .. U.sortearInt(rng, 0, 9) end
  return s
end

function M.fazerPratica(c, carteira, meio, rng)
  rng = rng or math.random
  M.garantir(c)
  local d = c.docs
  local pr = d.processo
  if not pr or pr.etapa ~= 'pratica' then return false, 'A prova prática não está disponível.' end
  if pr.aulas < 2 then return false, 'Faça pelo menos 2 aulas práticas antes da prova.' end
  if pr.tent_pratica >= 1 then
    local ok, msg = pagar(c, M.CNH.repratica, 'Taxa de reaplicação da prova prática', carteira, meio)
    if not ok then return false, msg end
  end
  pr.tent_pratica = pr.tent_pratica + 1
  if rng() < M.chancePratica(c) then
    d.cnh = { numero = numeroCnh(rng), categoria = 'B', emitida = c.dia, validade = c.dia + M.CNH.validade_anos * M.ANO, status = 'ok' }
    d.processo = nil
    C.historico(c, 'Tirou a CNH categoria B')
    Email.enviar(c, { de = 'detran@sa.gov', tipo = 'info', assunto = 'Sua CNH foi emitida!',
      corpo = 'Parabéns! Você foi aprovado na prova prática.\n\nCNH categoria B, nº ' .. d.cnh.numero ..
        '\nValidade: 10 anos (' .. (10 * M.ANO) .. ' dias de jogo).\n\nDirija com responsabilidade: 20 pontos em 12 meses suspendem o direito de dirigir.' })
    return true, 'APROVADO! Sua CNH categoria B foi emitida.'
  end
  return false, string.format('Reprovado na prova prática (chance era %d%%). Faça mais aulas e tente de novo por $%d.',
    math.floor(M.chancePratica(c) * 100 + 0.5), M.CNH.repratica)
end

function M.custoRenovacao() return M.CNH.renovacao + M.CNH.medico end

function M.renovarCnh(c, carteira, meio)
  M.garantir(c)
  local h = c.docs.cnh
  if not h then return false, 'Você não tem CNH.' end
  if h.status == 'suspensa' then return false, 'CNH suspensa: espere o fim da suspensão.' end
  if c.dia < h.validade - 2 * M.MES then return false, 'A renovação só abre 2 meses antes de vencer.' end
  local ok, msg = pagar(c, M.custoRenovacao(), 'Renovação da CNH', carteira, meio)
  if not ok then return false, msg end
  h.validade = math.max(c.dia, h.validade) + M.CNH.validade_anos * M.ANO
  return true, 'CNH renovada por mais 10 anos.'
end

------------------------------------------------------------------------
-- Carro: IPVA e licenciamento
------------------------------------------------------------------------
function M.garantirCarro(c, car)
  if not car.docs then car.docs = { ipva_ate = c.dia + 3, lic_ate = c.dia + 3 } end
  return car.docs
end

-- carro recém-comprado vem emplacado e em dia por 1 ano
function M.carroNovo(c, car)
  car.docs = { ipva_ate = c.dia + M.ANO, lic_ate = c.dia + M.ANO }
end

function M.ipvaValor(c, car, valorCarro)
  local d = M.garantirCarro(c, car)
  local base = math.max(400, valorCarro * M.IPVA_TAXA)
  if c.dia <= d.ipva_ate then return math.ceil(base * (1 - M.IPVA_DESCONTO)), 'à vista com 3% de desconto' end
  local atraso = c.dia - d.ipva_ate
  return math.ceil(base * (1 + 0.20 + 0.01 * atraso)), string.format('em atraso há %d dia(s): multa de 20%% + juros', atraso)
end

function M.ipvaEmDia(c, car) return c.dia <= M.garantirCarro(c, car).ipva_ate end
function M.licEmDia(c, car) return c.dia <= M.garantirCarro(c, car).lic_ate end
function M.regular(c, car) return M.ipvaEmDia(c, car) and M.licEmDia(c, car) end

function M.pagarIpva(c, car, valorCarro, carteira, meio)
  local d = M.garantirCarro(c, car)
  if d.ipva_ate - c.dia > 2 * M.MES then return false, 'O IPVA do próximo ano só abre 2 meses antes de vencer.' end
  local valor = M.ipvaValor(c, car, valorCarro)
  local ok, msg = pagar(c, valor, 'IPVA ' .. (car.nome or ''), carteira, meio)
  if not ok then return false, msg end
  d.ipva_ate = math.max(d.ipva_ate, c.dia) + M.ANO
  return true, string.format('IPVA pago: $%s.', U.dinheiro(valor))
end

function M.multasVencidas(c)
  local n = 0
  for _, m in ipairs(c.docs.multas) do
    if not m.paga and c.dia > m.vence then n = n + 1 end
  end
  return n
end

function M.pagarLicenciamento(c, car, carteira, meio)
  local d = M.garantirCarro(c, car)
  if d.lic_ate - c.dia > 2 * M.MES then return false, 'O licenciamento só abre 2 meses antes de vencer.' end
  if M.multasVencidas(c) > 0 then return false, 'Há multas vencidas: pague-as antes de licenciar o carro.' end
  local ok, msg = pagar(c, M.LICENCIAMENTO, 'Licenciamento ' .. (car.nome or ''), carteira, meio)
  if not ok then return false, msg end
  d.lic_ate = math.max(d.lic_ate, c.dia) + M.ANO
  return true, string.format('Licenciamento pago: $%d.', M.LICENCIAMENTO)
end

------------------------------------------------------------------------
-- Multas e pontos
------------------------------------------------------------------------
function M.autuar(c, car, tipo)
  M.garantir(c)
  local t = M.TIPOS[tipo]
  if not t then return nil end
  local d = c.docs
  d.proxima_multa = d.proxima_multa + 1
  local m = { id = d.proxima_multa, carro = car and car.id or nil, placa = car and car.placa or '-', carro_nome = car and car.nome or '-',
    desc = t.desc, valor = t.valor, pts = t.pts, dia = c.dia, desc_ate = c.dia + M.MULTA.dias_desconto,
    vence = c.dia + M.MULTA.dias_vencer, paga = false, recorreu = false }
  table.insert(d.multas, 1, m)
  while #d.multas > 30 do table.remove(d.multas) end
  if t.pts > 0 and d.cnh then table.insert(d.pontos, { dia = c.dia, pts = t.pts, multa = m.id }) end
  local suspensa = false
  if d.cnh and d.cnh.status == 'ok' and (t.suspende or M.pontos(c) >= M.PONTOS_LIMITE) then
    d.cnh.status, d.cnh.suspensa_ate = 'suspensa', c.dia + 3
    suspensa = true
  end
  Email.enviar(c, { de = 'detran@sa.gov', tipo = 'info', assunto = 'Auto de infração: ' .. t.desc,
    corpo = string.format('Veículo %s (placa %s).\nInfração: %s\nValor: R$ %s%s\nVencimento: dia %d (com 40%% de desconto até o dia %d).%s',
      m.carro_nome, m.placa, t.desc, U.dinheiro(t.valor), t.pts > 0 and (' • ' .. t.pts .. ' pontos') or '', m.vence, m.desc_ate,
      suspensa and '\n\nSEU DIREITO DE DIRIGIR FOI SUSPENSO por 3 meses (dias de jogo).' or '') })
  return m, suspensa
end

-- valor a pagar hoje por uma multa
function M.valorMulta(c, m)
  if c.dia <= m.desc_ate and not m.recorreu then return math.ceil(m.valor * (1 - M.MULTA.desconto)), true end
  if c.dia <= m.vence then return math.ceil(m.valor), false end
  return math.ceil(m.valor * (1 + M.MULTA.atraso)), false
end

function M.acharMulta(c, id)
  for _, m in ipairs(c.docs.multas) do if m.id == id then return m end end
end

function M.pagarMulta(c, id, carteira, meio)
  local m = M.acharMulta(c, id)
  if not m or m.paga then return false, 'Multa não encontrada.' end
  local v = M.valorMulta(c, m)
  local ok, msg = pagar(c, v, 'Multa: ' .. m.desc, carteira, meio)
  if not ok then return false, msg end
  m.paga = true
  return true, string.format('Multa paga: $%s.', U.dinheiro(v))
end

-- Pontos na carteira: dá para pagar uma taxa de regularização (curso de reciclagem) e tirar os pontos de uma multa.
M.CUSTO_PONTO = 250
local function achaPonto(c, m)
  for i, p in ipairs(c.docs.pontos) do
    if p.multa == m.id or (p.multa == nil and p.dia == m.dia and p.pts == m.pts) then return i, p end
  end
end
function M.temPontos(c, m)
  return m.pts > 0 and not m.anulada and achaPonto(c, m) ~= nil and c.dia - m.dia < M.ANO
end
function M.custoTirarPontos(m) return m.pts * M.CUSTO_PONTO end
function M.tirarPontos(c, id, carteira, meio)
  local m = M.acharMulta(c, id)
  if not m then return false, 'Multa não encontrada.' end
  if not M.temPontos(c, m) then return false, 'Esta multa não tem pontos na carteira.' end
  local v = M.custoTirarPontos(m)
  local ok, msg = pagar(c, v, 'Curso de reciclagem (tirar ' .. m.pts .. ' pontos)', carteira, meio)
  if not ok then return false, msg end
  table.remove(c.docs.pontos, (achaPonto(c, m)))
  return true, string.format('Pontos removidos da carteira por $%s (%d pontos). Total agora: %d.', U.dinheiro(v), m.pts, M.pontos(c))
end
-- paga a multa e já tira os pontos
function M.pagarETirarPontos(c, id, carteira, meio)
  local m = M.acharMulta(c, id)
  if not m or m.paga then return false, 'Multa não encontrada.' end
  local ok, msg = M.pagarMulta(c, id, carteira, meio)
  if not ok then return false, msg end
  local ok2, msg2 = M.tirarPontos(c, id, carteira, meio)
  return true, msg .. (ok2 and (' ' .. msg2) or '')
end

-- recurso: 25% de chance de anular (tira os pontos); só uma vez por multa
function M.recorrer(c, id, rng)
  rng = rng or math.random
  local m = M.acharMulta(c, id)
  if not m or m.paga then return false, 'Multa não encontrada.' end
  if m.recorreu then return false, 'Você já recorreu desta multa.' end
  m.recorreu = true
  if rng() < 0.25 then
    m.paga = true
    m.anulada = true
    local d = c.docs
    for i = #d.pontos, 1, -1 do
      if d.pontos[i].dia == m.dia and d.pontos[i].pts == m.pts then table.remove(d.pontos, i) break end
    end
    return true, 'Recurso aceito! A multa foi anulada e os pontos devolvidos.'
  end
  return false, 'Recurso negado. O desconto de 40% não vale mais para esta multa.'
end

function M.multasAbertas(c)
  local r = {}
  for _, m in ipairs(c.docs.multas) do if not m.paga then r[#r + 1] = m end end
  return r
end

------------------------------------------------------------------------
-- Fiscalização (chamada pelo script a cada segundo dirigindo)
------------------------------------------------------------------------
-- irregularidades que a polícia pode flagrar, da mais grave para a menos grave
function M.irregularidades(c, car)
  M.garantir(c)
  local r = {}
  local ok, motivo = M.cnhValida(c)
  if not ok then r[#r + 1] = motivo end
  if car and not M.licEmDia(c, car) then r[#r + 1] = 'licenciamento' end
  return r
end

local function tipoRadar(vel)
  if vel > M.LIMITE_KMH * 1.5 then return 'radar_gravissima' end
  if vel > M.LIMITE_KMH * 1.2 then return 'radar_grave' end
  return 'radar_media'
end

-- d = { vel = km/h, carro = carro da garagem (ou nil), segundos = 1 }.
-- Retorna nil ou { tipo, multa, suspensa, apreender }
function M.fiscalizar(c, d, rng)
  rng = rng or math.random
  M.garantir(c)
  local dc = c.docs
  if c.agora < dc.fiscal_ate then return nil end
  local seg = d.segundos or 1
  local tipo
  if d.radar_perto ~= nil then   -- jogo real: radar só nos pontos fixos
    if d.radar_perto and d.vel > M.LIMITE_KMH * 1.1 then tipo = tipoRadar(d.vel) end
  elseif d.vel > M.LIMITE_KMH * 1.1 and rng() < M.CHANCE_RADAR * seg then tipo = tipoRadar(d.vel) end
  if not tipo then
    local irr = M.irregularidades(c, d.carro)
    if #irr > 0 and rng() < M.CHANCE_BLITZ * seg then tipo = irr[1] end
  end
  if not tipo then return nil end
  dc.fiscal_ate = c.agora + M.COOLDOWN_FISCAL
  local m, suspensa = M.autuar(c, d.carro, tipo)
  return { tipo = tipo, multa = m, suspensa = suspensa, apreender = M.TIPOS[tipo].apreende and d.carro ~= nil }
end

------------------------------------------------------------------------
-- Apreensão
------------------------------------------------------------------------
function M.apreender(c, car)
  car.apreendido, car.apreendido_dia = true, c.dia
end

function M.custoPatio(c, car)
  local dias = math.min(10, math.max(0, c.dia - (car.apreendido_dia or c.dia)))
  return M.PATIO.base + dias * M.PATIO.diaria
end

function M.liberar(c, car, carteira, meio)
  if not car.apreendido then return false, 'O carro não está no pátio.' end
  local valor = M.custoPatio(c, car)
  local ok, msg = pagar(c, valor, 'Pátio: liberação do ' .. (car.nome or 'carro'), carteira, meio)
  if not ok then return false, msg end
  car.apreendido, car.apreendido_dia = nil, nil
  return true, string.format('Carro liberado por $%s. Ele está esperando na sua frente.', U.dinheiro(valor))
end

------------------------------------------------------------------------
-- Virada do dia: lembretes, fim de suspensão, validade
------------------------------------------------------------------------
function M.novoDia(c, carros)
  M.garantir(c)
  local d = c.docs
  local ev = {}
  for i = #d.pontos, 1, -1 do                                 -- pontos de mais de 12 meses saem
    if d.pontos[i].dia <= c.dia - M.ANO then table.remove(d.pontos, i) end
  end
  local h = d.cnh
  if h then
    if h.status == 'suspensa' and c.dia >= (h.suspensa_ate or 0) then
      h.status, h.suspensa_ate = 'ok', nil
      ev[#ev + 1] = 'Sua CNH foi reabilitada: você já pode dirigir.'
    end
    if c.dia == h.validade - 2 * M.MES then
      ev[#ev + 1] = 'Sua CNH vence em 2 meses: renove no app Meu Carro.'
    elseif c.dia == h.validade + 1 then
      ev[#ev + 1] = 'Sua CNH VENCEU. Renove antes de dirigir.'
    end
  end
  for _, m in ipairs(d.multas) do
    if not m.paga and c.dia == m.vence + 1 then ev[#ev + 1] = 'Multa vencida (' .. m.desc .. '): ficou 10% mais cara.' end
  end
  for _, car in ipairs(carros or {}) do
    local cd = M.garantirCarro(c, car)
    if c.dia == cd.ipva_ate - 2 * M.MES then
      ev[#ev + 1] = string.format('IPVA do %s vence em 2 meses.', car.nome)
    elseif c.dia == cd.ipva_ate + 1 then
      ev[#ev + 1] = string.format('IPVA do %s VENCEU: multa de 20%% + juros.', car.nome)
    end
    if c.dia == cd.lic_ate - 2 * M.MES then
      ev[#ev + 1] = string.format('Licenciamento do %s vence em 2 meses.', car.nome)
    elseif c.dia == cd.lic_ate + 1 then
      ev[#ev + 1] = string.format('Licenciamento do %s VENCEU: dirigir assim dá multa e apreensão.', car.nome)
    end
  end
  return ev
end

return M
