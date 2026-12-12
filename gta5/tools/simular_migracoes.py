"""Roda as migrações do save do GTA 5 numa CÓPIA do save real e mostra o resultado (o save do jogo não é tocado).
Uso: python gta5/tools/simular_migracoes.py"""
import os, shutil, tempfile
from lupa import LuaRuntime

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/')
SAVE = 'F:/GTA/steamapps/common/Grand Theft Auto V/VidaReal/save.json'

tmp = tempfile.mkdtemp(prefix='vr_mig_')
os.makedirs(os.path.join(tmp, 'VidaReal'))
shutil.copy(SAVE, os.path.join(tmp, 'VidaReal', 'save.json'))
L = LuaRuntime(unpack_returned_tuples=True)
L.execute("package.path = [[%s/gta5/lua/?.lua;%s/moonloader/lib/?.lua;]] .. package.path\n"
          "MISC = { GET_HASH_KEY = function(s) return #s end }" % (RAIZ, RAIZ))
os.chdir(tmp)
S = L.eval("(require 'vidareal.save')")
c, _ = S.carregar()
s0 = c.banco.saldo
S.migrar(c, L.eval('function(...) print("  ", ...) end'))
print('saldo', round(s0), '->', round(c.banco.saldo))
print('casas:', [m.nome for m in c.imoveis.lista.values()])
print('placas:', [(x.nome, x.placa) for x in c.garagem.lista.values()])
os.chdir(RAIZ)
shutil.rmtree(tmp)
