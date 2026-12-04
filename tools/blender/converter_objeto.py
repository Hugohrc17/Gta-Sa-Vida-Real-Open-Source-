"""Converte um modelo glTF/FBX em objeto do GTA SA (.dff + .col + texturas PNG para o .txd) e gera renders.
Roda no Blender sem janela:
  blender.exe -b --factory-startup --python tools/blender/converter_objeto.py -- '<json>'
JSON: { "entrada", "saida", "nome", "largura" (m), "max_tris", "tex" (px), "rot": [x, y, z] graus,
        "emissivo": bool (soma a textura emissiva na base, ex.: tela acesa), "eixo_largura": "x" }
"""
import bpy, sys, os, json, math, addon_utils
from mathutils import Vector

cfg = json.loads(sys.argv[sys.argv.index('--') + 1])
os.makedirs(cfg['saida'], exist_ok=True)
NOME = cfg['nome']
info = {'nome': NOME}

bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable('DragonFF', default_set=True)

# ---------------- importar ----------------
ext = os.path.splitext(cfg['entrada'])[1].lower()
if ext in ('.gltf', '.glb'):
    bpy.ops.import_scene.gltf(filepath=cfg['entrada'])
else:
    bpy.ops.import_scene.fbx(filepath=cfg['entrada'])

malhas = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in malhas:
    o.select_set(True)
bpy.context.view_layer.objects.active = malhas[0]
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if len(malhas) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
for o in list(bpy.context.scene.objects):
    if o != obj:
        bpy.data.objects.remove(o, do_unlink=True)
obj.name = NOME
obj.data.name = NOME


def contar_tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


info['tris_original'] = contar_tris(obj)

# ---------------- reduzir polígonos ----------------
# funde vértices duplicados (costuras entre peças) antes, senão a simplificação rende pouco
# só quando precisa reduzir, e com distância proporcional ao tamanho do modelo (escalas variam entre arquivos)
if info['tris_original'] > cfg['max_tris']:
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=max(obj.dimensions) * 1e-4)
    bpy.ops.object.mode_set(mode='OBJECT')
info['vertices_apos_fusao'] = len(obj.data.vertices)
if info['tris_original'] > cfg['max_tris']:
    mod = obj.modifiers.new('reduzir', 'DECIMATE')
    mod.ratio = cfg['max_tris'] / info['tris_original']
    bpy.ops.object.modifier_apply(modifier=mod.name)
info['tris_final'] = contar_tris(obj)
info['vertices_final'] = len(obj.data.vertices)
print('REDUCAO', json.dumps(info))

# ---------------- orientar, escalar e apoiar no chão ----------------
rx, ry, rz = [math.radians(a) for a in cfg.get('rot', [0, 0, 0])]
obj.rotation_mode = 'XYZ'   # o importador de glTF usa quaternion; Euler seria ignorado
obj.rotation_euler = (rx, ry, rz)
bpy.ops.object.transform_apply(rotation=True)
dims = obj.dimensions
largura_atual = dims.x if cfg.get('eixo_largura', 'x') == 'x' else dims.y
esc = cfg['largura'] / largura_atual
obj.scale = (esc, esc, esc)
bpy.ops.object.transform_apply(scale=True)
cantos = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
mn = Vector((min(c.x for c in cantos), min(c.y for c in cantos), min(c.z for c in cantos)))
mx = Vector((max(c.x for c in cantos), max(c.y for c in cantos), max(c.z for c in cantos)))
centro = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
obj.data.transform(__import__('mathutils').Matrix.Translation(-centro))
obj.location = (0, 0, 0)
info['dimensoes_m'] = [round(v, 3) for v in obj.dimensions]

# ---------------- texturas: uma por material, potência de 2 ----------------
TEX = cfg['tex']


def imagem_ligada(no, entrada):
    """Segue a cadeia de nós ligada à entrada até achar uma textura de imagem (pode passar por Mix etc.)."""
    if entrada not in no.inputs or not no.inputs[entrada].is_linked:
        return None
    pilha, vistos = [no.inputs[entrada].links[0].from_node], set()
    while pilha:
        n = pilha.pop(0)
        if n.name in vistos:
            continue
        vistos.add(n.name)
        if n.type == 'TEX_IMAGE' and n.image is not None:
            return n.image
        for inp in n.inputs:
            for lk in inp.links:
                pilha.append(lk.from_node)
    return None


texturas = []
for i, slot in enumerate(obj.material_slots):
    mat = slot.material
    if mat is None:
        continue
    nome_tex = f'{NOME}_{i}'[:31]
    principled = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None) if mat.use_nodes else None
    base_img = imagem_ligada(principled, 'Base Color') if principled else None
    if base_img is None and mat.use_nodes:
        # materiais "unlit" (KHR_materials_unlit) e afins não têm Principled: usa a primeira imagem do material
        base_img = next((n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image is not None), None)
    emi_img = imagem_ligada(principled, 'Emission Color') if principled else None
    lado = TEX if base_img is not None else 8   # cor lisa: textura 8x8 basta
    nova = bpy.data.images.new(nome_tex, lado, lado, alpha=True)
    if base_img is not None:
        copia = base_img.copy()
        copia.scale(TEX, TEX)
        px = list(copia.pixels[:])
        if cfg.get('emissivo') and emi_img is not None:
            ce = emi_img.copy()
            ce.scale(TEX, TEX)
            pe = ce.pixels[:]
            for k in range(0, len(px), 4):
                for j in range(3):
                    px[k + j] = min(1.0, px[k + j] + pe[k + j])
        nova.pixels[:] = px
    else:
        cor = principled.inputs['Base Color'].default_value if principled else (0.6, 0.6, 0.6, 1)
        nova.pixels[:] = [cor[0], cor[1], cor[2], 1.0] * (lado * lado)
    caminho = os.path.join(cfg['saida'], nome_tex + '.png')
    nova.filepath_raw = caminho
    nova.file_format = 'PNG'
    nova.save()
    texturas.append(nome_tex)
    # material simples: só a textura base (o GTA não usa os outros mapas)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    saida_no = nt.nodes.new('ShaderNodeOutputMaterial')
    bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled')
    tex_no = nt.nodes.new('ShaderNodeTexImage')
    tex_no.image = nova
    tex_no.label = nome_tex
    nt.links.new(tex_no.outputs['Color'], bsdf.inputs['Base Color'])
    nt.links.new(bsdf.outputs['BSDF'], saida_no.inputs['Surface'])
info['texturas'] = texturas

# ---------------- exportar DFF ----------------
bpy.ops.export_dff.scene(filepath=os.path.join(cfg['saida'], NOME + '.dff'), only_selected=False,
                         export_version='0x36003')   # GTA SA (RW 3.6); o padrão do DragonFF é GTA III

# ---------------- colisão (caixa do tamanho do objeto) ----------------
d = obj.dimensions
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, d.z / 2))
col = bpy.context.active_object
col.scale = (d.x, d.y, d.z)
bpy.ops.object.transform_apply(scale=True)
col.dff.type = 'COL'
colecao = bpy.data.collections.new(NOME)
bpy.context.scene.collection.children.link(colecao)
for c in list(col.users_collection):
    c.objects.unlink(col)
colecao.objects.link(col)
colecao.dff.type = 'CMN'
bpy.ops.object.select_all(action='DESELECT')
col.select_set(True)
bpy.ops.export_col.scene(filepath=os.path.join(cfg['saida'], NOME + '.col'), only_selected=True,
                         export_version='3')         # COL3 (GTA SA PC)
bpy.data.objects.remove(col, do_unlink=True)

# ---------------- renders para conferência ----------------
cena = bpy.context.scene
cena.render.engine = 'BLENDER_WORKBENCH'
cena.display.shading.light = 'STUDIO'
cena.display.shading.color_type = 'TEXTURE'
cena.render.resolution_x, cena.render.resolution_y = 480, 360
cena.render.film_transparent = False
cena.world = bpy.data.worlds.new('fundo')
cam_data = bpy.data.cameras.new('cam')
cam_data.type = 'ORTHO'
cam_data.ortho_scale = max(d.x, d.y, d.z) * 1.6
cam = bpy.data.objects.new('cam', cam_data)
cena.collection.objects.link(cam)
cena.camera = cam
alvo = Vector((0, 0, d.z / 2))
vistas = {'frente_menosY': Vector((0, -2, 0.0)), 'tras_maisY': Vector((0, 2, 0.0)), 'lado_maisX': Vector((2, 0, 0.0)),
          'topo': Vector((0, -0.001, 2)), 'tres_quartos': Vector((1.4, -1.4, 1.0))}
for nome_v, direcao in vistas.items():
    cam.location = alvo + direcao
    cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cena.render.filepath = os.path.join(cfg['saida'], f'render_{nome_v}.png')
    bpy.ops.render.render(write_still=True)

# foto de vitrine: fundo claro, quadrada, vista 3/4 de um dos lados (cfg 'foto_lado': '+' ou '-' em Y)
cena.world.color = (0.94, 0.95, 0.97)
cena.render.resolution_x = cena.render.resolution_y = 256
cam_data.ortho_scale = max(d.x, d.y, d.z) * 1.45
for lado, sinal in (('mais', 1), ('menos', -1)):
    cam.location = alvo + Vector((1.5, sinal * 1.5, 1.2))
    cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cena.render.filepath = os.path.join(cfg['saida'], f'foto_{lado}.png')
    bpy.ops.render.render(write_still=True)

with open(os.path.join(cfg['saida'], 'info.json'), 'w') as f:
    json.dump(info, f, indent=2)
print('CONVERSAO_OK', json.dumps(info))
