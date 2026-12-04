-- devremoto/processo.lua - Vagas, freelas, processo seletivo, propostas, recrutadores e golpes.
--
-- Candidatura: { id, vaga, etapa, prazo, chance_final, perguntas }
--   etapas: 'triagem' (aguardando resposta) -> 'teste' (jogador faz no PC) -> 'entrevista' (jogador faz)
--           -> 'resultado' (aguardando resposta) -> 'proposta' (jogador decide)
-- As respostas chegam por e-mail com "roleta" (chance + resultado sorteado, revelado ao abrir).

local C = require 'devremoto.carreira'
local Email = require 'devremoto.email'
local D, U = C.dados, C.util

local M = {}

local function dominio(emp) return D.dominios[emp] or 'empresa.com' end

local function sortearJornada(rng)
  return U.sortearPeso(rng, D.jornadas).horas
end

-- Monta uma proposta de trabalho (usada por vagas e por recrutadores).
local function montarProposta(rng, mercado, nivel, salarioMin)
  local faixa = D.faixas[mercado][nivel]
  local mk = C.mercado(mercado)
  local p = {
    empresa = U.sortearItem(rng, D.empresas[mercado]),
    area = U.sortearItem(rng, D.areas),
    nivel = nivel, mercado = mercado,
    moeda = mk.moeda,
    jornada = sortearJornada(rng),
  }
  if mk.idiomas then p.idioma = U.sortearItem(rng, mk.idiomas) end
  local salario = U.sortearInt(rng, faixa[1], faixa[2])
  if mk.exterior or rng() < D.chance_pj_local then
    p.contrato = 'PJ'
    if mercado == 'local' then salario = salario * D.bonus_pj end
    p.vr, p.saude = 0, false
  else
    p.contrato = 'CLT'
    p.vr = U.arredondar(U.sortearInt(rng, D.vr_clt[1], D.vr_clt[2]), 50)
    p.saude = rng() < D.chance_saude_clt
  end
  if salarioMin then salario = math.max(salario, salarioMin) end
  p.salario = U.arredondar(salario, 100)
  return p
end
M.montarProposta = montarProposta

------------------------------------------------------------------------
-- Vagas do dia
------------------------------------------------------------------------
function M.gerarVagas(c, rng)
  rng = rng or math.random
  local vagas, id = {}, 0
  for _, g in ipairs(D.vagas_por_dia) do
    local req = D.requisito_meses[g.nivel]
    for _ = 1, g.qtd do
      id = id + 1
      local v = montarProposta(rng, g.mercado, g.nivel)
      v.id = id
      v.requisito_meses = U.sortearInt(rng, req[1], req[2])
      vagas[#vagas + 1] = v
    end
  end
  c.vagas, c.vagas_dia = vagas, c.dia
end

function M.chanceTriagem(c, vaga)
  local base = D.chance_triagem[vaga.mercado][vaga.nivel] or 0.3
  local extra = math.max(0, C.meses(c) - vaga.requisito_meses) * D.triagem_por_mes_extra
  local area = math.min(0.10, C.mesesArea(c, vaga.area) * D.triagem_por_mes_area)
  local rep = math.min(0.20, c.atributos.reputacao * D.triagem_por_reputacao)
  return U.clamp(base + extra + area + rep, 0.05, 0.95)
end

-- Retorna: pode, motivo, chance
function M.avaliarVaga(c, vaga)
  local chance = M.chanceTriagem(c, vaga)
  local nivel = C.nivelProfissional(c)
  if vaga.candidatado then return false, 'Candidatura enviada', chance end
  if vaga.nivel ~= nivel then
    if C.indiceNivel(vaga.nivel) > C.indiceNivel(nivel) then
      return false, string.format('Exige nível %s (%d meses)', C.nomeNivel(vaga.nivel), C.NIVEL[vaga.nivel].def.meses), chance
    end
    return false, string.format('Abaixo do seu nível (%s)', C.nomeNivel(nivel)), chance
  end
  if c.emprego and c.emprego.empresa == vaga.empresa then
    return false, 'Você já trabalha aqui (para sair: aba Trabalho > Pedir demissão)', chance
  end
  if C.meses(c) < vaga.requisito_meses then
    return false, string.format('Exige %d meses de experiência', vaga.requisito_meses), chance
  end
  local mk = C.mercado(vaga.mercado)
  if mk.exterior then
    local req = (mk.exigido or {})[vaga.nivel] or 1
    local idi = C.idiomaDe(vaga) or 'ingles'
    if C.nivelIdioma(c, idi) < req then
      return false, string.format('Exige %s %s', C.nomeIdioma(idi), C.nomeIngles(req)), chance
    end
  end
  if #c.candidaturas >= D.max_candidaturas then
    return false, string.format('Máximo de %d processos ao mesmo tempo', D.max_candidaturas), chance
  end
  return true, nil, chance
end

function M.candidatar(c, vaga, rng)
  rng = rng or math.random
  local pode, motivo = M.avaliarVaga(c, vaga)
  if not pode then return false, motivo end
  vaga.candidatado = true
  c.proximo_cand = c.proximo_cand + 1
  local cand = { id = c.proximo_cand, vaga = U.copia(vaga), etapa = 'triagem',
    prazo = c.agora + U.sortearInt(rng, D.resposta_triagem_min[1], D.resposta_triagem_min[2]) }
  table.insert(c.candidaturas, cand)
  Email.enviar(c, { de = 'vagas@' .. dominio(vaga.empresa), tipo = 'candidatura',
    assunto = 'Recebemos sua candidatura - ' .. vaga.empresa,
    corpo = string.format('Olá! Recebemos sua candidatura para Dev %s %s.\nNosso time vai analisar seu currículo e '
      .. 'responder em algumas horas.', vaga.area, C.nomeNivel(vaga.nivel)) })
  return true, 'Candidatura enviada para ' .. vaga.empresa .. '. Aguarde a resposta por e-mail.'
end

function M.buscarCand(c, id)
  for i, cd in ipairs(c.candidaturas) do
    if cd.id == id then return cd, i end
  end
end

local function encerrarCand(c, id)
  local _, i = M.buscarCand(c, id)
  if i then table.remove(c.candidaturas, i) end
end
M.encerrarCand = encerrarCand

local NOME_ETAPA = { triagem = 'Triagem de currículo', teste = 'Teste técnico', entrevista = 'Entrevista',
  resultado = 'Aguardando resultado', proposta = 'Proposta' }
function M.nomeEtapa(e) return NOME_ETAPA[e] or e end

------------------------------------------------------------------------
-- Etapas feitas pelo jogador
------------------------------------------------------------------------
-- Gera a sequência de letras do teste técnico (uma por rodada).
function M.gerarTeste(c, cand, rng)
  rng = rng or math.random
  local tam = (D.teste_tam[cand.vaga.nivel] or 5) + (C.mercado(cand.vaga.mercado).dif or 0)
  local rodadas = {}
  for r = 1, D.teste_rodadas do
    local s = {}
    for i = 1, tam do
      local k = U.sortearInt(rng, 1, #D.letras_tarefa)
      s[i] = D.letras_tarefa:sub(k, k)
    end
    rodadas[r] = table.concat(s)
  end
  return rodadas
end

-- score 0..1. Retorna aprovado, chance (para a roleta).
function M.concluirTeste(c, candId, score, rng)
  rng = rng or math.random
  local cand = M.buscarCand(c, candId)
  if not cand or cand.etapa ~= 'teste' then return false, 0 end
  local chance = U.clamp(0.25 + 0.70 * score, 0.05, 0.95)
  local aprovado = rng() < chance
  local emp = cand.vaga.empresa
  if aprovado then
    cand.etapa = 'entrevista'
    cand.prazo = c.agora + D.prazo_etapa_min
    Email.enviar(c, { de = 'vagas@' .. dominio(emp), tipo = 'entrevista', dados = { cand = candId },
      assunto = 'Convite para entrevista - ' .. emp, expira = cand.prazo,
      corpo = string.format('Parabéns, você foi bem no teste técnico (%d%%)! Queremos conversar com você.\n'
        .. 'Faça a entrevista pelo PC ou pelo celular em até 1 dia.%s', math.floor(score * 100),
        D.nota_entrevista[C.idiomaDe(cand.vaga) or ''] and ('\n\n' .. D.nota_entrevista[C.idiomaDe(cand.vaga)]) or '') })
  else
    encerrarCand(c, candId)
    Email.enviar(c, { de = 'vagas@' .. dominio(emp), tipo = 'info', assunto = 'Retorno do teste - ' .. emp,
      corpo = string.format('Obrigado por fazer o teste (%d%%). Infelizmente seguimos com outros candidatos.',
        math.floor(score * 100)) })
  end
  return aprovado, chance
end

function M.gerarPerguntas(c, cand, rng)
  rng = rng or math.random
  local banco = D.perguntas[C.idiomaDe(cand.vaga) or cand.vaga.mercado]
  local idx = {}
  for i = 1, #banco do idx[i] = i end
  for i = #idx, 2, -1 do
    local j = U.sortearInt(rng, 1, i)
    idx[i], idx[j] = idx[j], idx[i]
  end
  local r = {}
  for i = 1, math.min(D.perguntas_por_entrevista, #idx) do r[i] = idx[i] end
  cand.perguntas = r
  return r
end

-- score 0..1 (média das respostas).
function M.concluirEntrevista(c, candId, score, rng)
  rng = rng or math.random
  local cand = M.buscarCand(c, candId)
  if not cand or cand.etapa ~= 'entrevista' then return false end
  local chance = 0.30 + 0.60 * score + c.atributos.reputacao * 0.001
  local mk = C.mercado(cand.vaga.mercado)
  if mk.exterior then
    local req = (mk.exigido or {})[cand.vaga.nivel] or 1
    chance = chance + 0.05 * (C.nivelIdioma(c, C.idiomaDe(cand.vaga) or 'ingles') - req)
  end
  cand.chance_final = U.clamp(chance, 0.05, 0.95)
  cand.etapa = 'resultado'
  cand.prazo = c.agora + U.sortearInt(rng, D.resposta_entrevista_min[1], D.resposta_entrevista_min[2])
  -- resolve o e-mail do convite
  for _, m in ipairs(c.email.mensagens) do
    if m.tipo == 'entrevista' and m.dados and m.dados.cand == candId then m.resolvido = true end
  end
  return true
end

------------------------------------------------------------------------
-- Propostas (de processo seletivo ou de recrutador)
------------------------------------------------------------------------
function M.aceitarProposta(c, msg)
  if msg.resolvido or Email.expirado(c, msg) then return false, 'Esta proposta não está mais disponível.' end
  local p = msg.dados.proposta
  local anterior = C.contratar(c, p)
  msg.resolvido = true
  if msg.dados.cand then encerrarCand(c, msg.dados.cand) end
  local txt = string.format('Contratado! Dev %s %s na %s.', p.area, C.nomeNivel(p.nivel), p.empresa)
  if anterior then txt = txt .. ' Você saiu da ' .. anterior.empresa .. '.' end
  return true, txt
end

function M.recusarProposta(c, msg)
  msg.resolvido = true
  if msg.dados and msg.dados.cand then encerrarCand(c, msg.dados.cand) end
  return true, 'Proposta recusada.'
end

-- pct = 10 ou 20. Retorna aceito, chance, mensagem.
function M.negociar(c, msg, pct, rng)
  rng = rng or math.random
  if msg.resolvido or msg.dados.negociado or Email.expirado(c, msg) then return false, 0, 'Não dá mais para negociar.' end
  local chance = D.negociacao[pct] or 0.3
  msg.dados.negociado = true
  local p = msg.dados.proposta
  if rng() < chance then
    local antigo = p.salario
    p.salario = U.arredondar(p.salario * (1 + pct / 100), 50)
    return true, chance, string.format('Aceitaram! Salário de %s para %s.', U.dinheiro(antigo), U.dinheiro(p.salario))
  end
  if rng() < D.negociacao_desiste then
    msg.resolvido = true
    msg.dados.retirada = true
    if msg.dados.cand then encerrarCand(c, msg.dados.cand) end
    return false, chance, 'A empresa não gostou e retirou a proposta.'
  end
  return false, chance, 'Não aceitaram o aumento, mas a proposta original continua de pé.'
end

-- Usa uma oferta para pedir aumento na empresa atual. Retorna ok, chance, mensagem.
function M.pedirContraproposta(c, msg, rng)
  rng = rng or math.random
  local emp = c.emprego
  if not emp then return false, 0, 'Você não está empregado.' end
  if msg.dados.contraproposta then return false, 0, 'Você já usou esta proposta.' end
  msg.dados.contraproposta = true
  local chance = U.clamp(D.chance_contraproposta + (emp.satisfacao - 60) * 0.005, 0.1, 0.85)
  local p = msg.dados.proposta
  local alvoJogo = C.brutoJogo(p) * (U.sortearInt(rng, 95, 100) / 100)
  C.ajustarSatisfacao(c, -3)
  if not c.emprego then return false, chance, 'Você foi desligado.' end
  if rng() < chance and alvoJogo > C.brutoJogo(emp) then
    local antigo = emp.salario
    emp.salario = U.arredondar(alvoJogo / C.moeda(emp.moeda).cambio, 50)
    return true, chance, string.format('A %s cobriu a proposta! Salário %s -> %s.', emp.empresa,
      U.dinheiro(antigo), U.dinheiro(emp.salario))
  end
  return false, chance, string.format('A %s não quis cobrir a proposta.', emp.empresa)
end

------------------------------------------------------------------------
-- Recrutadores e golpes
------------------------------------------------------------------------
local function enviarOferta(c, rng)
  local nivel = C.nivelProfissional(c)
  local emp = c.emprego
  local mercado = 'local'
  if C.indiceNivel(nivel) >= C.indiceNivel('pleno') and rng() < 0.4 then
    local poss = {}
    for _, m in ipairs(D.mercados_ordem) do
      local mk = D.mercados[m]
      if mk.exterior and D.faixas[m][nivel] then
        for _, idi in ipairs(mk.idiomas) do
          if C.nivelIdioma(c, idi) >= ((mk.exigido or {})[nivel] or 1) then poss[#poss + 1] = m break end
        end
      end
    end
    if #poss > 0 then mercado = U.sortearItem(rng, poss) end
  end
  local minimo
  if emp then
    local aumento = D.oferta_aumento[1] + rng() * (D.oferta_aumento[2] - D.oferta_aumento[1])
    minimo = C.brutoJogo(emp) * (1 + aumento) / C.moeda(C.mercado(mercado).moeda).cambio
  end
  local p = montarProposta(rng, mercado, nivel, minimo)
  if p.idioma and C.nivelIdioma(c, p.idioma) < ((C.mercado(mercado).exigido or {})[nivel] or 1) then
    local ok = false   -- suíça: só serve o idioma que o jogador fala
    for _, idi in ipairs(C.mercado(mercado).idiomas) do
      if C.nivelIdioma(c, idi) >= ((C.mercado(mercado).exigido or {})[nivel] or 1) then p.idioma = idi ok = true break end
    end
    if not ok then return end
  end
  if emp and p.empresa == emp.empresa then return end
  if rng() < 0.45 and p.jornada == 8 then p.jornada = 6 end
  if rng() < 0.30 then p.bonus_assinatura = U.arredondar(C.brutoJogo(p) * 0.5, 100) end
  local recrutador = U.sortearItem(rng, D.recrutadores)
  Email.enviar(c, {
    de = recrutador:lower():gsub(' ', '.') .. '@' .. dominio(p.empresa), tipo = 'oferta',
    assunto = string.format('Proposta: Dev %s %s - %s', p.area, C.nomeNivel(p.nivel), p.empresa),
    expira = c.agora + U.sortearInt(rng, D.oferta_expira_min[1], D.oferta_expira_min[2]),
    dados = { proposta = p },
    corpo = string.format('Oi! Sou %s, recrutador(a) da %s. Vi seu perfil e gostaria de te fazer uma proposta '
      .. 'direta, sem processo seletivo:\n\nDev %s %s\n%s\n%s', recrutador, p.empresa, p.area, C.nomeNivel(p.nivel),
      C.textoSalario(p), C.textoBeneficios(p)),
  })
end

local function enviarGolpe(c, rng)
  local g = U.sortearItem(rng, D.golpistas)
  local taxa = U.arredondar(U.sortearInt(rng, D.golpe_taxa[1], D.golpe_taxa[2]), 50)
  local salario = U.arredondar(U.sortearInt(rng, 25000, 60000), 1000)
  Email.enviar(c, {
    de = g.de, tipo = 'golpe', expira = c.agora + 720, dados = { taxa = taxa, empresa = g.empresa },
    assunto = 'URGENTE!!! Vaga HOME OFFICE R$ ' .. U.dinheiro(salario) .. ' sem experiência',
    corpo = string.format('PARABÉNS!!! Voce foi SELECIONADO para trabalhar na %s.\nSalario de R$ %s por mes, '
      .. 'apenas 2 horas por dia, sem experiencia!!!\n\nPara garantir sua vaga pague a TAXA DE CADASTRO de $%s ainda HOJE. '
      .. 'Vagas limitadas!!!', g.empresa, U.dinheiro(salario), U.dinheiro(taxa)),
  })
end

function M.pagarGolpe(c, msg)
  if msg.resolvido then return 0 end
  msg.resolvido = true
  c.golpe_revelar = { quando = c.agora + 60, empresa = msg.dados.empresa, taxa = msg.dados.taxa }
  return msg.dados.taxa
end

------------------------------------------------------------------------
-- Tick (1 vez por minuto de jogo)
------------------------------------------------------------------------
function M.tick(c, rng)
  rng = rng or math.random
  -- candidaturas
  for i = #c.candidaturas, 1, -1 do
    local cand = c.candidaturas[i]
    local v = cand.vaga
    if c.agora >= cand.prazo then
      if cand.etapa == 'triagem' then
        local chance = M.chanceTriagem(c, v)
        local ok = rng() < chance
        local msg = { de = 'vagas@' .. dominio(v.empresa), tipo = 'triagem',
          roleta = { chance = chance, aprovado = ok, visto = false },
          assunto = 'Resultado da triagem - ' .. v.empresa,
          corpo = string.format('Analisamos seu currículo para Dev %s %s.', v.area, C.nomeNivel(v.nivel)) }
        if ok then
          cand.etapa = 'teste'
          cand.prazo = c.agora + D.prazo_etapa_min
          msg.dados = { cand = cand.id }
          msg.expira = cand.prazo
          msg.corpo = msg.corpo .. '\nVocê passou! Próxima etapa: teste técnico (faça pelo PC em até 1 dia).'
        else
          table.remove(c.candidaturas, i)
          msg.corpo = msg.corpo .. '\nInfelizmente seu perfil não avançou desta vez.'
        end
        Email.enviar(c, msg)
      elseif cand.etapa == 'resultado' then
        local ok = rng() < cand.chance_final
        local msg = { de = 'vagas@' .. dominio(v.empresa), tipo = 'proposta',
          roleta = { chance = cand.chance_final, aprovado = ok, visto = false },
          assunto = 'Resultado final - ' .. v.empresa }
        if ok then
          cand.etapa = 'proposta'
          cand.prazo = c.agora + D.prazo_proposta_min
          msg.expira = cand.prazo
          msg.dados = { cand = cand.id, proposta = U.copia(v) }
          msg.corpo = string.format('Temos o prazer de oferecer a vaga de Dev %s %s!\n%s\n%s\n\n'
            .. 'Você pode aceitar, recusar ou negociar o salário.', v.area, C.nomeNivel(v.nivel),
            C.textoSalario(v), C.textoBeneficios(v))
        else
          table.remove(c.candidaturas, i)
          msg.tipo = 'info'
          msg.corpo = 'Agradecemos sua participação, mas seguimos com outro candidato.'
        end
        Email.enviar(c, msg)
      else -- teste / entrevista / proposta: prazo do jogador estourou
        table.remove(c.candidaturas, i)
        Email.enviar(c, { de = 'vagas@' .. dominio(v.empresa), tipo = 'info',
          assunto = 'Processo encerrado - ' .. v.empresa,
          corpo = 'O prazo da etapa "' .. M.nomeEtapa(cand.etapa) .. '" terminou e o processo foi encerrado.' })
      end
    end
  end

  -- recrutadores
  if c.proxima_oferta == 0 then
    c.proxima_oferta = c.agora + U.sortearInt(rng, D.oferta_intervalo_min[1], D.oferta_intervalo_min[2])
  elseif c.agora >= c.proxima_oferta then
    if rng() < D.chance_golpe then
      enviarGolpe(c, rng)
    elseif c.emprego or C.meses(c) >= 2 then
      enviarOferta(c, rng)
    end
    local fator = 1 - c.atributos.reputacao / 200
    c.proxima_oferta = c.agora + math.floor(U.sortearInt(rng, D.oferta_intervalo_min[1], D.oferta_intervalo_min[2]) * fator)
  end

  -- golpe revelado
  if c.golpe_revelar and c.agora >= c.golpe_revelar.quando then
    local g = c.golpe_revelar
    c.golpe_revelar = nil
    Email.enviar(c, { de = 'seguranca@bancodosantos.com.br', tipo = 'info', assunto = 'Alerta: possível golpe',
      corpo = g.texto or string.format('A "%s" não existe. Os $%s pagos de "taxa de cadastro" não voltam.\n\n'
        .. 'Dicas: empresa séria não cobra para contratar, e-mails com erros de português, domínio estranho, '
        .. 'urgência e salário alto demais são sinais de golpe.', g.empresa, U.dinheiro(g.taxa)) })
    C.historico(c, 'Caiu num golpe: -$' .. U.dinheiro(g.taxa))
  end
end

------------------------------------------------------------------------
-- Freelas
------------------------------------------------------------------------
function M.gerarFreelas(c, rng)
  rng = rng or math.random
  local nivel = C.nivelProfissional(c)
  local faixa = D.freela_valor_hora[nivel]
  local lista = {}
  for i = 1, D.freelas_por_dia do
    local horas = U.sortearInt(rng, D.freela_horas[1], D.freela_horas[2])
    lista[i] = { id = i, titulo = U.sortearItem(rng, D.freela_titulos), area = U.sortearItem(rng, D.areas), horas = horas,
      valor = U.arredondar(horas * U.sortearInt(rng, faixa[1], faixa[2]), 10) }
  end
  c.freelas, c.freelas_dia = lista, c.dia
end

function M.aceitarFreela(c, f)
  if c.emprego then return false, 'Freelas são para quem está sem emprego.' end
  if c.freela then return false, 'Termine o freela atual primeiro.' end
  if f.aceito then return false, 'Freela já aceito.' end
  f.aceito = true
  c.freela = { titulo = f.titulo, area = f.area, valor = f.valor, total = f.horas * 60, feitos = 0 }
  return true, 'Freela aceito: ' .. f.titulo .. '. Trabalhe nele pelo PC.'
end

function M.garantirDia(c, rng)
  local esperado = 0
  for _, g in ipairs(D.vagas_por_dia) do esperado = esperado + g.qtd end
  -- regenera também quando a lista veio de uma versão antiga (com menos vagas)
  if c.vagas_dia ~= c.dia or #c.vagas < esperado then M.gerarVagas(c, rng) end
  if c.freelas_dia ~= c.dia then M.gerarFreelas(c, rng) end
end

return M
