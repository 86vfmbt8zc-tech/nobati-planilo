import bpy, math
from mathutils import Vector
def reset(w, h, samples=40, film=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples
    s.cycles.use_denoising = True; s.cycles.denoiser = 'OPENIMAGEDENOISE'; s.cycles.max_bounces = 6
    s.render.resolution_x, s.render.resolution_y = w, h; s.render.film_transparent = film
    s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'None'
    wd = bpy.data.worlds.new('w'); s.world = wd; wd.use_nodes = True
    bg(0, 0, 0, 0); return s
def bg(r, g, b, k):
    n = bpy.context.scene.world.node_tree.nodes; b0 = n.get('Background') or n.new('ShaderNodeBackground')
    b0.inputs[0].default_value = (r, g, b, 1); b0.inputs[1].default_value = k
def lin(h): c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]; return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)
def mat(name, color='222222', metal=0., rough=.4, coat=0., emit=None, power=0., trans=0., ior=1.45, alpha=1.):
    m = bpy.data.materials.new(name); m.use_nodes = True; p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = lin(color); p.inputs['Metallic'].default_value = metal; p.inputs['Roughness'].default_value = rough
    p.inputs['Coat Weight'].default_value = coat; p.inputs['Coat Roughness'].default_value = .03; p.inputs['Transmission Weight'].default_value = trans; p.inputs['IOR'].default_value = ior
    if emit: p.inputs['Emission Color'].default_value = lin(emit); p.inputs['Emission Strength'].default_value = power
    return m
def add(o, m=None):
    bpy.context.scene.collection.objects.link(o)
    if m: o.data.materials.append(m)
    return o
def rr_points(w, h, r, n=14):
    P = []
    for cx, cy, a in ((w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180), (w/2-r, -h/2+r, 270)):
        for i in range(n + 1): t = math.radians(a + 90 * i / n); P.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return P
def slab(w, h, r, depth, bevel, m, z=0, holes=(), loc=(0, 0)):
    """لوح مستدير الأركان، وقد تكون فيه فتحات"""
    c = bpy.data.curves.new('slab', 'CURVE'); c.dimensions = '2D'; c.fill_mode = 'BOTH'; c.extrude = depth / 2 - bevel; c.bevel_depth = bevel; c.bevel_resolution = 5
    for (ww, hh, rr, ox, oy) in ((w, h, r, 0, 0),) + tuple(holes):
        P = rr_points(ww, hh, rr); s = c.splines.new('POLY'); s.points.add(len(P) - 1); s.use_cyclic_u = True
        for q, (x, y) in zip(s.points, P): q.co = (x + ox, y + oy, 0, 1)
    o = add(bpy.data.objects.new('slab', c), m); o.location = (*loc, z - depth / 2); return o
def tube(P, r, m, cyclic=False, loc=(0, 0, 0), flat=None):
    c = bpy.data.curves.new('tube', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 4; c.use_fill_caps = True
    s = c.splines.new('POLY'); s.points.add(len(P) - 1); s.use_cyclic_u = cyclic
    for q, p in zip(s.points, P): q.co = (*p, 1)
    o = add(bpy.data.objects.new('tube', c), m); o.location = loc; return o
def area(loc, look, size, power, color='FFFFFF', size_y=None):
    l = bpy.data.lights.new('a', 'AREA'); l.energy = power; l.size = size; l.color = lin(color)[:3]
    if size_y: l.shape = 'RECTANGLE'; l.size_y = size_y
    o = bpy.data.objects.new('a', l); o.location = loc; o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o); return o
def cam(loc, look, lens=70, ortho=None):
    c = bpy.data.cameras.new('c'); c.lens = lens
    if ortho: c.type = 'ORTHO'; c.ortho_scale = ortho
    o = bpy.data.objects.new('c', c); o.location = loc; o.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o); bpy.context.scene.camera = o; return o
def shoot(path): bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
