-- devremoto/atividades_catalogo.lua - Zonas e atividades de lazer. SÓ DADOS: acrescente linhas para criar mais coisas para fazer.
--
-- Zona: { nome, cidade, x, y, raio, tipo, gente = { base, fds, sol }, modelos, ambulante = { h0, h1 }, areia = true }
--   gente = pessoas por perto; modelos = skins (padrão: peds de praia); ambulante = horário do vendedor;
--   areia = true: só em terreno de praia (sem água/rua)
-- Atividade: { id, nome, zona, h0, h1 (janela de horário, h1 pode passar da meia-noite), dias ('fds'|'util'|nil = todos),
--   custo, minutos (duração no jogo), efeitos { fome, sono, higiene, diversao, social, energia }, desc, texto (mensagem final) }

local K = {}

K.zonas = {
  praia_sm = { nome = 'Praia de Santa Maria', cidade = 'Los Santos', x = 350.0, y = -1850.0, raio = 150, tipo = 'praia',
               gente = { base = 6, fds = 10, sol = 8 }, ambulante = { 8, 18 }, areia = true },
  praia_vr = { nome = 'Praia de Verona', cidade = 'Los Santos', x = 860.0, y = -1850.0, raio = 140, tipo = 'praia',
               gente = { base = 5, fds = 9, sol = 7 }, ambulante = { 8, 18 }, areia = true },
  boteco   = { nome = 'Boteco Ten Green Bottles', cidade = 'Los Santos', x = 2310.0, y = -1650.0, raio = 45, tipo = 'boteco',
               gente = { base = 3, fds = 5, sol = 0 }, modelos = { 20, 98, 154, 12, 91, 93 } },
  parque   = { nome = 'Glen Park', cidade = 'Los Santos', x = 1960.0, y = -1200.0, raio = 110, tipo = 'parque',
               gente = { base = 4, fds = 8, sol = 6 }, modelos = { 20, 98, 154, 12, 91, 93, 139, 18 } },
  academia = { nome = 'Academia Ganton', cidade = 'Los Santos', x = 2229.0, y = -1722.0, raio = 30, tipo = 'academia',
               gente = { base = 1, fds = 1, sol = 0 }, modelos = { 20, 18, 154 } },
}

K.atividades = {
  { id = 'banho_mar',  nome = 'Banho de mar',          zona = 'praia', h0 = 7,  h1 = 19, custo = 0,  minutos = 40,
    efeitos = { higiene = 15, diversao = 25, social = 5, energia = -5 },
    desc = 'Um mergulho para espantar o calor.', texto = 'Você deu um mergulho e saiu renovado.' },
  { id = 'ambulante',  nome = 'Milho e picolé do ambulante', zona = 'praia', h0 = 8,  h1 = 18, custo = 12, minutos = 10,
    efeitos = { fome = 25, diversao = 5, social = 3 }, ambulante = true,
    desc = 'Comprar do ambulante da praia.', texto = 'Milho cozido na brasa e um picolé de limão. Perfeito.' },
  { id = 'volei',      nome = 'Racha de vôlei de praia', zona = 'praia', h0 = 8,  h1 = 18, custo = 0,  minutos = 60,
    efeitos = { diversao = 30, social = 25, fome = -12, higiene = -8, energia = -15 },
    desc = 'Entrar num racha com a galera da areia.', texto = 'Jogo bom! Fez uns amigos novos na areia.' },
  { id = 'por_do_sol', nome = 'Ver o pôr do sol',      zona = 'praia', h0 = 17, h1 = 20, custo = 0,  minutos = 30,
    efeitos = { diversao = 18, social = 6, energia = 5 },
    desc = 'Sentar na areia e ver o dia acabar.', texto = 'O céu ficou laranja e rosa. Valeu a pena parar.' },
  { id = 'agua_coco',  nome = 'Água de coco gelada',   zona = 'praia', h0 = 8,  h1 = 18, custo = 8,  minutos = 8,
    efeitos = { fome = 8, diversao = 4, energia = 8 }, ambulante = true,
    desc = 'Coco gelado direto do ambulante.', texto = 'Água de coco gelada: nada melhor no calor.' },
  -- boteco
  { id = 'cerveja',    nome = 'Cerveja gelada e petisco', zona = 'boteco', h0 = 16, h1 = 4, custo = 45, minutos = 90,
    efeitos = { fome = 20, diversao = 22, social = 20, higiene = -4, energia = -5 },
    desc = 'Mesa na calçada, cerveja no ponto e petisco.', texto = 'Papo bom, cerveja gelada e uma porção de calabresa.' },
  { id = 'sinuca',     nome = 'Sinuca valendo a rodada', zona = 'boteco', h0 = 16, h1 = 4, custo = 20, minutos = 60,
    efeitos = { diversao = 28, social = 22 },
    desc = 'Desafiar o pessoal na mesa de sinuca.', texto = 'Perdeu a primeira, ganhou a revanche. Zoeira garantida.' },
  { id = 'jogo_tv',    nome = 'Jogo na TV do boteco', zona = 'boteco', h0 = 18, h1 = 23, dias = 'fds', custo = 30, minutos = 120,
    efeitos = { diversao = 32, social = 25, fome = 10 },
    desc = 'Assistir ao jogo com a galera, no fim de semana.', texto = 'Gritou no gol como se estivesse no estádio.' },
  -- parque
  { id = 'pelada',     nome = 'Pelada no campinho', zona = 'parque', h0 = 7, h1 = 19, custo = 0, minutos = 70,
    efeitos = { diversao = 30, social = 25, energia = -20, fome = -12, higiene = -10 },
    desc = 'Racha de futebol com a turma do bairro.', texto = 'Fez dois gols e levou uma canelada. Valeu!' },
  { id = 'corrida',    nome = 'Corrida no parque', zona = 'parque', h0 = 5, h1 = 20, custo = 0, minutos = 45,
    efeitos = { diversao = 12, energia = -15, higiene = -8, sono = 6 },
    desc = 'Correr para espairecer a cabeça.', texto = 'Cansou, mas a cabeça ficou leve.' },
  { id = 'piquenique', nome = 'Piquenique', zona = 'parque', h0 = 9, h1 = 17, custo = 35, minutos = 60,
    efeitos = { fome = 30, diversao = 20, social = 15, energia = 5 },
    desc = 'Toalha na grama, suco e sanduíche.', texto = 'Comeu, deitou na grama e olhou as nuvens.' },
  -- academia
  { id = 'treino',     nome = 'Treino na academia', zona = 'academia', h0 = 6, h1 = 22, custo = 25, minutos = 75,
    efeitos = { diversao = 10, energia = -22, higiene = -12, social = 5, sono = 8 },
    desc = 'Musculação do dia.', texto = 'Treino pesado: o corpo agradece depois do banho.' },
}

return K
