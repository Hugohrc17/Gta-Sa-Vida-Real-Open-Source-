-- vidareal/expediente.lua - Relógio da carreira e expediente no PC (mesma lógica do SA: devremoto.sim/trabalho).
--  * O relógio do GTA 5 move a carreira: cada minuto de jogo roda a simulação do SA; meia-noite vira o dia;
--    no dia de conta (a cada 5 dias) cai o salário do mês e são cobradas as contas (aluguel, parcelas, seguro).
--  * No PC (tela Expediente): Enter inicia/para; tarefas aparecem e se resolvem digitando as letras (reunião: Y);
--    C toma café; F pula o resto do expediente (o relógio avança e o trabalho conta como feito, sem tarefas).
-- Salário e bônus caem na conta do Ipê Bank (o dinheiro do Franklin acompanha pela sincronia do dinheiro.lua).

local S = require 'devremoto.sim'
local C = require 'devremoto.carreira'
local Tr = require 'devremoto.trabalho'
local B = require 'devremoto.banco'
local Email = require 'devremoto.email'
local CL = require 'devremoto.celular_logica'
local U = require 'devremoto.util'
local D = require 'vidareal.desenho'
local T = D.tema

local X = { ultimaHora = -1, ultimoAgora = -1, sessao = nil, tarefa = nil, pulando = false, sujo = false, minutosSemSalvar = 0 }
local log = function() end

function X.iniciar(c, fnLog)
  log = fnLog or log
  S.inicializar(c)
end

-- depois de pausa/carregamento: não "recupera" o tempo nem vira o dia por causa de um save diferente
function X.reset() X.ultimaHora, X.ultimoAgora = -1, -1 end

local function avisar(titulo, txt) D.notificar('~b~' .. titulo .. '~s~~n~' .. txt) end

------------------------------------------------------------------------
-- sessão
------------------------------------------------------------------------
local function finalizarTarefa(c, ok, frac)
  local tf = X.tarefa
  if not tf then return end
  X.tarefa = nil
  local txt = Tr.resolverTarefa(c, tf.t, ok, frac)
  if txt then avisar(ok and 'Tarefa entregue' or 'Tarefa falhou', txt) end
  X.sujo = true
end

function X.iniciarSessao(c, modo)
  modo = modo or (c.freela and not c.emprego and 'freela') or 'emprego'
  local pode, motivo = Tr.podeSessao(c, modo)
  if not pode then return false, motivo end
  X.sessao = modo
  log('sessão iniciada:', modo)
  return true, modo == 'freela' and 'Freela iniciado. Bom trabalho!' or 'Expediente iniciado. Bom trabalho!'
end

function X.pararSessao(c, motivo)
  if not X.sessao then return end
  X.pulando = false
  if X.tarefa then finalizarTarefa(c, false, 0) end
  X.sessao = nil
  C.fecharSalarioDia(c)
  X.sujo = true
  log('expediente parado:', motivo or 'pelo jogador')
  if motivo then avisar('Trabalho', motivo) end
end

function X.pular(c)
  if not c.emprego and not c.freela then return false, 'Você não tem emprego nem freela.' end
  if not X.sessao then
    local ok, msg = X.iniciarSessao(c)
    if not ok then return false, msg end
  end
  local h, m = CLOCK.GET_CLOCK_HOURS(), CLOCK.GET_CLOCK_MINUTES()
  local rest = math.min(Tr.limiteHoje(c) - c.minutos_hoje, 23 * 60 + 59 - (h * 60 + m))   -- não atravessa a meia-noite
  if rest < 1 then return false, 'Já está no fim do dia: não dá para pular mais.' end
  if X.tarefa then finalizarTarefa(c, false, 0) end
  X.pulando = true
  local alvo = h * 60 + m + rest
  CLOCK.SET_CLOCK_TIME(math.floor(alvo / 60), alvo % 60, 0)
  return true, string.format('Pulou %s de expediente.', U.horasMin and U.horasMin(rest) or (rest .. ' min'))
end

function X.cafe(c)
  local ok, msg = Tr.tomarCafe(c)
  X.sujo = X.sujo or ok
  return ok, msg
end

local function minutoSessao(c)
  if X.pulando then
    if c.atributos.energia < 1 then c.atributos.energia = 1 end     -- pulando: exaustão não interrompe
    c.bloqueio_ate = 0
  end
  local r = Tr.minuto(c, X.sessao)
  for _, ev in ipairs(r.eventos) do avisar('Trabalho', ev) end
  if r.tarefa and not X.tarefa and not X.pulando then
    X.tarefa = { t = r.tarefa, pos = 1, inicio = MISC.GET_GAME_TIMER() }
    AUDIO.PLAY_SOUND_FRONTEND(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
  end
  if r.parar then X.pararSessao(c, r.parar) end
end

------------------------------------------------------------------------
-- relógio (todo quadro, com o mundo pronto)
------------------------------------------------------------------------
function X.tick(c)
  local h, m = CLOCK.GET_CLOCK_HOURS(), CLOCK.GET_CLOCK_MINUTES()
  if X.ultimaHora >= 0 and h < X.ultimaHora then
    if X.sessao then X.pararSessao(c, 'Meia-noite: expediente encerrado.') end
    for _, ev in ipairs(S.novoDia(c)) do avisar('Novo dia', ev) end
    log('novo dia:', c.dia)
    X.sujo = true
  end
  X.ultimaHora = h
  S.atualizarRelogio(c, h, m)
  local alvo = c.agora
  if X.ultimoAgora < 0 then X.ultimoAgora = alvo end
  local passos = math.max(0, math.min(alvo - X.ultimoAgora, 1440))
  for i = 1, passos do
    c.agora = alvo - passos + i
    local emSessao = X.sessao ~= nil
    if emSessao then minutoSessao(c) end
    local r = S.tickMinuto(c, emSessao, nil, { aberto = X.celAberto })
    if r and r.ligar_chefe then require('vidareal.chamadas').chegar(c, CL.ligacaoChefe(c)) end
    if c.agora % 60 == 0 then
      local txt = B.atualizarNivel(c, 0)
      if txt then avisar('Ipê Bank', txt) end
    end
  end
  c.agora, X.ultimoAgora = alvo, alvo
  if X.pulando and not X.sessao then X.pulando = false end
  X.minutosSemSalvar = X.minutosSemSalvar + passos
  if X.minutosSemSalvar >= 30 then X.minutosSemSalvar, X.sujo = 0, true end
  -- pagamentos da carreira (salário, bônus, prêmios): tudo na conta
  local v = C.pegarPagamento(c)
  if v ~= 0 then c.banco.saldo = c.banco.saldo + v X.sujo = true end
  B.pegarDeltaCarteira(c)                      -- no GTA 5 não há carteira separada: o dinheiro do jogo é a conta
  for _, n in ipairs(Email.pegarNotificacoes(c)) do
    avisar('E-mail', (n.de or '') .. ': ' .. (n.assunto or ''))
    local ch = CL.talvezLigar(c, n)
    if ch then require('vidareal.chamadas').chegar(c, ch) end
  end
  -- DevShop: a encomenda que chega "na porta" é recebida na hora (no GTA 5 não há porta para ir buscar)
  local LV = require 'devremoto.loja_virtual'
  for _, pd in ipairs(LV.pedidosNaPorta(c)) do
    local ok, msg = LV.retirar(c, pd.id)
    if ok then avisar('DevShop', msg) X.sujo = true end
  end
  for _, n in ipairs(CL.pegarNotificacoes(c)) do avisar(n.titulo or 'Aviso', n.texto or '') end
end

------------------------------------------------------------------------
-- tarefa (letras) - chamado pelo PC enquanto ele está aberto
------------------------------------------------------------------------
local function letraApertada()
  for k = 0x41, 0x5A do if wasKeyPressed(k) then return string.char(k) end end
end

function X.processarTeclas(c)
  if not X.sessao or not X.noExpediente then return end
  local tf = X.tarefa
  local letra = letraApertada()
  if letra == 'C' then
    local ok, msg = X.cafe(c)
    avisar('Café', msg)
    return
  end
  if letra == 'F' and not tf and not X.pulando then
    local ok, msg = X.pular(c)
    avisar('Trabalho', msg)
    return
  end
  if not tf then return end
  local t = tf.t
  local frac = 1 - (MISC.GET_GAME_TIMER() - tf.inicio) / t.tempo_ms
  if frac <= 0 then finalizarTarefa(c, false, 0) return end
  if t.sequencia == '' then
    if letra == 'Y' then finalizarTarefa(c, true, frac) end
    return
  end
  if letra then
    if letra == t.sequencia:sub(tf.pos, tf.pos) then
      tf.pos = tf.pos + 1
      if tf.pos > #t.sequencia then finalizarTarefa(c, true, frac) end
    elseif letra ~= 'Y' then
      tf.inicio = tf.inicio - 700                    -- errou: perde tempo
    end
  end
end

------------------------------------------------------------------------
-- tela Expediente do PC (dentro do retângulo t)
------------------------------------------------------------------------
local function barra(x, y, w, rot, val, frac, cor)
  D.texto(rot, x, y, 0.25, T.suave)
  D.texto(val, x + w, y, 0.25, T.texto, 'd')
  D.barra(x, y + 0.026, w, 0.006, frac, cor)
end

function X.desenharPC(c, t, inp, avisarApp)
  local x, w = t.x + t.w * 0.04, t.w * 0.92
  D.ret(t.x, t.y, t.w, t.h, T.fundo)
  D.texto('Expediente', x, t.y + 0.012, 0.50, T.texto)
  local e = c.emprego
  local y = t.y + 0.075
  if not e then
    local f = c.freela
    if not f then
      D.cartao(x, y, w, 0.07, 0.015, T.cartao, T.fundo)
      D.texto('Sem emprego e sem freela. Veja o app Vagas.', x + 0.012, y + 0.022, 0.26, T.suave)
      return
    end
    local ativo = X.sessao == 'freela'
    D.cartao(x, y, w, 0.085, 0.015, ativo and { 22, 70, 46 } or { 34, 52, 110 }, T.fundo)
    D.texto(D.corta(tostring(f.titulo or f.nome or 'Freela'), 30), x + 0.012, y + 0.012, 0.32, T.texto)
    D.texto(ativo and 'Trabalhando... (Enter para parar)' or 'Enter para iniciar o freela', x + 0.012, y + 0.050, 0.24, T.suave)
    if inp.enter or (inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, 0.085)) then
      local ok, msg
      if ativo then X.pararSessao(c) ok, msg = true, 'Freela pausado.' else ok, msg = X.iniciarSessao(c, 'freela') end
      if avisarApp and msg then avisarApp(msg, ok) end
    end
    return
  end
  -- cabeçalho da empresa
  D.degrade(x, y, w, 0.085, { 78, 120, 245 }, { 34, 52, 150 }, 10)
  D.cantos(x, y, w, 0.085, 0.012, T.fundo)
  D.texto(D.corta(e.empresa, 26), x + 0.012, y + 0.010, 0.36, { 255, 255, 255 })
  D.texto(C.nomeNivel(e.nivel) .. ' - ' .. tostring(e.area) .. '  |  ' .. string.format('%02d:%02d', CLOCK.GET_CLOCK_HOURS(), CLOCK.GET_CLOCK_MINUTES()),
    x + 0.012, y + 0.050, 0.24, { 255, 255, 255, 210 })
  y = y + 0.10
  -- barras
  local lim = Tr.limiteHoje(c)
  barra(x, y, w, 'Horas hoje', string.format('%dh%02d de %dh', math.floor(c.minutos_hoje / 60), c.minutos_hoje % 60, math.floor(lim / 60)),
    c.minutos_hoje / math.max(1, lim), T.azul)
  y = y + 0.045
  local en = c.atributos.energia or 0
  barra(x, y, w, 'Energia', string.format('%d%%', math.floor(en)), en / 100, en < 25 and T.vermelho or T.amarelo)
  y = y + 0.045
  local s = e.satisfacao or 0
  barra(x, y, w, 'Satisfação da empresa', string.format('%d%%', s), s / 100, s >= 70 and T.verde or s >= 40 and T.amarelo or T.vermelho)
  y = y + 0.05
  D.texto(string.format('Ganho hoje: $%s   |   Acumulado no mês: $%s', U.dinheiro(c.salario_hoje or 0), U.dinheiro(c.salario_mes or 0)),
    x, y, 0.24, T.verde)
  y = y + 0.04
  -- tarefa ou botão
  local hT = 0.15
  if X.sessao and X.tarefa then
    local tf, tt = X.tarefa, X.tarefa.t
    local frac = math.max(0, 1 - (MISC.GET_GAME_TIMER() - tf.inicio) / tt.tempo_ms)
    D.cartao(x, y, w, hT, 0.015, T.cartao2, T.fundo)
    D.texto('TAREFA', x + 0.012, y + 0.010, 0.22, T.amarelo)
    D.texto(tt.titulo, x + 0.012, y + 0.030, 0.34, T.texto)
    if tt.sequencia == '' then
      D.texto('Reunião: aperte Y para entrar', x + w / 2, y + 0.075, 0.40, T.texto, 'c')
    else
      local n = #tt.sequencia
      local passo = math.min(0.03, (w - 0.03) / n)
      local x0 = x + w / 2 - passo * n / 2
      for i = 1, n do
        local feito = i < tf.pos
        D.texto(tt.sequencia:sub(i, i), x0 + passo * (i - 0.5), y + 0.068, 0.62, feito and T.verde or (i == tf.pos and T.texto or T.suave), 'c')
      end
    end
    D.barra(x + 0.012, y + hT - 0.02, w - 0.024, 0.006, frac, frac > 0.3 and T.azul or T.vermelho)
  else
    local pode, motivo = Tr.podeSessao(c, 'emprego')
    local ativo = X.sessao ~= nil
    D.cartao(x, y, w, 0.07, 0.015, ativo and { 22, 70, 46 } or (pode and { 34, 52, 110 } or T.cartao), T.fundo)
    local titulo = ativo and (X.pulando and 'Pulando o expediente...' or 'Trabalhando... (Enter para parar)')
      or (pode and 'Iniciar expediente (Enter)' or 'Expediente indisponível')
    D.texto(titulo, x + 0.012, y + 0.012, 0.32, T.texto)
    D.texto(ativo and 'Tarefas aparecem aqui. Digite as letras antes do tempo acabar.' or (motivo or 'O dia passa no relógio do jogo.'),
      x + 0.012, y + 0.043, 0.22, T.suave)
    if (inp.enter or (inp.clicou and D.dentro(inp.mx, inp.my, x, y, w, 0.07))) then
      local ok, msg
      if ativo then X.pararSessao(c) ok, msg = true, 'Expediente pausado.'
      else ok, msg = X.iniciarSessao(c) end
      if avisarApp and msg then avisarApp(msg, ok) end
    end
  end
  y = y + hT + 0.015
  D.texto(string.format('Atalhos: F pular expediente   C café (%d)   Enter iniciar/parar   Backspace sair', (c.inventario and c.inventario.cafe) or 0),
    x, y, 0.22, T.suave)
end

return X
