"""Confere a sintaxe Lua de todos os arquivos do mod (LuaJIT). Uso: python tools/checar_sintaxe.py"""
import os, sys
from lupa import luajit21 as lj

raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lua = lj.LuaRuntime(unpack_returned_tuples=True)
lua.execute("function checar(p) local f, e = loadfile(p) if f then return nil end return e end")
erros = []
n = 0
for r, _, arqs in os.walk(os.path.join(raiz, 'moonloader')):
    for a in arqs:
        if a.endswith('.lua'):
            n += 1
            e = lua.globals().checar(os.path.join(r, a))
            if e:
                erros.append(str(e))
for e in erros:
    print('ERRO', e)
print(f'{n} arquivos Lua:', 'TUDO OK' if not erros else f'{len(erros)} ERRO(S)')
sys.exit(1 if erros else 0)
