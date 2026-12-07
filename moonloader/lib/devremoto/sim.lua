-- devremoto/sim.lua - Orquestra a simulação: inicialização/migração, ticks por minuto e virada do dia.

local C = require 'devremoto.carreira'
local P = require 'devremoto.processo'
local T = require 'devremoto.trabalho'
local Email = require 'devremoto.email'
local B = require 'devremoto.banco'
local CL = require 'devremoto.celular_logica'
local LV = require 'devremoto.loja_virtual'
local CR = require 'devremoto.carros'
local Doc = require 'devremoto.documentos'
local Imo = require 'devremoto.imoveis'
local Nam = require 'devremoto.namoro'
local Nec = require 'devremoto.necessidades'
local Laz = require 'devremoto.atividades'
local D, U = C.dados, C.util

local M = {}

-- Converte a carreira da v0.2 (minutos_trabalhados, emprego simples) para o formato atual.
local function migrarV2(c)
  if c.versao and c.versao >= 3 then return end
  c.exp = c.exp or c.minutos_trabalhados or 0
  c.minutos_trabalhados = nil
  c.centavos = c.centavos or c.centavos_pendentes or 0
  c.centavos_pendentes = nil
  c.vagas, c.vagas_dia = {}, 0
  local e = c.emprego
  if e then
    e.contrato = e.contrato or (e.mercado == 'gringa' and 'PJ' or 'CLT')
    e.jornada = e.jornada or 8
    e.vr = e.vr or 0
    e.saude = e.saude or false
    e.exp_empresa = e.exp_empresa or e.minutos_na_empresa or 0
    e.minutos_na_empresa = nil
    e.satisfacao = e.satisfacao or D.satisfacao_inicial
    e.advertencias = e.advertencias or 0
    local meses = C.mesesNaEmpresa(e)
    e.prox_avaliacao = e.prox_avaliacao or (math.floor(meses / D.avaliacao_cada_meses) + 1) * D.avaliacao_cada_meses
    e.prox_13 = e.prox_13 or (math.floor(meses / 12) + 1) * 12
  end
  c.versao = 3
end

function M.inicializar(c, rng)
  rng = rng or math.random
  migrarV2(c)
  U.preencher(c, C.novoEstado())
  B.garantir(c)
  CL.garantir(c)
  LV.garantir(c)
  CR.garantir(c)
  Doc.garantir(c)
  Imo.garantir(c)
  Nam.garantir(c, rng)
  Nec.garantir(c)
  Laz.garantir(c)
  LV.garantirEstoque(c, rng)
  P.garantirDia(c, rng)
  if not c.boas_vindas then
    c.boas_vindas = true
    Email.enviar(c, { de = 'sistema@devos.app', tipo = 'info', assunto = 'Bem-vindo ao DevOS!',
      corpo = 'Este é seu computador de trabalho.\n\n'
        .. '- Vagas: candidate-se a vagas do seu nível. O processo tem triagem, teste técnico, entrevista e proposta.\n'
        .. '- E-mail: respostas das empresas, propostas de recrutadores (cuidado com golpes!).\n'
        .. '- Trabalho: inicie o expediente. Resolva as tarefas que aparecerem (digite as letras) e use C para tomar café.\n'
        .. '- Loja e Cursos: upgrades do setup, café e inglês (obrigatório para a gringa).\n\n'
        .. 'Sem emprego? Faça freelas na aba Vagas para ganhar dinheiro e experiência.' })
  end
end

-- Chamado a cada minuto de jogo. emSessao = true se o jogador está trabalhando/estudando no PC.
-- info = { aberto = celular aberto, carregando = sentado no PC }. Retorna o resultado do tick do celular.
function M.tickMinuto(c, emSessao, rng, info)
  rng = rng or math.random
  P.tick(c, rng)
  if not emSessao then T.descansar(c, 1) end
  if c.agora % 60 == 0 then B.tickHora(c, rng) end
  LV.tick(c)
  Imo.tickObras(c)
  Nam.tickMinuto(c)
  for _, aviso in ipairs(Nec.tickMinuto(c, { dormindo = info and info.dormindo })) do CL.notificar(c, 'saude', 'Saúde', aviso) end
  return CL.tick(c, info or {}, rng)
end

-- Chamado quando o relógio do jogo passa da meia-noite. Retorna eventos (textos).
function M.novoDia(c, rng)
  rng = rng or math.random
  local eventos = {}
  C.fecharSalarioDia(c)
  C.virarDia(c, rng, eventos)
  if C.diaDeConta(c) then
    local v = C.pagarSalarioMes(c)
    if v > 0 then eventos[#eventos + 1] = string.format('Salário do mês caiu: $%s.', C.util.dinheiro(v)) end
  end
  P.gerarVagas(c, rng)
  P.gerarFreelas(c, rng)
  for _, ev in ipairs(B.novoDia(c, rng)) do eventos[#eventos + 1] = ev end
  for _, ev in ipairs(LV.novoDia(c, rng)) do eventos[#eventos + 1] = ev end
  if C.diaDeConta(c) then   -- parcelas e seguro dos carros: 1x por mês
    eventos[#eventos + 1] = string.format('Dia de pagar as contas do mês (a cada %d dias de jogo).', C.dados.dias_por_mes)
    for _, ev in ipairs(CR.novoDia(c)) do
      eventos[#eventos + 1] = ev
      if ev:find('atrasada', 1, true) or ev:find('retomou', 1, true) or ev:find('Seguro', 1, true) then CL.notificar(c, 'banco', 'Ipê Bank', ev) end
    end
    for _, ev in ipairs(Imo.novoMes(c)) do
      eventos[#eventos + 1] = ev
      CL.notificar(c, 'banco', 'Ipê Bank', ev)
    end
  end
  for _, ev in ipairs(CR.avisarVencimento(c, CL)) do eventos[#eventos + 1] = ev end
  for _, ev in ipairs(Imo.avisarVencimento(c, CL)) do eventos[#eventos + 1] = ev end
  Nam.novoDia(c, rng)
  for _, ev in ipairs(Imo.novoDia(c)) do eventos[#eventos + 1] = ev; CL.notificar(c, 'banco', 'Imóveis', ev) end
  for _, ev in ipairs(Doc.novoDia(c, CR.ativos(c))) do eventos[#eventos + 1] = ev end
  eventos[#eventos + 1] = 'Novo dia: vagas e freelas atualizados.'
  return eventos
end

-- Calcula o relógio absoluto a partir do dia salvo e da hora do jogo.
function M.atualizarRelogio(c, hora, minuto)
  c.agora = c.dia * 1440 + hora * 60 + minuto
end

return M
