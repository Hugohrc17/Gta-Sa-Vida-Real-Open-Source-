"""Otimiza carros que estão no gta3.img do jogo (polígonos e texturas) e instala por cima pelo ModLoader.
Não altera o gta3.img. Uso: python tools/blender/otimizar_do_jogo.py primo huntley [--tris 45000] [--tex 512]
"""
import glob, json, os, shutil, subprocess, sys, tempfile
sys.stdout.reconfigure(encoding='utf-8', errors='replace')

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
sys.path.insert(0, os.path.join(RAIZ, 'tools'))
import txd_writer
from img_tools import listar_img, ler_entrada

BLENDER = r'D:\ferramentas\blender-4.2.23-windows-x64\blender.exe'
IMG = r'D:\GTA San Andreas\models\gta3.img'
DESTINO = os.path.join(RAIZ, 'modloader', 'Carros Otimizados')
args = [a for a in sys.argv[1:] if not a.startswith('--')]
tris = int(sys.argv[sys.argv.index('--tris') + 1]) if '--tris' in sys.argv else 45000
tex = int(sys.argv[sys.argv.index('--tex') + 1]) if '--tex' in sys.argv else 512
args = [a for a in args if not a.isdigit()]
idx = {n.lower(): (o, s) for n, o, s in listar_img(IMG)}
ok_geral = True
os.makedirs(DESTINO, exist_ok=True)
for nome in args:
    w = tempfile.mkdtemp(prefix='otim_' + nome + '_')
    for ext in ('dff', 'txd'):
        open(os.path.join(w, f'{nome}.{ext}'), 'wb').write(ler_entrada(IMG, *idx[f'{nome}.{ext}']))
    cfg = dict(dff=os.path.join(w, nome + '.dff').replace(os.sep, '/'), txd=os.path.join(w, nome + '.txd').replace(os.sep, '/'),
               saida=os.path.join(w, 'out').replace(os.sep, '/'), nome=nome, alvo_tris=tris, tex_max=tex, min_tris_peca=400)
    r = subprocess.run([BLENDER, '-b', '--factory-startup', '--python', os.path.join(AQUI, 'otimizar_carro.py'), '--', json.dumps(cfg)],
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    if 'OTIMIZADO_OK' not in r.stdout:
        print('FALHA', nome, r.stdout[-700:], r.stderr[-500:])
        ok_geral = False
        continue
    out = os.path.join(w, 'out')
    pngs = sorted(glob.glob(os.path.join(out, nome + '_png', '*.png')))
    txd_writer.gerar(os.path.join(out, nome + '.txd'), [(os.path.splitext(os.path.basename(p))[0], p) for p in pngs])
    bruto = os.path.join(out, nome + '_bruto.dff')
    os.replace(os.path.join(out, nome + '.dff'), bruto)
    subprocess.run([sys.executable, os.path.join(RAIZ, 'tools', 'consertar_dff.py'), os.path.join(w, nome + '.dff'), bruto,
                    os.path.join(out, nome + '.dff')], check=True)
    v = subprocess.run([sys.executable, os.path.join(RAIZ, 'tools', 'verificar_carro.py'), os.path.join(w, nome + '.dff'),
                        os.path.join(out, nome + '.dff'), os.path.join(out, nome + '.txd')], capture_output=True, text=True,
                       encoding='utf-8', errors='replace')
    info = json.load(open(os.path.join(out, 'info.json')))
    print(f"{nome}: {info['antes']} -> {info['depois']} triângulos; dff {os.path.getsize(os.path.join(w, nome + '.dff')) // 1024} KB -> "
          f"{os.path.getsize(os.path.join(out, nome + '.dff')) // 1024} KB; txd {os.path.getsize(os.path.join(w, nome + '.txd')) // 1024} KB -> "
          f"{os.path.getsize(os.path.join(out, nome + '.txd')) // 1024} KB")
    print(v.stdout.strip())
    if v.returncode != 0:
        ok_geral = False
        continue
    for ext in ('dff', 'txd'):
        shutil.copy2(os.path.join(out, f'{nome}.{ext}'), DESTINO)
print('TUDO OK' if ok_geral else 'COM ERROS')
sys.exit(0 if ok_geral else 1)
