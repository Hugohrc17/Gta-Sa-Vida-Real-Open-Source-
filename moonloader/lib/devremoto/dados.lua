-- devremoto/dados.lua - Tabelas de balanceamento. Sem chamadas do jogo.
--
-- Fontes dos salários (pesquisa de 2026-12-01):
--  * Local (R$/mês): Pesquisa Salarial de Programadores 2025 do Código Fonte TV (12.510 respostas):
--    médias Jr R$ 4.154, Pleno R$ 7.841, Sênior R$ 15.635, Especialista/Tech Lead R$ 19.290.
--    Faixas CLT de mercado: Jr R$ 2.500-4.500, Pleno R$ 5.000-9.000, Sênior R$ 10.000-18.000 (Mestres da Web 2026).
--  * Gringa (US$/mês): TechFX Global Salary 2025 (1.428 brasileiros remotos): Pleno ~US$ 54.900/ano (~4.575/mês),
--    Sênior ~US$ 83.200/ano (~6.930/mês), Staff/Principal US$ 92.300-122.500/ano.
--  * PJ costuma pagar ~30% a mais no bruto, sem benefícios.
-- No jogo, R$ 1 = $1. Gringa: US$ x cambio_usd (5, simplificação pedida).

local D = {}

-- Tempo ---------------------------------------------------------------------
D.ms_por_minuto     = 1000  -- 1 minuto de jogo = 1 s real (relógio padrão do SA)
D.dias_por_mes      = 5     -- dias de jogo em 1 mês financeiro: salário rende por hora, contas e parcelas vencem 1x por mês
D.minutos_por_mes   = 480   -- unidades de experiência por mês (1 expediente completo = 1 mês)
D.horas_max_dia     = 8     -- teto de horas de trabalho por dia (a jornada do contrato pode ser menor)
D.cambio_usd        = 5

-- Moedas: no jogo $ 1 = R$ 1; cambio = quantos $ vale 1 unidade da moeda (simplificado, só para o jogo ficar divertido)
D.moedas = {
  BRL = { simb = 'R$',  cambio = 1,   nome = 'Real' },
  USD = { simb = 'US$', cambio = 5,   nome = 'Dólar' },
  EUR = { simb = '€',   cambio = 6,   nome = 'Euro' },
  CHF = { simb = 'CHF', cambio = 7,   nome = 'Franco suíço' },
  CNY = { simb = '¥',   cambio = 0.8, nome = 'Yuan' },
}

-- Níveis profissionais (experiência total em meses) ---------------------------
D.niveis = {
  { id = 'jr',     nome = 'Júnior',    meses = 0 },
  { id = 'pleno',  nome = 'Pleno',     meses = 6 },
  { id = 'senior', nome = 'Sênior',    meses = 18 },
  { id = 'lead',   nome = 'Tech Lead', meses = 36 },
}

-- Faixas salariais mensais brutas [min, max] -----------------------------------
D.faixas = {
  ['local'] = {
    jr = { 2000, 5000 }, pleno = { 5000, 10000 }, senior = { 10000, 19000 }, lead = { 16000, 26000 },
  },
  gringa = {
    pleno = { 3000, 6000 }, senior = { 5500, 9000 }, lead = { 8000, 12000 },   -- US$
  },
  franca   = { pleno = { 3500, 5500 },  senior = { 5000, 7500 },   lead = { 6500, 9500 } },     -- EUR
  alemanha = { pleno = { 4500, 6500 },  senior = { 6000, 8500 },   lead = { 7500, 10500 } },    -- EUR
  suica    = { pleno = { 6500, 9000 },  senior = { 8500, 11500 },  lead = { 10500, 14000 } },   -- CHF (1 franco = $ 7)
  china    = { pleno = { 20000, 35000 }, senior = { 30000, 50000 }, lead = { 45000, 70000 } },   -- CNY (1 yuan = $ 0,8)
}
D.bonus_pj = 1.30          -- vagas PJ locais pagam ~30% a mais no bruto
D.chance_pj_local = 0.35   -- fração das vagas locais que são PJ (gringa é sempre PJ)

-- Impostos simplificados (líquido = bruto x fator) -----------------------------
D.liquido = { CLT = 0.85, PJ = 0.94 }
D.vr_clt = { 600, 1000 }   -- vale-refeição mensal das vagas CLT

-- Jornadas possíveis (horas por dia) e chance de cada uma
D.jornadas = { { horas = 8, peso = 70 }, { horas = 6, peso = 25 }, { horas = 4, peso = 5 } }

-- Requisito de experiência por vaga [min, max] em meses
D.requisito_meses = { jr = { 0, 0 }, pleno = { 6, 8 }, senior = { 18, 22 }, lead = { 36, 40 } }

-- Vagas geradas por dia
D.vagas_por_dia = {
  { mercado = 'local',  nivel = 'jr',     qtd = 5 },
  { mercado = 'local',  nivel = 'pleno',  qtd = 4 },
  { mercado = 'local',  nivel = 'senior', qtd = 3 },
  { mercado = 'local',  nivel = 'lead',   qtd = 2 },
  { mercado = 'gringa', nivel = 'pleno',  qtd = 2 },
  { mercado = 'gringa', nivel = 'senior', qtd = 2 },
  { mercado = 'gringa', nivel = 'lead',   qtd = 1 },
  { mercado = 'franca',   nivel = 'pleno',  qtd = 1 },
  { mercado = 'franca',   nivel = 'senior', qtd = 1 },
  { mercado = 'alemanha', nivel = 'pleno',  qtd = 1 },
  { mercado = 'alemanha', nivel = 'senior', qtd = 1 },
  { mercado = 'alemanha', nivel = 'lead',   qtd = 1 },
  { mercado = 'suica',    nivel = 'pleno',  qtd = 1 },
  { mercado = 'suica',    nivel = 'senior', qtd = 1 },
  { mercado = 'suica',    nivel = 'lead',   qtd = 1 },
  { mercado = 'china',    nivel = 'pleno',  qtd = 1 },
  { mercado = 'china',    nivel = 'senior', qtd = 1 },
}
D.chance_saude_clt = 0.7   -- vagas CLT com plano de saúde

-- Idiomas ---------------------------------------------------------------------
D.ingles_nomes = { [0] = 'Básico', [1] = 'Intermediário', [2] = 'Avançado', [3] = 'Fluente' }
D.ingles_exigido_gringa = { pleno = 1, senior = 2, lead = 2 }
D.idiomas_ordem = { 'ingles', 'frances', 'alemao', 'mandarim' }
D.idiomas_nome = { ingles = 'Inglês', frances = 'Francês', alemao = 'Alemão', mandarim = 'Mandarim' }

-- Mercados: 'local' (Brasil) e países de fora. exigido = nível mínimo do idioma por nível profissional (0-3);
-- dif = letras extras no teste técnico; vagas de fora são sempre PJ e mais difíceis de passar na triagem.
D.mercados_ordem = { 'local', 'gringa', 'franca', 'alemanha', 'suica', 'china' }
D.mercados = {
  ['local'] = { rotulo = 'LOCAL', moeda = 'BRL', dif = 0 },
  gringa   = { rotulo = 'EUA/EUROPA', moeda = 'USD', idiomas = { 'ingles' },  exterior = true, dif = 0, exigido = { pleno = 1, senior = 2, lead = 2 } },
  franca   = { rotulo = 'FRANÇA',     moeda = 'EUR', idiomas = { 'frances' }, exterior = true, dif = 0, exigido = { pleno = 1, senior = 2, lead = 2 } },
  alemanha = { rotulo = 'ALEMANHA',   moeda = 'EUR', idiomas = { 'alemao' },  exterior = true, dif = 1, exigido = { pleno = 1, senior = 2, lead = 3 } },
  suica    = { rotulo = 'SUÍÇA',      moeda = 'CHF', idiomas = { 'alemao', 'frances' }, exterior = true, dif = 2, exigido = { pleno = 2, senior = 2, lead = 3 } },
  china    = { rotulo = 'CHINA',      moeda = 'CNY', idiomas = { 'mandarim' }, exterior = true, dif = 2, exigido = { pleno = 2, senior = 3, lead = 3 } },
}

-- Processo seletivo -----------------------------------------------------------
D.max_candidaturas = 3
D.chance_triagem = {
  ['local'] = { jr = 0.60, pleno = 0.55, senior = 0.50, lead = 0.45 },
  gringa    = {            pleno = 0.40, senior = 0.35, lead = 0.30 },
  franca    = {            pleno = 0.35, senior = 0.30, lead = 0.25 },
  alemanha  = {            pleno = 0.33, senior = 0.28, lead = 0.22 },
  suica     = {            pleno = 0.25, senior = 0.20, lead = 0.15 },
  china     = {            pleno = 0.28, senior = 0.22, lead = 0.18 },
}
D.triagem_por_mes_extra   = 0.02   -- por mês acima do requisito
D.triagem_por_mes_area    = 0.01   -- por mês de experiência na mesma área (máx. +10%)
D.triagem_por_reputacao   = 0.002  -- por ponto de reputação (máx. +20%)
D.resposta_triagem_min    = { 60, 180 }  -- minutos de jogo até a resposta
D.resposta_entrevista_min = { 60, 150 }
D.prazo_etapa_min         = 1440   -- prazo para fazer teste/entrevista (1 dia)
D.prazo_proposta_min      = 1440
D.negociacao = { [10] = 0.70, [20] = 0.40 }   -- chance de aceitarem a contraproposta
D.negociacao_desiste = 0.5                     -- se recusarem, chance de retirarem a proposta

-- Teste técnico (minigame de digitação)
D.teste_rodadas = 3
D.teste_tam = { jr = 4, pleno = 5, senior = 6, lead = 7 }
D.teste_tempo_ms = 7000

-- Recrutadores ---------------------------------------------------------------
D.oferta_intervalo_min = { 3600, 5760 }  -- entre propostas (diminui com reputação)
D.oferta_aumento = { 0.15, 0.45 }      -- quanto a mais que o emprego atual
D.oferta_expira_min = { 1440, 2880 }
D.chance_golpe = 0.12
D.golpe_taxa = { 300, 1500 }
D.chance_contraproposta = 0.5

-- Desempenho, avaliações e riscos ----------------------------------------------
D.satisfacao_inicial = 60
D.avaliacao_cada_meses = 6
D.layoff_chance_dia = { ['local'] = 0.012, gringa = 0.018 }
D.faltas_toleradas = 1          -- dias seguidos sem trabalhar antes de perder satisfação
D.penalidade_falta = 6
D.reputacao_inicial = 10

-- Energia ----------------------------------------------------------------------
D.energia_gasto_hora = 10       -- por hora trabalhada
D.energia_recupera_hora = 15    -- por hora sem trabalhar
D.energia_baixa = 25
D.cafe = { energia = 30, energia_cafeteira = 45 }

-- Tarefas durante o expediente ---------------------------------------------------
D.tarefa_intervalo_min = { 11, 19 }   -- ~4 tarefas por hora de trabalho
D.tarefa_bonus_horas = 3   -- bônus por entregar cedo = ganho/hora x bonus da tarefa x este fator x tempo restante
D.tarefa_tempo_ms = 8000
D.tarefas = {
  { tipo = 'bug',     titulo = 'Bug em produção',    tam = 5, satisf = 4, bonus = 0.10 },
  { tipo = 'feature', titulo = 'Nova feature',       tam = 6, satisf = 3, bonus = 0.08 },
  { tipo = 'review',  titulo = 'Code review',        tam = 4, satisf = 2, bonus = 0.05 },
  { tipo = 'reuniao', titulo = 'Reunião (aperte Y)', tam = 0, satisf = 2, bonus = 0.0, energia = 5 },
}
D.tarefa_falha_satisf = 5
D.letras_tarefa = 'ABDEFGHIJKLMNOPQRSTUVWXZ'  -- sem C (café) e Y (pausa)

-- Eventos aleatórios (chance por hora trabalhada) --------------------------------
D.evento_chance_hora = 0.12
D.eventos = {
  { id = 'internet', titulo = 'Sua internet caiu!',               peso = 25, bloqueio_min = 20 },
  { id = 'deploy',   titulo = 'Deploy de sexta quebrou produção!', peso = 15, tarefa = 'bug' },
  { id = 'elogio',   titulo = 'O chefe elogiou seu trabalho',      peso = 20, satisf = 5 },
  { id = 'reuniao',  titulo = 'Reunião que podia ser um e-mail',   peso = 25, energia = -10 },
  { id = 'hackathon',titulo = 'Seu time venceu o hackathon!',      peso = 8,  bonus_salario = 0.25, rep = 2 },
  { id = 'escopo',   titulo = 'Mudança de escopo de última hora',  peso = 7,  satisf = -3 },
}

-- Loja -------------------------------------------------------------------------
D.upgrades = {
  { id = 'notebook',  nome = 'Notebook gamer',       preco = 6000,  desc = '+2 s para resolver tarefas' },
  { id = 'monitor',   nome = 'Segundo monitor',      preco = 1500,  desc = 'Sequências das tarefas 1 letra menores' },
  { id = 'internet',  nome = 'Internet fibra',       preco = 1200,  desc = 'Internet quase nunca cai' },
  { id = 'cadeira',   nome = 'Cadeira ergonômica',   preco = 2500,  desc = 'Energia cai 30% mais devagar' },
  { id = 'cafeteira', nome = 'Cafeteira expresso',   preco = 900,   desc = 'Café recupera 45 de energia' },
}
D.cursos_ingles = {
  [1] = { nome = 'Inglês Intermediário', preco = 3000,  horas = 16 },
  [2] = { nome = 'Inglês Avançado',      preco = 8000,  horas = 24 },
  [3] = { nome = 'Inglês Fluente',       preco = 15000, horas = 32 },
}

-- Cursos dos outros idiomas (mais caros e longos quanto mais difícil o idioma para um brasileiro)
D.cursos = {
  ingles = D.cursos_ingles,
  frances = {
    [1] = { nome = 'Francês Intermediário', preco = 4000,  horas = 20 },
    [2] = { nome = 'Francês Avançado',      preco = 9500,  horas = 30 },
    [3] = { nome = 'Francês Fluente',       preco = 17000, horas = 40 },
  },
  alemao = {
    [1] = { nome = 'Alemão Intermediário', preco = 4500,  horas = 24 },
    [2] = { nome = 'Alemão Avançado',      preco = 11000, horas = 36 },
    [3] = { nome = 'Alemão Fluente',       preco = 20000, horas = 48 },
  },
  mandarim = {
    [1] = { nome = 'Mandarim Intermediário', preco = 6000,  horas = 32 },
    [2] = { nome = 'Mandarim Avançado',      preco = 14000, horas = 48 },
    [3] = { nome = 'Mandarim Fluente',       preco = 26000, horas = 64 },
  },
}

-- Freelas (só para quem está desempregado) -----------------------------------------
D.freelas_por_dia = 3
D.freela_horas = { 2, 4 }
D.freela_valor_hora = { jr = { 60, 120 }, pleno = { 120, 220 }, senior = { 220, 380 }, lead = { 350, 550 } }
D.freela_exp = 0.5   -- freela dá metade da experiência

-- Empresas fictícias ---------------------------------------------------------------
D.empresas = {
  ['local'] = {
    'Capivara Labs', 'Tucano Tech', 'Ipê Sistemas', 'Jabuticaba Digital', 'Caju Pay',
    'Mandacaru Cloud', 'Pão de Queijo Software', 'Sabiá Games', 'Araucária Dados', 'Boto Bank',
  },
  gringa = {
    'Northwind Systems (EUA)', 'Maple Stack (Canadá)', 'Fjord Software (Noruega)',
    'Lisbon Bytes (Portugal)', 'Bavaria Cloud (Alemanha)', 'Kiwi Devs (Nova Zelândia)',
    'Tulip Data (Holanda)', 'Harbor Fintech (Reino Unido)',
  },
}
D.empresas.franca = { 'Baguette Systems (Paris)', 'Lyon Logiciel (Lyon)', 'Provence Cloud (Marselha)', 'Riviera Pay (Nice)' }
D.empresas.alemanha = { 'Rhein Software (Colônia)', 'Berlin Byte GmbH (Berlim)', 'Schwarzwald Daten (Stuttgart)', 'Hanse Cloud (Hamburgo)' }
D.empresas.suica = { 'Alpen Bank Tech (Zurique)', 'Matterhorn Systems (Genebra)', 'Helvetia Data (Basileia)', 'Uhrwerk Digital (Berna)' }
D.empresas.china = { 'Shenzhen Cloud (Shenzhen)', 'Hangzhou Pay (Hangzhou)', 'Dragon Stack (Pequim)', 'Pearl River Games (Cantão)' }
D.dominios = {
  ['Baguette Systems (Paris)'] = 'baguette.fr', ['Lyon Logiciel (Lyon)'] = 'lyonlogiciel.fr', ['Provence Cloud (Marselha)'] = 'provence.cloud',
  ['Riviera Pay (Nice)'] = 'rivierapay.fr',
  ['Rhein Software (Colônia)'] = 'rhein.software', ['Berlin Byte GmbH (Berlim)'] = 'berlinbyte.de',
  ['Schwarzwald Daten (Stuttgart)'] = 'schwarzwald.de', ['Hanse Cloud (Hamburgo)'] = 'hanse.cloud',
  ['Alpen Bank Tech (Zurique)'] = 'alpenbank.ch', ['Matterhorn Systems (Genebra)'] = 'matterhorn.ch',
  ['Helvetia Data (Basileia)'] = 'helvetiadata.ch', ['Uhrwerk Digital (Berna)'] = 'uhrwerk.ch',
  ['Shenzhen Cloud (Shenzhen)'] = 'szcloud.cn', ['Hangzhou Pay (Hangzhou)'] = 'hzpay.cn',
  ['Dragon Stack (Pequim)'] = 'dragonstack.cn', ['Pearl River Games (Cantão)'] = 'pearlriver.cn',
  ['Capivara Labs'] = 'capivaralabs.com.br', ['Tucano Tech'] = 'tucano.tech', ['Ipê Sistemas'] = 'ipesistemas.com.br',
  ['Jabuticaba Digital'] = 'jabuticaba.digital', ['Caju Pay'] = 'cajupay.com.br', ['Mandacaru Cloud'] = 'mandacaru.cloud',
  ['Pão de Queijo Software'] = 'paodequeijo.dev', ['Sabiá Games'] = 'sabiagames.com.br',
  ['Araucária Dados'] = 'araucariadados.com.br', ['Boto Bank'] = 'botobank.com.br',
  ['Northwind Systems (EUA)'] = 'northwind.io', ['Maple Stack (Canadá)'] = 'maplestack.ca',
  ['Fjord Software (Noruega)'] = 'fjord.no', ['Lisbon Bytes (Portugal)'] = 'lisbonbytes.pt',
  ['Bavaria Cloud (Alemanha)'] = 'bavaria.cloud', ['Kiwi Devs (Nova Zelândia)'] = 'kiwidevs.nz',
  ['Tulip Data (Holanda)'] = 'tulipdata.nl', ['Harbor Fintech (Reino Unido)'] = 'harborfintech.co.uk',
}
D.recrutadores = { 'Ana Souza', 'Bruno Lima', 'Carla Mendes', 'Diego Rocha', 'Fernanda Alves', 'Rafael Costa' }
D.golpistas = {
  { de = 'rh-vagas-urgente@gmail-oportunidade.biz', empresa = 'Mega Tech Global Corporation LTDA' },
  { de = 'contato@vagasdosonho.xyz',                empresa = 'Dream Job International' },
  { de = 'recrutamento.premium@hotmall.com',        empresa = 'Silicon Valey Solutions' },
}

D.areas = { 'Front-end', 'Back-end', 'Full Stack', 'Mobile', 'Dados', 'DevOps', 'QA' }

D.freela_titulos = {
  'Landing page para pizzaria', 'Bot de WhatsApp para loja', 'Corrigir site em WordPress',
  'Planilha automatizada', 'API para app de delivery', 'Dashboard de vendas', 'App de agendamento para barbearia',
}

-- Entrevistas: cada pergunta tem 3 respostas com pontos (1 = ótima, 0.5 = ok, 0 = ruim)
D.perguntas = {
  ['local'] = {
    { p = 'Por que você quer trabalhar aqui?', r = {
      { 'Gosto do produto de vocês e quero crescer com o time.', 1 },
      { 'Preciso de um emprego.', 0.5 },
      { 'Sinceramente, só pelo salário mesmo.', 0 } } },
    { p = 'Conte de um bug difícil que você resolveu.', r = {
      { 'Reproduzi o erro, isolei a causa com logs e escrevi um teste.', 1 },
      { 'Fui tentando várias coisas até funcionar.', 0.5 },
      { 'Nunca tive bug difícil, meu código não tem bug.', 0 } } },
    { p = 'Como você lida com prazo apertado?', r = {
      { 'Priorizo o essencial e alinho expectativas cedo.', 1 },
      { 'Faço hora extra até terminar.', 0.5 },
      { 'Entrego quando der.', 0 } } },
    { p = 'Você discordou de uma decisão técnica do time. O que faz?', r = {
      { 'Apresento argumentos e dados, e sigo a decisão final.', 1 },
      { 'Fico quieto para evitar conflito.', 0.5 },
      { 'Faço do meu jeito mesmo assim.', 0 } } },
    { p = 'Onde você se vê em 3 anos?', r = {
      { 'Mais sênior, ajudando a formar outras pessoas.', 1 },
      { 'Não sei ainda.', 0.5 },
      { 'Na empresa concorrente, ganhando mais.', 0 } } },
    { p = 'O que é código limpo para você?', r = {
      { 'Código fácil de ler, testar e mudar.', 1 },
      { 'Código com bastante comentário.', 0.5 },
      { 'Código que roda.', 0 } } },
  },
  gringa = {
    { p = 'Why do you want to join our company?', r = {
      { 'I admire your product and I want to grow with a global team.', 1 },
      { 'I want to earn in dollars.', 0.5 },
      { 'Me no understand question.', 0 } } },
    { p = 'How do you handle working across time zones?', r = {
      { 'I keep async updates and overlap a few hours with the team.', 1 },
      { 'I work whenever I can.', 0.5 },
      { 'I only work in my own hours, no meetings.', 0 } } },
    { p = 'Tell me about a project you are proud of.', r = {
      { 'I led a migration that cut our response time by 40%.', 1 },
      { 'I built some websites.', 0.5 },
      { 'Nothing special, really.', 0 } } },
    { p = 'How do you give feedback to a teammate?', r = {
      { 'Privately, specific and focused on the work, not the person.', 1 },
      { 'I tell the manager.', 0.5 },
      { 'I complain in the public channel.', 0 } } },
    { p = 'What would you do if you missed a deadline?', r = {
      { 'Communicate early, explain why and propose a new plan.', 1 },
      { 'Work overnight and hope nobody notices.', 0.5 },
      { 'Blame the QA team.', 0 } } },
  },
}
D.perguntas.ingles = D.perguntas.gringa
D.perguntas.frances = {
  { p = 'Pourquoi voulez-vous rejoindre notre entreprise ?', r = {
    { 'J\'admire votre produit et je veux grandir avec votre équipe.', 1 },
    { 'Je cherche un travail en Europe.', 0.5 },
    { 'Je ne comprends pas la question.', 0 } } },
  { p = 'Comment gérez-vous un délai très serré ?', r = {
    { 'Je priorise l\'essentiel et je préviens l\'équipe tôt.', 1 },
    { 'Je travaille la nuit jusqu\'à terminer.', 0.5 },
    { 'Je livre quand c\'est prêt.', 0 } } },
  { p = 'Parlez-moi d\'un projet dont vous êtes fier.', r = {
    { 'J\'ai mené une migration qui a réduit le temps de réponse de 40 %.', 1 },
    { 'J\'ai fait quelques sites web.', 0.5 },
    { 'Rien de spécial.', 0 } } },
}
D.perguntas.alemao = {
  { p = 'Warum möchten Sie bei uns arbeiten?', r = {
    { 'Ich schätze Ihr Produkt und möchte im Team wachsen.', 1 },
    { 'Ich brauche eine Stelle in Europa.', 0.5 },
    { 'Ich verstehe die Frage nicht.', 0 } } },
  { p = 'Wie gehen Sie mit knappen Fristen um?', r = {
    { 'Ich setze Prioritäten und informiere das Team früh.', 1 },
    { 'Ich arbeite nachts, bis es fertig ist.', 0.5 },
    { 'Ich liefere, wenn es fertig ist.', 0 } } },
  { p = 'Erzählen Sie von einem Projekt, auf das Sie stolz sind.', r = {
    { 'Ich habe eine Migration geleitet, die die Antwortzeit um 40 % senkte.', 1 },
    { 'Ich habe ein paar Webseiten gebaut.', 0.5 },
    { 'Nichts Besonderes.', 0 } } },
}
D.perguntas.mandarim = {
  { p = 'Nin wei shenme xiang jiaru women gongsi?', r = {
    { 'Wo xinshang nimen de chanpin, xiwang he tuandui yiqi chengzhang.', 1 },
    { 'Wo xuyao yi fen gongzuo.', 0.5 },
    { 'Wo ting bu dong zhe ge wenti.', 0 } } },
  { p = 'Ruguo shijian hen jin, nin zenme ban?', r = {
    { 'Wo xian chuli zui zhongyao de shi, bing jishi gen tuandui goutong.', 1 },
    { 'Wo tongxiao jiaban zhidao wancheng.', 0.5 },
    { 'Wancheng le zai jiao.', 0 } } },
  { p = 'Qing jiangjiang nin zui zihao de xiangmu.', r = {
    { 'Wo zhuchi le yi ci qianyi, ba xiangying shijian jiangdi le 40%.', 1 },
    { 'Wo zuo guo yixie wangzhan.', 0.5 },
    { 'Mei shenme tebie de.', 0 } } },
}
D.nota_entrevista = {
  ingles = 'Note: the interview will be in English.',
  frances = 'Note : l\'entretien se déroulera en français.',
  alemao = 'Hinweis: Das Gespräch findet auf Deutsch statt.',
  mandarim = 'Zhuyi: mianshi jiang yong Zhongwen (mandarim) jinxing.',
}
D.perguntas_por_entrevista = 3

return D
