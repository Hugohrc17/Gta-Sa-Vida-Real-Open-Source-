"""Gera todos os objetos de tools/blender/objetos.json: extrai o zip baixado, converte no Blender (DFF RW 3.6 + COL3),
gera o .txd, confere as versões e copia para modloader/DevRemoto Objetos (projeto).
Uso: python tools/blender/gerar_objetos.py [pasta_dos_zips]   (padrão: D:\\MODS GTA SA)
"""
import json, os, shutil, struct, subprocess, sys, tempfile, zipfile

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
sys.path.insert(0, os.path.join(RAIZ, 'tools'))
import txd_writer

BLENDER = r'D:\ferramentas\blender-4.2.23-windows-x64\blender.exe'
ZIPS = sys.argv[1] if len(sys.argv) > 1 else r'D:\MODS GTA SA'
DESTINO = os.path.join(RAIZ, 'modloader', 'DevRemoto Objetos')
objetos = json.load(open(os.path.join(AQUI, 'objetos.json'), encoding='utf-8'))
trabalho = tempfile.mkdtemp(prefix='devremoto_obj_')


def versao_rw(caminho):
    t, s, v = struct.unpack_from('<III', open(caminho, 'rb').read(12), 0)
    return v


ok_geral = True
for nome, o in objetos.items():
    pasta_zip = os.path.join(trabalho, 'zip_' + nome)
    zipfile.ZipFile(os.path.join(ZIPS, o['zip'])).extractall(pasta_zip)
    entrada = os.path.join(pasta_zip, 'scene.gltf')
    saida = os.path.join(trabalho, nome)
    cfg = dict(entrada=entrada.replace('\\', '/'), saida=saida.replace('\\', '/'), nome=nome, largura=o['largura'],
               max_tris=o['max_tris'], tex=o['tex'], rot=o['rot'], emissivo=o.get('emissivo', False))
    r = subprocess.run([BLENDER, '-b', '--factory-startup', '--python', os.path.join(AQUI, 'converter_objeto.py'), '--',
                        json.dumps(cfg)], capture_output=True, text=True, encoding='utf-8', errors='replace')
    linha = next((l for l in r.stdout.splitlines() if l.startswith('CONVERSAO_OK')), None)
    if not linha:
        print('FALHA', nome, r.stdout[-800:], r.stderr[-800:])
        ok_geral = False
        continue
    info = json.load(open(os.path.join(saida, 'info.json'), encoding='utf-8'))
    txd = os.path.join(saida, nome + '.txd')
    txd_writer.gerar(txd, [(t, os.path.join(saida, t + '.png')) for t in info['texturas']])
    dff, col = os.path.join(saida, nome + '.dff'), os.path.join(saida, nome + '.col')
    v_dff, v_txd = versao_rw(dff), versao_rw(txd)
    fourcc = open(col, 'rb').read(4)
    certo = v_dff == 0x1803FFFF and v_txd == 0x1803FFFF and fourcc == b'COL3'
    ok_geral &= certo
    print(f"{'OK  ' if certo else 'ERRO'} {nome}: {info['tris_final']} tris, {info['dimensoes_m']} m, "
          f"dff 0x{v_dff:08X}, txd 0x{v_txd:08X}, col {fourcc.decode()}")
    os.makedirs(DESTINO, exist_ok=True)
    for arq in (dff, txd):
        shutil.copy2(arq, DESTINO)
    os.makedirs(os.path.join(RAIZ, 'tools', 'out', 'col'), exist_ok=True)
    shutil.copy2(col, os.path.join(RAIZ, 'tools', 'out', 'col'))
    lado = o.get('foto_lado', 'mais')
    destino_foto = os.path.join(RAIZ, 'moonloader', 'recursos', 'fotos')
    os.makedirs(destino_foto, exist_ok=True)
    shutil.copy2(os.path.join(saida, f'foto_{lado}.png'), os.path.join(destino_foto, nome + '.png'))
    for render in ('render_tres_quartos.png', 'render_tras_maisY.png', 'foto_mais.png', 'foto_menos.png'):
        if os.path.exists(os.path.join(saida, render)):
            shutil.copy2(os.path.join(saida, render), os.path.join(RAIZ, 'tools', 'out', f'{nome}_{render}'))
subprocess.run([sys.executable, os.path.join(AQUI, 'empacotar_col.py')])
print('TUDO OK' if ok_geral else 'COM ERROS')
sys.exit(0 if ok_geral else 1)
