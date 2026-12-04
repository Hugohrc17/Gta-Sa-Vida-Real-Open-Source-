-- devremoto/imoveis_decor.lua - Decoração dos imóveis reformados + editor de layout dentro do jogo.
--
-- Os layouts ficam em config/imoveis_layouts.json: { [interior nativo] = { [estilo] = { { m = modelo, x, y, z, r } } } }.
-- Um imóvel reformado (m.estilo) mostra os objetos do layout do seu interior e estilo quando você está dentro.
-- O editor (F7, só dentro de um imóvel) serve para montar esses layouts: você anda, posiciona um "fantasma" com o teclado
-- numérico, escolhe o modelo e aperta Enter para fixar. Os móveis originais do interior continuam lá (só dá para acrescentar).

local json = require 'devremoto.json'

local M = {}

local ESTILOS = { 'basico', 'medio', 'luxo' }
local VELOCIDADES = { 0.5, 1.5, 4.0 }      -- m/s do fantasma, conforme o passo

local VK = { F7 = 0x76, ENTER = 0x0D, DEL = 0x2E, N0 = 0x60, N1 = 0x61, N2 = 0x62, N3 = 0x63, N4 = 0x64, N5 = 0x65, N6 = 0x66,
  N7 = 0x67, N8 = 0x68, N9 = 0x69, MUL = 0x6A, ADD = 0x6B, SUB = 0x6D, DIV = 0x6F }

function M.criar(ctx)
  local obj = { ativo = false }
  local caminho = getWorkingDirectory() .. '/config/imoveis_layouts.json'
  local layouts = {}
  local montados = {}                 -- handles dos objetos fixos exibidos agora
  local montadoChave                    -- 'nativo|estilo' montado agora
  local ghost                           -- handle do fantasma
  local ed = { estilo = 'basico', modelo = 1702, f = 2.0, d = 0.0, z = 0.0, rot = 0.0, passo = 2, interior = 0, nativo = '' }
  local tAnterior = 0

  local function log(msg) if ctx.diag then pcall(ctx.diag.registrar, 'decor: ' .. msg) end end

  local function carregar()
    if not doesFileExist(caminho) then return end
    local f = io.open(caminho, 'r')
    if not f then return end
    local texto = f:read('*a'); f:close()
    local ok, d = pcall(decodeJson, texto)
    if ok and type(d) == 'table' then layouts = d end
  end

  local function salvar()
    local dir = getWorkingDirectory() .. '/config'
    if not doesDirectoryExist(dir) then createDirectory(dir) end
    local f = io.open(caminho, 'w')
    if not f then log('não foi possível salvar o layout') return end
    f:write(json.encode(layouts), '\n'); f:close()
  end

  local function lista(nativo, estilo, criar)
    layouts[nativo] = layouts[nativo] or (criar and {} or nil)
    if not layouts[nativo] then return nil end
    if criar then layouts[nativo][estilo] = layouts[nativo][estilo] or {} end
    return layouts[nativo][estilo]
  end

  local function modeloOk(m)
    if m < 321 or m > 19999 then return false end
    local ok, existe = pcall(isModelInCdimage, m)
    return ok and existe
  end

  local function carregarModelo(m)
    if not modeloOk(m) then return false end
    requestModel(m)
    loadAllModelsNow()
    for _ = 1, 200 do
      if hasModelLoaded(m) then return true end
      wait(0)
    end
    return false
  end

  local function criarFixo(e, interior)
    if not carregarModelo(e.m) then return nil end
    local o = createObject(e.m, e.x, e.y, e.z)
    setObjectHeading(o, e.r or 0)
    linkObjectToInterior(o, interior)
    setObjectDynamic(o, false)
    freezeObjectPosition(o, true)
    markModelAsNoLongerNeeded(e.m)
    return o
  end

  local function apagarLista(l)
    for _, o in ipairs(l) do if doesObjectExist(o) then deleteObject(o) end end
  end

  function obj.desmontar()
    apagarLista(montados)
    montados, montadoChave = {}, nil
  end

  -- Mostra a decoração do estilo (nil = nenhuma).
  function obj.montar(nativo, estilo, interior)
    local chave = nativo .. '|' .. tostring(estilo)
    if montadoChave == chave then return end
    obj.desmontar()
    montadoChave = chave
    local l = estilo and lista(nativo, estilo)
    if not l then return end
    for _, e in ipairs(l) do
      local o = criarFixo(e, interior)
      if o then montados[#montados + 1] = o end
    end
    log(string.format('%d objeto(s) montados (%s, %s)', #montados, nativo, tostring(estilo)))
  end

  ----------------------------------------------------------------------
  -- Editor
  ----------------------------------------------------------------------
  local function apagarGhost()
    if ghost and doesObjectExist(ghost) then deleteObject(ghost) end
    ghost = nil
  end

  local function criarGhost()
    apagarGhost()
    if not carregarModelo(ed.modelo) then return false end
    ghost = createObject(ed.modelo, 0, 0, 0)
    setObjectCollision(ghost, false)
    linkObjectToInterior(ghost, ed.interior)
    markModelAsNoLongerNeeded(ed.modelo)
    return true
  end

  local function trocarModelo(delta)
    local m = ed.modelo
    for _ = 1, 400 do
      m = m + (delta > 0 and 1 or -1) * math.max(1, math.abs(delta) == 10 and 1 or 1)
      if m < 321 then m = 19999 elseif m > 19999 then m = 321 end
      if modeloOk(m) then
        -- passos de 10: pula 10 modelos válidos
        if math.abs(delta) == 10 then
          local n = 1
          while n < 10 do
            m = m + (delta > 0 and 1 or -1)
            if m < 321 then m = 19999 elseif m > 19999 then m = 321 end
            if modeloOk(m) then n = n + 1 end
          end
        end
        ed.modelo = m
        criarGhost()
        return
      end
    end
  end

  local function posGhost()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local h = math.rad(getCharHeading(PLAYER_PED))
    local x = px - math.sin(h) * ed.f + math.cos(h) * ed.d
    local y = py + math.cos(h) * ed.f + math.sin(h) * ed.d
    return x, y, pz - 1.0 + ed.z
  end

  local function recarregarEstilo()
    -- mostra o layout do estilo escolhido para ver o que já foi colocado
    obj.desmontar()
    obj.montar(ed.nativo, ed.estilo, ed.interior)
  end

  local function ligar()
    local d = ctx.imovelDentro
    local IM = ctx.IM
    local im = d and IM.POR_ID[d.id]
    if not im then return end
    ed.nativo, ed.interior = im.nativo, im.interior
    obj.ativo = true
    tAnterior = getGameTimer()
    recarregarEstilo()
    criarGhost()
    ctx.CL.notificar(ctx.c(), 'imoveis', 'Editor de decoração', 'Teclado numérico: 8/2 frente-trás, 4/6 lados, 9/3 altura, 7/1 gira, 5 velocidade, +/- modelo (* e / de 10 em 10), 0 muda o estilo, Enter fixa, Del apaga o mais próximo, F7 sai.')
  end

  function obj.desligar()
    if not obj.ativo then return end
    obj.ativo = false
    apagarGhost()
    salvar()
  end

  local function fixar()
    local x, y, z = posGhost()
    local e = { m = ed.modelo, x = x, y = y, z = z, r = ed.rot }
    local l = lista(ed.nativo, ed.estilo, true)
    l[#l + 1] = e
    local o = criarFixo(e, ed.interior)
    if o then montados[#montados + 1] = o end
    salvar()
  end

  local function apagarProximo()
    local l = lista(ed.nativo, ed.estilo)
    if not l or #l == 0 then return end
    local x, y, z = posGhost()
    local melhor, md
    for i, e in ipairs(l) do
      local d = (e.x - x) ^ 2 + (e.y - y) ^ 2 + (e.z - z) ^ 2
      if not md or d < md then melhor, md = i, d end
    end
    if melhor and md < 9 then
      table.remove(l, melhor)
      salvar()
      montadoChave = nil
      obj.montar(ed.nativo, ed.estilo, ed.interior)
    end
  end

  -- chamado todo quadro quando você está dentro do imóvel, a pé
  function obj.quadro()
    if isKeyJustPressed(VK.F7) then
      if obj.ativo then obj.desligar() else ligar() end
    end
    if not obj.ativo then return end
    local agora = getGameTimer()
    local dt = math.min(0.1, (agora - tAnterior) / 1000)
    tAnterior = agora
    local v = VELOCIDADES[ed.passo]
    if isKeyDown(VK.N8) then ed.f = ed.f + v * dt end
    if isKeyDown(VK.N2) then ed.f = ed.f - v * dt end
    if isKeyDown(VK.N6) then ed.d = ed.d + v * dt end
    if isKeyDown(VK.N4) then ed.d = ed.d - v * dt end
    if isKeyDown(VK.N9) then ed.z = ed.z + v * dt end
    if isKeyDown(VK.N3) then ed.z = ed.z - v * dt end
    if isKeyDown(VK.N7) then ed.rot = (ed.rot + 60 * (v / 1.5) * dt) % 360 end
    if isKeyDown(VK.N1) then ed.rot = (ed.rot - 60 * (v / 1.5) * dt) % 360 end
    if isKeyJustPressed(VK.N5) then ed.passo = ed.passo % #VELOCIDADES + 1 end
    if isKeyJustPressed(VK.ADD) then trocarModelo(1) end
    if isKeyJustPressed(VK.SUB) then trocarModelo(-1) end
    if isKeyJustPressed(VK.MUL) then trocarModelo(10) end
    if isKeyJustPressed(VK.DIV) then trocarModelo(-10) end
    if isKeyJustPressed(VK.N0) then
      local i = 1
      for k, s in ipairs(ESTILOS) do if s == ed.estilo then i = k end end
      ed.estilo = ESTILOS[i % #ESTILOS + 1]
      recarregarEstilo()
    end
    if isKeyJustPressed(VK.ENTER) then fixar() end
    if isKeyJustPressed(VK.DEL) then apagarProximo() end
    if ghost and doesObjectExist(ghost) then
      local x, y, z = posGhost()
      setObjectCoordinates(ghost, x, y, z)
      setObjectHeading(ghost, ed.rot)
    end
    local l = lista(ed.nativo, ed.estilo)
    printStringNow(string.format('EDITOR %s  modelo %d  fixos %d  velocidade %d  (F7 sai)', ed.estilo, ed.modelo, l and #l or 0, ed.passo), 100)
  end

  function obj.limpar()
    obj.desligar()
    obj.desmontar()
  end

  carregar()
  return obj
end

return M
