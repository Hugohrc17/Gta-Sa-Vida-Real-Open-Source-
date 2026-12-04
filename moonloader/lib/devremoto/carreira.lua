-- devremoto/carreira.lua - Núcleo da carreira: estado, níveis, contratos, satisfação, marcos.
-- Lógica pura (sem funções do jogo). Dinheiro a creditar vai para c._pagar (o script do jogo paga).
--
-- Emprego: { empresa, area, nivel, mercado, moeda ('BRL'|'USD'), salario (bruto mensal na moeda),
--            contrato ('CLT'|'PJ'), jornada (h/dia), vr, saude, desde_dia, exp_empresa,
--            satisfacao, advertencias, prox_avaliacao (meses), prox_13 (meses) }

local D = require 'devremoto.dados'
local U = require 'devremoto.util'
local Email = require 'devremoto.email'

local M = { dados = D, util = U }

local NIVEL = {}
for i, n in ipairs(D.niveis) do NIVEL[n.id] = { i = i, def = n } end
M.NIVEL = NIVEL

------------------------------------------------------------------------
-- Estado
------------------------------------------------------------------------
function M.novoEstado()
  return {
    versao = 3,
    dia = 1, agora = 1440 + 8 * 60,
    minutos_hoje = 0, faltas_seguidas = 0,
    exp = 0, exp_areas = {},
    atributos = { ingles = 0, reputacao = D.reputacao_inicial, energia = 100 },
    inventario = { cafe = 2 },
    upgrades = {},
    vagas = {}, vagas_dia = 0,
    freelas = {}, freelas_dia = 0,
    candidaturas = {}, proximo_cand = 0,
    email = { proximo_id = 0, mensagens = {} },
    proxima_oferta = 0,
    centavos = 0, total_ganho = 0, salario_mes = 0,
    historico = {}, extrato = {},
    bloqueio_ate = 0, proxima_tarefa = 0,
    boas_vindas = false,
  }
end

function M.historico(c, texto)
  table.insert(c.historico, 1, { dia = c.dia, texto = texto })
  while #c.historico > 20 do table.remove(c.historico) end
end

-- Credita dinheiro (inteiro) para o jogo pagar e registra no extrato.
function M.creditar(c, valor, desc)
  valor = math.floor(valor)
  if valor == 0 then return end
  c._pagar = (c._pagar or 0) + valor
  if valor > 0 then c.total_ganho = c.total_ganho + valor end
  if desc then M.extratoAdd(c, valor, desc) end
end

-- Linha no extrato com sinal (negativo = débito; quem tira o dinheiro é o script do jogo).
-- Com o banco ativo, tudo vai para o extrato do Ipê Bank.
function M.extratoAdd(c, valor, desc)
  local lista = c.banco and c.banco.extrato or c.extrato
  table.insert(lista, 1, { dia = c.dia, valor = math.floor(valor), desc = desc,
    cat = valor >= 0 and 'entrada' or 'compra' })
  while #lista > 60 do table.remove(lista) end
end

-- Lança no extrato o salário acumulado do dia (pago minuto a minuto).
-- O salário é pago 1x por mês (a cada D.dias_por_mes dias de jogo): o que você ganha trabalhando vai acumulando em salario_mes.
function M.fecharSalarioDia(c)
  c.salario_hoje = 0
end

-- Paga o salário acumulado do mês de uma vez (dia de conta, demissão ou pedido de demissão). Retorna o valor pago.
function M.pagarSalarioMes(c, desc)
  local v = math.floor(c.salario_mes or 0)
  c.salario_mes = 0
  if v > 0 then M.creditar(c, v, desc or ('Salário - ' .. (c.emprego and c.emprego.empresa or 'mês'))) end
  return v
end

function M.pegarPagamento(c)
  local v = c._pagar or 0
  c._pagar = 0
  return v
end

------------------------------------------------------------------------
-- Experiência e nível
------------------------------------------------------------------------
function M.meses(c) return math.floor(c.exp / D.minutos_por_mes) end

function M.nomeNivel(id) return NIVEL[id] and NIVEL[id].def.nome or tostring(id) end

function M.nivelProfissional(c)
  local meses, atual = M.meses(c), D.niveis[1].id
  for _, n in ipairs(D.niveis) do
    if meses >= n.meses then atual = n.id end
  end
  return atual
end

function M.indiceNivel(id) return NIVEL[id].i end

function M.progressoNivel(c)
  local idx = NIVEL[M.nivelProfissional(c)].i
  local prox = D.niveis[idx + 1]
  if not prox then return 1, 0, nil end
  local ini = D.niveis[idx].meses * D.minutos_por_mes
  local fim = prox.meses * D.minutos_por_mes
  return U.clamp((c.exp - ini) / (fim - ini), 0, 1), math.ceil((fim - c.exp) / D.minutos_por_mes), prox
end

function M.mesesArea(c, area) return math.floor((c.exp_areas[area] or 0) / D.minutos_por_mes) end

function M.nomeIngles(n) return D.ingles_nomes[n] or '?' end

-- Idiomas: o inglês fica em atributos.ingles (saves antigos); os outros em atributos.idiomas[id].
function M.nivelIdioma(c, id)
  if id == nil or id == 'ingles' then return c.atributos.ingles or 0 end
  return (c.atributos.idiomas or {})[id] or 0
end
function M.setNivelIdioma(c, id, n)
  if id == nil or id == 'ingles' then c.atributos.ingles = n return end
  c.atributos.idiomas = c.atributos.idiomas or {}
  c.atributos.idiomas[id] = n
end
function M.nomeIdioma(id) return D.idiomas_nome[id or 'ingles'] or '?' end
-- idioma exigido por uma vaga/emprego (vagas antigas de 'gringa' não tinham o campo)
function M.idiomaDe(v) return v.idioma or (v.mercado == 'gringa' and 'ingles') or nil end
function M.moeda(cod) return D.moedas[cod or 'BRL'] or D.moedas.BRL end
function M.mercado(m) return D.mercados[m or 'local'] or D.mercados['local'] end

------------------------------------------------------------------------
-- Dinheiro do contrato
------------------------------------------------------------------------
function M.brutoJogo(emp)
  local cb = M.moeda(emp.moeda).cambio
  if cb ~= 1 then return emp.salario * cb end
  return emp.salario
end

function M.liquidoMensal(emp)
  return M.brutoJogo(emp) * (D.liquido[emp.contrato] or 1) + (emp.vr or 0)
end

-- O salário é mensal e o mês tem D.dias_por_mes dias de jogo: trabalhar a jornada todo dia por um mês rende o salário.
function M.ganhoPorHora(emp) return M.liquidoMensal(emp) / (emp.jornada * D.dias_por_mes) end

-- Dia de vencimento das contas (parcelas, seguro, assinaturas, rendimentos): 1 por mês.
function M.diaDeConta(c) return c.dia % D.dias_por_mes == 0 end
function M.diasParaConta(c) return D.dias_por_mes - (c.dia % D.dias_por_mes) end

function M.textoSalario(emp)
  local base
  local m = M.moeda(emp.moeda)
  if m.cambio ~= 1 then
    base = string.format('%s %s/mês (x%s = $%s)', m.simb, U.dinheiro(emp.salario), tostring(m.cambio), U.dinheiro(M.brutoJogo(emp)))
  else
    base = string.format('R$ %s/mês', U.dinheiro(emp.salario))
  end
  return base
end

function M.textoBeneficios(emp)
  local partes = { emp.contrato, string.format('%dh/dia', emp.jornada) }
  if emp.vr and emp.vr > 0 then partes[#partes + 1] = 'VR R$ ' .. U.dinheiro(emp.vr) end
  if emp.saude then partes[#partes + 1] = 'Plano de saúde' end
  if emp.contrato == 'CLT' then partes[#partes + 1] = '13º + férias' end
  if emp.bonus_assinatura and emp.bonus_assinatura > 0 then
    partes[#partes + 1] = 'Bônus de entrada $' .. U.dinheiro(emp.bonus_assinatura)
  end
  return table.concat(partes, ' · ')
end

function M.mesesNaEmpresa(emp) return math.floor((emp.exp_empresa or 0) / D.minutos_por_mes) end

------------------------------------------------------------------------
-- Reputação e satisfação
------------------------------------------------------------------------
function M.ajustarReputacao(c, delta)
  c.atributos.reputacao = U.clamp(c.atributos.reputacao + delta, 0, 100)
end

function M.ajustarEnergia(c, delta)
  c.atributos.energia = U.clamp(c.atributos.energia + delta, 0, 100)
end

local demitir -- forward

function M.ajustarSatisfacao(c, delta, eventos)
  local emp = c.emprego
  if not emp then return end
  emp.satisfacao = U.clamp(emp.satisfacao + delta, 0, 100)
  if emp.satisfacao <= 10 then demitir(c, 'desempenho', eventos) end
end

------------------------------------------------------------------------
-- Entrar e sair de empregos
------------------------------------------------------------------------
function M.contratar(c, p)
  local anterior = c.emprego
  if anterior and M.mesesNaEmpresa(anterior) < 3 then
    M.ajustarReputacao(c, -5)
    M.historico(c, 'Saiu cedo da ' .. anterior.empresa .. ' (-5 reputação)')
  end
  c.emprego = {
    empresa = p.empresa, area = p.area, nivel = p.nivel, mercado = p.mercado, moeda = p.moeda,
    salario = p.salario, contrato = p.contrato, jornada = p.jornada, vr = p.vr or 0, saude = p.saude or false,
    desde_dia = c.dia, exp_empresa = 0, satisfacao = D.satisfacao_inicial, advertencias = 0,
    prox_avaliacao = D.avaliacao_cada_meses, prox_13 = 12,
  }
  c.freela = nil
  c.faltas_seguidas = 0
  if p.bonus_assinatura and p.bonus_assinatura > 0 then
    M.creditar(c, p.bonus_assinatura, 'Bônus de contratação - ' .. p.empresa)
  end
  M.historico(c, string.format('Contratado: %s (%s %s)', p.empresa, p.area, M.nomeNivel(p.nivel)))
  Email.enviar(c, {
    de = 'rh@' .. (D.dominios[p.empresa] or 'empresa.com'), tipo = 'info',
    assunto = 'Bem-vindo(a) à ' .. p.empresa .. '!',
    corpo = string.format('Seu acesso foi liberado. Cargo: Dev %s %s.\nSalário: %s\n%s\n\n'
      .. 'Inicie o expediente pelo PC. Lembre-se: entregue as tarefas no prazo e evite faltar.',
      p.area, M.nomeNivel(p.nivel), M.textoSalario(p), M.textoBeneficios(p)),
  })
  return anterior
end

function M.pedirDemissao(c)
  local emp = c.emprego
  if not emp then return false, 'Você não está empregado.' end
  if M.mesesNaEmpresa(emp) < 3 then M.ajustarReputacao(c, -5) end
  M.pagarSalarioMes(c, 'Saldo de salário - ' .. emp.empresa)
  c.emprego = nil
  M.historico(c, 'Pediu demissão: ' .. emp.empresa)
  return true, string.format('Você pediu demissão da %s.', emp.empresa)
end

demitir = function(c, motivo, eventos)
  local emp = c.emprego
  if not emp then return end
  M.pagarSalarioMes(c, 'Saldo de salário - ' .. emp.empresa)
  c.emprego = nil
  local corpo, assunto
  if motivo == 'layoff' then
    assunto = 'Comunicado: reestruturação'
    corpo = 'Infelizmente a empresa passou por um layoff e sua posição foi encerrada.'
    if emp.contrato == 'CLT' then
      local rescisao = M.liquidoMensal(emp)
      M.creditar(c, rescisao, 'Rescisão - ' .. emp.empresa)
      corpo = corpo .. string.format('\nComo você era CLT, recebeu a rescisão: $%s.', U.dinheiro(rescisao))
    else
      corpo = corpo .. '\nComo PJ, não há rescisão.'
    end
    M.historico(c, 'Layoff na ' .. emp.empresa)
  else
    assunto = 'Desligamento'
    corpo = 'Após avaliar seu desempenho, decidimos encerrar seu contrato.'
    M.ajustarReputacao(c, -10)
    M.historico(c, 'Demitido por desempenho: ' .. emp.empresa .. ' (-10 reputação)')
  end
  Email.enviar(c, { de = 'rh@' .. (D.dominios[emp.empresa] or 'empresa.com'), tipo = 'demissao',
    assunto = assunto, corpo = corpo })
  if eventos then eventos[#eventos + 1] = (motivo == 'layoff' and 'LAYOFF! ' or 'DEMITIDO! ') .. emp.empresa end
end
M.demitir = demitir

------------------------------------------------------------------------
-- Marcos: promoção, avaliação, 13º
------------------------------------------------------------------------
local function promocao(c, eventos)
  local emp = c.emprego
  local nivel = M.nivelProfissional(c)
  if NIVEL[nivel].i <= NIVEL[emp.nivel].i then return end
  local faixa = D.faixas[emp.mercado][nivel]
  local novo = U.arredondar(emp.salario * 1.35, 100)
  if faixa then
    local piso = faixa[1] * ((emp.contrato == 'PJ' and emp.mercado == 'local') and D.bonus_pj or 1)
    novo = math.max(novo, U.arredondar(piso, 100))
  end
  local antigo = emp.salario
  emp.nivel, emp.salario = nivel, novo
  M.ajustarReputacao(c, 3)
  M.historico(c, string.format('Promovido a %s na %s', M.nomeNivel(nivel), emp.empresa))
  local simb = M.moeda(emp.moeda).simb
  local txt = string.format('PROMOÇÃO! Você agora é %s. Salário: %s %s -> %s %s',
    M.nomeNivel(nivel), simb, U.dinheiro(antigo), simb, U.dinheiro(novo))
  eventos[#eventos + 1] = txt
  Email.enviar(c, { de = 'rh@' .. (D.dominios[emp.empresa] or 'empresa.com'), tipo = 'info',
    assunto = 'Parabéns pela promoção!', corpo = txt })
end

local function avaliacao(c, eventos, rng)
  local emp = c.emprego
  local s = emp.satisfacao
  local simb = M.moeda(emp.moeda).simb
  local corpo, assunto
  if s >= 80 then
    local pct = U.sortearInt(rng, 10, 15)
    local antigo = emp.salario
    emp.salario = U.arredondar(emp.salario * (1 + pct / 100), 50)
    M.ajustarReputacao(c, 3)
    assunto = 'Avaliação: EXCELENTE'
    corpo = string.format('Seu desempenho foi excelente! Aumento de %d%%: %s %s -> %s %s.',
      pct, simb, U.dinheiro(antigo), simb, U.dinheiro(emp.salario))
  elseif s >= 55 then
    local pct = U.sortearInt(rng, 3, 6)
    local antigo = emp.salario
    emp.salario = U.arredondar(emp.salario * (1 + pct / 100), 50)
    M.ajustarReputacao(c, 1)
    assunto = 'Avaliação: BOA'
    corpo = string.format('Bom trabalho. Reajuste de %d%%: %s %s -> %s %s.',
      pct, simb, U.dinheiro(antigo), simb, U.dinheiro(emp.salario))
  elseif s >= 35 then
    assunto = 'Avaliação: REGULAR'
    corpo = 'Seu desempenho está abaixo do esperado. Sem reajuste desta vez. Precisamos de mais entregas.'
  else
    emp.advertencias = emp.advertencias + 1
    assunto = 'Avaliação: ADVERTÊNCIA (' .. emp.advertencias .. '/2)'
    corpo = 'Seu desempenho está ruim. Com 2 advertências o contrato será encerrado.'
  end
  Email.enviar(c, { de = 'gestor@' .. (D.dominios[emp.empresa] or 'empresa.com'), tipo = 'avaliacao',
    assunto = assunto, corpo = corpo })
  eventos[#eventos + 1] = assunto
  M.historico(c, assunto .. ' - ' .. emp.empresa)
  if emp.advertencias >= 2 then demitir(c, 'desempenho', eventos) end
end

local function decimoTerceiro(c, eventos)
  local emp = c.emprego
  local liquido = M.liquidoMensal(emp)
  local valor = liquido + liquido / 3
  M.creditar(c, valor, '13º salário + 1/3 de férias - ' .. emp.empresa)
  eventos[#eventos + 1] = string.format('13º + férias recebidos: $%s', U.dinheiro(valor))
end

function M.verificarMarcos(c, eventos, rng)
  if not c.emprego then return end
  promocao(c, eventos)
  local emp = c.emprego
  if not emp then return end
  local meses = M.mesesNaEmpresa(emp)
  if meses >= emp.prox_avaliacao then
    emp.prox_avaliacao = emp.prox_avaliacao + D.avaliacao_cada_meses
    avaliacao(c, eventos, rng)
  end
  emp = c.emprego
  if emp and emp.contrato == 'CLT' and meses >= emp.prox_13 then
    emp.prox_13 = emp.prox_13 + 12
    decimoTerceiro(c, eventos)
  end
end

------------------------------------------------------------------------
-- Virada do dia (faltas e layoff)
------------------------------------------------------------------------
function M.virarDia(c, rng, eventos)
  local emp = c.emprego
  if emp then
    if c.minutos_hoje < 60 and c.falta_avisada ~= c.dia then
      c.faltas_seguidas = c.faltas_seguidas + 1
      if c.faltas_seguidas > D.faltas_toleradas then
        M.ajustarSatisfacao(c, -D.penalidade_falta, eventos)
        eventos[#eventos + 1] = 'Você faltou ao trabalho. Satisfação do chefe caiu.'
      end
    else
      c.faltas_seguidas = 0
    end
    emp = c.emprego
    if emp then
      local chance = D.layoff_chance_dia[emp.mercado] or 0.01
      if emp.satisfacao >= 70 then chance = chance / 2 end
      if rng() < chance then demitir(c, 'layoff', eventos) end
    end
  end
  c.dia = c.dia + 1
  c.minutos_hoje = 0
end

return M
