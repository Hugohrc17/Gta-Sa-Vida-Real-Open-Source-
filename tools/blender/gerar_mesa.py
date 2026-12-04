"""Gera a mesa lisa dr_mesa (ID 19904): tampo de madeira + 4 pernas, sem monitor embutido.
Uso: python tools/blender/gerar_mesa.py   -> escreve em modloader/DevRemoto Objetos e tools/out
"""
import json, os, shutil, struct, subprocess, sys, tempfile

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
sys.path.insert(0, os.path.join(RAIZ, 'tools'))
import txd_writer

BLENDER = r'D:\ferramentas\blender-4.2.23-windows-x64\blender.exe'
DESTINO = os.path.join(RAIZ, 'modloader', 'DevRemoto Objetos')
trab = tempfile.mkdtemp(prefix='dr_mesa_')

SCRIPT = r'''
import bpy, bmesh, os, sys, json, addon_utils
from mathutils import Vector
cfg = json.loads(sys.argv[sys.argv.index('--') + 1])
saida = cfg['saida']
bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable('DragonFF', default_set=True)
L, P, A, E = 1.40, 0.75, 0.80, 0.04     # largura, profundidade, altura total, espessura do tampo
PERNA = 0.05

def caixa(bm, cx, cy, cz, sx, sy, sz, mat):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r['verts']:
        v.co = Vector((v.co.x * sx + cx, v.co.y * sy + cy, v.co.z * sz + cz))
    for f in {f for v in r['verts'] for f in v.link_faces}:
        f.material_index = mat

malha = bpy.data.meshes.new('dr_mesa')
obj = bpy.data.objects.new('dr_mesa', malha)
bpy.context.scene.collection.objects.link(obj)
bm = bmesh.new()
caixa(bm, 0, 0, A - E / 2, L, P, E, 0)                                   # tampo
for sx in (-1, 1):
    for sy in (-1, 1):
        caixa(bm, sx * (L / 2 - PERNA), sy * (P / 2 - PERNA), (A - E) / 2, PERNA, PERNA, A - E, 1)
caixa(bm, 0, P / 2 - PERNA / 2, A - E - 0.12, L - 2 * PERNA, 0.02, 0.22, 1)   # painel de trás
bm.to_mesh(malha); bm.free()
for p in malha.polygons:
    p.use_smooth = False
# UV simples (projeção por caixa)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.cube_project(cube_size=1.0)
bpy.ops.object.mode_set(mode='OBJECT')

cores = [(0.52, 0.36, 0.22, 1), (0.14, 0.14, 0.16, 1)]
nomes = []
for i, cor in enumerate(cores):
    nome = f'dr_mesa_{i}'
    img = bpy.data.images.new(nome, 8, 8, alpha=True)
    img.pixels[:] = list(cor) * 64
    img.filepath_raw = os.path.join(saida, nome + '.png'); img.file_format = 'PNG'; img.save()
    mat = bpy.data.materials.new(nome); mat.use_nodes = True
    nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled')
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img; tex.label = nome
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color']); nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    malha.materials.append(mat); nomes.append(nome)

bpy.ops.export_dff.scene(filepath=os.path.join(saida, 'dr_mesa.dff'), only_selected=False, export_version='0x36003')

# colisão: cópia da própria malha (caixas), como objeto COL
col = obj.copy(); col.data = malha.copy(); col.name = 'dr_mesa_col'
col.data.materials.clear()
colecao = bpy.data.collections.new('dr_mesa'); bpy.context.scene.collection.children.link(colecao)
colecao.objects.link(col); bpy.context.scene.collection.objects.unlink(col) if col.name in bpy.context.scene.collection.objects else None
col.dff.type = 'COL'; colecao.dff.type = 'CMN'
bpy.data.objects.remove(obj, do_unlink=True)
bpy.ops.object.select_all(action='DESELECT'); col.select_set(True)
bpy.ops.export_col.scene(filepath=os.path.join(saida, 'dr_mesa.col'), only_selected=True, export_version='3')

# render de conferência (recria a malha visível)
bpy.data.objects.remove(col, do_unlink=True)
m2 = bpy.data.meshes.new('v'); o2 = bpy.data.objects.new('v', m2); bpy.context.scene.collection.objects.link(o2)
bm = bmesh.new()
caixa(bm, 0, 0, A - E / 2, L, P, E, 0)
for sx in (-1, 1):
    for sy in (-1, 1):
        caixa(bm, sx * (L / 2 - PERNA), sy * (P / 2 - PERNA), (A - E) / 2, PERNA, PERNA, A - E, 1)
bm.to_mesh(m2); bm.free()
for i, cor in enumerate(cores):
    mat = bpy.data.materials.new(f'c{i}'); mat.diffuse_color = cor; m2.materials.append(mat)
bpy.ops.object.select_all(action='DESELECT')
for p in m2.polygons: p.material_index = 0 if p.center.z > A - E - 0.01 else 1
cena = bpy.context.scene
cena.render.engine = 'BLENDER_WORKBENCH'; cena.display.shading.color_type = 'MATERIAL'
cena.render.resolution_x, cena.render.resolution_y = 256, 256
cena.world = bpy.data.worlds.new('f'); cena.world.color = (0.94, 0.95, 0.97)
cam_d = bpy.data.cameras.new('c'); cam_d.type = 'ORTHO'; cam_d.ortho_scale = 2.1
cam = bpy.data.objects.new('c', cam_d); cena.collection.objects.link(cam); cena.camera = cam
cam.location = Vector((1.8, -1.8, 1.6)); cam.rotation_euler = (Vector((0, 0, 0.4)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
cena.render.filepath = os.path.join(saida, 'render.png'); bpy.ops.render.render(write_still=True)
json.dump({'texturas': nomes}, open(os.path.join(saida, 'info.json'), 'w'))
print('MESA_OK')
'''

arq = os.path.join(trab, 'm.py')
open(arq, 'w', encoding='utf-8').write(SCRIPT)
r = subprocess.run([BLENDER, '-b', '--factory-startup', '--python', arq, '--', json.dumps({'saida': trab.replace('\\', '/')})],
                   capture_output=True, text=True, encoding='utf-8', errors='replace')
if 'MESA_OK' not in r.stdout:
    print(r.stdout[-1500:], r.stderr[-1500:])
    sys.exit(1)
info = json.load(open(os.path.join(trab, 'info.json')))
txd = os.path.join(trab, 'dr_mesa.txd')
txd_writer.gerar(txd, [(t, os.path.join(trab, t + '.png')) for t in info['texturas']])
os.makedirs(DESTINO, exist_ok=True)
for n in ('dr_mesa.dff', 'dr_mesa.txd'):
    shutil.copy2(os.path.join(trab, n), DESTINO)
os.makedirs(os.path.join(RAIZ, 'tools', 'out', 'col'), exist_ok=True)
shutil.copy2(os.path.join(trab, 'dr_mesa.col'), os.path.join(RAIZ, 'tools', 'out', 'col'))
subprocess.run([sys.executable, os.path.join(AQUI, 'empacotar_col.py')])
os.makedirs(os.path.join(RAIZ, 'tools', 'out'), exist_ok=True)
shutil.copy2(os.path.join(trab, 'render.png'), os.path.join(RAIZ, 'tools', 'out', 'dr_mesa_render.png'))
os.makedirs(os.path.join(RAIZ, 'moonloader', 'recursos', 'fotos'), exist_ok=True)
shutil.copy2(os.path.join(trab, 'render.png'), os.path.join(RAIZ, 'moonloader', 'recursos', 'fotos', 'dr_mesa.png'))
for n in ('dr_mesa.dff', 'dr_mesa.txd'):
    print(n, hex(struct.unpack_from('<III', open(os.path.join(DESTINO, n), 'rb').read(12))[2]))
