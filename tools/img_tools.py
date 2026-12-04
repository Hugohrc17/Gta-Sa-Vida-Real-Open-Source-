"""Leitura de arquivos IMG v2 (GTA SA) e IPLs binarios. Somente leitura."""
import math, struct

def listar_img(path):
    with open(path, 'rb') as f:
        assert f.read(4) == b'VER2', 'IMG nao e VER2'
        n, = struct.unpack('<I', f.read(4))
        out = []
        for _ in range(n):
            off, s1, s2, nome = struct.unpack('<IHH24s', f.read(32))
            out.append((nome.split(b'\0')[0].decode('latin1'), off * 2048, (s1 or s2) * 2048))
        return out

def ler_entrada(path, off, size):
    with open(path, 'rb') as f:
        f.seek(off); return f.read(size)

def inst_binarias(dados):
    """Retorna [(id, x, y, z, qx, qy, qz, qw, interior)] de um IPL binario."""
    if dados[:4] != b'bnry':
        return []
    n_inst, = struct.unpack_from('<I', dados, 4)
    off_inst, = struct.unpack_from('<I', dados, 0x1C)
    r = []
    for i in range(n_inst):
        x, y, z, qx, qy, qz, qw, mid, inter, lod = struct.unpack_from('<7fiii', dados, off_inst + i * 40)
        r.append((mid, x, y, z, qx, qy, qz, qw, inter))
    return r

def heading_de_quat(qx, qy, qz, qw):
    # IPL do SA guarda o quaternion conjugado; heading (graus, anti-horario) = -2*atan2(qz,qw)
    return (-2 * math.degrees(math.atan2(qz, qw))) % 360

def _chunks(d, off, end):
    while off + 12 <= end:
        t, s, v = struct.unpack_from('<III', d, off)
        yield t, off + 12, s, v
        off += 12 + s

def dff_geometrias(d):
    """Retorna lista de (vertices[(x,y,z)], triangulos[(a,b,c)]) de um DFF (parser minimo)."""
    geos = []
    def walk(off, end):
        for t, o, s, v in _chunks(d, off, end):
            if t in (0x10, 0x1A):            # Clump, GeometryList
                walk(o, o + s)
            elif t == 0x0F:                  # Geometry
                st_t, st_o, st_s, st_v = next(_chunks(d, o, o + s))
                flags, nuv, native, ntri, nvert, nmorph = struct.unpack_from('<HBBiii', d, st_o)
                p = st_o + 16
                ver = ((st_v >> 14) & 0x3FF00) + 0x30000 | ((st_v >> 16) & 0x3F) if st_v & 0xFFFF0000 else st_v << 8
                if ver < 0x34000: p += 12
                if flags & 8: p += nvert * 4
                nuv = nuv or (2 if flags & 0x80 else 1 if flags & 4 else 0)
                p += nuv * nvert * 8
                tris = []
                for i in range(ntri):
                    b, a, m, c = struct.unpack_from('<HHHH', d, p + i * 8); tris.append((a, b, c))
                p += ntri * 8
                p += 16  # bounding sphere
                hasv, hasn = struct.unpack_from('<II', d, p); p += 8
                verts = [struct.unpack_from('<3f', d, p + i * 12) for i in range(nvert)] if hasv else []
                geos.append((verts, tris))
    walk(0, len(d))
    return geos
