-- devremoto/loja.lua - Upgrades do setup, café e cursos de inglês.
-- As funções recebem o saldo atual e retornam (ok, mensagem, custo, descrição). Quem debita é o script do jogo.

local C = require 'devremoto.carreira'
local D, U = C.dados, C.util

local M = {}

function M.comprarUpgrade(c, id, saldo)
  local item
  for _, u in ipairs(D.upgrades) do if u.id == id then item = u end end
  if not item then return false, 'Item inválido.', 0 end
  if c.upgrades[id] then return false, 'Você já tem ' .. item.nome .. '.', 0 end
  if saldo < item.preco then return false, string.format('Dinheiro insuficiente ($%s).', U.dinheiro(item.preco)), 0 end
  c.upgrades[id] = true
  C.historico(c, 'Comprou ' .. item.nome)
  return true, item.nome .. ' comprado!', item.preco, 'Loja: ' .. item.nome
end

function M.proximoCurso(c, idioma)
  idioma = idioma or 'ingles'
  local alvo = C.nivelIdioma(c, idioma) + 1
  return (D.cursos[idioma] or {})[alvo], alvo
end

function M.comprarCurso(c, saldo, idioma)
  idioma = idioma or 'ingles'
  local curso, alvo = M.proximoCurso(c, idioma)
  if not curso then return false, 'Você já é fluente em ' .. C.nomeIdioma(idioma) .. '!', 0 end
  if c.estudo then return false, 'Termine o curso atual primeiro.', 0 end
  if saldo < curso.preco then return false, string.format('Dinheiro insuficiente ($%s).', U.dinheiro(curso.preco)), 0 end
  c.estudo = { alvo = alvo, nome = curso.nome, total = curso.horas * 60, feitos = 0, idioma = idioma }
  return true, curso.nome .. ' comprado! Estude pelo PC (Loja e cursos).', curso.preco, 'Curso: ' .. curso.nome
end

return M
