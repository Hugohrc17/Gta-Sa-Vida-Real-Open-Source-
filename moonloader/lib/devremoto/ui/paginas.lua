-- devremoto/ui/paginas.lua - Páginas do DevOS, usadas pelo PC e pelo celular.
--
-- ctx (montado pelo dev_remoto.lua):
--   ctx.C, ctx.P, ctx.T, ctx.L, ctx.E, ctx.D, ctx.U   módulos de lógica
--   ctx.c()               estado da carreira
--   ctx.saldo()           dinheiro do jogador
--   ctx.agir(fn, depois)  executa fn no loop principal; depois(resultado) opcional
--   ctx.sessao()          modo da sessão atual ou nil
--   ctx.iniciarSessao(modo), ctx.tomarCafe(), ctx.levantar()
-- ui (estado da janela): ui.compacto (celular), ui.abrirModal(tipo, dados), ui.setPagina(id)

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local Pg = {}
local V2 = imgui.ImVec2

local function corMercado(m) return (m ~= 'local') and T.cor.roxo or T.cor.destaque end

local function badgesProposta(ctx, p)
  local l = {
    { ctx.C.mercado(p.mercado).rotulo, corMercado(p.mercado) },
    { p.contrato, p.contrato == 'PJ' and T.cor.laranja or T.cor.verde },
    { ctx.C.nomeNivel(p.nivel), T.cor.suave },
    { p.jornada .. 'h/dia', p.jornada < 8 and T.cor.verde or T.cor.suave },
  }
  local idi = ctx.C.idiomaDe(p)
  if idi then table.insert(l, 2, { ctx.C.nomeIdioma(idi), T.cor.amarelo }) end
  if p.moeda and p.moeda ~= 'BRL' then table.insert(l, 2, { p.moeda, T.cor.suave }) end
  return l
end

------------------------------------------------------------------------
-- Início
------------------------------------------------------------------------
function Pg.inicio(ctx, ui)
  local C, U, c = ctx.C, ctx.U, ctx.c()
  local emp = c.emprego
  T.titulo(emp and ('Olá, Dev ' .. C.nomeNivel(emp.nivel) .. '!') or 'Olá! Bora arrumar um emprego?')
  T.suave(emp and (emp.empresa .. ' • ' .. emp.area) or 'Você está sem emprego no momento.')
  imgui.Spacing()

  local largura = imgui.GetContentRegionAvail().x
  local col = ui.compacto and 2 or 4
  local w = (largura - (col - 1) * 8) / col
  local stats = {
    { 'Nível', C.nomeNivel(C.nivelProfissional(c)), T.cor.destaque2 },
    { 'Experiência', C.meses(c) .. ' meses', T.cor.texto },
    { 'Reputação', string.format('%d/100', c.atributos.reputacao), T.cor.amarelo },
    { 'Energia', string.format('%d%%', c.atributos.energia), c.atributos.energia < 25 and T.cor.vermelho or T.cor.verde },
  }
  for i, s in ipairs(stats) do
    if (i - 1) % col ~= 0 then imgui.SameLine(0, 8) end
    imgui.PushStyleColor(imgui.Col.ChildBg, T.cor.cartao)
    T.beginChild('stat' .. i, V2(w, 58), false, 0)
    imgui.SetCursorPos(V2(10, 8))
    T.stat(s[1], s[2], s[3])
    imgui.EndChild()
    imgui.PopStyleColor(1)
  end
  imgui.Spacing()

  local frac, faltam, prox = C.progressoNivel(c)
  T.barra('Progresso de carreira', frac, T.cor.destaque,
    prox and string.format('%s em %d mês(es)', prox.nome, faltam) or 'Nível máximo')
  imgui.Spacing()

  local naoLidos = ctx.E.naoLidos(c)
  T.cartao('resumo', ui.compacto and 120 or 96, function()
    T.txt(string.format('E-mails não lidos: %d', naoLidos))
    T.txt(string.format('Processos seletivos: %d de %d', #c.candidaturas, ctx.D.max_candidaturas))
    if emp then
      T.txt(string.format('Hoje: %s de %dh • %s/h', U.horasMin(c.minutos_hoje), ctx.T.limiteHoje(c) / 60,
        '$' .. U.dinheiro(C.ganhoPorHora(emp))))
    elseif c.freela then
      T.txt(string.format('Freela: %s (%d%%)', c.freela.titulo, math.floor(c.freela.feitos / c.freela.total * 100)))
    else
      T.txt('Dica: faça freelas na aba Vagas enquanto procura emprego.')
    end
  end)
  imgui.Spacing()
  if naoLidos > 0 and T.botaoPrimario('Abrir e-mails (' .. naoLidos .. ')') then ui.setPagina('email') end
  if not ui.compacto then
    imgui.SameLine()
    if emp and T.botaoVerde('Iniciar expediente') then ctx.iniciarSessao('emprego') end
  end
end

------------------------------------------------------------------------
-- E-mail
------------------------------------------------------------------------
local function acoesEmail(ctx, ui, m)
  local C, P, E, U, c = ctx.C, ctx.P, ctx.E, ctx.U, ctx.c()
  if m.roleta and not m.roleta.visto then return end
  if E.expirado(c, m) then T.cor_txt(T.cor.vermelho, 'Expirado.') return end
  if m.resolvido then
    if m.dados and m.dados.retirada then T.cor_txt(T.cor.vermelho, 'Proposta retirada pela empresa.')
    else T.suave('Resolvido.') end
    return
  end
  if m.expira then T.cor_txt(T.cor.amarelo, 'Prazo: ' .. U.textoPrazo(m.expira - c.agora)) end

  if m.tipo == 'triagem' and m.dados and m.dados.cand then
    local cand = P.buscarCand(c, m.dados.cand)
    if cand and cand.etapa == 'teste' then
      if ui.compacto then T.cor_txt(T.cor.amarelo, 'O teste técnico só pode ser feito no PC.')
      elseif T.botaoPrimario('Fazer teste técnico', V2(200, 30)) then ui.abrirModal('teste', { cand = cand.id, msg = m.id }) end
    end
  elseif m.tipo == 'entrevista' and m.dados then
    local cand = P.buscarCand(c, m.dados.cand)
    if cand and cand.etapa == 'entrevista' then
      if T.botaoPrimario('Fazer entrevista', V2(200, 30)) then ui.abrirModal('entrevista', { cand = cand.id }) end
    end
  elseif (m.tipo == 'proposta' or m.tipo == 'oferta') and m.dados and m.dados.proposta then
    local p = m.dados.proposta
    T.badges(badgesProposta(ctx, p))
    T.cor_txt(T.cor.verde, C.textoSalario(p))
    T.suave(C.textoBeneficios(p))
    T.suave(string.format('Líquido no jogo: ~$%s/mês', U.dinheiro(C.liquidoMensal(p))))
    if c.emprego then
      T.suave(string.format('Seu atual: %s (líquido ~$%s)', C.textoSalario(c.emprego), U.dinheiro(C.liquidoMensal(c.emprego))))
    end
    imgui.Spacing()
    if T.botaoVerde('Aceitar') then
      ctx.agir(function() local ok, txt = P.aceitarProposta(c, m) return { msg = txt, tipo = ok and 'ok' or 'erro' } end)
    end
    if not m.dados.negociado then
      imgui.SameLine()
      if T.botao('Pedir +10%') then
        ctx.agir(function() local ok, ch, txt = P.negociar(c, m, 10) return { roleta = { ch, ok, 'Negociação +10%' }, msg = txt, tipo = ok and 'ok' or 'erro' } end)
      end
      imgui.SameLine()
      if T.botao('Pedir +20%') then
        ctx.agir(function() local ok, ch, txt = P.negociar(c, m, 20) return { roleta = { ch, ok, 'Negociação +20%' }, msg = txt, tipo = ok and 'ok' or 'erro' } end)
      end
    end
    if m.tipo == 'oferta' and c.emprego and not m.dados.contraproposta then
      if ui.compacto or m.dados.negociado then else imgui.SameLine() end
      if T.botao('Usar como contraproposta') then
        ctx.agir(function() local ok, ch, txt = P.pedirContraproposta(c, m) return { roleta = { ch, ok, 'Contraproposta na ' .. (c.emprego and c.emprego.empresa or 'empresa') }, msg = txt, tipo = ok and 'ok' or 'erro' } end)
      end
    end
    if T.botaoVermelho('Recusar') then
      ctx.agir(function() local _, txt = P.recusarProposta(c, m) return { msg = txt, tipo = 'info' } end)
    end
  elseif m.tipo == 'golpe' then
    if T.botaoVermelho(string.format('Pagar taxa de $%s', U.dinheiro(m.dados.taxa))) then
      ctx.agir(function()
        if ctx.saldo() < m.dados.taxa then return { msg = 'Saldo insuficiente.', tipo = 'erro' } end
        local taxa = P.pagarGolpe(c, m)
        ctx.debitar(taxa, 'Taxa de cadastro - ' .. m.dados.empresa)
        return { msg = 'Taxa paga. Aguarde o contato da empresa...', tipo = 'info' }
      end)
    end
    imgui.SameLine()
    if T.botao('Ignorar e apagar') then
      ctx.agir(function() E.remover(c, m.id); ui.emailSel = nil return { msg = 'E-mail apagado. Boa!', tipo = 'ok' } end)
    end
  end
end

function Pg.email(ctx, ui)
  local E, U, c = ctx.E, ctx.U, ctx.c()
  local msgs = c.email.mensagens
  local sel = ui.emailSel and E.buscar(c, ui.emailSel)

  if ui.compacto and sel then
    if T.botao('< Caixa de entrada') then ui.emailSel = nil return end
  end

  local function lista()
    if #msgs == 0 then T.suave('Nenhum e-mail.') end
    for _, m in ipairs(msgs) do
      imgui.PushIDInt(m.id)
      local d, h, mi = U.relogio(m.quando or 0)
      local rot = (m.lido and '   ' or '• ') .. m.assunto
      if imgui.Selectable(rot .. '##e', sel and sel.id == m.id, 0, V2(0, 0)) then
        ui.emailSel = m.id
        m.lido = true
      end
      T.suave(string.format('   %s  •  %s %02d:%02d%s', m.de, ctx.U.data(d - 1), h, mi,
        (m.expira and not m.resolvido and not E.expirado(c, m)) and '  •  com prazo' or ''))
      imgui.PopID()
    end
  end

  local function leitura()
    if not sel then T.suave('Selecione um e-mail.') return end
    sel.lido = true
    T.titulo(sel.assunto, 1.15)
    T.suave('De: ' .. sel.de)
    imgui.Separator()
    if sel.roleta then
      if not sel.roleta.visto then
        ui.roletaEmail = ui.roletaEmail or {}
        local rl = ui.roletaEmail[sel.id]
        if not rl then
          rl = T.novaRoleta(sel.roleta.chance, sel.roleta.aprovado)
          ui.roletaEmail[sel.id] = rl
        end
        if T.roleta(rl, ui.compacto and 70 or 85) then sel.roleta.visto = true end
        return
      end
      T.cor_txt(sel.roleta.aprovado and T.cor.verde or T.cor.vermelho,
        string.format('%s (chance era %d%%)', sel.roleta.aprovado and 'Aprovado' or 'Reprovado',
          math.floor(sel.roleta.chance * 100 + 0.5)))
    end
    T.wrap(sel.corpo or '')
    imgui.Spacing()
    acoesEmail(ctx, ui, sel)
    if sel.resolvido or not sel.expira or E.expirado(ctx.c(), sel) then
      imgui.Spacing()
      if T.botao('Apagar') then
        ctx.agir(function() E.remover(c, sel.id) end)
        ui.emailSel = nil
      end
    end
  end

  if ui.compacto then
    T.beginChild('email_c', V2(0, 0), false, 0)
    if sel then leitura() else lista() end
    imgui.EndChild()
  else
    local w = imgui.GetContentRegionAvail().x
    T.beginChild('email_lista', V2(w * 0.40, 0), true, 0)
    lista()
    imgui.EndChild()
    imgui.SameLine()
    T.beginChild('email_ler', V2(0, 0), true, 0)
    leitura()
    imgui.EndChild()
  end
end

------------------------------------------------------------------------
-- Vagas, processos e freelas
------------------------------------------------------------------------
local function listaVagas(ctx, ui)
  local C, P, U, c = ctx.C, ctx.P, ctx.U, ctx.c()
  local idi = {}
  for _, id in ipairs(ctx.D.idiomas_ordem) do
    local n = C.nivelIdioma(c, id)
    if n > 0 then idi[#idi + 1] = C.nomeIdioma(id) .. ' ' .. C.nomeIngles(n) end
  end
  T.suave(string.format('Seu nível: %s • %d/%d processos', C.nomeNivel(C.nivelProfissional(c)), #c.candidaturas, ctx.D.max_candidaturas))
  T.suave('Idiomas: ' .. (#idi > 0 and table.concat(idi, ', ') or 'só português'))
  T.suave('Câmbio: US$ 1 = $5  •  € 1 = $6  •  CHF 1 = $7  •  ¥ 1 = $0,8')
  for _, v in ipairs(c.vagas) do
    imgui.PushIDInt(v.id)
    local pode, motivo, chance = P.avaliarVaga(c, v)
    T.cartao('vaga', ui.compacto and 122 or 98, function()
      T.cor_txt(T.cor.texto, v.empresa)
      if not ui.compacto then imgui.SameLine() end
      T.badges(badgesProposta(ctx, v))
      T.cor_txt(T.cor.verde, 'Dev ' .. v.area .. ' • ' .. C.textoSalario(v))
      T.suave(string.format('Exige %d meses • Triagem %d%% • %s', v.requisito_meses,
        math.floor(chance * 100 + 0.5), C.textoBeneficios(v)))
      if pode then
        if T.botaoPrimario('Candidatar-se') then
          ctx.agir(function() local ok, txt = P.candidatar(c, v) return { msg = txt, tipo = ok and 'ok' or 'erro' } end)
        end
      else
        T.cor_txt(v.candidatado and T.cor.amarelo or T.cor.suave, motivo)
      end
    end)
    imgui.PopID()
  end
end

local function listaProcessos(ctx, ui)
  local C, P, U, c = ctx.C, ctx.P, ctx.U, ctx.c()
  if #c.candidaturas == 0 then T.suave('Nenhum processo em andamento. Candidate-se na aba Vagas.') return end
  local etapas = { 'triagem', 'teste', 'entrevista', 'resultado', 'proposta' }
  for _, cand in ipairs(c.candidaturas) do
    imgui.PushIDInt(cand.id)
    T.cartao('proc', 100, function()
      T.cor_txt(T.cor.texto, cand.vaga.empresa .. ' • Dev ' .. cand.vaga.area .. ' ' .. C.nomeNivel(cand.vaga.nivel))
      local idx = 1
      for i, e in ipairs(etapas) do if e == cand.etapa then idx = i end end
      T.barra('Etapa: ' .. P.nomeEtapa(cand.etapa), idx / #etapas, T.cor.destaque,
        cand.prazo and ('prazo ' .. U.textoPrazo(cand.prazo - c.agora)) or nil)
      if cand.etapa == 'teste' then
        if ui.compacto then T.cor_txt(T.cor.amarelo, 'Faça o teste pelo PC.')
        elseif T.botaoPrimario('Fazer teste técnico') then ui.abrirModal('teste', { cand = cand.id }) end
      elseif cand.etapa == 'entrevista' then
        if T.botaoPrimario('Fazer entrevista') then ui.abrirModal('entrevista', { cand = cand.id }) end
      elseif cand.etapa == 'proposta' then
        T.cor_txt(T.cor.verde, 'Você recebeu uma proposta! Veja no e-mail.')
      else
        T.suave('Aguardando resposta da empresa por e-mail...')
      end
    end)
    imgui.PopID()
  end
end

local function listaFreelas(ctx, ui)
  local P, U, c = ctx.P, ctx.U, ctx.c()
  if c.emprego then T.suave('Freelas são para quem está sem emprego.') return end
  if c.freela then
    local f = c.freela
    T.cartao('freela_ativo', 90, function()
      T.cor_txt(T.cor.texto, 'Freela ativo: ' .. f.titulo)
      T.barra('Progresso', f.feitos / f.total, T.cor.verde, string.format('%s de %s', U.horasMin(f.feitos), U.horasMin(f.total)))
      if not ui.compacto and T.botaoVerde('Trabalhar no freela') then ctx.iniciarSessao('freela') end
    end)
    return
  end
  T.suave('Trabalhos rápidos: pagam na entrega e dão metade da experiência.')
  for _, f in ipairs(c.freelas) do
    imgui.PushIDInt(f.id)
    T.cartao('fr', 70, function()
      T.cor_txt(T.cor.texto, f.titulo)
      T.suave(string.format('%s • %dh • paga $%s', f.area, f.horas, U.dinheiro(f.valor)))
      if f.aceito then T.suave('Aceito') elseif T.botaoPrimario('Aceitar freela') then
        ctx.agir(function() local ok, txt = P.aceitarFreela(c, f) return { msg = txt, tipo = ok and 'ok' or 'erro' } end)
      end
    end)
    imgui.PopID()
  end
end

function Pg.vagas(ctx, ui)
  if imgui.BeginTabBar('abas_vagas', 0) then
    if imgui.BeginTabItem('Vagas do dia', nil, 0) then
      T.beginChild('vg', V2(0, 0), false, 0); listaVagas(ctx, ui); imgui.EndChild()
      imgui.EndTabItem()
    end
    if imgui.BeginTabItem('Meus processos (' .. #ctx.c().candidaturas .. ')', nil, 0) then
      T.beginChild('pr', V2(0, 0), false, 0); listaProcessos(ctx, ui); imgui.EndChild()
      imgui.EndTabItem()
    end
    if imgui.BeginTabItem('Freelas', nil, 0) then
      T.beginChild('fr', V2(0, 0), false, 0); listaFreelas(ctx, ui); imgui.EndChild()
      imgui.EndTabItem()
    end
    imgui.EndTabBar()
  end
end

------------------------------------------------------------------------
-- Trabalho
------------------------------------------------------------------------
function Pg.trabalho(ctx, ui)
  local C, U, D, c = ctx.C, ctx.U, ctx.D, ctx.c()
  local emp = c.emprego
  if not emp then
    T.titulo('Sem emprego')
    T.wrap('Procure vagas na aba Vagas ou faça freelas. Recrutadores também podem te mandar propostas por e-mail.')
    if c.freela and not ui.compacto then
      imgui.Spacing()
      if T.botaoVerde('Trabalhar no freela: ' .. c.freela.titulo) then ctx.iniciarSessao('freela') end
    end
    return
  end
  T.titulo(emp.empresa)
  T.badges(badgesProposta(ctx, emp))
  T.cor_txt(T.cor.verde, C.textoSalario(emp) .. string.format('  •  líquido ~$%s/mês  •  $%s/h',
    U.dinheiro(C.liquidoMensal(emp)), U.dinheiro(C.ganhoPorHora(emp))))
  T.suave(C.textoBeneficios(emp) .. string.format('  •  %d meses de casa', C.mesesNaEmpresa(emp)))
  imgui.Spacing()
  local s = emp.satisfacao
  T.barra('Satisfação do chefe', s / 100, s >= 70 and T.cor.verde or s >= 40 and T.cor.amarelo or T.cor.vermelho,
    string.format('%d%%  •  advertências %d/2', s, emp.advertencias))
  T.barra('Expediente de hoje', c.minutos_hoje / ctx.T.limiteHoje(c), T.cor.destaque,
    string.format('%s de %dh', U.horasMin(c.minutos_hoje), ctx.T.limiteHoje(c) / 60))
  T.barra('Energia', c.atributos.energia / 100, c.atributos.energia < 25 and T.cor.vermelho or T.cor.verde,
    string.format('%d%%  •  %d café(s)', c.atributos.energia, c.inventario.cafe or 0))
  T.cor_txt(T.cor.verde, string.format('Salário acumulado do mês: $%s  •  paga em %d dia(s) de jogo', U.dinheiro(math.floor(c.salario_mes or 0)), ctx.C.diasParaConta(c)))
  T.suave(string.format('Próxima avaliação: %d meses de casa  •  13º: %s', emp.prox_avaliacao,
    emp.contrato == 'CLT' and (emp.prox_13 .. ' meses') or 'não tem (PJ)'))
  imgui.Spacing()

  local pode, motivo = ctx.T.podeSessao(c, 'emprego')
  if not ui.compacto then
    if pode then
      if T.botaoVerde('Iniciar expediente', V2(190, 34)) then ctx.iniciarSessao('emprego') end
    else
      T.cor_txt(T.cor.amarelo, motivo)
    end
    imgui.SameLine()
    if T.botao('Tomar café (C)', V2(140, 34)) then ctx.tomarCafe() end
    if pode and T.botao('Pular até o fim do expediente') then ctx.pularExpediente() end
  end
  imgui.Spacing(); imgui.Separator(); imgui.Spacing()
  if not ui.confirmarDemissao then
    if T.botaoVermelho('Pedir demissão') then ui.confirmarDemissao = true end
  else
    T.cor_txt(T.cor.vermelho, 'Tem certeza? Sair antes de 3 meses custa reputação.')
    if T.botaoVermelho('Sim, pedir demissão') then
      ui.confirmarDemissao = false
      ctx.agir(function() local ok, txt = C.pedirDemissao(c) return { msg = txt, tipo = 'info' } end)
    end
    imgui.SameLine()
    if T.botao('Cancelar') then ui.confirmarDemissao = false end
  end
end

------------------------------------------------------------------------
-- Cursos (os upgrades e o café agora são vendidos e entregues pela DevShop)
------------------------------------------------------------------------
function Pg.cursos(ctx, ui)
  local L, U, c, C, D = ctx.L, ctx.U, ctx.c(), ctx.C, ctx.D
  T.titulo('Cursos de idiomas', 1.15)
  T.suave('Idiomas abrem vagas em outros países: inglês (EUA/Europa), francês (França, Suíça), alemão (Alemanha, Suíça) e mandarim (China).')
  T.suave('Mandarim e alemão são mais caros e longos. Um curso por vez.')
  for _, id in ipairs(D.idiomas_ordem) do
    local curso = L.proximoCurso(c, id)
    imgui.PushIDStr('idi' .. id)
    T.cartao('curso', 96, function()
      T.txt(string.format('%s: %s', C.nomeIdioma(id), C.nomeIngles(C.nivelIdioma(c, id))))
      if c.estudo and (c.estudo.idioma or 'ingles') == id then
        local e = c.estudo
        T.barra(e.nome, e.feitos / e.total, T.cor.roxo, U.horasMin(e.total - e.feitos) .. ' restantes')
        if not ui.compacto and T.botaoPrimario('Estudar agora') then ctx.iniciarSessao('estudo') end
      elseif curso then
        T.suave(string.format('%s • $%s • %dh de estudo no PC', curso.nome, U.dinheiro(curso.preco), curso.horas))
        if T.botaoPrimario('Comprar curso') then
          ctx.agir(function()
            local ok, txt, custo, desc = L.comprarCurso(c, ctx.saldo(), id)
            if ok and custo > 0 then ctx.debitar(custo, desc) end
            return { msg = txt, tipo = ok and 'ok' or 'erro' }
          end)
        end
      else
        T.cor_txt(T.cor.verde, 'Você é fluente!')
      end
    end)
    imgui.PopID()
  end
end

function Pg.devshop(ctx, ui)
  require('devremoto.ui.devshop').desenhar(ctx, ui, Pg)
end
Pg.loja = Pg.devshop

------------------------------------------------------------------------
-- Banco
------------------------------------------------------------------------
function Pg.carros(ctx, ui)
  T.titulo('Concessionárias online', 1.3)
  T.suave('Compre sem sair de casa: retire na loja ou receba por caminhão cegonha.')
  ui.co = ui.co or {}
  require('devremoto.ui.concessionaria').online(ctx, ui.co, ctx.c())
end

function Pg.imoveis(ctx, ui)
  require('devremoto.ui.imoveis_ui').desenhar(ctx, ui)
end

function Pg.banco(ctx, ui)
  require('devremoto.ui.banco_ui').desenhar(ctx, ui)
end

------------------------------------------------------------------------
-- Perfil
------------------------------------------------------------------------
function Pg.perfil(ctx, ui)
  local C, U, D, c = ctx.C, ctx.U, ctx.D, ctx.c()
  T.titulo('Perfil profissional')
  T.txt(string.format('Nível: %s  •  %d meses de experiência', C.nomeNivel(C.nivelProfissional(c)), C.meses(c)))
  for _, id in ipairs(D.idiomas_ordem) do T.txt(C.nomeIdioma(id) .. ': ' .. (C.nivelIdioma(c, id) > 0 and C.nomeIngles(C.nivelIdioma(c, id)) or 'não fala')) end
  T.barra('Reputação', c.atributos.reputacao / 100, T.cor.amarelo, string.format('%d/100', c.atributos.reputacao))
  T.suave('Reputação alta = mais propostas de recrutadores e mais chance na triagem.')
  imgui.Spacing()
  T.txt('Experiência por área')
  local tem = false
  for _, a in ipairs(D.areas) do
    local m = (c.exp_areas[a] or 0) / D.minutos_por_mes
    if m > 0 then
      tem = true
      T.barra(a, math.min(1, m / 24), T.cor.destaque, string.format('%.1f meses', m))
    end
  end
  if not tem then T.suave('Nenhuma ainda.') end
  imgui.Spacing()
  T.txt('Upgrades: ' .. (function()
    local l = {}
    for _, u in ipairs(D.upgrades) do if c.upgrades[u.id] then l[#l + 1] = u.nome end end
    return #l > 0 and table.concat(l, ', ') or 'nenhum'
  end)())
  imgui.Separator()
  T.txt('Histórico')
  for i = 1, math.min(10, #c.historico) do
    T.suave(string.format('%s  %s', ctx.U.data(c.historico[i].dia), c.historico[i].texto))
  end
end

return Pg
