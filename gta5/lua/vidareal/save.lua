-- vidareal/save.lua - Save próprio do GTA 5 (VidaReal/save.json na pasta do jogo).
-- Na primeira vez importa a carreira do save do SA (só LEITURA: o arquivo do SA nunca é alterado).
-- Grava em .tmp e troca, guardando a versão anterior em .bak.

local J = require 'vidareal.json'
local S = {}

S.ARQ = 'VidaReal/save.json'                                        -- relativo à pasta do jogo
S.SA = 'D:/GTA San Andreas/moonloader/config/dev_remoto.json'

local function ler(arq)
  local f = io.open(arq, 'rb')
  if not f then return nil end
  local s = f:read('*a')
  f:close()
  return s
end

function S.salvar(c)
  local txt = J.encode(c)
  local tmp = S.ARQ .. '.tmp'
  local f = assert(io.open(tmp, 'wb'), 'não consegui criar ' .. tmp .. ' (a pasta VidaReal existe?)')
  f:write(txt)
  f:close()
  os.remove(S.ARQ .. '.bak')
  os.rename(S.ARQ, S.ARQ .. '.bak')
  local ok, err = os.rename(tmp, S.ARQ)
  if not ok then error('falha ao gravar o save: ' .. tostring(err)) end
end

------------------------------------------------------------------------
-- migrações: cada uma roda UMA vez por save (marcadas em c.gta5.migracoes)
------------------------------------------------------------------------
S.CASA_PRAIA = {
  id = 'g5_vbh', nome = 'Casa de praia em Del Perro', bairro = 'Del Perro (beira da praia)', tipo = 'casa alto padrão',
  preco = 2800000,            -- aluguel = 0,55% do valor ao mês (regra do SA) = $15.400; caução de 2 aluguéis
}

local MIGRACOES = {
  -- 2026-12-07: no GTA 5 só ficam os carros que existem no GTA 5 (os do SA, com financiamentos, saem da garagem)
  { id = 'so_carros_gta5', fn = function(c, log)
    local l = c.garagem and c.garagem.lista or {}
    for i = #l, 1, -1 do
      if not l[i].gta5 then log('migração: carro do SA removido da garagem:', l[i].nome, l[i].placa) table.remove(l, i) end
    end
  end },
  -- 2026-12-07: aluguel da casa de praia (add-on "vbh") onde o Franklin mora: caução + 1º aluguel, regra do SA
  { id = 'casa_praia_vbh', fn = function(c, log)
    local B = require 'devremoto.banco'
    local C = require 'devremoto.carreira'
    local K = S.CASA_PRAIA
    c.imoveis = c.imoveis or { lista = {}, visitas = {}, extras = {}, ajustes = {} }
    for _, m in ipairs(c.imoveis.lista) do if m.id == K.id then return end end
    local aluguel = math.floor(K.preco * 0.0055 / 10) * 10
    local caucao = aluguel * 2
    local ok, msg = B.pagar(c, caucao + aluguel, 'Aluguel (caução + 1º mês): ' .. K.nome, 0, 'debito')
    if not ok then error('aluguel não pago: ' .. tostring(msg)) end
    table.insert(c.imoveis.lista, { id = K.id, modo = 'alugado', nome = K.nome, preco = K.preco, comprado = c.dia,
      atrasos = 0, cond_divida = 0, aluguel = aluguel, condominio = 0, caucao = caucao,
      gta5 = { bairro = K.bairro, tipo = K.tipo } })
    pcall(C.historico, c, 'Alugou o imóvel: ' .. K.nome)
    log('migração: casa de praia alugada; aluguel', aluguel, 'caução', caucao)
  end },
  -- nome bonito para os add-ons (o jogo devolvia só "FORD" para a Ranger)
  { id = 'nomes_modelos', fn = function(c)
    local MOD = require 'vidareal.modelos'
    for _, car in ipairs(c.garagem and c.garagem.lista or {}) do
      local f = car.gta5 and MOD.ficha(car.gta5.modelo)
      if f then car.nome = f.nome end
    end
  end },
  -- 2026-12-07: o sorteio de placas repetia a sequência a cada sessão (HR-V nasceu com a placa da Ranger)
  { id = 'placas_unicas', fn = function(c, log)
    local CR = require 'devremoto.carros'
    local usadas = {}
    for _, car in ipairs(c.garagem and c.garagem.lista or {}) do
      if usadas[car.placa] then
        local p repeat p = CR.placaNova() until not usadas[p]
        log('migração: placa repetida', car.placa, 'do', car.nome, '->', p)
        car.placa = p
      end
      usadas[car.placa] = true
    end
  end },
  -- 2026-12-07: a pedido do usuário, saem os aluguéis de casas do SA (não existem no GTA 5). A caução volta
  -- inteira (sem a multa de rescisão antecipada: a saída é da migração, não uma escolha dentro do jogo).
  { id = 'sem_casas_sa', fn = function(c, log)
    local B = require 'devremoto.banco'
    local l = c.imoveis and c.imoveis.lista or {}
    for i = #l, 1, -1 do
      local m = l[i]
      if not m.gta5 and m.modo == 'alugado' then
        local volta = m.caucao or 0
        if volta > 0 then
          c.banco.saldo = c.banco.saldo + volta
          B.extrato(c, volta, 'Caução devolvida: ' .. m.nome, 'entrada')
        end
        log('migração: aluguel do SA encerrado:', m.nome, 'caução devolvida', volta)
        if c.imoveis.dentro == m.id then c.imoveis.dentro = nil end
        table.remove(l, i)
      end
    end
  end },
  -- carros do GTA 5 sem combustível registrado começam com 60%
  { id = 'combustivel_inicial', fn = function(c)
    for _, car in ipairs(c.garagem and c.garagem.lista or {}) do
      if car.gta5 and not car.combustivel then car.combustivel = 60 end
    end
  end },
}

-- aplica as migrações pendentes; devolve true se mudou algo
function S.migrar(c, log)
  log = log or function() end
  c.gta5 = c.gta5 or {}
  c.gta5.migracoes = c.gta5.migracoes or {}
  local mudou = false
  for _, m in ipairs(MIGRACOES) do
    if not c.gta5.migracoes[m.id] then
      local ok, err = pcall(m.fn, c, log)
      if ok then c.gta5.migracoes[m.id] = true mudou = true
      else log('FALHA migração', m.id, err) end
    end
  end
  return mudou
end

-- devolve a carreira e de onde veio
function S.carregar()
  local s = ler(S.ARQ)
  if s then return J.decode(s), 'save do GTA 5' end
  local sa = assert(ler(S.SA), 'save do SA não encontrado em ' .. S.SA)
  local c = J.decode(sa).carreira
  c.gta5 = { importado_em = os.date('%Y-%m-%d %H:%M') }
  S.salvar(c)
  return c, 'importado do SA'
end

return S
