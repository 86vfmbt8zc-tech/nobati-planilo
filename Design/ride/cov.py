import sys, math, random, numpy as np; sys.dont_write_bytecode = True; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from kit import *
W, H = 1344, 852
OUT = '/tmp/'
def surf(fn, nu, nv, m):
    V = [fn(i / (nu - 1), j / (nv - 1)) for j in range(nv) for i in range(nu)]; F = [(j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i) for j in range(nv - 1) for i in range(nu - 1)]
    me = bpy.data.meshes.new('s'); me.from_pydata(V, [], F); me.polygons.foreach_set('use_smooth', [True] * len(F)); o = add(bpy.data.objects.new('s', me), m); return o
def titan():
    from PIL import Image, ImageDraw, ImageFilter
    rng = np.random.default_rng(3); n = rng.normal(0, 1, (H * 2, W * 2)); k = np.ones(420) / 420 ** .5
    b = np.stack([np.convolve(r, k, 'same') for r in n]); b = (b - b.min()) / (b.max() - b.min())
    im = Image.fromarray(np.clip((b * .16 + .8) * 255, 0, 255).astype('uint8')); im.save(OUT + 'bump.png')
    reset(W, H, 28); bg(.55, .6, .66, .25); m = bpy.data.materials.new('t'); m.use_nodes = True; N = m.node_tree; p = N.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = lin('B9B7B2'); p.inputs['Metallic'].default_value = 1; p.inputs['Roughness'].default_value = .36; p.inputs['Anisotropic'].default_value = 0
    t = N.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(OUT + 'bump.png'); t.image.colorspace_settings.name = 'Non-Color'; bp = N.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = .55; bp.inputs['Distance'].default_value = .012
    N.links.new(t.outputs[0], bp.inputs['Height']); N.links.new(bp.outputs[0], p.inputs['Normal'])
    bpy.ops.mesh.primitive_plane_add(size=1); o = bpy.context.object; o.scale = (W / 300, H / 300, 1); o.data.materials.append(m)
    area((-2.6, 2.6, 3.4), (-.4, .2, 0), 3.2, 120, 'FFF6EA', 1.2); area((3.4, -1.2, 3), (1, 0, 0), 2, 42, 'DCE8FF', 2); area((0, 0, 7), (0, 0, 0), 6, 60)
    cam((0, 0, 10), (0, 0, 0), 50, ortho=W / 300); shoot(OUT + 'titan.png')
def glass():
    reset(W, H, 14); bg(.02, .05, .09, 1)
    cols = [('0A2540', '0E5B7A'), ('0B3C66', '17A0B4'), ('0F5E8C', '3FE0D0'), ('123A8A', '5AA8FF'), ('0C7F8C', 'B8FFF0')]
    for k, (a, b) in enumerate(cols):
        m = bpy.data.materials.new('g'); m.use_nodes = True; N = m.node_tree; L = N.links.new; lw = N.nodes.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value = .42
        r = N.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color = lin(a); r.color_ramp.elements[1].color = lin(b); r.color_ramp.elements[1].position = .85; L(lw.outputs['Facing'], r.inputs[0])
        e = N.nodes.new('ShaderNodeEmission'); e.inputs[1].default_value = .9; L(r.outputs[0], e.inputs[0]); tr = N.nodes.new('ShaderNodeBsdfTransparent'); gl = N.nodes.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .18
        m1 = N.nodes.new('ShaderNodeMixShader'); f = N.nodes.new('ShaderNodeMapRange'); L(lw.outputs['Facing'], f.inputs[0]); f.inputs[3].default_value = .30; f.inputs[4].default_value = .96; L(f.outputs[0], m1.inputs[0]); L(tr.outputs[0], m1.inputs[1]); L(e.outputs[0], m1.inputs[2])
        m2 = N.nodes.new('ShaderNodeMixShader'); m2.inputs[0].default_value = .16; L(m1.outputs[0], m2.inputs[1]); L(gl.outputs[0], m2.inputs[2]); L(m2.outputs[0], N.nodes['Material Output'].inputs[0])
        ph = k * 1.1
        surf(lambda u, v, k=k, ph=ph: ((u - .5) * 8, (v - .5) * 2.6 - 1.55 + .42 * k + .62 * math.sin(u * 4.2 + ph) + .30 * math.sin(u * 7.3 - ph * 1.7), -1.5 + k * .45 + 1.25 * math.sin(v * 3.1 + u * 2.6 + ph) + .5 * math.cos(u * 5 + ph)), 220, 90, m)
    area((-3, 4, 5), (0, 0, 0), 4, 420, 'DFFBFF', 1.2); area((4, 2, 4), (0, -1, 0), 1.2, 120, 'BFD8FF', 4)
    cam((0, 0, 10), (0, 0, 0), 50, ortho=W / 300); shoot(OUT + 'glass.png')
def night():
    sys.argv = ['x', 'none']; src = open('trails.py').read().rsplit('\n', 2)[0]; g = {}
    src = src.replace("cam((-1.55, -3.4, 1.25) if not close else (-1.9, -3.0, 1.35), (3.5, 12, .95) if not close else (4.6, 9, 1.18), 25 if not close else 42)", "cam((-1.35, -3.2, 1.05), (2.45, 12, 1.02), 27)").replace("f'/tmp/{name}.png'", "OUT + name + '.png'").replace('import sys, math, random', 'import sys, math, random; OUT = "/tmp/"')
    exec(src, g); g['go'](W, H, 'night')
{'titan': titan, 'glass': glass, 'night': night}[sys.argv[1]]()
