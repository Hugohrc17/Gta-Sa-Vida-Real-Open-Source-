-- vidareal/estado.lua - "O mundo está pronto?" O mod só mexe no jogo (dinheiro, carros, posto, PC) com o jogo
-- rodando normalmente: nunca no menu de pausa (é de lá que se carrega um save), com a tela escurecida, na tela de
-- carregamento ou na troca de personagem. Depois que tudo volta ao normal, espera alguns segundos antes de agir.

local E = { prontoDesde = nil }
local ESPERA = 3000   -- ms de jogo normal antes de voltar a agir

local function sim(ns, nome, ...)
  local ok, r = pcall(function(...) return ns[nome](...) end, ...)
  return ok and r == true
end

-- motivo pelo qual o mundo NÃO está pronto (nil = pronto agora)
function E.motivo()
  if sim(DLC, 'GET_IS_LOADING_SCREEN_ACTIVE') then return 'carregando' end
  if sim(HUD, 'IS_PAUSE_MENU_ACTIVE') then return 'pausa' end
  if sim(CAM, 'IS_SCREEN_FADED_OUT') or sim(CAM, 'IS_SCREEN_FADING_OUT') or sim(CAM, 'IS_SCREEN_FADING_IN') then return 'tela escura' end
  if sim(STREAMING, 'IS_PLAYER_SWITCH_IN_PROGRESS') then return 'troca de personagem' end
  local ok, jogando = pcall(function() return PLAYER.IS_PLAYER_PLAYING(PLAYER.PLAYER_ID()) end)
  if ok and jogando == false then return 'jogador fora de jogo' end
  return nil
end

-- true quando o mundo está pronto há pelo menos ESPERA ms
function E.pronto()
  local agora = MISC.GET_GAME_TIMER()
  if E.motivo() then E.prontoDesde = nil return false end
  E.prontoDesde = E.prontoDesde or agora
  return agora - E.prontoDesde >= ESPERA
end

return E
