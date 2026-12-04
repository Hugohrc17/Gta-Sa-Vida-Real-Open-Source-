"""Instala o V HUD (gennariarmando, v0.944) em scripts\\ do GTA SA.
- Cria scripts\\VHud.asi e scripts\\VHud\\ (arquivos novos, registrados em manifesto_vhud.txt).
- Troca bass.dll 2.4.13 pela 2.4.16 do V HUD (backup em _backup_antes_vhud\\bass.dll).
- Esconde o dinheiro do HUD (HUD_CASH com alfa 0): o saldo fica no celular.
Uso: python -I graficos/instalar_vhud.py <v-hud-v0.944.zip>
"""
import os, sys, zipfile, re, shutil

GTA = r'D:\GTA San Andreas'
AQUI = os.path.dirname(os.path.abspath(__file__))
z = zipfile.ZipFile(sys.argv[1])
criados = []


def novo(rel, dados):
    destino = os.path.join(GTA, rel)
    if os.path.exists(destino):
        raise SystemExit(f'JÁ EXISTE (não vou sobrescrever): {destino}')
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    with open(destino, 'wb') as f:
        f.write(dados)
    criados.append(rel)


novo(r'scripts\VHud.asi', z.read('VHud.asi'))
for n in z.namelist():
    if n.startswith('VHud/') and not n.endswith('/'):
        dados = z.read(n)
        if n == 'VHud/data/hud.dat':
            t = dados.decode('latin1')
            t = re.sub(r'(?m)^(HUD_CASH\s+.*?)(\d+)\s*$', lambda m: m.group(1) + '0', t)
            assert re.search(r'(?m)^HUD_CASH\s+.*\s0\s*$', t), 'HUD_CASH não ajustado'
            dados = t.encode('latin1')
        novo(os.path.join('scripts', n.replace('/', os.sep)), dados)

# bass.dll: backup da atual e troca pela versão mais nova do V HUD
backup = os.path.join(GTA, '_backup_antes_vhud')
os.makedirs(backup, exist_ok=True)
if not os.path.exists(os.path.join(backup, 'bass.dll')):
    shutil.copy2(os.path.join(GTA, 'bass.dll'), os.path.join(backup, 'bass.dll'))
with open(os.path.join(GTA, 'bass.dll'), 'wb') as f:
    f.write(z.read('bass.dll'))

with open(os.path.join(AQUI, 'manifesto_vhud.txt'), 'w', encoding='utf-8') as f:
    f.write('\n'.join(criados) + '\n')
linhas = ['@echo off', 'rem Remove o V HUD e restaura o bass.dll anterior', f'set GTA={GTA}',
          'if exist "%GTA%\\scripts\\VHud.asi" del /Q "%GTA%\\scripts\\VHud.asi"',
          'if exist "%GTA%\\scripts\\VHud" rmdir /S /Q "%GTA%\\scripts\\VHud"',
          'if exist "%GTA%\\_backup_antes_vhud\\bass.dll" copy /Y "%GTA%\\_backup_antes_vhud\\bass.dll" "%GTA%\\bass.dll"',
          'echo V HUD removido.', 'pause']
with open(os.path.join(AQUI, 'desinstalar_vhud.bat'), 'w', encoding='cp1252') as f:
    f.write('\r\n'.join(linhas) + '\r\n')
print(f'{len(criados)} arquivos criados; bass.dll atualizado (backup em _backup_antes_vhud).')
