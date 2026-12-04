-- devremoto/controle_carro.lua - painel de comandos do carro: motor, capô, mala, trava, farol e setas.
-- Toda a interação com o jogo passa pela tabela `api` (injetada), para a lógica poder ser testada fora do jogo.
--
-- api = { semCombustivel(h) (opcional), agora() -> ms, alvo() -> handle, dentro (bool) | nil, existe(h), modelo(h), posicao(h) -> x,y,z,
--         motorLigado(h), ligarMotor(h, bool), travar(h, bool), porta(h, id, aberta), luzes(h, 0|1|2),
--         offset(h, x, y, z) -> x,y,z, dimensoes(modelo) -> minx,miny,minz,maxx,maxy,maxz | nil,
--         corona(x, y, z, r, g, b), som() }

local M = {}

M.PARTIDA_MS = 900
M.PISCA_MS = 700           -- período da seta (metade ligada, metade desligada)
M.LUZES = { [0] = 'automático', [1] = 'desligado', [2] = 'ligado' }
M.CICLO_LUZES = { [0] = 2, [2] = 1, [1] = 0 }

M.ITENS = {
  { id = 'motor',  tecla = 1, nome = 'Motor' },
  { id = 'capo',   tecla = 2, nome = 'Capô' },
  { id = 'mala',   tecla = 3, nome = 'Mala' },
  { id = 'trava',  tecla = 4, nome = 'Trava' },
  { id = 'farol',  tecla = 5, nome = 'Farol' },
  { id = 'esq',    tecla = 6, nome = 'Seta esquerda' },
  { id = 'dir',    tecla = 7, nome = 'Seta direita' },
  { id = 'alerta', tecla = 8, nome = 'Pisca-alerta' },
}

function M.novo(api)
  local self = { aberto = false, carro = nil, msg = nil, msgAte = 0, estados = {} }

  local function estadoDe(h)
    local e = self.estados[h]
    if not e then
      e = { capo = false, mala = false, trava = false, luzes = 0, seta = nil, partidaAte = nil, flashAte = 0 }
      self.estados[h] = e
    end
    return e
  end

  local function aviso(txt)
    self.msg, self.msgAte = txt, api.agora() + 2500
  end

  -- carro que o painel controla: o que você dirige, ou o mais próximo (até 6 m)
  function self.escolherAlvo()
    local h, dentro = api.alvo()
    if h and api.existe(h) then return h, dentro end
    return nil, false
  end

  function self.estadoTexto(id)
    local h = self.carro
    if not h then return '-' end
    local e = estadoDe(h)
    if id == 'motor' then
      if e.partidaAte then return 'ligando...' end
      return api.motorLigado(h) and 'ligado' or 'desligado'
    elseif id == 'capo' then return e.capo and 'aberto' or 'fechado'
    elseif id == 'mala' then return e.mala and 'aberta' or 'fechada'
    elseif id == 'trava' then return e.trava and 'travado' or 'destravado'
    elseif id == 'farol' then return M.LUZES[e.luzes]
    elseif id == 'esq' then return e.seta == 'esq' and 'LIGADA' or 'desligada'
    elseif id == 'dir' then return e.seta == 'dir' and 'LIGADA' or 'desligada'
    elseif id == 'alerta' then return e.seta == 'alerta' and 'LIGADO' or 'desligado'
    end
    return ''
  end

  function self.ativo(id)
    local h = self.carro
    if not h then return false end
    local e = estadoDe(h)
    if id == 'motor' then return api.motorLigado(h) and true or false
    elseif id == 'capo' then return e.capo
    elseif id == 'mala' then return e.mala
    elseif id == 'trava' then return e.trava
    elseif id == 'farol' then return e.luzes ~= 0
    elseif id == 'esq' or id == 'dir' or id == 'alerta' then return e.seta == id
    end
    return false
  end

  function self.abrir()
    local h = self.escolherAlvo()
    if not h then aviso('Chegue perto de um carro para usar o painel.'); return false end
    self.aberto, self.carro = true, h
    return true
  end

  function self.fechar() self.aberto, self.carro = false, nil end

  function self.alternar()
    if self.aberto then self.fechar(); return false end
    return self.abrir()
  end

  -- executa a ação do item `id` no carro atual do painel; devolve o texto de retorno
  function self.acao(id)
    local h, dentro = self.escolherAlvo()
    if not h then self.fechar(); return 'Nenhum carro por perto.' end
    self.carro = h
    local e = estadoDe(h)
    local agora = api.agora()
    local txt
    if id == 'motor' then
      if not dentro then txt = 'Entre no carro para ligar ou desligar o motor.'
      elseif e.partidaAte then txt = 'Já está dando a partida.'
      elseif api.motorLigado(h) then api.ligarMotor(h, false); txt = 'Motor desligado.'
      elseif api.semCombustivel and api.semCombustivel(h) then txt = 'Sem combustível: abasteça em um posto.'
      else e.partidaAte = agora + M.PARTIDA_MS; api.som(); txt = 'Girando a chave...' end
    elseif id == 'capo' then
      e.capo = not e.capo; api.porta(h, 0, e.capo); txt = e.capo and 'Capô aberto.' or 'Capô fechado.'
    elseif id == 'mala' then
      e.mala = not e.mala; api.porta(h, 1, e.mala); txt = e.mala and 'Mala aberta.' or 'Mala fechada.'
    elseif id == 'trava' then
      e.trava = not e.trava; api.travar(h, e.trava)
      e.flashAte = agora + 350; api.som()
      txt = e.trava and 'Carro travado.' or 'Carro destravado.'
    elseif id == 'farol' then
      e.luzes = M.CICLO_LUZES[e.luzes]; api.luzes(h, e.luzes)
      txt = 'Farol: ' .. M.LUZES[e.luzes] .. '.'
    elseif id == 'esq' or id == 'dir' or id == 'alerta' then
      e.seta = (e.seta ~= id) and id or nil
      local nomes = { esq = 'Seta esquerda', dir = 'Seta direita', alerta = 'Pisca-alerta' }
      txt = nomes[id] .. (e.seta and ' ligada.' or ' desligada.')
    else
      return nil
    end
    aviso(txt)
    return txt
  end

  function self.tecla(n)
    for _, it in ipairs(M.ITENS) do
      if it.tecla == n then return self.acao(it.id) end
    end
  end

  -- seta piscando agora? (usada pelo desenho do carro e pelo indicador do painel)
  function self.piscaLigado()
    return api.agora() % M.PISCA_MS < M.PISCA_MS / 2
  end

  local function desenharSetas(h, e)
    if not e.seta or not self.piscaLigado() then return end
    local d = self.dimsCache and self.dimsCache[h]
    if not d then
      self.dimsCache = self.dimsCache or {}
      local a, b, c, x, y, z = api.dimensoes(api.modelo(h))
      if a then d = { a, b, c, x, y, z } else d = { -0.9, -2.3, -0.7, 0.9, 2.3, 0.7 } end
      self.dimsCache[h] = d
    end
    local larg, frente, tras = d[4] * 0.88, d[5] * 0.96, d[2] * 0.96
    local z = d[3] + (d[6] - d[3]) * 0.32
    local lados = {}
    if e.seta == 'esq' or e.seta == 'alerta' then lados[#lados + 1] = -larg end
    if e.seta == 'dir' or e.seta == 'alerta' then lados[#lados + 1] = larg end
    for _, lx in ipairs(lados) do
      for _, ly in ipairs({ frente, tras }) do
        local x, y, zz = api.offset(h, lx, ly, z)
        api.corona(x, y, zz, 255, 140, 0)
      end
    end
  end

  -- chamada a cada frame
  function self.quadro()
    self.atualizarSeta()
    local agora = api.agora()
    if self.msg and agora > self.msgAte then self.msg = nil end
    for h, e in pairs(self.estados) do
      if not api.existe(h) then
        self.estados[h] = nil
        if self.dimsCache then self.dimsCache[h] = nil end
        if self.carro == h then self.fechar() end
      else
        if e.partidaAte and agora >= e.partidaAte then
          e.partidaAte = nil
          if api.semCombustivel and api.semCombustivel(h) then aviso('Sem combustível.')
          else api.ligarMotor(h, true); aviso('Motor ligado.') end
        end
        if e.luzes ~= 0 then api.luzes(h, e.luzes)
        elseif agora < e.flashAte then api.luzes(h, 2)
        elseif e.flashAte ~= 0 then e.flashAte = 0; api.luzes(h, 0) end
        desenharSetas(h, e)
      end
    end
  end

  -- carro (se algum) com seta ligada que o jogador está dirigindo, para o indicador na tela
  -- Guardado em cache pelo loop principal (self.atualizarSeta): a condição de desenho do imgui roda em
  -- outro contexto e NÃO pode chamar funções do jogo (isso matou o script no teste).
  function self.setaDoMotorista() return self.setaCache end

  function self.atualizarSeta()
    local ok, h, dentro = pcall(self.escolherAlvo)
    local e = ok and h and dentro and self.estados[h] or nil
    self.setaCache = e and e.seta or nil
  end

  return self
end

return M
