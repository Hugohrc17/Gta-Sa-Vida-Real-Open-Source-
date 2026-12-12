-- vidareal/moradia.lua - Entrar e sair dos imóveis que usam interiores NATIVOS do GTA 5 (casas dos protagonistas).
-- Só entra quem comprou ou alugou o imóvel (c.imoveis.lista com m.gta5). Perto da porta: E entra; dentro, no ponto de chegada: E sai.
-- Cada imóvel nativo tem a porta (x,y,z) e o ponto de chegada dentro da casa (int). Se o ponto ainda não é conhecido, o jogador entra
-- pela porta do jogo (se ela abrir) e aperta Ctrl+F9 dentro: o ponto fica gravado no save (c.gta5.interiores) e passa a valer.
-- Segurança: o teleporte congela o Franklin até a colisão carregar; se não carregar em 6 s, volta para a porta.

local D = require 'vidareal.desenho'
local Imo = require 'devremoto.imoveis'
require 'vidareal.imoveis_g5'

local M = { fase = nil, id = nil, ate = 0, dentro = nil, destino = nil }
local log = function() end
local RAIO = 2.2

local function q(f, ...) local ok, a, b, c2 = pcall(f, ...) if ok then return a, b, c2 end end

-- imóveis do jogador com interior nativo
local function meus(c)
  local r = {}
  for _, m in ipairs(Imo.meus(c)) do
    local def = Imo.POR_ID[m.id]
    if m.gta5 and def and def.nativo then r[#r + 1] = def end
  end
  return r
end

function M.ponto(c, def)
  local salvo = c.gta5 and c.gta5.interiores and c.gta5.interiores[def.id]
  return salvo or def.int
end

local function dist2(p, x, y, z) return (p.x - x) ^ 2 + (p.y - y) ^ 2 + (p.z - z) ^ 2 end

local function iniciar(c, def, entrando)
  local d = entrando and M.ponto(c, def) or { x = def.x, y = def.y, z = def.z, h = def.h or 0 }
  if not d then return false end
  M.fase, M.id, M.destino, M.entrando = 'apagando', def.id, d, entrando
  M.ate = MISC.GET_GAME_TIMER() + 3000
  CAM.DO_SCREEN_FADE_OUT(500)
  return true
end

-- máquina de estados por quadro (sem yield: o teleporte nunca trava o laço principal)
local function andamento(c)
  local ped = PLAYER.PLAYER_PED_ID()
  local agora = MISC.GET_GAME_TIMER()
  local d = M.destino
  if M.fase == 'apagando' then
    if CAM.IS_SCREEN_FADED_OUT() or agora > M.ate then
      M.antes = ENTITY.GET_ENTITY_COORDS(ped, true)
      q(STREAMING.REQUEST_COLLISION_AT_COORD, d.x, d.y, d.z)
      local it = q(INTERIOR.GET_INTERIOR_AT_COORDS, d.x, d.y, d.z)
      if it and it ~= 0 then q(INTERIOR.PIN_INTERIOR_IN_MEMORY, it) end
      ENTITY.SET_ENTITY_COORDS_NO_OFFSET(ped, d.x, d.y, d.z, false, false, false)
      ENTITY.SET_ENTITY_HEADING(ped, d.h or 0.0)
      ENTITY.FREEZE_ENTITY_POSITION(ped, true)
      M.fase, M.ate = 'carregando', agora + 6000
    end
  elseif M.fase == 'carregando' then
    q(STREAMING.REQUEST_COLLISION_AT_COORD, d.x, d.y, d.z)
    if ENTITY.HAS_COLLISION_LOADED_AROUND_ENTITY(ped) then
      ENTITY.FREEZE_ENTITY_POSITION(ped, false)
      M.dentro = M.entrando and M.id or nil
      M.fase = 'acendendo'
      CAM.DO_SCREEN_FADE_IN(600)
      log('moradia:', M.entrando and 'entrou' or 'saiu', M.id)
    elseif agora > M.ate then
      -- não carregou: volta para onde estava
      log('moradia: colisão não carregou; voltando')
      local a = M.antes
      ENTITY.SET_ENTITY_COORDS_NO_OFFSET(ped, a.x, a.y, a.z, false, false, false)
      ENTITY.FREEZE_ENTITY_POSITION(ped, false)
      M.dentro, M.fase = nil, 'acendendo'
      CAM.DO_SCREEN_FADE_IN(600)
      D.notificar('~r~Não foi possível carregar o interior.')
    end
  elseif M.fase == 'acendendo' then
    if CAM.IS_SCREEN_FADED_IN() or agora > M.ate + 4000 then M.fase = nil end
  end
end

-- tecla Ctrl+F9: grava o ponto onde o jogador está como ponto de chegada do imóvel nativo mais próximo (até 200 m da porta)
local function calibrar(c)
  local ped = PLAYER.PLAYER_PED_ID()
  local p = ENTITY.GET_ENTITY_COORDS(ped, true)
  local melhor, md = nil, 200 * 200
  for _, def in ipairs(meus(c)) do
    local d2 = dist2(p, def.x, def.y, def.z)
    if d2 < md then melhor, md = def, d2 end
  end
  if not melhor then D.notificar('Perto de um imóvel seu com interior do jogo, aperte Ctrl+F9 dentro dele.') return end
  c.gta5 = c.gta5 or {}
  c.gta5.interiores = c.gta5.interiores or {}
  c.gta5.interiores[melhor.id] = { x = p.x, y = p.y, z = p.z, h = ENTITY.GET_ENTITY_HEADING(ped) }
  require('vidareal.save').sujo = true
  D.notificar('~g~Interior gravado~s~~n~' .. melhor.nome .. ': ponto de entrada salvo.')
  log('moradia: interior gravado', melhor.id, p.x, p.y, p.z)
end

function M.quadro(c, fnLog, ocupado)
  log = fnLog or log
  if M.fase then andamento(c) return end
  if ocupado then return end
  local ped = PLAYER.PLAYER_PED_ID()
  if PED.IS_PED_IN_ANY_VEHICLE(ped, false) then return end
  local p = ENTITY.GET_ENTITY_COORDS(ped, true)
  if wasKeyPressed(0x78) and isKeyDown(0x11) then calibrar(c) return end
  if M.dentro then
    local def = Imo.POR_ID[M.dentro]
    local d = def and M.ponto(c, def)
    if not d then M.dentro = nil return end
    if dist2(p, d.x, d.y, d.z) < 3.5 * 3.5 then
      D.ajuda('Pressione E para sair de ' .. def.nome)
      if wasKeyPressed(0x45) then iniciar(c, def, false) end
    end
    return
  end
  for _, def in ipairs(meus(c)) do
    if dist2(p, def.x, def.y, def.z) < RAIO * RAIO then
      if M.ponto(c, def) then
        D.ajuda('Pressione E para entrar em ' .. def.nome)
        if wasKeyPressed(0x45) then iniciar(c, def, true) end
      else
        D.ajuda('Interior ainda não gravado: entre pela porta do jogo e aperte Ctrl+F9 lá dentro')
      end
      return
    end
  end
end

return M
