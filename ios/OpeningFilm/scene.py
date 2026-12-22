"""K12 Stack opening, in Blender (bpy). 5 seconds, 30 fps, portrait 9:16.
Usage: python3 scene.py --out DIR [--frames 0,40,149 | --range a b] [--scale 25] [--samples 32] [--save file.blend]

The story: seventeen separate glass blocks (the 17 live stacks) lock into one stack, light runs out through the
district's own ground, and students, kindergarten to graduate, stand on top of the systems. Then the name.
"""
import argparse, json, math, os, random, re, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, Quaternion

ap = argparse.ArgumentParser()
ap.add_argument('--out', default='frames'); ap.add_argument('--frames'); ap.add_argument('--range', nargs=2, type=int)
ap.add_argument('--scale', type=int, default=100); ap.add_argument('--samples', type=int, default=48)
ap.add_argument('--fast', default=''); ap.add_argument('--border', nargs=4, type=float); ap.add_argument('--save'); ap.add_argument('--step', type=int, default=1)
A = ap.parse_args()
FPS, N = 30, 150
random.seed(12)
HERE = os.path.dirname(os.path.abspath(__file__))

# ---------- helpers ----------
def clamp(x, a=0., b=1.): return max(a, min(b, x))
def prog(t, a, b): return clamp((t - a) / (b - a))
def ease(x): return x * x * (3 - 2 * x)
def out3(x): return 1 - (1 - x) ** 3
def out5(x): return 1 - (1 - x) ** 5
def inout(x): return x**3 * (x * (6 * x - 15) + 10)
def back(x, c=1.3): return 0. if x <= 0 else 1. if x >= 1 else 1 + (c + 1) * (x - 1)**3 + c * (x - 1)**2
def pulse(t, at, rise, fall): return ease(prog(t, at - rise, at)) * (1 - ease(prog(t, at, at + fall)))
def srgb(h):
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1.,)
NAVY, BLUE, SKY, ICE, GOLD = map(srgb, ('141A2B', '0066CC', '38B6FF', 'BFE4FF', 'FFC24F'))

bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene; COL = S.collection
def link(name, data, parent=None):
    o = bpy.data.objects.new(name, data); COL.objects.link(o)
    if parent: o.parent = parent
    return o

def mat(name, base=(.8, .8, .8, 1), rough=.3, metal=0., trans=0., emit=None, strength=0., coat=0., ior=1.45, alpha=1.):
    m = bpy.data.materials.new(name)
    try: m.use_nodes = True
    except Exception: pass
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    I = b.inputs
    I['Base Color'].default_value = base; I['Roughness'].default_value = rough; I['Metallic'].default_value = metal
    I['Transmission Weight'].default_value = trans; I['IOR'].default_value = ior; I['Coat Weight'].default_value = coat
    I['Coat Roughness'].default_value = .05; I['Alpha'].default_value = alpha
    I['Emission Color'].default_value = emit or base; I['Emission Strength'].default_value = strength
    return m
def glow(m): return next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs['Emission Strength']

# ---------- the stack: 17 blocks in three panes ----------
root = link('Stack', None)
H = .20                       # pane thickness
LEVEL = [.34, .86, 1.38]      # pane centers, bottom to top
s = .36
LAYOUT = [
    [(-1 + 2*i/3, -1 + 2*(i+1)/3, -1 + j, j) for i in range(3) for j in range(2)],
    [(-1 + i, i, -1 + 2*j/3, -1 + 2*(j+1)/3) for i in range(2) for j in range(3)],
    [(-1, s, s, 1), (s, 1, -s, 1), (-s, 1, -1, -s), (-1, -s, -1, s), (-s, s, -s, s)],
]
FACE = [srgb('1C3F86'), srgb('0A78E6'), srgb('7CCBFF')]
RIM = [srgb('2F7BFF'), srgb('2FA0FF'), srgb('BFE8FF')]
faceM = [mat(f'Glass {i}', FACE[i], rough=.16, trans=.72, coat=1., ior=1.35, emit=FACE[i], strength=.05) for i in range(3)]
rimM = [mat(f'Edge {i}', RIM[i], rough=.2, emit=RIM[i], strength=1.) for i in range(3)]

def tile_outline(x0, x1, y0, y1, gap=.014, R=.30, r=.035, seg=8):
    pts = []
    for (cx, cy, sx, sy) in ((x1, y1, 1, 1), (x0, y1, -1, 1), (x0, y0, -1, -1), (x1, y0, 1, -1)):
        outer = abs(abs(cx) - 1) < 1e-6 and abs(abs(cy) - 1) < 1e-6
        rad = R if outer else r
        px, py = cx - sx * gap, cy - sy * gap
        ox, oy = px - sx * rad, py - sy * rad
        a0 = {(1, 1): 0, (-1, 1): 90, (-1, -1): 180, (1, -1): 270}[(sx, sy)]
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((ox + rad * math.cos(a), oy + rad * math.sin(a)))
    return pts

def tile_mesh(name, rect, layer):
    cx, cy = (rect[0] + rect[1]) / 2, (rect[2] + rect[3]) / 2
    bm = bmesh.new()
    pts = tile_outline(*rect)
    lo = [bm.verts.new((x - cx, y - cy, -H/2)) for x, y in pts]
    hi = [bm.verts.new((x - cx, y - cy, H/2)) for x, y in pts]
    bm.faces.new(hi); bm.faces.new(lo[::-1])
    n = len(pts)
    for i in range(n): bm.faces.new((lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]))
    bm.normal_update()
    edges = [e for e in bm.edges if (e.verts[0].co.z == e.verts[1].co.z)]
    res = bmesh.ops.bevel(bm, geom=edges, offset=.016, segments=2, affect='EDGES', profile=.5, material=1)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(faceM[layer]); me.materials.append(rimM[layer])
    for p in me.polygons: p.use_smooth = p.material_index == 1 or abs(p.normal.z) < .5
    return me, Vector((cx, cy, LEVEL[layer]))

tiles = []
order = 0
for L, rects in enumerate(LAYOUT):
    ids = list(range(len(rects))); random.shuffle(ids)
    for k, i in enumerate(ids):
        me, home = tile_mesh(f'Block {L}-{i}', rects[i], L)
        o = link(me.name, me, root); o.rotation_mode = 'QUATERNION'
        ang = order * 2.39996 + random.uniform(-.2, .2)
        rad = random.uniform(2.0, 4.3)
        start = Vector((rad * math.cos(ang), rad * math.sin(ang), random.uniform(.6, 4.6)))
        spin = Quaternion(Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-.4, .4))).normalized(), random.uniform(1.4, 3.0))
        t0 = .22 + L * .27 + k * .045
        tiles.append((o, home, start, spin, t0, t0 + .92, L))
        order += 1
LOCK = [max(x[5] for x in tiles if x[6] == L) - .12 for L in range(3)]   # when each pane closes

# Circuit lines etched on the top pane, as on today's opening
def poly_curve(name, pts, r, material, parent=None, cyclic=False):
    c = bpy.data.curves.new(name, 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 1
    c.bevel_factor_mapping_end = 'SPLINE'
    sp = c.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts): p.co = (*q, 1)
    sp.use_cyclic_u = cyclic
    c.materials.append(material)
    return link(name, c, parent)
def ring(cx, cy, z, r, n=20): return [(cx + r*math.cos(2*math.pi*i/n), cy + r*math.sin(2*math.pi*i/n), z) for i in range(n)]

etchM = mat('Etched light', ICE, emit=ICE, strength=0.)
zt = LEVEL[2] + H/2 + .002
ETCH = [[(-.86, .62), (-.45, .62), (-.12, .84)], [(.62, .86), (.62, .42), (.84, .2)], [(.86, -.62), (.42, -.62), (.14, -.84)], [(-.62, -.86), (-.62, -.44), (-.84, -.22)]]
etch = []
for i, line in enumerate(ETCH):
    etch.append(poly_curve(f'Etch {i}', [(x, y, zt) for x, y in line], .0085, etchM, root))
    etch.append(poly_curve(f'Etch end {i}', ring(*line[-1], zt, .034), .0085, etchM, root, True))
    etch.append(poly_curve(f'Etch start {i}', ring(*line[0], zt, .034), .0085, etchM, root, True))

# The light of the shared core, up through every pane
coreM = mat('Core light', ICE, emit=srgb('9AD8FF'), strength=0.)
bpy.ops.mesh.primitive_cylinder_add(radius=.045, depth=1, vertices=24)
core = bpy.context.object; core.name = 'Core'; core.data.materials.append(coreM); core.parent = root

# ---------- students, kindergarten to graduate ----------
stuRoot = link('Students', None, root)
WARM = srgb('FFC46B')
def lathe(name, prof, material, parent, n=36):
    bm = bmesh.new(); rings = []
    for r, z in prof: rings.append([bm.verts.new((r*math.cos(2*math.pi*k/n), r*math.sin(2*math.pi*k/n), z)) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k+1) % n], b[(k+1) % n], b[k]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(material); return link(name, me, parent)
students = []
stuM = mat('Student', srgb('FFF0CF'), rough=.22, trans=.25, ior=1.3, coat=1., emit=srgb('FFC04A'), strength=0.)
_n = stuM.node_tree.nodes; _l = stuM.node_tree.links; _b = next(x for x in _n if x.type == 'BSDF_PRINCIPLED')
_lw = _n.new('ShaderNodeLayerWeight'); _lw.inputs['Blend'].default_value = .45; _mx = _n.new('ShaderNodeMix'); _mx.data_type = 'RGBA'
_ci = [i for i in _mx.inputs if i.type == 'RGBA']; _ci[0].default_value = srgb('FFF1CC'); _ci[1].default_value = srgb('FFA928')
_l.new(_lw.outputs['Facing'], _mx.inputs['Factor']); _l.new(next(x for x in _mx.outputs if x.type == 'RGBA'), _b.inputs['Emission Color'])
capM = mat('Cap', srgb('FFF3DC'), rough=.3, coat=.6, emit=srgb('FFC070'), strength=0.)
HEIGHTS = [.42, .53, .65, .78, .92]
# A gentle arc across the top, in the camera's view (the stack stands turned 45 degrees)
for i, h in enumerate(HEIGHTS):
    e = link(f'Student {i}', None, stuRoot)
    u = (i - 2) * .325; v = .10 - .10 * abs(i - 2)
    a = math.radians(-45); e.location = (u*math.cos(a) - v*math.sin(a), u*math.sin(a) + v*math.cos(a), LEVEL[2] + H/2 + .002)
    w = .062 + .090 * h; hr = .066 + .044 * h      # shoulders, head radius
    top = h - 2 * hr - .022
    prof = [(w*.78, 0), (w*.82, .012)]
    prof += [(w*(.82 + .18*ease(k/6)), .01 + (top*.72)*k/6) for k in range(1, 7)]
    zc = prof[-1][1]; prof += [(w*math.cos(math.pi/2*k/8)**.75, zc + (top - zc)*math.sin(math.pi/2*k/8)) for k in range(1, 8)] + [(.004, top)]
    lathe(f'Body {i}', prof, stuM, e)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=hr, segments=32, ring_count=20, location=(0, 0, h - hr))
    hd = bpy.context.object; hd.name = f'Head {i}'; hd.parent = e; hd.data.materials.append(stuM)
    for p in hd.data.polygons: p.use_smooth = True
    if i == 4:                                       # the graduate
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, h + .006)); c = bpy.context.object
        c.scale = (hr*2.75, hr*2.75, .014); c.rotation_euler = (math.radians(7), math.radians(-6), math.radians(8)); c.parent = e; c.data.materials.append(capM); c.name = 'Cap board'
        bpy.ops.mesh.primitive_cylinder_add(radius=hr*.93, depth=.05, location=(0, 0, h - .04)); c = bpy.context.object
        c.parent = e; c.data.materials.append(capM); c.name = 'Cap'
    students.append((e, 2.02 + i * .11))
warm = link('Warm light', bpy.data.lights.new('Warm light', 'POINT'), root)
warm.location = (0, 0, LEVEL[2] + .75); warm.data.color = GOLD[:3]; warm.data.shadow_soft_size = .35
coreL = link('Core glow', bpy.data.lights.new('Core glow', 'POINT'), root)
coreL.location = (0, 0, .60); coreL.data.color = SKY[:3]; coreL.data.shadow_soft_size = .12

# ---------- the ground: the district's own, lit by circuit traces ----------
bpy.ops.mesh.primitive_plane_add(size=120); floor = bpy.context.object; floor.name = 'Ground'
fm = mat('Ground', srgb('070B16'), rough=.17, coat=0.); floor.data.materials.append(fm)
nt = fm.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
b.inputs['Specular IOR Level'].default_value = .55
out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); mx = nt.nodes.new('ShaderNodeMixShader'); tr = nt.nodes.new('ShaderNodeBsdfTransparent')
geo = nt.nodes.new('ShaderNodeNewGeometry'); ln = nt.nodes.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; mr = nt.nodes.new('ShaderNodeMapRange')
mr.inputs['From Min'].default_value = 7.5; mr.inputs['From Max'].default_value = 22; mr.interpolation_type = 'SMOOTHSTEP'
nt.links.new(geo.outputs['Position'], ln.inputs[0]); nt.links.new(ln.outputs['Value'], mr.inputs['Value']); nt.links.new(mr.outputs[0], mx.inputs[0])
nt.links.new(b.outputs[0], mx.inputs[1]); nt.links.new(tr.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], out.inputs['Surface'])

traceM = mat('Trace', SKY, emit=srgb('2C9BFF'), strength=6.)
sparkM = mat('Spark', ICE, emit=ICE, strength=40.)
nodeM = mat('Node', SKY, emit=srgb('5FC0FF'), strength=7.)
D8 = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
traces = []
rng = random.Random(5)
for i in range(46):
    a = 2 * math.pi * (i + .5) / 46 + rng.uniform(-.05, .05)
    h = round(a / (math.pi/4)) % 8
    r0 = rng.uniform(1.0, 1.45)
    p = Vector((r0*math.cos(a), r0*math.sin(a))); pts = [(*p, .004)]
    for k in range(rng.randint(3, 5)):
        d = Vector(D8[h]).normalized(); p = p + d * rng.uniform(.7, 2.4); pts.append((*p, .004))
        home = round(math.atan2(p.y, p.x) / (math.pi/4)) % 8
        h = (home + rng.choice((-1, 0, 1))) % 8
    if any(abs(q[0]) < 1.75 and q[1] < -2.4 for q in pts) or any(abs((Vector(p1)*(1-u)+Vector(p2)*u).x) < 1.7 and (Vector(p1)*(1-u)+Vector(p2)*u).y < -2.5 for p1, p2 in zip(pts, pts[1:]) for u in (.25, .5, .75)): continue
    o = poly_curve(f'Trace {i}', pts, .011, traceM)
    nd = poly_curve(f'Trace end {i}', ring(p.x, p.y, .004, .07), .013, nodeM, None, True)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.034, segments=12, ring_count=8); sp = bpy.context.object
    sp.name = f'Spark {i}'; sp.data.materials.append(sparkM)
    traces.append((o, nd, sp, [Vector(q) for q in pts], rng.uniform(0, .28), Vector((p.x, p.y, 0))))
def along(pts, u):
    ls = [(b - a).length for a, b in zip(pts, pts[1:])]; left = u * sum(ls)
    for a, b, l in zip(pts, pts[1:], ls):
        if left <= l: return a.lerp(b, left / l)
        left -= l
    return pts[-1]
# A ring of light that runs out over the ground when the stack closes
waveM = mat('Wave', SKY, emit=srgb('57B8FF'), strength=0.)
wave = poly_curve('Wave', ring(0, 0, 0, 1, 160), .010, waveM, None, True); wave.cycles.use_motion_blur = False

# Dust in the air, for depth
dustM = mat('Dust', ICE, emit=srgb('8CCBFF'), strength=5.)
bm = bmesh.new()
for i in range(230):
    p = Vector((rng.uniform(-7, 7), rng.uniform(-7, 9), rng.uniform(.1, 9)))
    if p.xy.length < 1.7 and p.z < 3: continue
    if p.y < -1.8 and p.z < 3.4: continue
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rng.choice((.006, .008, .011, .016)), matrix=Matrix.Translation(p))
me = bpy.data.meshes.new('Dust'); bm.to_mesh(me); bm.free(); me.materials.append(dustM); dust = link('Dust', me)

# ---------- the name, from the brand's own outlines ----------
svg = open(os.path.join(HERE, 'k12stack-mark.svg')).read()
paths = re.findall(r'<path[^>]*? d="([^"]+)"', svg)
def contours(d):
    out, cur, pos = [], [], (0, 0)
    for cmd, args in re.findall(r'([MLHVQZ])([^MLHVQZ]*)', d):
        v = [float(x) for x in re.findall(r'-?\d*\.?\d+', args)]
        if cmd == 'M':
            cur = [(v[0], v[1])]; pos = cur[0]; v = v[2:]; cmd = 'L'
        if cmd == 'L':
            for x, y in zip(v[::2], v[1::2]): pos = (x, y); cur.append(pos)
        elif cmd == 'H':
            for x in v: pos = (x, pos[1]); cur.append(pos)
        elif cmd == 'V':
            for y in v: pos = (pos[0], y); cur.append(pos)
        elif cmd == 'Q':
            for i in range(0, len(v), 4):
                (x0, y0), (x1, y1, x2, y2) = pos, v[i:i+4]
                for k in range(1, 9):
                    u = k / 8; cur.append(((1-u)**2*x0 + 2*u*(1-u)*x1 + u*u*x2, (1-u)**2*y0 + 2*u*(1-u)*y1 + u*u*y2))
                pos = (x2, y2)
        elif cmd == 'Z':
            c = [cur[0]]
            for p in cur[1:]:
                if math.dist(p, c[-1]) > .02: c.append(p)
            if math.dist(c[0], c[-1]) < .02: c.pop()
            out.append(c)
    return out
def inside(p, poly):
    r = False
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        if (y1 > p[1]) != (y2 > p[1]) and p[0] < (x2-x1)*(p[1]-y1)/(y2-y1)+x1: r = not r
    return r
name = link('Name', None)
k12M = mat('K12', srgb('FFFFFF'), rough=.18, metal=.0, coat=1., emit=srgb('DCEBFF'), strength=.42)
stackM = mat('STACK', srgb('1C93FF'), rough=.22, coat=1., emit=srgb('1E95FF'), strength=1.15)
sideM = mat('Letter side', srgb('0B4FB0'), rough=.25, coat=1., emit=srgb('0A5AD6'), strength=.35)
side2M = mat('Letter side 2', srgb('0A2F7A'), rough=.2, coat=1., emit=srgb('0B3FA8'), strength=.5)
SC = 2.30 / 171.9
letters = []
def face_gradient(m, lo, hi, y0, y1):
    n = m.node_tree.nodes; l = m.node_tree.links; b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    tc = n.new('ShaderNodeTexCoord'); sx = n.new('ShaderNodeSeparateXYZ'); mr = n.new('ShaderNodeMapRange'); mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'
    mr.inputs['From Min'].default_value = y0; mr.inputs['From Max'].default_value = y1
    l.new(tc.outputs['Object'], sx.inputs[0]); l.new(sx.outputs['Y'], mr.inputs['Value']); l.new(mr.outputs[0], mx.inputs['Factor'])
    ci = [i for i in mx.inputs if i.type == 'RGBA']; ci[0].default_value = lo; ci[1].default_value = hi
    o = next(x for x in mx.outputs if x.type == 'RGBA'); l.new(o, b.inputs['Base Color']); l.new(o, b.inputs['Emission Color'])
face_gradient(k12M, srgb('D6EAFF'), srgb('FFFFFF'), 46.6*SC, 90*SC); face_gradient(stackM, srgb('0074F0'), srgb('2FB2FF'), 0, 35*SC)
for row, d in enumerate(paths[:2]):
    cs = contours(d); outer = []
    for c in cs:
        host = next((g for g in outer if inside(c[0], g[0])), None)
        if host: host.append(c)
        else: outer.append([c])
    outer.sort(key=lambda g: min(p[0] for p in g[0]))
    for g in outer:
        cu = bpy.data.curves.new('Letter', 'CURVE'); cu.dimensions = '2D'; cu.fill_mode = 'BOTH'
        cu.extrude = .15; cu.bevel_depth = .012; cu.bevel_resolution = 2
        for c in g:
            sp = cu.splines.new('POLY'); sp.points.add(len(c) - 1); sp.use_cyclic_u = True
            for p, (x, y) in zip(sp.points, c): p.co = ((x - 85.95) * SC, (146.6 - y) * SC, 0, 1)
        tmp = link('tmp', cu); me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(tmp)
        me.materials.clear(); me.materials.append([k12M, stackM][row]); me.materials.append([sideM, side2M][row])
        for p in me.polygons: p.material_index = 0 if p.normal.z > .9 else 1
        o = link(f'Letter {row}-{len(letters)}', me, name)
        letters.append((o, row, len(letters)))
name.location = (0, -4.05, .03); name.rotation_euler = (math.radians(74), 0, 0)
nameL = link('Name light', bpy.data.lights.new('Name light', 'AREA')); nameL.data.shape = 'RECTANGLE'; nameL.data.size = 5; nameL.data.size_y = .6
nameL.location = (0, -6.2, 5.2); nameL.rotation_euler = (math.radians(32), 0, 0); nameL.data.color = (.86, .93, 1)

# ---------- light and air ----------
w = bpy.data.worlds.new('Night'); S.world = w
try: w.use_nodes = True
except Exception: pass
wn = w.node_tree; bg = next(n for n in wn.nodes if n.type == 'BACKGROUND')
tc = wn.nodes.new('ShaderNodeTexCoord'); sx = wn.nodes.new('ShaderNodeSeparateXYZ'); cr = wn.nodes.new('ShaderNodeValToRGB')
wn.links.new(tc.outputs['Generated'], sx.inputs[0]); wn.links.new(sx.outputs['Z'], cr.inputs[0]); wn.links.new(cr.outputs[0], bg.inputs['Color'])
E = cr.color_ramp.elements; E[0].position = 0.; E[0].color = srgb('060D22'); E[1].position = .55; E[1].color = srgb('03050D')
e = cr.color_ramp.elements.new(.16); e.color = srgb('0B1838')
bg.inputs['Strength'].default_value = 1.
def area(name, loc, target, size, size_y, color, power):
    l = bpy.data.lights.new(name, 'AREA'); l.shape = 'RECTANGLE'; l.size = size; l.size_y = size_y; l.color = color[:3]; l.energy = power
    o = link(name, l); o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); o.visible_camera = False
    return o
studio = bpy.data.collections.new('Lit by studio lights')
COL.children.link(studio)
for o in [x[0] for x in tiles] + [x[0] for x in letters] + [o for o in bpy.data.objects if o.parent and o.parent.name.startswith('Student ')]: studio.objects.link(o)
studio_lights = []
studio_lights += [area('Top softbox', (0, 2.5, 7.5), (0, 0, .8), 5, 2.2, srgb('CFE6FF'), 420)]
studio_lights += [area('Left rim', (-6, 2.5, 2.6), (0, 0, .9), .7, 5, srgb('8A7BFF'), 520)]
studio_lights += [area('Right rim', (6, 2.0, 2.4), (0, 0, .9), .7, 5, srgb('25D6C8'), 380)]
studio_lights += [area('Front fill', (-2.5, -7, 4.5), (0, 0, .9), 3, 1, srgb('9CC8FF'), 170)]
for l in studio_lights + [nameL]: l.light_linking.receiver_collection = studio

# ---------- camera ----------
cam = link('Camera', bpy.data.cameras.new('Camera')); S.camera = cam; cam.rotation_mode = 'QUATERNION'
cam.data.sensor_fit = 'HORIZONTAL'; cam.data.sensor_width = 36
cam.data.dof.use_dof = True

def key(o, path, f, idx=-1): o.keyframe_insert(path, frame=f, index=idx)
def keyval(sock, v, f): sock.default_value = v; sock.keyframe_insert('default_value', frame=f)

prevq = None
for f in range(-1, N + 1):
    t = f / FPS
    # the stack turns as it builds, and is still drifting very slightly at the end
    root.rotation_euler = (0, 0, math.radians(45 - 150 * (1 - out3(prog(t, 0, 3.3))) - 5 * (1 - ease(prog(t, 2.4, 5.2)))))
    key(root, 'rotation_euler', f)
    for o, home, start, spin, a, b, L in tiles:
        p = prog(t, a, b); e = inout(p) ** .9
        away = (start - home) * (1 - e)
        swirl = Matrix.Rotation((1 - e) * 1.9, 3, 'Z')
        lift = Vector((0, 0, .55 * math.sin(math.pi * clamp(e)) * (1 - e)))
        drift = Vector((math.sin(t*1.3 + a*9), math.cos(t*1.1 + a*7), math.sin(t*1.7 + a*5))) * .10 * (1 - e)
        kick = -.045 * pulse(t, b + .02, .05, .16)     # each lands and gives a little
        o.location = home + swirl @ away + lift + drift + Vector((0, 0, kick))
        o.rotation_quaternion = Quaternion().slerp(spin, clamp((1 - e) * (.87 + .13 * math.sin(t*2 + a*4))))
        key(o, 'location', f); key(o, 'rotation_quaternion', f)
    close = LOCK[2]
    for L in range(3):
        keyval(glow(rimM[L]), 1.1 + 9 * pulse(t, LOCK[L] + .05, .10, .45) + 5 * pulse(t, close + .22, .10, .6) + .5 * ease(prog(t, close, close + .5)), f)
        keyval(glow(faceM[L]), .04 + .55 * pulse(t, LOCK[L] + .05, .1, .5) + .05 * ease(prog(t, close, close + .5)), f)
    g = ease(prog(t, close - .02, close + .30))
    keyval(glow(etchM), 5 * g + 14 * pulse(t, close + .25, .15, .5), f)
    for o in etch: o.data.bevel_factor_end = max(.0001, ease(prog(t, close, close + .45))); o.data.keyframe_insert('bevel_factor_end', frame=f)
    cz = ease(prog(t, close - .05, close + .28)); zb, zt_ = .02, LEVEL[2] - H/2 - .01
    core.scale = (1, 1, max(.001, (zt_ - zb) * cz)); core.location = (0, 0, zb + (zt_ - zb) * cz / 2)
    key(core, 'scale', f); key(core, 'location', f)
    keyval(glow(coreM), 16 * cz + 40 * pulse(t, close + .2, .15, .5), f)
    coreL.data.energy = 3 + 70 * cz + 170 * pulse(t, close + .2, .15, .55); coreL.data.keyframe_insert('energy', frame=f)
    w_ = ease(prog(t, 2.05, 2.75))
    warm.data.energy = 34 * w_ + 60 * pulse(t, 2.35, .3, .8); warm.data.keyframe_insert('energy', frame=f)
    keyval(glow(stuM), .9 * w_ + 1.2 * pulse(t, 2.3, .25, .8), f); keyval(glow(capM), .5 * w_, f)
    for e_, a in students:
        p = prog(t, a, a + .55); q = back(p, 1.5)
        e_.scale = (max(.001, .55*q + .45*p),) * 2 + (max(.001, q),); key(e_, 'scale', f)
    # ground
    for o, nd, sp, pts, d, endp in traces:
        u = out3(prog(t, close + .10 + d, close + 1.05 + d))
        o.data.bevel_factor_end = max(.0001, u); o.data.keyframe_insert('bevel_factor_end', frame=f)
        sp.location = along(pts, u); vis = 1. if 0 < u < .985 else 0.001
        sp.scale = (vis,)*3; key(sp, 'location', f); key(sp, 'scale', f)
        r = max(.0001, back(prog(t, close + .85 + d, close + 1.2 + d)))
        nd.scale = (r,)*3; nd.location = endp * (1 - r); key(nd, 'scale', f); key(nd, 'location', f)
    keyval(glow(traceM), 3.4 + 7 * pulse(t, close + .5, .3, 1.), f)
    r = .9 + 11 * out3(prog(t, close + .05, close + 1.15)); r = r if close + .05 < t < close + .98 else .001; wave.scale = (r, r, 1); wave.data.bevel_depth = .016 / max(r, .5) ** .8; wave.data.keyframe_insert('bevel_depth', frame=f); wave.location = (0, 0, .004); key(wave, 'scale', f)
    keyval(glow(waveM), 16 * (1 - prog(t, close + .05, close + .95)) * (t > close + .05), f)
    # name: rises out of the ground, "K12" then "STACK"
    for o, row, k in letters:
        a = 2.62 + (.0 if row == 0 else .22) + .055 * (k if row == 0 else k - 3)
        p = out5(prog(t, a, a + .85))
        o.location = (0, -2.1 * (1 - p), 0); key(o, 'location', f); o.scale = (1, 1, 1) if t > a else (.001,)*3; key(o, 'scale', f)
    keyval(glow(k12M), .72 + 1.0 * pulse(t, 3.45, .35, .7), f); keyval(glow(stackM), .95 + 2.0 * pulse(t, 3.6, .35, .7), f)
    nameL.data.energy = 60 * ease(prog(t, 2.5, 3.3)); nameL.data.keyframe_insert('energy', frame=f)
    dust.location = (0, 0, .12 * t); dust.rotation_euler = (0, 0, .03 * t); key(dust, 'location', f); key(dust, 'rotation_euler', f)
    # camera: starts low among the loose blocks, sweeps round and up, and settles square to the name
    c = inout(prog(t, -.5, 3.35)); c2 = ease(prog(t, 2.6, 5.4))
    az = math.radians(-90 - 78 * (1 - c)); el = math.radians(6 + 25.5 * c)
    dist = 7.4 + 8.0 * c - .35 * c2
    tgt = Vector((0, 0, 1.45)).lerp(Vector((0, -1.45, .55)), c)
    pos = tgt + dist * Vector((math.cos(az)*math.cos(el), math.sin(az)*math.cos(el), math.sin(el)))
    cam.location = pos; q = (tgt - pos).to_track_quat('-Z', 'Y')
    if prevq and prevq.dot(q) < 0: q.negate()
    prevq = q.copy(); cam.rotation_quaternion = q
    ang = math.radians(33 - 16.8 * c); cam.data.lens = 18 / math.tan(ang / 2)
    cam.data.dof.focus_distance = (Vector((0, -.4 - 1.2*c2, 1.0)) - pos).length; cam.data.dof.aperture_fstop = .9 + 1.6 * c
    key(cam, 'location', f); key(cam, 'rotation_quaternion', f); cam.data.keyframe_insert('lens', frame=f)
    cam.data.dof.keyframe_insert('focus_distance', frame=f); cam.data.dof.keyframe_insert('aperture_fstop', frame=f)

# ---------- render ----------
S.frame_start, S.frame_end = 0, N - 1
R = S.render; R.engine = 'CYCLES'; R.fps = FPS; R.resolution_x, R.resolution_y, R.resolution_percentage = 1080, 1920, A.scale
C = S.cycles; C.device = 'CPU'; C.samples = A.samples; C.use_adaptive_sampling = True; C.adaptive_threshold = .05
C.use_denoising = True; C.denoiser = 'OPENIMAGEDENOISE'; C.max_bounces = 7; C.transmission_bounces = 6; C.glossy_bounces = 3; C.diffuse_bounces = 1
C.caustics_reflective = C.caustics_refractive = False; C.sample_clamp_indirect = 4.; C.blur_glossy = 1.
R.use_motion_blur = True; R.motion_blur_shutter = .45; R.use_persistent_data = True
S.view_settings.view_transform = 'Standard'
R.image_settings.file_format = 'OPEN_EXR'; R.image_settings.color_depth = '16'; R.image_settings.color_mode = 'RGB'
if 'nomb' in A.fast: R.use_motion_blur = False
if 'lowb' in A.fast: C.max_bounces = 5; C.transmission_bounces = 5; C.glossy_bounces = 2
if A.border: R.use_border = True; R.use_crop_to_border = True; R.border_min_x, R.border_max_x, R.border_min_y, R.border_max_y = A.border
if A.save: bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(A.save))
if A.frames: fs = [int(x) for x in A.frames.split(',')]
elif A.range:   # coarse first, so problems show early
    fs = sorted(range(*A.range), key=lambda f: (f % 10 != 0, f % 5 != 0, f))
else: fs = []
os.makedirs(A.out, exist_ok=True)
for f in fs:
    p = os.path.abspath(f'{A.out}/{f:04d}.exr')
    if os.path.exists(p): continue
    S.frame_set(f); R.filepath = p; bpy.ops.render.render(write_still=True)
