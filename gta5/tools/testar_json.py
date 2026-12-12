"""Testa gta5/lua/vidareal/json.lua (decode) com o save real do SA e confere a sintaxe do fase0.lua.
Uso: python gta5/tools/testar_json.py"""
import json, os
from lupa import LuaRuntime

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SAVE = 'D:/GTA San Andreas/moonloader/config/dev_remoto.json'

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("package.path = [[%s/gta5/lua/?.lua;%s/moonloader/lib/?.lua;]] .. package.path" % (RAIZ, RAIZ))
J = lua.eval("(require 'vidareal.json')")

with open(SAVE, encoding='utf-8') as f:
    texto = f.read()
v = J.decode(texto)
c = v['carreira']
print('dia', c['dia'], 'saldo', c['banco']['saldo'], 'nivel', c['banco']['nivel'], 'score', c['banco']['score'])
ref = json.loads(texto)['carreira']
assert c['banco']['saldo'] == ref['banco']['saldo']
assert c['dia'] == ref['dia']

casos = {
    '{"a":[1,2,{"b":"x\\u00e9\\n"}],"c":true,"d":null,"e":-1.5e2}': None,
    '"\\ud83d\\ude00"': None,
}
for s in casos:
    r = J.decode(s)
    print(repr(s), '->', ascii(r if not hasattr(r, 'keys') else dict(r)))
assert J.decode('-1.5e2') == -150
assert J.decode('"\\u00e9"') == 'é'
# erro esperado
ok = lua.eval("function(s) return pcall(require('vidareal.json').decode, s) end")('{"a":}')
assert not ok[0], ok
print('erro detectado:', ok[1])

# sintaxe do fase0.lua (só compila)
with open(os.path.join(RAIZ, 'gta5', 'lua', 'fase0.lua'), encoding='utf-8') as f:
    r = lua.eval('function(s) return load(s, "fase0.lua") end')(f.read()); fn, err = (r, None) if not isinstance(r, tuple) else r
print('sintaxe fase0:', 'ok' if fn else err)
assert fn
print('TUDO OK')
