-- devremoto/trabalho.lua - Sessão no PC: expediente, freela ou estudo; energia, tarefas e eventos.
--
-- Tarefa: { tipo, titulo, sequencia ('' = reunião: apertar Y), tempo_ms, def }

local C = require 'devremoto.carreira'
local Email = require 'devremoto.email'
local D, U = C.dados, C.util

local M = {}

local function temUpgrade(c, id) return c.upgrades[id] == true end

function M.limiteHoje(c)
  local emp = c.emprego
  local jornada = emp and emp.jornada or D.horas_max_dia
  return math.min(jornada, D.horas_max_dia) * 60
end

-- modo: 'emprego' | 'freela' | 'estudo'
function M.podeSessao(c, modo)
  if c.atributos.energia <= 0 then return false, 'Você está exausto. Tome um café ou descanse um pouco.' end
  if modo == 'emprego' then
    if not c.emprego then return false, 'Você está desempregado.' end
    if c.minutos_hoje >= M.limiteHoje(c) then return false, 'Expediente de hoje concluído. Volte amanhã.' end
  elseif modo == 'freela' then
    if not c.freela then return false, 'Nenhum freela ativo.' end
    if c.minutos_hoje >= D.horas_max_dia * 60 then return false, 'Você já trabalhou o máximo hoje.' end
  elseif modo == 'estudo' then
    if not c.estudo then return false, 'Nenhum curso em andamento.' end
  end
  return true
end

local function gerarSequencia(rng, tam)
  local s = {}
  for i = 1, tam do
    local k = U.sortearInt(rng, 1, #D.letras_tarefa)
    s[i] = D.letras_tarefa:sub(k, k)
  end
  return table.concat(s)
end

function M.gerarTarefa(c, rng, tipo)
  local def
  if tipo then
    for _, t in ipairs(D.tarefas) do if t.tipo == tipo then def = t end end
  end
  def = def or U.sortearItem(rng, D.tarefas)
  local tam = def.tam
  if tam > 0 and temUpgrade(c, 'monitor') then tam = math.max(3, tam - 1) end
  local tempo = D.tarefa_tempo_ms
  if temUpgrade(c, 'notebook') then tempo = tempo + 2000 end
  if c.atributos.energia < D.energia_baixa then tempo = tempo - 2000 end
  return { tipo = def.tipo, titulo = def.titulo, sequencia = tam > 0 and gerarSequencia(rng, tam) or '',
    tempo_ms = tempo, def = def }
end

-- fracRestante: 0..1 do tempo que sobrou ao terminar. Retorna mensagem.
function M.resolverTarefa(c, tarefa, sucesso, fracRestante)
  local emp = c.emprego
  if not emp then return nil end
  local def = tarefa.def
  local eventos = {}
  if def.energia then C.ajustarEnergia(c, -def.energia) end
  if sucesso then
    C.ajustarSatisfacao(c, def.satisf, eventos)
    local bonus = C.ganhoPorHora(emp) * def.bonus * D.tarefa_bonus_horas * (fracRestante or 0)
    if bonus >= 1 then C.creditar(c, bonus, 'Bônus de tarefa: ' .. def.titulo) end
    return string.format('%s entregue! +%d satisfação%s', def.titulo, def.satisf,
      bonus >= 1 and string.format(', bônus $%s', U.dinheiro(bonus)) or ''), eventos
  end
  C.ajustarSatisfacao(c, -D.tarefa_falha_satisf, eventos)
  return string.format('%s falhou. -%d satisfação', def.titulo, D.tarefa_falha_satisf), eventos
end

function M.tomarCafe(c)
  if (c.inventario.cafe or 0) <= 0 then return false, 'Sem café! Compre na Loja do PC.' end
  if c.atributos.energia >= 100 then return false, 'Energia já está cheia.' end
  c.inventario.cafe = c.inventario.cafe - 1
  local e = temUpgrade(c, 'cafeteira') and D.cafe.energia_cafeteira or D.cafe.energia
  C.ajustarEnergia(c, e)
  return true, string.format('Café! +%d energia (restam %d)', e, c.inventario.cafe)
end

local function sortearEvento(c, rng, r)
  local ev = U.sortearPeso(rng, D.eventos)
  if ev.id == 'internet' and temUpgrade(c, 'internet') and rng() < 0.8 then return end
  local emp = c.emprego
  local msg = ev.titulo
  if ev.bloqueio_min then
    c.bloqueio_ate = c.agora + ev.bloqueio_min
    msg = msg .. string.format(' (%d min sem trabalhar)', ev.bloqueio_min)
  end
  if ev.satisf then C.ajustarSatisfacao(c, ev.satisf, r.eventos) end
  if ev.energia then C.ajustarEnergia(c, ev.energia) end
  if ev.rep then C.ajustarReputacao(c, ev.rep) end
  if ev.bonus_salario and emp then
    local v = C.liquidoMensal(emp) * ev.bonus_salario
    C.creditar(c, v, 'Prêmio: ' .. ev.titulo)
    msg = msg .. string.format(' Prêmio de $%s!', U.dinheiro(v))
  end
  if ev.tarefa then r.tarefa = M.gerarTarefa(c, rng, ev.tarefa) end
  r.eventos[#r.eventos + 1] = msg
end

-- Processa 1 minuto de sessão. Retorna { eventos = {...}, tarefa = nil|tarefa, parar = nil|motivo, bloqueado = bool }
function M.minuto(c, modo, rng)
  rng = rng or math.random
  local r = { eventos = {} }
  local pode, motivo = M.podeSessao(c, modo)
  if not pode then r.parar = motivo return r end

  local gasto = D.energia_gasto_hora / 60
  if temUpgrade(c, 'cadeira') then gasto = gasto * 0.7 end

  if modo == 'estudo' then
    local e = c.estudo
    e.feitos = e.feitos + 1
    C.ajustarEnergia(c, -gasto / 2) -- estudar cansa metade do que trabalhar
    if e.feitos >= e.total then
      C.setNivelIdioma(c, e.idioma, e.alvo)
      c.estudo = nil
      local nome = C.nomeIdioma(e.idioma) .. ' ' .. C.nomeIngles(e.alvo)
      C.historico(c, 'Concluiu curso: ' .. nome)
      Email.enviar(c, { de = 'certificados@englishnow.com', tipo = 'info', assunto = 'Certificado: ' .. nome,
        corpo = 'Parabéns! Você concluiu o curso e agora tem ' .. nome .. '.' })
      r.eventos[#r.eventos + 1] = 'Curso concluído! ' .. nome
      r.parar = 'Curso concluído!'
    end
    return r
  end

  if c.agora < c.bloqueio_ate then r.bloqueado = true return r end

  c.minutos_hoje = c.minutos_hoje + 1
  C.ajustarEnergia(c, -gasto)

  if modo == 'freela' then
    local f = c.freela
    local un = D.minutos_por_mes / (D.horas_max_dia * 60) * D.freela_exp
    c.exp = c.exp + un
    c.exp_areas[f.area] = (c.exp_areas[f.area] or 0) + un
    f.feitos = f.feitos + 1
    if f.feitos >= f.total then
      C.creditar(c, f.valor, 'Freela: ' .. f.titulo)
      C.ajustarReputacao(c, 1)
      C.historico(c, 'Freela entregue: ' .. f.titulo)
      c.freela = nil
      r.eventos[#r.eventos + 1] = string.format('Freela entregue! +$%s', U.dinheiro(f.valor))
      r.parar = 'Freela entregue!'
    end
    return r
  end

  -- emprego
  local emp = c.emprego
  local un = D.minutos_por_mes / (emp.jornada * 60)
  c.exp = c.exp + un
  c.exp_areas[emp.area] = (c.exp_areas[emp.area] or 0) + un
  emp.exp_empresa = emp.exp_empresa + un

  c.centavos = c.centavos + C.ganhoPorHora(emp) / 60 * 100
  local inteiro = math.floor(c.centavos / 100)
  if inteiro > 0 then
    c.centavos = c.centavos - inteiro * 100
    c.salario_mes = (c.salario_mes or 0) + inteiro   -- acumula: o pagamento cai 1x por mês, no dia de conta
    c.salario_hoje = (c.salario_hoje or 0) + inteiro
  end

  C.verificarMarcos(c, r.eventos, rng)
  if not c.emprego then r.parar = 'Você foi desligado da empresa.' return r end

  if c.minutos_hoje % 60 == 0 and rng() < D.evento_chance_hora then sortearEvento(c, rng, r) end

  if not r.tarefa then
    if c.proxima_tarefa == 0 or c.proxima_tarefa > c.agora + 200 then
      c.proxima_tarefa = c.agora + U.sortearInt(rng, D.tarefa_intervalo_min[1], D.tarefa_intervalo_min[2])
    elseif c.agora >= c.proxima_tarefa then
      r.tarefa = M.gerarTarefa(c, rng)
      c.proxima_tarefa = c.agora + U.sortearInt(rng, D.tarefa_intervalo_min[1], D.tarefa_intervalo_min[2])
    end
  end

  if c.minutos_hoje >= M.limiteHoje(c) then
    C.ajustarSatisfacao(c, 1, r.eventos)
    C.ajustarReputacao(c, 0.2)
    C.fecharSalarioDia(c)
    r.eventos[#r.eventos + 1] = 'Expediente concluído!'
    r.parar = 'Expediente de hoje concluído. Bom trabalho!'
  end
  return r
end

-- Recuperação de energia fora do PC (chamado a cada minuto de jogo quando não está numa sessão).
function M.descansar(c, minutos)
  C.ajustarEnergia(c, D.energia_recupera_hora / 60 * (minutos or 1))
end

return M
