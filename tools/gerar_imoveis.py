"""Gera lib/devremoto/imoveis_catalogo.lua a partir das entradas/saídas (enex) das casas nativas do jogo.
Uso: python -I tools/extrair_enex.py <data/maps> <enex.json>   e depois   python -I tools/gerar_imoveis.py <enex.json> <saida.lua>
"""
import json, sys, math

dados = json.load(open(sys.argv[1]))

# Interiores: nome -> (rótulo, quartos, área m², tipo)
INT = {
    'SVCUNT':  ('Casa de campo', 1, 38, 'casa'),
    'SVLAMD':  ('Casa térrea', 2, 62, 'casa'),
    'SVLASM':  ('Apartamento compacto', 1, 34, 'apto'),
    'SVSFSM':  ('Casa pequena', 2, 55, 'casa'),
    'SVSFMD':  ('Casa média', 2, 70, 'casa'),
    'SVSFBG':  ('Casa grande', 3, 110, 'casa'),
    'SVHOT1':  ('Suíte de hotel', 1, 45, 'apto'),
    'SVVGHO1': ('Casa de bairro', 2, 75, 'casa'),
    'SVVGHO2': ('Casa de bairro', 2, 80, 'casa'),
    'SVVGMD':  ('Casa média', 2, 70, 'casa'),
    'BURHOUS': ('Casa com quintal', 2, 60, 'casa'),
    'LAHS2A':  ('Casa geminada', 2, 60, 'casa'),
    'LAHS1B':  ('Casa geminada', 2, 58, 'casa'),
    'SFHSS1':  ('Casa de vila', 2, 55, 'casa'),
    'SFHSS2':  ('Casa de vila', 2, 62, 'casa'),
    'SFHSB1':  ('Mansão', 4, 170, 'mansao'),
    'SFHSB3':  ('Sobrado de alto padrão', 3, 140, 'casa'),
    'SFHSM1':  ('Casa de médio porte', 3, 120, 'casa'),
    'SFHSM2':  ('Casa de médio porte', 3, 125, 'casa'),
}

# Bairros: (nome, cidade, x, y)
BAIRROS = [
    ('Mulholland', 'Los Santos', 1330, -640), ('Ganton', 'Los Santos', 2500, -1700), ('Idlewood', 'Los Santos', 1950, -1800),
    ('Jefferson', 'Los Santos', 2150, -1250), ('East Beach', 'Los Santos', 2800, -1800), ('Playa del Seville', 'Los Santos', 2750, -2000),
    ('El Corona', 'Los Santos', 1800, -2100), ('Market', 'Los Santos', 1000, -1500), ('Santa Maria Beach', 'Los Santos', 300, -1900),
    ('Los Flores', 'Los Santos', 2700, -1200),
    ('Ocean Flats', 'San Fierro', -2700, -150), ('Garcia', 'San Fierro', -2300, -130), ('Easter Basin', 'San Fierro', -1650, 150),
    ('Hashbury', 'San Fierro', -2550, 600), ('Paradiso', 'San Fierro', -2650, 850), ('Juniper Hollow', 'San Fierro', -2200, 1050),
    ('Downtown', 'San Fierro', -1850, 850), ('Doherty', 'San Fierro', -2050, -200), ('Calton Heights', 'San Fierro', -2000, 850),
    ('Queens', 'San Fierro', -2200, 700), ('Chinatown', 'San Fierro', -2150, 750), ('Hospital', 'San Fierro', -2350, 550),
    ('Cidade Alta', 'San Fierro', -1800, 1200), ('Jardins', 'San Fierro', -2250, 1220),
    ('Come-A-Lot', 'Las Venturas', 2200, 1200), ('Redsands East', 'Las Venturas', 2000, 1850), ('Rockshore', 'Las Venturas', 2350, 2150),
    ('Prickle Pine', 'Las Venturas', 1280, 2500), ('Redsands West', 'Las Venturas', 1400, 1900), ('Whitewood Estates', 'Las Venturas', 950, 2000),
    ('Spinybed', 'Las Venturas', 2800, 2000), ('Roca Escalante', 'Las Venturas', 2450, 700), ('Pilgrim', 'Las Venturas', 1950, 1600),
    ('Dillimore', 'Red County', 795, -507), ('Blueberry', 'Red County', 207, -113), ('Palomino Creek', 'Red County', 2237, 168),
    ('Angel Pine', 'Flint County', -2076, -2313), ('Whetstone', 'Whetstone', -1439, -1545), ('Las Barrancas', 'Tierra Robada', -1051, 1550),
    ('Fort Carson', 'Bone County', -369, 1169), ('El Quebrados', 'Tierra Robada', -1533, 2657), ('Bayside', 'Tierra Robada', -2636, 2352),
    ('Verdant Meadows', 'Bone County', 422, 2537),
]

def bairro(x, y):
    return min(BAIRROS, key=lambda b: (b[2] - x) ** 2 + (b[3] - y) ** 2)

M2 = {'Los Santos': 6500, 'San Fierro': 9500, 'Las Venturas': 5200}

def lua(s): return '"' + s.replace('"', '\\"') + '"'
def ang(v): return ((v + 180) % 360) - 180
def n(v): return ('%.3f' % v).rstrip('0').rstrip('.')

vistos = set()
itens = []
for d in dados:
    nome = d['nome']
    if nome not in INT: continue
    if abs(d['ex'] - 794.884) < 3 and abs(d['ey'] + 506.702) < 3: continue   # a casa de Dillimore (onde o jogador mora) fica de fora
    chave = (round(d['ex']), round(d['ey']))
    if chave in vistos: continue
    vistos.add(chave)
    rot, q, area, tipo = INT[nome]
    b = bairro(d['ex'], d['ey'])
    m2 = M2.get(b[1], 3200)
    preco = int(round(area * m2 / 5000.0)) * 5000
    d['sa'] = ang(d['sa']); d['ia'] = ang(d['ia'])
    itens.append((b[1], d['ex'], d, rot, q, area, tipo, b, preco))

itens.sort(key=lambda t: (t[0], t[1]))
out = ['-- GERADO por tools/gerar_imoveis.py a partir dos enex nativos do jogo. Não edite à mão.',
       '-- Cada imóvel: porta (ex,ey,ez,ea), saída (sx,sy,sz,sa = onde o jogador aparece ao sair), interior (int) e chegada (ix,iy,iz,ia),',
       '-- porta interna (px,py,pz). "nativo" = nome do enex nativo que é desligado quando o imóvel não é do jogador.',
       'return {']
for i, (cid, _, d, rot, q, area, tipo, b, preco) in enumerate(itens, 1):
    nomeCasa = '%s em %s' % (rot, b[0])
    out.append('  { id = %s, nome = %s, rotulo = %s, bairro = %s, cidade = %s, tipo = %s, quartos = %d, area = %d, preco = %d, nativo = %s, interior = %d,'
               % (lua('im%02d' % i), lua(nomeCasa), lua(rot), lua(b[0]), lua(b[1]), lua(tipo), q, area, preco, lua(d['nome']), d['int']))
    out.append('    ex = %s, ey = %s, ez = %s, ea = %s, sx = %s, sy = %s, sz = %s, sa = %s,'
               % tuple(n(d[k]) for k in ('ex', 'ey', 'ez', 'ea', 'sx', 'sy', 'sz', 'sa')))
    out.append('    ix = %s, iy = %s, iz = %s, ia = %s, px = %s, py = %s, pz = %s },'
               % tuple(n(d[k]) for k in ('ix', 'iy', 'iz', 'ia', 'px', 'py', 'pz')))
# Imóveis de mods (ids fixos no fim, para os ids dos nativos não mudarem). Interior 0: o mod coloca o apartamento no mundo, no alto do prédio.
EXTRAS = [
    dict(id='im66', nome='Cobertura de luxo no Eclipse Towers', rotulo='Cobertura de luxo', bairro='Vinewood', cidade='Los Santos', tipo='mansao',
         quartos=3, area=220, preco=3500000, nativo='ECLIPSE', interior=0,
         ex=1104.842, ey=-920.454, ez=42.964, ea=0, sx=1104.842, sy=-920.454, sz=42.964, sa=0,
         ix=1099.161, iy=-906.253, iz=132.501, ia=180, px=1099.683, py=-896.79, pz=133.103),
]
for e in EXTRAS:
    out.append('  { id = %s, nome = %s, rotulo = %s, bairro = %s, cidade = %s, tipo = %s, quartos = %d, area = %d, preco = %d, nativo = %s, interior = %d,'
               % (lua(e['id']), lua(e['nome']), lua(e['rotulo']), lua(e['bairro']), lua(e['cidade']), lua(e['tipo']), e['quartos'], e['area'], e['preco'], lua(e['nativo']), e['interior']))
    out.append('    ex = %s, ey = %s, ez = %s, ea = %s, sx = %s, sy = %s, sz = %s, sa = %s,' % tuple(n(e[k]) for k in ('ex', 'ey', 'ez', 'ea', 'sx', 'sy', 'sz', 'sa')))
    out.append('    ix = %s, iy = %s, iz = %s, ia = %s, px = %s, py = %s, pz = %s, mod = true },' % tuple(n(e[k]) for k in ('ix', 'iy', 'iz', 'ia', 'px', 'py', 'pz')))
out.append('}')
open(sys.argv[2], 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print(len(itens), 'imóveis')
