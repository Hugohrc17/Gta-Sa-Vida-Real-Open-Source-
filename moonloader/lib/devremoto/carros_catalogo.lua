-- devremoto/carros_catalogo.lua - Catálogo de carros e concessionárias. SÓ DADOS: edite aqui para adicionar carros.
--
-- Para adicionar um carro BAIXADO (sem substituir os do jogo): instale o modelo com um ID novo (ver docs) e acrescente uma linha:
--   { id = 'creta', modelo = 19950, nome = 'Hyundai Creta EV', marca = 'Hyundai', cat = 'SUV', preco = 189990,
--     conc = { 'wang' }, consumo = 0, eletrico = true, tanque = 100, ano = 2021 },
-- Preços em R$ (referência de mercado brasileiro; no jogo R$ 1 = $1). consumo = L/100 km (0 = elétrico).

local K = {}

K.concessionarias = {
  -- x, y = centro da zona (tirado dos arquivos do jogo); raio em metros.
  ottos = { nome = "Otto's Autos", cidade = 'San Fierro', x = -1657.0, y = 1212.0, raio = 38, desc = 'Seminovos e populares.' },
  wang  = { nome = 'Wang Cars',    cidade = 'San Fierro', x = -1955.0, y = 285.0,  raio = 42, desc = 'Esportivos e importados.' },
  vegas = { nome = 'Vegas Car Show', cidade = 'Las Venturas', x = 2162.5, y = 1403.0, raio = 40, desc = 'Luxo, SUVs e superesportivos.' },
  jettech = { nome = 'Jet Tech Náutica', cidade = 'Las Payasadas', x = -224.3, y = 2680.2, raio = 40, desc = 'Jet ski, carretinhas e off-road. Loja do Mod Jetski.' },
}

K.categorias = { 'Popular', 'Sedã', 'SUV', 'Picape', 'Esportivo', 'Superesportivo', 'Moto', 'Off-road', 'Náutico', 'Reboque' }
-- Campos extras: soRetirada = true (compra online só para retirar na loja, sem frete); consumo = 0 = sem combustível
-- (reboques, e o jet ski, que ficaria parado no mar sem posto).

-- modelo = ID do modelo no jogo (nativos conferidos em data/vehicles.ide).
K.carros = {
  -- populares
  { id = 'onix',     modelo = 547, nome = 'Chevrolet Onix Activ', marca = 'Chevrolet', cat = 'Popular', preco = 79900, conc = { 'ottos', 'wang' }, consumo = 6.8, tanque = 44, ano = 2019 },   -- mod instalado no lugar do Primo
  { id = 'previon',  modelo = 436, nome = 'Previon',  cat = 'Popular',  preco = 69900,  conc = { 'ottos' }, consumo = 7.5,  tanque = 50 },
  { id = 'tampa',    modelo = 549, nome = 'Tampa',    cat = 'Popular',  preco = 84900,  conc = { 'ottos' }, consumo = 8.0,  tanque = 52 },
  { id = 'peren',    modelo = 404, nome = 'Perennial', cat = 'Popular', preco = 99900,  conc = { 'ottos' }, consumo = 8.5,  tanque = 55 },
  -- sedãs
  { id = 'premier',  modelo = 426, nome = 'Premier',  cat = 'Sedã',     preco = 229900, conc = { 'ottos', 'wang' }, consumo = 9.0, tanque = 60 },
  { id = 'sentinel', modelo = 405, nome = 'Sentinel', cat = 'Sedã',     preco = 289900, conc = { 'wang' }, consumo = 9.5,  tanque = 62 },
  { id = 'elegant',  modelo = 507, nome = 'Elegant',  cat = 'Sedã',     preco = 339900, conc = { 'wang', 'vegas' }, consumo = 10.0, tanque = 65 },
  { id = 'stratum',  modelo = 561, nome = 'Stratum',  cat = 'Sedã',     preco = 219900, conc = { 'ottos' }, consumo = 9.0,  tanque = 60 },
  { id = 'admiral',  modelo = 445, nome = 'Admiral',  cat = 'Sedã',     preco = 449900, conc = { 'vegas' }, consumo = 11.0, tanque = 70 },
  { id = 'washing',  modelo = 421, nome = 'Washington', cat = 'Sedã',   preco = 589900, conc = { 'vegas' }, consumo = 13.0, tanque = 75 },
  -- SUVs
  { id = 'rancher',  modelo = 489, nome = 'Ford Ranger Unlimited', marca = 'Ford', cat = 'Picape', preco = 279990, conc = { 'ottos', 'vegas' }, consumo = 9.5, tanque = 80, ano = 2024 },   -- mod no lugar do Rancher (id interno mantido)
  { id = 'mesa',     modelo = 500, nome = 'Jeep Compass', marca = 'Jeep', cat = 'SUV', preco = 189990, conc = { 'ottos', 'wang' }, consumo = 8.0, tanque = 60, ano = 2024 },   -- mod no lugar do Mesa
  { id = 'landstal', modelo = 400, nome = 'Volkswagen Nivus', marca = 'Volkswagen', cat = 'SUV', preco = 159990, conc = { 'ottos', 'vegas' }, consumo = 7.4, tanque = 52, ano = 2024 },   -- mod no lugar do Landstalker (id interno mantido)
  { id = 'huntley',  modelo = 579, nome = 'Toyota Hilux SRX 2021', marca = 'Toyota', cat = 'Picape', preco = 295990, conc = { 'vegas', 'ottos' }, consumo = 10.0, tanque = 80, ano = 2021 },   -- mod no lugar do Huntley (id interno mantido)
  -- picapes
  { id = 'sadler',   modelo = 543, nome = 'Sadler',   cat = 'Picape',   preco = 149900, conc = { 'ottos' }, consumo = 11.0, tanque = 60 },
  { id = 'bobcat',   modelo = 422, nome = 'Bobcat',   cat = 'Picape',   preco = 289900, conc = { 'ottos', 'vegas' }, consumo = 12.0, tanque = 80 },
  -- esportivos
  { id = 'sultan',   modelo = 560, nome = 'Sultan',   cat = 'Esportivo', preco = 329900, conc = { 'wang' }, consumo = 11.0, tanque = 60 },
  { id = 'zr350',    modelo = 477, nome = 'ZR-350',   cat = 'Esportivo', preco = 389900, conc = { 'wang' }, consumo = 11.5, tanque = 65 },
  { id = 'buffalo',  modelo = 402, nome = 'Buffalo',  cat = 'Esportivo', preco = 469900, conc = { 'wang', 'vegas' }, consumo = 14.0, tanque = 70 },
  { id = 'phoenix',  modelo = 603, nome = 'Phoenix',  cat = 'Esportivo', preco = 549900, conc = { 'vegas' }, consumo = 15.0, tanque = 70 },
  { id = 'comet',    modelo = 480, nome = 'Comet',    cat = 'Esportivo', preco = 719900, conc = { 'wang', 'vegas' }, consumo = 12.5, tanque = 64 },
  -- superesportivos
  { id = 'banshee',  modelo = 429, nome = 'Banshee',  cat = 'Superesportivo', preco = 1399900, conc = { 'vegas' }, consumo = 18.0, tanque = 75 },
  { id = 'bullet',   modelo = 541, nome = 'Bullet',   cat = 'Superesportivo', preco = 1799900, conc = { 'vegas' }, consumo = 19.0, tanque = 80 },
  { id = 'cheetah',  modelo = 415, nome = 'Cheetah',  cat = 'Superesportivo', preco = 2899900, conc = { 'wang', 'vegas' }, consumo = 20.0, tanque = 80 },
  { id = 'turismo',  modelo = 451, nome = 'Turismo',  cat = 'Superesportivo', preco = 3199900, conc = { 'vegas' }, consumo = 20.0, tanque = 85 },
  { id = 'infernus', modelo = 411, nome = 'Infernus', cat = 'Superesportivo', preco = 3499900, conc = { 'vegas' }, consumo = 21.0, tanque = 85 },
  -- motos (modelos nativos do jogo)
  { id = 'faggio',   modelo = 462, nome = 'Faggio',   cat = 'Moto', preco = 14900,  conc = { 'ottos' }, consumo = 2.2, tanque = 5,  moto = true },
  { id = 'wayfarer', modelo = 586, nome = 'Wayfarer', cat = 'Moto', preco = 32900,  conc = { 'ottos', 'wang' }, consumo = 3.6, tanque = 14, moto = true },
  { id = 'sanchez',  modelo = 468, nome = 'Sanchez',  cat = 'Moto', preco = 38900,  conc = { 'ottos' }, consumo = 3.0, tanque = 10, moto = true },
  { id = 'bf400',    modelo = 581, nome = 'BF-400',   cat = 'Moto', preco = 44900,  conc = { 'ottos', 'wang' }, consumo = 3.2, tanque = 12, moto = true },
  { id = 'freeway',  modelo = 463, nome = 'Freeway',  cat = 'Moto', preco = 79900,  conc = { 'wang', 'vegas' }, consumo = 5.5, tanque = 16, moto = true },
  { id = 'pcj600',   modelo = 461, nome = 'BMW R 1200', marca = 'BMW', cat = 'Moto', preco = 109900, conc = { 'wang', 'vegas' }, consumo = 5.0, tanque = 20, moto = true, ano = 2020 },   -- mod no lugar da PCJ-600 (id mantido para nao quebrar saves)
  { id = 'fcr900',   modelo = 521, nome = 'FCR-900',  cat = 'Moto', preco = 74900,  conc = { 'wang', 'vegas' }, consumo = 4.8, tanque = 17, moto = true },
  { id = 'nrg500',   modelo = 522, nome = 'NRG-500',  cat = 'Moto', preco = 149900, conc = { 'vegas' }, consumo = 5.8, tanque = 18, moto = true },
  { id = 'quad',     modelo = 471, nome = 'Quadriciclo', cat = 'Moto', preco = 41900, conc = { 'ottos' }, consumo = 4.0, tanque = 12, moto = true },
  -- off-road, náutico e reboques
  { id = 'bfinjection', modelo = 424, nome = 'BF Injection (buggy)', cat = 'Off-road', preco = 89900, conc = { 'ottos', 'vegas', 'jettech' }, consumo = 14.0, tanque = 45 },
  { id = 'seadoo',   modelo = 668, nome = 'Jet Ski Sea-Doo', marca = 'Sea-Doo', cat = 'Náutico', preco = 54900, conc = { 'jettech' }, consumo = 0, tanque = 1, soRetirada = true, ano = 2018 },   -- Mod Jetski (id 668)
  { id = 'carretinha_jet', modelo = 611, nome = 'Carretinha para jet ski', cat = 'Reboque', preco = 6900, conc = { 'jettech', 'ottos' }, consumo = 0, tanque = 1, reboque = true },   -- Mod Jetski substitui o Utility Trailer (611)
  { id = 'carreta_plataforma', modelo = 607, nome = 'Carreta plataforma (carros e motos)', cat = 'Reboque', preco = 38900, conc = { 'jettech', 'vegas' }, consumo = 0, tanque = 1, reboque = true },
}

-- Cores de carro do jogo (índices de carcols.dat) usadas na compra (neutras e populares)
K.cores = { 0, 1, 2, 3, 4, 7, 10, 13, 16, 20, 27, 36, 51, 75, 79, 92, 101, 113 }

-- Paleta para o jogador escolher: { índice no carcols do jogo, nome, r, g, b } (cores aproximadas das do jogo)
K.paleta = {
  { 0, 'Preto', 0.04, 0.04, 0.04 }, { 1, 'Branco', 0.96, 0.96, 0.96 }, { 8, 'Prata', 0.74, 0.75, 0.78 },
  { 13, 'Grafite', 0.35, 0.35, 0.36 }, { 2, 'Azul', 0.16, 0.47, 0.63 }, { 7, 'Azul royal', 0.30, 0.46, 0.72 },
  { 79, 'Azul marinho', 0.05, 0.19, 0.43 }, { 16, 'Verde', 0.20, 0.37, 0.25 }, { 51, 'Verde escuro', 0.19, 0.31, 0.27 },
  { 3, 'Vermelho', 0.52, 0.02, 0.06 }, { 18, 'Vinho', 0.48, 0.04, 0.16 }, { 6, 'Laranja', 0.84, 0.56, 0.06 }, { 5, 'Roxo', 0.53, 0.27, 0.43 },
  { 57, 'Bege', 0.61, 0.55, 0.44 }, { 61, 'Dourado', 0.57, 0.45, 0.28 }, { 36, 'Chumbo', 0.15, 0.15, 0.16 },
  { 14, 'Branco gelo', 0.84, 0.85, 0.84 }, { 15, 'Prata clara', 0.61, 0.63, 0.64 }, { 11, 'Cinza', 0.40, 0.42, 0.47 },
  { 24, 'Antracite', 0.31, 0.34, 0.36 }, { 19, 'Champagne', 0.62, 0.61, 0.58 }, { 20, 'Azul aço', 0.23, 0.31, 0.47 },
  { 12, 'Azul acinzentado', 0.36, 0.49, 0.55 }, { 9, 'Verde acinzentado', 0.37, 0.44, 0.45 },
}

return K
