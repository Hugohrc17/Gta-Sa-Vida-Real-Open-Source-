-- devremoto/ui/teste.lua - Menu de Teste (cheat DEVTESTE): atalhos para testar sem esperar o tempo do jogo.
-- Cada botão chama ctx.teste.<acao>() (definidas no dev_remoto.lua, executadas no loop principal).

local imgui = require 'mimgui'
local T = require 'devremoto.ui.tema'

local M = {}
local V2 = imgui.ImVec2

local SECOES = {
  { 'Dinheiro e status', {
    { 'dinheiro_carteira', '+$10 mil (vivo)' }, { 'dinheiro_conta', '+$50 mil (conta)' },
    { 'status_cheio', 'Vida, energia e bateria 100%' }, { 'banco_nivel', 'Subir nível da conta' },
  } },
  { 'Tempo', {
    { 'avancar_1h', 'Avançar 1 hora' }, { 'avancar_6h', 'Avançar 6 horas' }, { 'proximo_dia', 'Pular para amanhã 08:00' },
  } },
  { 'DevShop e entregas', {
    { 'pedido_teste', 'Pedido de teste (chega já)' }, { 'entregar_agora', 'Entregar pedidos agora' },
    { 'dar_notebook', 'Ganhar MacBook (montar no chão)' }, { 'dar_gamer', 'Ganhar Gamer (fica na mesa do PC)' },
    { 'colocar_notebook', 'Montar MacBook aqui' }, { 'guardar_notebook', 'Guardar MacBook (de onde estiver)' },
  } },
  { 'Carreira', {
    { 'contratar', 'Contratar (emprego de teste)' }, { 'mais_mes', '+1 mês de experiência' },
    { 'virar_pleno', 'Virar Pleno' }, { 'virar_senior', 'Virar Sênior' },
    { 'oferta_agora', 'Receber proposta/golpe agora' }, { 'ligacao', 'Receber ligação' },
  } },
  { 'PC (estação de trabalho)', {
    { 'remover_pc', 'Remover estação daqui' }, { 'colocar_pc', 'Colocar estação aqui' },
    { 'setup_pc', 'Mesa: PC antigo' }, { 'setup_gamer', 'Mesa: Notebook Gamer' },
    { 'setup_mac', 'Mesa: MacBook' },
  } },
  { 'Lugares', {
    { 'ir_estacao', 'Ir para a estação' }, { 'ir_porta', 'Ir para a porta de casa' },
    { 'ir_otto', "Ir ao Otto's Autos (SF)" }, { 'ir_wang', 'Ir à Wang Cars (SF)' }, { 'ir_vegas', 'Ir ao Vegas Car Show (LV)' },
    { 'ir_blueberry', 'Ir a Blueberry (ponto do travamento)' },
  } },
}

function M.criar(ctx)
  local aberto = imgui.new.bool(false)
  local ui = {}
  function ui.alternar() aberto[0] = not aberto[0] end
  function ui.fechar() aberto[0] = false end
  function ui.estaAberto() return aberto[0] end

  local function desenhar()
    local c = ctx.c()
    local U = ctx.U
    imgui.SetNextWindowPos(V2(30, 120), imgui.Cond.FirstUseEver, V2(0, 0))
    imgui.SetNextWindowSize(V2(430, 600), imgui.Cond.FirstUseEver)
    if imgui.Begin('Menu de Teste (DEVTESTE)', nil, imgui.WindowFlags.NoCollapse) then
      local _, h, m = U.relogio(c.agora)
      T.suave(string.format('Dia %d  %02d:%02d  •  conta $%s  •  vivo $%s', c.dia, h, m, U.dinheiro(c.banco.saldo),
        U.dinheiro(ctx.carteira())))
      local ativos = 0
      for _, pd in ipairs(c.loja.pedidos) do if pd.status ~= 'retirado' then ativos = ativos + 1 end end
      T.suave(string.format('Pedidos ativos: %d  •  porta: %s  •  MacBook montado: %s', ativos,
        ctx.temPorta() and 'marcada' or 'NÃO (use DEVPORTA)', ctx.ondeNotebook() or 'não'))
      T.suave(string.format('MacBook no inventário: %d  •  Gamer na mesa: %s', c.loja.inventario.notebook or 0,
        c.upgrades.notebook and 'sim' or 'não'))
      T.suave(string.format('Nível: %s (%d meses)  •  emprego: %s', ctx.C.nomeNivel(ctx.C.nivelProfissional(c)),
        ctx.C.meses(c), c.emprego and c.emprego.empresa or 'nenhum'))
      local msg, tipo = ctx.mensagem()
      if msg then T.cor_txt(tipo == 'erro' and T.cor.vermelho or T.cor.verde, msg) end
      imgui.Separator()
      local largura = (imgui.GetContentRegionAvail().x - 6) / 2
      for _, sec in ipairs(SECOES) do
        T.cor_txt(T.cor.destaque2, sec[1])
        for i, b in ipairs(sec[2]) do
          if i % 2 == 0 then imgui.SameLine(0, 6) end
          if T.botao(b[2] .. '##' .. b[1], V2(largura, 28)) then
            local f = ctx.teste[b[1]]
            if f then f() end
          end
        end
        imgui.Spacing()
      end
      imgui.Separator()
      if T.botaoVermelho('Fechar', V2(-1, 30)) then aberto[0] = false end
    end
    imgui.End()
  end

  local sub = imgui.OnFrame(function() return aberto[0] and not isPauseMenuActive() end, function()
    if not T.protegido('menu de teste', desenhar) then aberto[0] = false end
  end)
  sub.LockPlayer = true
  return ui
end

return M
