"""Testes da DevShop (loja virtual) e do parcelamento no cartão. Uso: python tools/testar_loja.py"""
import os, sys
sys.stdout.reconfigure(encoding='utf-8')
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
falhas = 0
def check(cond, msg):
    global falhas
    print(('OK    ' if cond else 'FALHA ') + msg)
    if not cond: falhas += 1

lua = lj.LuaRuntime(unpack_returned_tuples=True)
lib = os.path.join(raiz, 'moonloader', 'lib').replace(os.sep, '/')
lua.execute("package.path = '" + lib + "/?.lua;' .. package.path")
lua.execute(r'''
C = require 'devremoto.carreira'; B = require 'devremoto.banco'; S = require 'devremoto.sim'
LV = require 'devremoto.loja_virtual'
function fixo(v) return function() return v end end
function novo() local c = C.novoEstado(); S.inicializar(c, fixo(0.99)); return c end
function avancar(c, min) for _ = 1, min do c.agora = c.agora + 1; S.tickMinuto(c, false, fixo(0.5), {}) end end
''')
g = lua.globals()
B, LV, S, C = g.B, g.LV, g.S, g.C

c = g.novo()
check(LV.estoque(c, 'notebook') > 0 and LV.estoque(c, 'cafe') == 99, f'estoque do dia (notebook {LV.estoque(c, "notebook")})')

# ---------- Pix
ok, msg = LV.comprar(c, 'notebook', 'pix', None, 100, g.fixo(0.5))
check(not ok and 'Saldo' in msg, 'Pix sem saldo é recusado: ' + msg)
c.banco.saldo = 30000
est0 = LV.estoque(c, 'notebook')
ok, msg = LV.comprar(c, 'notebook', 'pix', None, 0, g.fixo(0.5))
check(ok and c.banco.saldo == 30000 - 17999, 'Pix debitou R$ 17.999: ' + msg)
check(LV.estoque(c, 'notebook') == est0 - 1, 'estoque diminuiu')
pd = c.loja.pedidos[1]
check(pd.status == 'aprovado', 'pedido aprovado')

# ---------- ciclo do pedido
g.avancar(c, LV.tempo_separar)
check(pd.status == 'separando', 'separando no estoque')
g.avancar(c, pd.saida - c.agora)
check(pd.status == 'a_caminho' and LV.proximoACaminho(c).id == pd.id, 'saiu para entrega (aguardando entregador)')
pd.npc = True
LV.marcarNaPorta(c, pd.id)
check(pd.status == 'na_porta' and len(list(LV.pedidosNaPorta(c).values())) == 1, 'entregador deixou na porta')
ok, msg = LV.retirar(c, pd.id)
check(ok and c.loja.inventario.notebook == 1 and pd.status == 'retirado', 'caixa retirada: notebook no inventário')

# fallback: sem entregador, a caixa fica na porta após o limite
c.banco.saldo = 1000
ok, _ = LV.comprar(c, 'energetico', 'pix', None, 0, g.fixo(0.5))
p2 = c.loja.pedidos[1]
g.avancar(c, p2.limite - c.agora + 1)
check(p2.status == 'na_porta', 'sem entregador por perto: entregue na porta após o limite')
LV.retirar(c, p2.id)
c.atributos.energia = 30
ok, msg = LV.usar(c, 'energetico')
check(ok and c.atributos.energia == 70 and c.loja.inventario.energetico == 5, 'energético: +40 energia, restam 5')

# ---------- parcelado no cartão
c3 = g.novo(); c3.banco.nivel = 'gold'; c3.banco.score = 800
lim = B.limiteCartao(c3)
ok, msg = LV.comprar(c3, 'monitor', 'parcelado', 10, 0, g.fixo(0.5))
check(ok and abs(c3.banco.cartao.aberta - 139.9) < 0.01, f'monitor em 10x: 1ª parcela na fatura ({msg})')
check(abs(B.limiteDisponivel(c3) - (lim - 1399)) < 0.01, 'limite total reservado')
for _ in range(15):
    c3.dia += 1; B.novoDia(c3, g.fixo(0.9))
pl = c3.banco.parcelamentos[1]
check(pl.restantes == 6, f'parcelas mensais entrando na fatura (restam {pl.restantes})')
for _ in range(50):
    c3.dia += 1; B.novoDia(c3, g.fixo(0.9))
check(len(list(c3.banco.parcelamentos.values())) == 0, 'parcelamento quitado')
c4 = g.novo()
ok, msg = LV.comprar(c4, 'notebook_gamer', 'parcelado', 12, 0, g.fixo(0.5))
check(not ok and 'Limite' in msg, 'sem limite no cartão Básica: ' + msg)

# não compra 2x o mesmo upgrade
c3.banco.saldo = 99999
ok, msg = LV.comprar(c3, 'monitor', 'pix', None, 0, g.fixo(0.5))
check(not ok, 'não deixa comprar upgrade repetido: ' + msg)

# ---------- assinatura (internet)
c5 = g.novo(); c5.banco.saldo = 150
ok, _ = LV.comprar(c5, 'roteador', 'pix', None, 0, g.fixo(0.5))
p5 = c5.loja.pedidos[1]; LV.marcarNaPorta(c5, p5.id); LV.retirar(c5, p5.id)
check(c5.upgrades.internet and c5.loja.assinaturas.internet.ativa, 'internet ativa ao instalar o roteador')
c5.dia = 4
S.novoDia(c5, g.fixo(0.9))
check(abs(c5.banco.saldo - 51) < 0.5, f'mensalidade debitada (saldo {c5.banco.saldo:.0f})')
c5.dia = 9
S.novoDia(c5, g.fixo(0.9))
check(not c5.loja.assinaturas.internet.ativa and not c5.upgrades.internet, 'sem saldo: assinatura cancelada')

# ---------- notebook portátil
ok, msg = LV.colocarNotebook(c, 10, 20, 30, 90, 0)
check(ok and c.loja.notebook and c.loja.inventario.notebook is None, 'notebook colocado no mundo')
ok, msg = LV.colocarNotebook(c, 1, 1, 1, 0, 0)
check(not ok, 'não coloca dois: ' + msg)
ok, msg = LV.guardarNotebook(c)
check(ok and c.loja.inventario.notebook == 1, 'notebook guardado')

# ---------- sem estoque
c6 = g.novo(); c6.banco.saldo = 99999
c6.loja.estoque.tv = 0
ok, msg = LV.comprar(c6, 'tv', 'pix', None, 0, g.fixo(0.5))
check(not ok and 'estoque' in msg, 'sem estoque: ' + msg)


# ---------- setup da mesa ----------
c7 = g.novo()
check(LV.setupAtual(c7) == 'pc', 'setup inicial: PC antigo')
ok, msg = LV.trocarSetup(c7, 'gamer')
check(not ok and 'Compre' in msg, 'Gamer sem ter comprado é recusado: ' + msg)
ok, msg = LV.trocarSetup(c7, 'macbook')
check(not ok and 'inventário' in msg, 'MacBook sem ter é recusado: ' + msg)
c7.upgrades.notebook = True
ok, msg = LV.trocarSetup(c7, 'gamer')
check(not ok and 'Mesa' in msg, 'Gamer sem a mesa é recusado: ' + msg)
c7.upgrades.mesa_lisa = True
ok, msg = LV.trocarSetup(c7, 'gamer')
check(ok and LV.setupAtual(c7) == 'gamer' and 'PC antigo foi retirado' in msg, 'trocou para o Gamer: ' + msg)
ok, msg = LV.trocarSetup(c7, 'gamer')
check(not ok, 'trocar para o mesmo é recusado: ' + msg)
c7.loja.inventario.notebook = 1
ok, msg = LV.trocarSetup(c7, 'macbook')
check(ok and c7.loja.inventario.notebook is None, 'MacBook vai para a mesa e sai do inventário')
ok, msg = LV.trocarSetup(c7, 'pc')
check(ok and c7.loja.inventario.notebook == 1 and LV.setupAtual(c7) == 'pc', 'voltou ao PC: MacBook devolvido ao inventário')
c7.loja.setup = 'qualquer_coisa'
check(LV.setupAtual(c7) == 'pc', 'setup inválido no save cai para o PC antigo')

# catálogo: MacBook com preço real e mesa como produto
check(LV.PROD.notebook.preco == 17999 and 'MacBook' in LV.PROD.notebook.nome, 'catálogo: MacBook Pro 14" a R$ 17.999')
check(LV.PROD.mesa_lisa.preco == 899 and LV.PROD.mesa_lisa.efeito.id == 'mesa_lisa', 'catálogo: mesa de escritório à venda (R$ 899)')
c8 = g.novo(); c8.banco.saldo = 5000
ok, _ = LV.comprar(c8, 'mesa_lisa', 'pix', None, 0, g.fixo(0.5))
pm = c8.loja.pedidos[1]; LV.marcarNaPorta(c8, pm.id); ok2, msg = LV.retirar(c8, pm.id)
check(ok and c8.upgrades.mesa_lisa and 'Setup' in msg, 'comprar e retirar a mesa libera o setup: ' + msg)
c9 = g.novo(); c9.loja.setup = 'gamer'; c9.upgrades.mesa_lisa = None
LV.garantir(c9)
check(c9.upgrades.mesa_lisa, 'save antigo que já usava a mesa lisa ganha o item (sem perder acesso)')
print(f'\n{"TUDO OK" if falhas == 0 else str(falhas) + " FALHA(S)"}')
sys.exit(1 if falhas else 0)
