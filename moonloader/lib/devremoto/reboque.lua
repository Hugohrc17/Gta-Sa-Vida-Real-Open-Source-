-- devremoto/reboque.lua - Reboque: regras puras (cabem quantos veículos, onde cada um fica, está em cima da carreta?).
-- O mundo (engate, prender, soltar) fica em reboque_mundo.lua.
--
-- Capacidade da carreta = 2 unidades: carro/jipe = 2 (sozinho, no centro); moto, quadriciclo, jet ski = 1 (duas lado a lado).

local M = {}

M.CAPACIDADE = 2
M.LARGURA_MOTO = 1.35      -- até essa largura (m) conta como 1 unidade
M.LADO = 0.55              -- afastamento lateral de cada moto

-- modelos de reboque que carregam veículos (plataforma aberta) e os que só engatam (qualquer reboque do jogo)
M.PLATAFORMAS = { [607] = true, [450] = true, [611] = true }   -- 607 = trailer de carros instalado no lugar do Bagbox B; 611 é a carretinha do Mod Jetski (só engata)
-- Piso da plataforma (medido no modelo): z = altura do piso e y = centro da parte plana, relativos à origem do reboque.
-- Sem entrada aqui, usa o topo do modelo (alto demais para reboques com grades/luzes).
M.PISO = { [607] = { z = 0.03, y = -0.95 }, [611] = { z = 0.10, y = -0.20 } }
-- Carretas que só levam certos modelos (a de jet ski só leva jet ski) e quantas unidades cabem (padrão: 2).
M.SO_MODELOS = { [611] = { [668] = true } }
M.CAPACIDADE_DE = { [611] = 1 }
M.PROPRIOS = {}
M.REBOQUES = { [611] = true, [450] = true, [435] = true, [591] = true, [584] = true, [606] = true, [607] = true, [608] = true, [610] = true }

function M.unidades(largura) return largura <= M.LARGURA_MOTO and 1 or 2 end

-- cargas = { { un = 1|2, lado = -1|0|1 }, ... } já na carreta. Devolve o lado livre para uma carga de `un` unidades,
-- ou nil, motivo se não cabe.
function M.alocar(cargas, un, capacidade)
  capacidade = capacidade or M.CAPACIDADE
  local usado, lados = 0, {}
  for _, c in ipairs(cargas) do usado = usado + c.un; lados[c.lado] = true end
  if usado + un > capacidade then return nil, 'A carreta já está cheia.' end
  if un == 2 or capacidade == 1 then return 0 end
  if not lados[-1] then return -1 end
  return 1
end

-- posição local (x, y) de um ponto do mundo em relação a um veículo com heading h (graus)
function M.paraLocal(h, dx, dy)
  local r = math.rad(h)
  return dx * math.cos(r) + dy * math.sin(r), -dx * math.sin(r) + dy * math.cos(r)
end

-- o veículo (centro em dx,dy,dz relativos à carreta) está sobre a plataforma? meio = { x, y } meia largura/comprimento
function M.sobrePlataforma(lx, ly, dz, meioX, meioY)
  return math.abs(lx) <= meioX + 0.3 and math.abs(ly) <= meioY + 0.3 and dz > -0.5 and dz < 2.5
end

-- deslocamento lateral final (metros) para um lado de moto
function M.offsetLado(lado) return lado * M.LADO end

return M
