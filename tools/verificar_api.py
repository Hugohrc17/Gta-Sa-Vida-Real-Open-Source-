"""Confere se as funções do mimgui/ImDrawList/MoonLoader usadas no código existem de verdade.
Fontes: moonloader/lib/mimgui instalado no jogo e docs/moonloader_funcoes.txt.
Uso: python tools/verificar_api.py
"""
import os, re, sys, glob
sys.stdout.reconfigure(encoding='utf-8')

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIMGUI = r'D:\GTA San Andreas\moonloader\lib\mimgui'
imgui_lua = open(os.path.join(MIMGUI, 'imgui.lua'), encoding='utf-8').read()
init_lua = open(os.path.join(MIMGUI, 'init.lua'), encoding='utf-8').read()
cdefs = open(os.path.join(MIMGUI, 'cdefs.lua'), encoding='utf-8').read()
funcoes_ml = open(os.path.join(RAIZ, 'docs', 'moonloader_funcoes.txt'), encoding='utf-8').read()

# funções de imgui (M.X / function M.X) + extras do init.lua (mimgui.X)
api_imgui = set(re.findall(r'^\s*(?:function\s+)?M\.([A-Za-z_]\w*)\s*[=(]', imgui_lua, re.M))
api_imgui |= set(re.findall(r'^\s*(?:function\s+)?mimgui\.([A-Za-z_]\w*)\s*[=(]', init_lua, re.M))
api_imgui |= {'ImVec2', 'ImVec4', 'lib'}
enums = {}
for nome in re.findall(r"^mimgui\.(\w+) = ImGuiEnum\('(\w+)'\)", init_lua, re.M):
    pass
for tabela, prefixo in re.findall(r"^mimgui\.(\w+) = ImGuiEnum\('(\w+)'\)", init_lua, re.M):
    enums[tabela] = set(re.findall(re.escape(prefixo) + r'(\w+)', cdefs))
drawlist = set(re.findall(r'function ImDrawList:(\w+)', imgui_lua)) | set(re.findall(r'^ImDrawList\.(\w+)\s*=', imgui_lua, re.M))
estilo = set(re.findall(r'^\s+(?:float|ImVec2|ImVec4|ImGuiDir|_Bool)\s+(\w+)', cdefs.split('struct ImGuiStyle\n{')[1].split('};')[0], re.M))
api_ml = set(re.findall(r'(?:^|[\s=,])([a-zA-Z_]\w*)\(', funcoes_ml, re.M))

arquivos = glob.glob(os.path.join(RAIZ, 'moonloader', '**', '*.lua'), recursive=True)
erros = 0
def erro(arq, msg):
    global erros
    erros += 1
    print(f'ERRO  {os.path.relpath(arq, RAIZ)}: {msg}')

LUA_BUILTIN = set('''assert error ipairs pairs next print require select setmetatable getmetatable tonumber tostring type
unpack pcall xpcall rawget rawset rawequal loadstring load dofile collectgarbage'''.split())
for arq in arquivos:
    src = open(arq, encoding='utf-8').read()
    sem_coment = re.sub(r'--[^\n]*', '', src)
    sem_str = re.sub(r"'(?:\\.|[^'\\])*'|\"(?:\\.|[^\"\\])*\"", "''", sem_coment)
    if 'mimgui' in src:
        for nome in set(re.findall(r'\bimgui\.([A-Za-z_]\w*)', sem_str)):
            if nome in enums: continue
            if nome not in api_imgui: erro(arq, f'imgui.{nome} não existe')
        for tab, val in set(re.findall(r'\bimgui\.(Col|WindowFlags|Cond|StyleVar)\.(\w+)', sem_str)):
            if val not in enums[tab]: erro(arq, f'imgui.{tab}.{val} não existe')
        for nome in set(re.findall(r'\bdl:(\w+)\(', sem_str)):
            if nome not in drawlist: erro(arq, f'ImDrawList:{nome} não existe')
        for campo in set(re.findall(r'\bs\.([A-Z]\w+)\s*[,=]', sem_str)):
            if campo not in estilo: erro(arq, f'ImGuiStyle.{campo} não existe')
    # funções globais do MoonLoader (chamadas sem prefixo, que não são locais/builtin)
    locais = set(re.findall(r'local\s+function\s+(\w+)', sem_str)) | set(re.findall(r'local\s+(\w+)\s*=', sem_str))
    locais |= set(re.findall(r'^function\s+(\w+)', sem_str, re.M))
    locais |= set(re.findall(r'local\s+([\w\s,]+)=', sem_str)[0].replace(' ', '').split(',')) if re.findall(r'local\s+([\w\s,]+)=', sem_str) else set()
    for m in re.findall(r'function\s*[\w.:]*\s*\(([^)]*)\)', sem_str):   # parâmetros
        locais |= {x.strip() for x in m.split(',') if x.strip() and x.strip() != '...'}
    for m in re.findall(r'local\s+([\w\s,]+?)\s*$', sem_str, re.M):          # declaração antecipada (1 ou mais nomes)
        locais |= {x.strip() for x in m.split(',') if x.strip()}
    for m in re.findall(r'local\s+([\w\s,]+?)\s*=', sem_str):
        locais |= {x.strip() for x in m.split(',')}
    for nome in set(re.findall(r'(?<![\w.:])([a-zA-Z_]\w*)\s*\(', sem_str)):
        if nome in LUA_BUILTIN or nome in locais or nome in ('function', 'if', 'while', 'for', 'and', 'or', 'not', 'return', 'until', 'elseif'):
            continue
        if nome not in api_ml:
            erro(arq, f'função global {nome}() não está em docs/moonloader_funcoes.txt')

# módulos do MoonLoader que precisam de require (não são globais)
for arq in arquivos:
    src = re.sub(r'--[^\n]*', '', open(arq, encoding='utf-8').read())
    for mod in ('memory', 'vkeys', 'encoding', 'ffi'):
        if re.search(r'(?<![\w.])' + mod + r'\.\w', src) and not re.search(r"local\s+" + mod + r"\s*=\s*require", src):
            erro(arq, f"usa {mod}.* sem 'local {mod} = require ...'")

# caracteres que a fonte do mimgui (Trebuchet, faixas Latin-1 + Cirílico + extras) não tem
EXTRAS = set('‚„…†‡€‰‹‘’“”•–—™›№')
for arq in arquivos:
    for n, linha in enumerate(open(arq, encoding='utf-8'), 1):
        for ch in linha:
            o = ord(ch)
            if o > 0xFF and ch not in EXTRAS and not (0x400 <= o <= 0x52F):
                erro(arq, f'linha {n}: caractere {ch!r} (U+{o:04X}) não existe na fonte do jogo')

usados_imgui = set()
for arq in arquivos:
    usados_imgui |= set(re.findall(r'\bimgui\.([A-Za-z_]\w*)', open(arq, encoding='utf-8').read()))
print(f'{len(arquivos)} arquivos verificados, {len(usados_imgui)} nomes do imgui usados.')
print('TUDO OK' if erros == 0 else f'{erros} ERRO(S)')
sys.exit(1 if erros else 0)
