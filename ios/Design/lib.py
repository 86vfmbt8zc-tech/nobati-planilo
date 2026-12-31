"""أدوات مشتركة: مشهد بلندر من فوق، وحدته النقطة على شاشة الآيفون (س إلى اليمين، ص إلى الأسفل، ع نحو العين)"""
import math, numpy as np, bpy

K = 0.01

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.use_denoising = True
    s.cycles.denoiser = 'OPENIMAGEDENOISE'
    s.cycles.max_bounces = 5
    s.cycles.caustics_reflective = s.cycles.caustics_refractive = False
    s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.render.resolution_percentage = 100
    return s

def camera(x0, y0, w, h, scale):
    s = bpy.context.scene
    c = bpy.data.cameras.new('cam'); o = bpy.data.objects.new('cam', c); s.collection.objects.link(o)
    c.type = 'ORTHO'; c.ortho_scale = max(w, h) * K
    o.location = ((x0 + w / 2) * K, -(y0 + h / 2) * K, 40)
    c.clip_end = 100
    s.camera = o
    s.render.resolution_x, s.render.resolution_y = round(w * scale), round(h * scale)
    return o

def grid(name, X, Y, Z, mat, smooth=True, keep=None):
    n, m = X.shape
    v = np.stack([X * K, -Y * K, Z * K], -1).reshape(-1, 3).astype(np.float32)
    i = np.arange(n * m).reshape(n, m)
    f = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
    if keep is not None: f = f[keep.reshape(-1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], f.tolist())
    me.update()
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    uv = me.uv_layers.new(name='uv')
    U, V = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, n))
    uvs = np.stack([U, V], -1).reshape(-1, 2)
    li = np.empty(len(me.loops), dtype=np.int32); me.loops.foreach_get('vertex_index', li)
    uv.data.foreach_set('uv', uvs[li].astype(np.float32).ravel())
    if mat: me.materials.append(mat)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o

def area(x, y, z, sx, sy, power, at=(0, 0, 0), color=(1, 1, 1), shape='RECTANGLE'):
    from mathutils import Vector
    l = bpy.data.lights.new('l', 'AREA'); l.shape = shape; l.size = sx * K; l.size_y = sy * K; l.energy = power; l.color = color
    o = bpy.data.objects.new('l', l); bpy.context.scene.collection.objects.link(o)
    o.location = (x * K, -y * K, z * K)
    d = Vector((at[0] * K, -at[1] * K, at[2] * K)) - o.location
    o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    o.visible_camera = False
    return o

def world(v, color=(1, 1, 1)):
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True
    b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (*color, 1); b.inputs[1].default_value = v

def lin(h):
    c = [(h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]

def cloth(name, color, rough=.35, sheen=0., aniso=0., spec=.5, weave=0., pitch=1.6, coat=0., tangent=None, mottle=0.):
    """قماش: ساتان إذا كان أملس، وصوف إذا كان خشنًا. الحياكة نتوء دقيق"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    n, L = m.node_tree.nodes, m.node_tree.links
    b = n['Principled BSDF']
    b.inputs['Base Color'].default_value = (*lin(color), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Specular IOR Level'].default_value = spec
    b.inputs['Sheen Weight'].default_value = sheen
    b.inputs['Sheen Roughness'].default_value = .45
    b.inputs['Anisotropic'].default_value = aniso
    b.inputs['Coat Weight'].default_value = coat
    if weave > 0 or mottle > 0:
        g = n.new('ShaderNodeNewGeometry')
    if weave > 0:
        t = n.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value = 100 / pitch; t.inputs['Detail'].default_value = 3
        L.new(g.outputs['Position'], t.inputs['Vector'])
        u = n.new('ShaderNodeBump'); u.inputs['Strength'].default_value = weave; u.inputs['Distance'].default_value = .01
        L.new(t.outputs['Fac'], u.inputs['Height']); L.new(u.outputs['Normal'], b.inputs['Normal'])
    if mottle > 0:
        t2 = n.new('ShaderNodeTexNoise'); t2.inputs['Scale'].default_value = 100 / (pitch * .8); t2.inputs['Detail'].default_value = 2
        L.new(g.outputs['Position'], t2.inputs['Vector'])
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = .3; r.inputs['From Max'].default_value = .7
        r.inputs['To Min'].default_value = 1 - mottle; r.inputs['To Max'].default_value = 1 + mottle
        L.new(t2.outputs['Fac'], r.inputs['Value'])
        x = n.new('ShaderNodeVectorMath'); x.operation = 'SCALE'; x.inputs[0].default_value = lin(color)
        L.new(r.outputs['Result'], x.inputs['Scale']); L.new(x.outputs['Vector'], b.inputs['Base Color'])
    return m

def catcher(x0, y0, w, h, z=0.):
    X, Y = np.meshgrid([x0, x0 + w], [y0, y0 + h])
    o = grid('shirt', X, Y, np.full_like(X, z, dtype=float), None, smooth=False)
    o.is_shadow_catcher = True
    return o

def render(path, samples=64):
    s = bpy.context.scene; s.cycles.samples = samples; s.render.filepath = path
    bpy.ops.render.render(write_still=True)

def spline(ts, P, t):
    """منحنى أملس يمرّ بالمفاتيح: P[k] مصفوفة لكل مفتاح"""
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(ts, np.stack(P), axis=0)(t)

def through(pts, u):
    """منحنى كاردينال يمرّ بالنقاط، موزّع بالتساوي على الطول"""
    from scipy.interpolate import CubicSpline
    p = np.asarray(pts, float); d = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T) ** .5)]
    c = CubicSpline(d / d[-1], p)
    q = c(np.linspace(0, 1, 800)); L = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
    return np.stack([np.interp(u * L[-1], L, q[:, 0]), np.interp(u * L[-1], L, q[:, 1])], -1)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
