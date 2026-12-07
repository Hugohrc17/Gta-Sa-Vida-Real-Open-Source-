"""Testes da lógica da carreira (LuaJIT via lupa). Uso: python tools/testar_logica.py"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0
def check(cond, msg):
    global falhas
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond: falhas += 1

lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
lua.execute(r'''
C = require 'devremoto.carreira'; P = require 'devremoto.processo'; T = require 'devremoto.trabalho'
L = require 'devremoto.loja'; S = require 'devremoto.sim'; E = require 'devremoto.email'; D = C.dados
function fixo(v) return function() return v end end
function seq(...) local t, i = {...}, 0 return function() i = i % #t + 1 return t[i] end end
function avancar(c, minutos, emSessao, rng)
  for _ = 1, minutos do c.agora = c.agora + 1; S.tickMinuto(c, emSessao, rng or fixo(0.5)) end
end
function acharEmail(c, tipo)
  for _, m in ipairs(c.email.mensagens) do if m.tipo == tipo and not m.resolvido then return m end end
end
function vagaDe(c, mercado, nivel)
  for _, v in ipairs(c.vagas) do if v.mercado == mercado and v.nivel == nivel and not v.candidatado then return v end end
end
''')
g = lua.globals()
C, P, T, L, S, E, D = g.C, g.P, g.T, g.L, g.S, g.E, g.D

# ---------- início
c = C.novoEstado(); S.inicializar(c, g.fixo(0.0))
check(c.emprego is None, 'começa desempregado')
check(E.naoLidos(c) == 1, 'e-mail de boas-vindas')
check(len(list(c.vagas.values())) == 29 and len(list(c.freelas.values())) == 3, 'vagas e freelas do dia gerados')

# ---------- processo seletivo completo (Jr local)
v = g.vagaDe(c, 'local', 'jr')
ok, msg = P.candidatar(c, v, g.fixo(0.0))
check(ok and len(list(c.candidaturas.values())) == 1, 'candidatura enviada: ' + msg)
ok2, motivo = P.avaliarVaga(c, v)[:2]
check(not ok2, 'não pode se candidatar 2x: ' + str(motivo))
g.avancar(c, 59, False, g.fixo(0.0))
check(c.candidaturas[1].etapa == 'triagem', 'triagem ainda em análise antes do prazo')
g.avancar(c, 200, False, g.fixo(0.0))
cand = c.candidaturas[1]
m = g.acharEmail(c, 'triagem')
check(cand.etapa == 'teste' and m and m.roleta.aprovado, 'triagem aprovada por e-mail com roleta')
rodadas = P.gerarTeste(c, cand, g.fixo(0.3))
check(len(list(rodadas.values())) == D.teste_rodadas and 'Y' not in ''.join(rodadas.values()) and 'C' not in ''.join(rodadas.values()), 'teste técnico sem C/Y')
apr, chance = P.concluirTeste(c, cand.id, 1.0, g.fixo(0.0))
check(apr and cand.etapa == 'entrevista' and abs(chance - 0.95) < 1e-9, f'teste aprovado (chance {chance:.2f})')
pergs = P.gerarPerguntas(c, cand, g.fixo(0.4))
check(len(list(pergs.values())) == 3, '3 perguntas de entrevista')
P.concluirEntrevista(c, cand.id, 1.0, g.fixo(0.0))
check(cand.etapa == 'resultado', 'aguardando resultado da entrevista')
g.avancar(c, 200, False, g.fixo(0.0))
prop = g.acharEmail(c, 'proposta')
check(prop and prop.roleta.aprovado and prop.dados.proposta, 'proposta recebida após resultado')
aceito, ch, txt = P.negociar(c, prop, 10, g.fixo(0.0))
check(aceito and prop.dados.negociado, 'negociação +10% aceita: ' + txt)
ok, txt = P.aceitarProposta(c, prop)
check(ok and c.emprego and len(list(c.candidaturas.values())) == 0, 'contratado: ' + txt)
emp = c.emprego
check(emp.satisfacao == D.satisfacao_inicial and emp.contrato in ('CLT', 'PJ'), f'contrato {emp.contrato} {emp.jornada}h')

# ---------- reprovação e roleta
c2 = C.novoEstado(); S.inicializar(c2, g.fixo(0.0))
P.candidatar(c2, g.vagaDe(c2, 'local', 'jr'), g.fixo(0.0))
g.avancar(c2, 200, False, g.fixo(0.99))
m = g.acharEmail(c2, 'triagem')
check(m and not m.roleta.aprovado and len(list(c2.candidaturas.values())) == 0, 'reprovado na triagem')

# ---------- expediente
emp.jornada = 8; emp.contrato = 'CLT'; emp.salario = 2000; emp.vr = 0; emp.moeda = 'BRL'
c.minutos_hoje = 0; c.proxima_tarefa = 0; c.atributos.energia = 100
pago, tarefas, eventos, parou = 0, 0, [], None
for i in range(600):
    c.agora += 1
    r = T.minuto(c, 'emprego', g.seq(0.9, 0.9, 0.9))
    pago += C.pegarPagamento(c)
    if r.tarefa: tarefas += 1
    eventos += list(r.eventos.values())
    if r.parar: parou = r.parar; break
liq = 2000 * D.liquido.CLT / D.dias_por_mes
pago = c.salario_mes
check(C.pegarPagamento(c) == 0, 'salário não cai a cada minuto (só acumula)')
check(abs(pago - liq) <= 2, f'expediente de 8h acumula 1 dia de salário líquido CLT (${pago} ~ {liq:.0f})')
check(parou and 'concluído' in parou, 'expediente para no limite: ' + str(parou))
check(tarefas >= 5, f'{tarefas} tarefas surgiram no expediente')
check(abs(c.atributos.energia - (100 - 8 * D.energia_gasto_hora)) < 0.5, f'energia gasta: {c.atributos.energia:.0f}')
check(not any('Salário' in x.desc for x in c.banco.extrato.values()), 'sem extrato de salário antes do dia de conta')
vpago = C.pagarSalarioMes(c)
check(vpago > 0 and any('Salário' in x.desc for x in c.banco.extrato.values()) and C.pegarPagamento(c) == vpago, 'salário do mês lançado no extrato de uma vez')
ok, motivo = T.podeSessao(c, 'emprego')
check(not ok, 'não trabalha mais hoje: ' + motivo)

# tarefas
t = T.gerarTarefa(c, g.fixo(0.0), 'bug')
s0 = c.emprego.satisfacao
msg, ev = T.resolverTarefa(c, t, True, 0.5)
pg = C.pegarPagamento(c)
check(c.emprego.satisfacao == s0 + 4 and pg > 0, f'tarefa entregue: {msg}')
msg, ev = T.resolverTarefa(c, t, False, 0)
check(c.emprego.satisfacao == s0 + 4 - D.tarefa_falha_satisf, 'tarefa falhou: ' + msg)
c.upgrades.monitor = True; c.upgrades.notebook = True; c.atributos.energia = 100
t2 = T.gerarTarefa(c, g.fixo(0.0), 'bug')
check(len(t2.sequencia) == 4 and t2.tempo_ms == D.tarefa_tempo_ms + 2000, 'upgrades: sequência menor e mais tempo')
t3 = T.gerarTarefa(c, g.fixo(0.0), 'reuniao')
check(t3.sequencia == '', 'reunião é apertar Y')

# café
c.atributos.energia = 10; c.inventario.cafe = 1
ok, msg = T.tomarCafe(c)
check(ok and c.atributos.energia == 40, 'café: ' + msg)
ok, msg = T.tomarCafe(c)
check(not ok, 'sem café: ' + msg)
c.atributos.energia = 0
ok, msg = T.podeSessao(c, 'emprego')
check(not ok and 'exausto' in msg, 'exausto não trabalha')
c.atributos.energia = 50
c.necess.fome = 100; c.necess.sono = 100
g.avancar(c, 60, False)
check(abs(c.atributos.energia - 65) < 0.01, 'energia recupera descansando (+15/h)')

# ---------- marcos: avaliação, promoção e 13º
c.emprego.satisfacao = 90
c.emprego.exp_empresa = 6 * D.minutos_por_mes; c.exp = 6 * D.minutos_por_mes
ev = lua.table()
antes = c.emprego.salario
C.verificarMarcos(c, ev, g.fixo(0.0))
evs = list(ev.values())
check(c.emprego.nivel == 'pleno', 'promovido a Pleno aos 6 meses')
check(any('EXCELENTE' in e for e in evs), 'avaliação excelente com satisfação 90')
check(c.emprego.salario > antes, f'salário subiu: {antes} -> {c.emprego.salario}')
c.emprego.exp_empresa = 12 * D.minutos_por_mes
ev = lua.table(); C.verificarMarcos(c, ev, g.fixo(0.0))
pg = C.pegarPagamento(c)
check(any('13º' in e for e in ev.values()) and pg > 0, f'13º + férias pagos: ${pg}')

# advertências e demissão
c.emprego.satisfacao = 20; c.emprego.advertencias = 1
c.emprego.exp_empresa = c.emprego.prox_avaliacao * D.minutos_por_mes
ev = lua.table(); C.verificarMarcos(c, ev, g.fixo(0.0))
check(c.emprego is None and any('DEMITIDO' in e for e in ev.values()), 'demitido com 2 advertências')
rep = c.atributos.reputacao

# ---------- layoff
c3 = C.novoEstado(); S.inicializar(c3, g.fixo(0.0))
C.contratar(c3, lua.table_from({'empresa': 'Boto Bank', 'area': 'QA', 'nivel': 'jr', 'mercado': 'local', 'moeda': 'BRL',
                 'salario': 3000, 'contrato': 'CLT', 'jornada': 8, 'vr': 0}))
c3.minutos_hoje = 300
evs = S.novoDia(c3, g.fixo(0.001))
pg = C.pegarPagamento(c3)
check(c3.emprego is None and pg == int(3000 * 0.85), f'layoff CLT paga rescisão (${pg})')

# faltas
C.contratar(c3, lua.table_from({'empresa': 'Boto Bank', 'area': 'QA', 'nivel': 'jr', 'mercado': 'local', 'moeda': 'BRL',
                 'salario': 3000, 'contrato': 'PJ', 'jornada': 8, 'vr': 0}))
s0 = c3.emprego.satisfacao
S.novoDia(c3, g.fixo(0.9)); S.novoDia(c3, g.fixo(0.9))
check(c3.emprego.satisfacao == s0 - D.penalidade_falta, 'faltar 2 dias seguidos reduz satisfação')

# ---------- recrutadores, contraproposta e golpe
c4 = C.novoEstado(); S.inicializar(c4, g.fixo(0.0))
c4.exp = 10 * D.minutos_por_mes; c4.atributos.ingles = 1
C.contratar(c4, lua.table_from({'empresa': 'Caju Pay', 'area': 'Back-end', 'nivel': 'pleno', 'mercado': 'local', 'moeda': 'BRL',
                 'salario': 6000, 'contrato': 'CLT', 'jornada': 8, 'vr': 800}))
c4.proxima_oferta = c4.agora + 1
g.avancar(c4, 2, False, g.seq(0.5, 0.9, 0.3, 0.2, 0.7, 0.1, 0.6))
of = g.acharEmail(c4, 'oferta')
check(of is not None, 'recrutador mandou proposta')
if of:
    p = of.dados.proposta
    check(C.brutoJogo(p) > C.brutoJogo(c4.emprego), f'proposta paga mais: {C.textoSalario(p)} | {C.textoBeneficios(p)}')
    ok, ch, txt = P.pedirContraproposta(c4, of, g.fixo(0.0))
    check(ok and C.brutoJogo(c4.emprego) > 6000, 'contraproposta: ' + txt)
    ok, ch, txt = P.pedirContraproposta(c4, of, g.fixo(0.0))
    check(not ok, 'contraproposta só 1 vez')
c4.proxima_oferta = c4.agora + 1
g.avancar(c4, 2, False, g.fixo(0.05))
gol = g.acharEmail(c4, 'golpe')
check(gol is not None, 'e-mail de golpe chegou')
if gol:
    taxa = P.pagarGolpe(c4, gol)
    check(taxa > 0, f'pagar golpe custa ${taxa}')
    g.avancar(c4, 61, False, g.fixo(0.9))
    check(any('golpe' in m.assunto.lower() for m in c4.email.mensagens.values()), 'aviso de golpe chega depois')

# gringa
c5 = C.novoEstado(); S.inicializar(c5, g.fixo(0.0))
c5.exp = 7 * D.minutos_por_mes
vg = g.vagaDe(c5, 'gringa', 'pleno')
pode, motivo, _ = P.avaliarVaga(c5, vg)
check(not pode and 'Inglês' in motivo, 'gringa exige inglês: ' + motivo)
c5.atributos.ingles = 1
vg.requisito_meses = 0
pode, motivo, _ = P.avaliarVaga(c5, vg)
check(pode, 'pleno com inglês intermediário pode pegar gringa')
check(vg.contrato == 'PJ' and vg.moeda == 'USD', 'gringa é PJ em dólar')
check(C.brutoJogo(vg) == vg.salario * 5, f'x5: US$ {vg.salario} = ${C.brutoJogo(vg)}')
vj = g.vagaDe(c5, 'local', 'jr')
check(not P.avaliarVaga(c5, vj)[0], 'pleno não pega Jr')

# ---------- loja e estudo
c6 = C.novoEstado(); S.inicializar(c6, g.fixo(0.0))
ok, msg, custo = L.comprarUpgrade(c6, 'cadeira', 100)[:3]
check(not ok and custo == 0, 'sem dinheiro: ' + msg)
ok, msg, custo, desc = L.comprarUpgrade(c6, 'cadeira', 99999)
check(ok and custo == 2500 and c6.upgrades.cadeira, 'comprou cadeira')
ok, msg, custo, desc = L.comprarCurso(c6, 99999)
check(ok and c6.estudo.total == 16 * 60, 'curso de inglês comprado')
parou = None
for _ in range(16 * 60):
    c6.atributos.energia = 100
    r = T.minuto(c6, 'estudo', g.fixo(0.5))
    if r.parar: parou = r.parar; break
check(c6.atributos.ingles == 1 and c6.estudo is None, 'curso concluído: inglês Intermediário')

# ---------- freela
f = c6.freelas[1]
ok, msg = P.aceitarFreela(c6, f)
check(ok, msg)
total, pago = c6.freela.total, 0
c6.atributos.energia = 100
for _ in range(total):
    c6.agora += 1
    r = T.minuto(c6, 'freela', g.fixo(0.5)); pago += C.pegarPagamento(c6)
check(c6.freela is None and pago == f.valor and c6.exp > 0, f'freela entregue: ${pago}, exp {c6.exp:.0f}')

# ---------- migração v0.2
velho = lua.table_from({'minutos_trabalhados': 1500, 'centavos_pendentes': 30, 'total_ganho': 5000, 'dia': 4,
    'historico': lua.table(), 'vagas': lua.table(), 'vagas_dia': 4,
    'emprego': lua.table_from({'empresa': 'Tucano Tech', 'area': 'Mobile', 'nivel': 'jr', 'mercado': 'local',
                               'moeda': 'BRL', 'salario': 2500, 'desde_dia': 1, 'minutos_na_empresa': 1500})})
S.inicializar(velho, g.fixo(0.0))
check(velho.versao == 3 and velho.exp == 1500 and velho.emprego.contrato == 'CLT' and velho.emprego.exp_empresa == 1500,
      'migração v0.2 -> v3 preserva experiência e emprego')
check(velho.emprego.prox_avaliacao == 6 and velho.atributos.energia == 100, 'migração preenche campos novos')

print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
