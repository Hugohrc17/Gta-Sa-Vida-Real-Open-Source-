"""Reduz os polígonos e as texturas de um carro (DFF + TXD) mantendo a hierarquia (portas, rodas, dummies).
Roda no Blender sem janela:
  blender.exe -b --factory-startup --python tools/blender/otimizar_carro.py -- '<json>'
JSON: { "dff", "txd", "saida", "nome", "alvo_tris", "tex_max", "min_tris_peca" }
Saída: <saida>/<nome>.dff, <saida>/<nome>_png/<textura>.png (o .txd é montado depois pelo tools/txd_writer.py).
"""
import bpy, addon_utils, sys, os, json

cfg = json.loads(sys.argv[sys.argv.index('--') + 1])
saida = cfg['saida']
os.makedirs(saida, exist_ok=True)
png = os.path.join(saida, cfg['nome'] + '_png')
os.makedirs(png, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable('DragonFF', default_set=True)
bpy.ops.import_scene.dff(filepath=cfg['dff'])
imgs_antes = set(i.name for i in bpy.data.images)
bpy.ops.import_scene.txd(filepath=cfg['txd'])

# ---------------- peças reais (sem as colisões que o importador cria) ----------------
for o in list(bpy.data.objects):
    if '_col.' in o.name or '.ColSphere' in o.name or '.ColBox' in o.name or '.ColMesh' in o.name:
        bpy.data.objects.remove(o, do_unlink=True)
malhas = [o for o in bpy.data.objects if o.type == 'MESH']


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


total = sum(tris(o) for o in malhas)
alvo = cfg['alvo_tris']
razao = min(1.0, alvo / total)
print('ANTES', total, 'triangulos em', len(malhas), 'peças; razão', round(razao, 4))

minimo = cfg.get('min_tris_peca', 400)
for o in malhas:
    n = tris(o)
    if n <= minimo:
        continue
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    # funde vértices quase iguais antes (costuras), com distância proporcional ao tamanho
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=max(o.dimensions) * 1e-5)
    bpy.ops.object.mode_set(mode='OBJECT')
    r = max(minimo / max(1, tris(o)), razao)
    mod = o.modifiers.new('red', 'DECIMATE')
    mod.ratio = min(1.0, r)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    o.select_set(False)

depois = sum(tris(o) for o in malhas)
print('DEPOIS', depois, 'triangulos')

# ---------------- texturas: reduz e mantém o NOME original da textura ----------------
def p2(v):
    p = 1
    while p * 2 <= v:
        p *= 2
    return p


txd_imgs = {}
for im in bpy.data.images:
    partes = im.name.split('/')
    if len(partes) >= 3 and partes[0].lower().endswith('.txd'):
        txd_imgs[partes[1].lower()] = (partes[1], im)

vistos = {}
for chave, (nome, im) in txd_imgs.items():                 # TODAS as texturas do TXD original, reduzidas
    w, h = im.size
    if w == 0 or h == 0:
        print('SEM_PIXELS', nome)
        continue
    nw, nh = p2(min(w, cfg['tex_max'])), p2(min(h, cfg['tex_max']))
    copia = im.copy()
    copia.scale(nw, nh)
    copia.filepath_raw = os.path.join(png, nome + '.png')
    copia.file_format = 'PNG'
    copia.save()
    vistos[nome] = (w, h, nw, nh)

faltando = set()
for o in malhas:                                           # materiais passam a apontar para a imagem do TXD, com o nome exato dela
    for mat in o.data.materials:
        if mat is None or not mat.use_nodes:
            continue
        for no in mat.node_tree.nodes:
            if no.type != 'TEX_IMAGE' or no.image is None:
                continue
            bruto = no.image.name
            partes = bruto.split('/')
            nome = partes[1] if len(partes) >= 3 else os.path.splitext(bruto)[0]
            achou = txd_imgs.get(nome.lower())
            if achou:
                no.image = achou[1]
                no.label = achou[0]
            else:
                no.label = nome
                faltando.add(nome)
print('TEXTURAS', json.dumps(vistos))
print('SEM_TEXTURA_NO_TXD', sorted(faltando))

# ---------------- exporta ----------------
for o in bpy.data.objects:
    o.select_set(False)
bpy.ops.export_dff.scene(filepath=os.path.join(saida, cfg['nome'] + '.dff'), only_selected=False, export_version='0x36003')
json.dump({'antes': total, 'depois': depois, 'texturas': vistos}, open(os.path.join(saida, 'info.json'), 'w'))
print('OTIMIZADO_OK')
