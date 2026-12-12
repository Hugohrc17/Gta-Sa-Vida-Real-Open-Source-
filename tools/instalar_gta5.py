"""Instala no GTA 5 (single-player): Script Hook V, Menyoo e o add-on Toyota Fortuner. Uso: python -I tools/instalar_gta5.py <pasta_do_jogo>
So copia arquivos para a pasta do jogo (nao sobrescreve nada sem avisar). O dlclist.xml continua sendo editado no OpenIV."""
import os, shutil, sys, zipfile

jogo = sys.argv[1]
down = r"C:\Users\hugoh\Downloads"
menyoo_dir = r"D:\SteamLibrary\steamapps\common\Grand Theft Auto V"
pref = 'GTA 5 Toyota Fortuner Legedner 2023 (Hindi Urdu Gaming)/[ Add-On ]/'


def extrair(zpath, origem, destino_base, ignorar=()):
    z = zipfile.ZipFile(zpath)
    for m in z.infolist():
        if m.is_dir() or not m.filename.startswith(origem): continue
        rel = m.filename[len(origem):]
        if rel in ignorar or '..' in rel.split('/'): continue
        dst = os.path.join(destino_base, *rel.split('/'))
        if os.path.exists(dst): print('ja existe, mantido:', dst); continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with z.open(m) as a, open(dst, 'wb') as b: shutil.copyfileobj(a, b, 1 << 20)
        print('copiado', rel)


# Script Hook V (sem o NativeTrainer: o Menyoo ja faz isso)
extrair(os.path.join(down, 'ScriptHookV_3889.0_1158.13.zip'), 'bin/', jogo, ignorar=('NativeTrainer.asi',))
# Menyoo
for f in ('Menyoo.asi',):
    dst = os.path.join(jogo, f)
    if not os.path.exists(dst): shutil.copy2(os.path.join(menyoo_dir, f), dst); print('copiado', f)
dst = os.path.join(jogo, 'menyooStuff')
if not os.path.exists(dst): shutil.copytree(os.path.join(menyoo_dir, 'menyooStuff'), dst); print('copiado menyooStuff')
# Fortuner (add-on): so o conteudo de mods/
extrair(os.path.join(down, 'GTA-5-Toyota-Fortuner-Legedner-2023-Hindi-Urdu-Gaming.zip'), pref + 'mods/', os.path.join(jogo, 'mods'))
print('pronto')
