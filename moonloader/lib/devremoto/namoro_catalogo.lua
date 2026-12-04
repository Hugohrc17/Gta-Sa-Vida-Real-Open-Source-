-- devremoto/namoro_catalogo.lua - Dados do sistema de namoro: traços de personalidade, as 6 namoradas do jogo, nomes para
-- pretendentes gerados, lugares de encontro e textos. SÓ DADOS (sem chamadas do jogo).
-- Modelos de ped (data/peds.ide): as namoradas nativas são 190 Barbara, 191 Helena, 192 Michelle, 193 Katie, 194 Millie, 195 Denise.

local K = {}

-- Tons de conversa: romantico, descontraido, direto
K.tons = { romantico = 'Romântico', descontraido = 'Descontraído', direto = 'Direto' }
K.tons_ordem = { 'romantico', 'descontraido', 'direto' }

-- tom = o que ela mais curte na conversa; lugares = tipos de encontro que ela prefere; carro = liga para o carro?
K.tracos = {
  romantica    = { nome = 'Romântica',    tom = 'romantico',    lugares = { 'romantico' }, desc = 'Gosta de gestos, atenção e momentos a dois.' },
  pratica      = { nome = 'Prática',      tom = 'direto',       lugares = { 'comer' },     desc = 'Vai direto ao ponto e valoriza estabilidade.', carro = true },
  festeira     = { nome = 'Festeira',     tom = 'descontraido', lugares = { 'festa' },     desc = 'Quer sair, dançar e viver o momento.', carro = true },
  ciumenta     = { nome = 'Ciumenta',     tom = 'romantico',    lugares = { 'romantico' }, desc = 'Intensa. Não gosta de ser deixada de lado.' },
  independente = { nome = 'Independente', tom = 'direto',       lugares = { 'passeio' },   desc = 'Tem a vida dela e não aceita ser controlada.' },
  familia      = { nome = 'Família',      tom = 'romantico',    lugares = { 'comer', 'passeio' }, desc = 'Valoriza a família e pensa no futuro.' },
}

-- Lugares de encontro: x, y são aproximados (o jogo encaixa na rua mais próxima). tipo: comer | festa | romantico | passeio
K.lugares = {
  { id = 'pizza',   nome = 'Pizzaria Well Stacked',  cidade = 'Los Santos', x = 2105,  y = -1808, tipo = 'comer',     custo = 220, desc = 'Pizza e conversa em Idlewood.' },
  { id = 'balada',  nome = 'Balada Alhambra',        cidade = 'Los Santos', x = 1830,  y = -1685, tipo = 'festa',     custo = 450, desc = 'Música alta e pista cheia.' },
  { id = 'praia',   nome = 'Passeio na praia',       cidade = 'Los Santos', x = 350,   y = -1850, tipo = 'romantico', custo = 120, desc = 'Pôr do sol em Santa Maria Beach.' },
  { id = 'mirante', nome = 'Mirante de Mulholland',  cidade = 'Los Santos', x = 1250,  y = -780,  tipo = 'romantico', custo = 80,  desc = 'Vista da cidade lá de cima.' },
  { id = 'sf',      nome = 'Jantar em San Fierro',   cidade = 'San Fierro', x = -1820, y = 950,   tipo = 'comer',     custo = 520, desc = 'Restaurante chique no centro.' },
  { id = 'role',    nome = 'Rolê de carro',          cidade = 'Los Santos', x = 1420,  y = -1450, tipo = 'passeio',   custo = 60,  desc = 'Dirigir sem rumo, ouvir música.' },
}

-- Perguntas da conversa inicial (3 rodadas). Cada opção tem um texto por tom.
K.topicos = {
  { chave = 'trabalho',
    pergunta = 'E aí, o que você faz da vida? Eu sou %s.',
    opcoes = { romantico = 'Trabalho com tecnologia, mas meu melhor projeto ainda tá por vir... talvez seja você.',
               descontraido = 'Programo de casa de pijama, o escritório mais confortável do mundo kkk.',
               direto = 'Sou dev, trabalho remoto. Boa renda e rotina organizada.' },
    resposta = { bom = 'Gostei da sua resposta!', ok = 'Hm, interessante.', ruim = 'Ah... tá.' } },
  { chave = 'livre',
    pergunta = 'Me conta: o que você faz quando não tá trabalhando?',
    opcoes = { romantico = 'Gosto de ver o pôr do sol e de uma boa conversa com alguém especial.',
               descontraido = 'Rodo de carro pela cidade e acabo em algum lugar maluco.',
               direto = 'Treino, durmo e cuido das minhas contas. Sou bem objetivo.' },
    resposta = { bom = 'Combina muito comigo!', ok = 'Legal, cada um com seu jeito.', ruim = 'Nossa, bem diferente de mim...' } },
  { chave = 'sonhos',
    pergunta = 'Última pergunta antes de eu decidir se te encontro: o que você quer da vida?',
    opcoes = { romantico = 'Construir algo de verdade com alguém: casa, família e muita risada.',
               descontraido = 'Curtir cada fase sem pressa e ver no que dá.',
               direto = 'Crescer na carreira, ter patrimônio e estabilidade.' },
    resposta = { bom = 'Era isso que eu queria ouvir.', ok = 'Faz sentido.', ruim = 'Hmm, não sei não...' } },
}

-- Reações após a pergunta final / convite para encontro
K.pos_conversa = 'Pronto, passou no meu teste! Topa a gente se ver pessoalmente? Marca pelo app, tá?'

-- Cenas do encontro (2 por encontro): título, três opções (uma por tom) e o tom "certo" é decidido pela personalidade dela
K.cenas = {
  comer = {
    { t = 'O garçom traz o cardápio. Ela pergunta o que você vai pedir.',
      romantico = 'Escolher algo para dividir com ela.', descontraido = 'Pedir o prato mais maluco do cardápio.', direto = 'Pedir o que você já sabe que gosta.' },
    { t = 'Ela conta uma história da infância.',
      romantico = 'Ouvir com atenção e segurar a mão dela.', descontraido = 'Contar uma história engraçada sua também.', direto = 'Perguntar o que ela busca num relacionamento.' },
  },
  festa = {
    { t = 'A música muda e ela puxa você pra pista.',
      romantico = 'Dançar coladinho com ela.', descontraido = 'Fazer uma dancinha ridícula e rir junto.', direto = 'Dizer que prefere conversar e propor ir pro bar.' },
    { t = 'Um cara esbarra nela sem querer.',
      romantico = 'Abraçar ela e garantir que está tudo bem.', descontraido = 'Fazer piada e aliviar o clima.', direto = 'Pedir desculpa pelo amigo dele e seguir em frente.' },
  },
  romantico = {
    { t = 'O sol está se pondo e ela fica em silêncio.',
      romantico = 'Dizer que esse é o melhor momento do seu dia.', descontraido = 'Quebrar o silêncio com uma brincadeira leve.', direto = 'Perguntar no que ela está pensando.' },
    { t = 'Bate um vento frio e ela abraça os próprios braços.',
      romantico = 'Colocar seu casaco nos ombros dela.', descontraido = 'Brincar que o aquecedor do carro está ligado.', direto = 'Sugerir voltar pro carro.' },
  },
  passeio = {
    { t = 'Ela pede para escolher a próxima música.',
      romantico = 'Deixar ela escolher e cantar junto.', descontraido = 'Fazer uma votação: ela escolhe, você veta.', direto = 'Dizer que a playlist do carro já está ótima.' },
    { t = 'Ela pergunta aonde vocês estão indo.',
      romantico = 'Dizer que vai levá-la a um lugar especial.', descontraido = 'Dizer "sem destino, é mais divertido!".', direto = 'Explicar o roteiro do passeio.' },
  },
}

-- As 6 namoradas do jogo: perfis fixos. casa = id do imóvel (imoveis_catalogo) onde moram.
K.nativas = {
  { id = 'denise', nome = 'Denise', sobrenome = 'Robinson', idade = 24, modelo = 195, profissao = 'Professora de dança', tracos = { 'romantica', 'familia' },
    casa = 'im13', exigente = 0.10,
    bio = 'Dou aula de dança e amo samba de gafieira. Procuro alguém que saiba ouvir. Sem joguinhos, por favor!',
    familia = { { 'Mãe', 'Dona Rita' }, { 'Irmão', 'Marcus' }, { 'Avó', 'Vó Cida' } } },
  { id = 'helena', nome = 'Helena', sobrenome = 'Wanderley', idade = 29, modelo = 191, profissao = 'Advogada', tracos = { 'pratica', 'independente' },
    casa = 'im03', exigente = 0.45,
    bio = 'Advogada, workaholic assumida. Gosto de conversa inteligente e de gente com planos. Quem se atrasa já perdeu pontos.',
    familia = { { 'Pai', 'Gustavo (juiz aposentado)' }, { 'Irmã', 'Clara' } } },
  { id = 'michelle', nome = 'Michelle', sobrenome = 'Cardoso', idade = 27, modelo = 192, profissao = 'Mecânica', tracos = { 'festeira', 'independente' },
    casa = 'im54', exigente = 0.25,
    bio = 'Mecânica de dia, balada de noite. Se você entende de carro, já tem meio caminho andado. Fala bonito não me ganha, rolê bom sim.',
    familia = { { 'Avô', 'Seu Waldemar (dono da oficina)' }, { 'Tio', 'Nando' } } },
  { id = 'katie', nome = 'Katie', sobrenome = 'Zhang', idade = 26, modelo = 193, profissao = 'Enfermeira', tracos = { 'romantica', 'ciumenta' },
    casa = 'im38', exigente = 0.20,
    bio = 'Enfermeira em plantão de hospital. Cuido de todo mundo, mas queria que cuidassem de mim também. Odeio sumiço.',
    familia = { { 'Mãe', 'Dona Mei' }, { 'Pai', 'Seu Chen' }, { 'Irmã', 'Lily' } } },
  { id = 'millie', nome = 'Millie', sobrenome = 'Perkins', idade = 25, modelo = 194, profissao = 'Fotógrafa', tracos = { 'festeira', 'romantica' },
    casa = 'im12', exigente = 0.20,
    bio = 'Fotógrafa freelancer, sempre com a câmera na bolsa. Gosto de pôr do sol, música ao vivo e gente espontânea.',
    familia = { { 'Mãe', 'Beth' }, { 'Irmão', 'Tyler' } } },
  { id = 'barbara', nome = 'Barbara', sobrenome = 'Schwartz', idade = 31, modelo = 190, profissao = 'Policial civil', tracos = { 'pratica', 'ciumenta' },
    casa = 'im02', exigente = 0.40,
    bio = 'Policial, direta e protetora. Não tenho paciência pra mentira. Se for sério, eu estou dentro.',
    familia = { { 'Pai', 'Seu Henrique (policial aposentado)' }, { 'Irmão', 'Dani' } } },
}

-- Pretendentes gerados: peds femininas jovens do jogo (data/peds.ide: sem as de rua/prostitutas)
K.modelos_ped = { 12, 13, 40, 41, 55, 56, 90, 91, 92, 93, 138, 139, 140, 145, 148, 150, 131, 151, 87, 11 }
K.nomes = { 'Ana', 'Beatriz', 'Camila', 'Daniela', 'Eduarda', 'Fernanda', 'Gabriela', 'Isabela', 'Juliana', 'Karina', 'Larissa',
  'Mariana', 'Natália', 'Patrícia', 'Renata', 'Sabrina', 'Tatiana', 'Vanessa', 'Yasmin', 'Bruna', 'Letícia', 'Carolina',
  'Aline', 'Bianca', 'Thaís', 'Luana', 'Priscila', 'Rafaela' }
K.sobrenomes = { 'Almeida', 'Barros', 'Cardoso', 'Dias', 'Esteves', 'Farias', 'Gomes', 'Horta', 'Ibrahim', 'Jardim', 'Lopes', 'Moreira',
  'Nunes', 'Oliveira', 'Pires', 'Quintana', 'Ramos', 'Siqueira', 'Teixeira', 'Vidal' }
K.profissoes = { 'Designer', 'Médica', 'Dentista', 'Bartender', 'Personal trainer', 'Professora', 'Arquiteta', 'Jornalista', 'Contadora',
  'Psicóloga', 'Barista', 'DJ', 'Veterinária', 'Engenheira', 'Chef de cozinha', 'Corretora de imóveis', 'Atriz', 'Publicitária' }
K.familia_modelos = {
  { { 'Mãe', 'Sônia' }, { 'Irmão', 'Pedro' } },
  { { 'Pai', 'Roberto' }, { 'Mãe', 'Lúcia' } },
  { { 'Mãe', 'Marta' }, { 'Irmã', 'Júlia' }, { 'Avó', 'Vó Nena' } },
  { { 'Pai', 'Carlos' }, { 'Irmão', 'Thiago' } },
  { { 'Mãe', 'Dalva' } },
  { { 'Pai', 'Seu Jorge' }, { 'Mãe', 'Dona Neide' }, { 'Irmã', 'Bia' } },
}
K.bios = {
  romantica    = { 'Acredito em amor de filme e em mensagem de bom dia.', 'Procuro alguém para dividir pôr do sol e playlist.' },
  pratica      = { 'Sem tempo a perder: sei o que quero e tenho meus planos.', 'Gosto de gente pontual, organizada e com os pés no chão.' },
  festeira     = { 'Quinta já é sexta. Bora dançar!', 'Se tem música e gente boa, eu tô lá.' },
  ciumenta     = { 'Sou intensa, mas fiel. Só peço o mesmo.', 'Prefiro poucas pessoas, mas que fiquem.' },
  independente = { 'Tenho minha vida, meus horários e meus sonhos.', 'Quero parceria, não dono.' },
  familia      = { 'Domingo é dia de almoço em família. Fui avisada que sou meio coruja.', 'Quero uma casa cheia de risada um dia.' },
}

return K
