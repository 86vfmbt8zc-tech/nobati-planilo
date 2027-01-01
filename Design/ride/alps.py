import sys, numpy as np; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from kit import *
# جبال محسوبة: ضجيج متدرج حاد القمم، ثلج فوق وغابة تحت، وضباب بالمسافة
rng = np.random.default_rng(11)
def val(x, y, seed):
    r = np.random.default_rng(seed).random((257, 257)); xi, yi = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - xi, y - yi
    fx, fy = fx**3 * (fx * (fx * 6 - 15) + 10), fy**3 * (fy * (fy * 6 - 15) + 10); g = lambda a, b: r[(yi + b) % 257, (xi + a) % 257]
    return (g(0, 0) * (1 - fx) + g(1, 0) * fx) * (1 - fy) + (g(0, 1) * (1 - fx) + g(1, 1) * fx) * fy
NX, NY = 900, 620; X, Y = np.meshgrid(np.linspace(-17, 17, NX), np.linspace(3, 30, NY))
wx = X + 1.2 * (val(X * .35 + 9, Y * .35, 1) - .5); wy = Y + 1.2 * (val(X * .35, Y * .35 + 5, 2) - .5)
h = np.zeros_like(X); amp, f, w = 1., .17, 1.
for k in range(9):
    n = 1 - np.abs(val(wx * f + 31 * k, wy * f + 17 * k, 10 + k) * 2 - 1); n = n * n * w; h += n * amp; w = np.clip(n * 1.7, 0, 1); amp *= .5; f *= 2.03
rise = np.clip((Y - 7.5) / 11, 0, 1) ** 1.25
Z = h * rise * 4.3 * (1 - .25 * np.clip((Y - 22) / 8, 0, 1)) + .10 * val(X * .9, Y * .9, 40) + .03 * val(X * 5, Y * 5, 41)
reset(1400, int(sys.argv[1]) if len(sys.argv) > 1 else 1300, 26)
V = np.stack([X, Y, Z], -1).reshape(-1, 3); i = np.arange(NX * NY).reshape(NY, NX); F = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
me = bpy.data.meshes.new('t'); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', [True] * len(F)); me.update(); m = bpy.data.materials.new('t'); m.use_nodes = True; add(bpy.data.objects.new('t', me), m)
N = m.node_tree; L = N.links.new; nd = N.nodes.new; p = N.nodes['Principled BSDF']; p.inputs['Roughness'].default_value = .85; p.inputs['Specular IOR Level'].default_value = .1
geo = nd('ShaderNodeNewGeometry'); sp = nd('ShaderNodeSeparateXYZ'); L(geo.outputs['Position'], sp.inputs[0]); sn = nd('ShaderNodeSeparateXYZ'); L(geo.outputs['Normal'], sn.inputs[0])
nz = nd('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 2.2; nz.inputs['Detail'].default_value = 9; L(geo.outputs['Position'], nz.inputs['Vector'])
def M(op, a, b, c=None):
    q = nd('ShaderNodeMath'); q.operation = op
    for k, v in enumerate((a, b, c)):
        if v is None: continue
        if isinstance(v, (int, float)): q.inputs[k].default_value = v
        else: L(v, q.inputs[k])
    return q.outputs[0]
def mix(f, a, b):
    q = nd('ShaderNodeMix'); q.data_type = 'RGBA'; L(f, q.inputs[0])
    for k, v in ((6, a), (7, b)):
        if isinstance(v, str): q.inputs[k].default_value = lin(v)
        else: L(v, q.inputs[k])
    return q.outputs[2]
def step(v, a, b): q = nd('ShaderNodeMapRange'); q.interpolation_type = 'SMOOTHSTEP'; L(v, q.inputs[0]); q.inputs[1].default_value = a; q.inputs[2].default_value = b; return q.outputs[0]
hz = M('ADD', sp.outputs['Z'], M('MULTIPLY', M('SUBTRACT', nz.outputs[0], .5), 1.5))
snow = M('MULTIPLY', step(hz, 1.0, 1.75), step(sn.outputs['Z'], .42, .70)); trees = nd('ShaderNodeTexNoise'); trees.inputs['Scale'].default_value = 26; trees.inputs['Detail'].default_value = 4; L(geo.outputs['Position'], trees.inputs['Vector'])
wood = mix(step(trees.outputs[0], .38, .62), '10231B', '2C4A34'); low = mix(step(hz, .28, .5), '6E8A45', wood); rock = mix(step(nz.outputs[0], .35, .65), '4F5358', '8C8A88')
col = mix(step(hz, 1.0, 1.5), low, rock); L(mix(snow, col, 'F4F7FB'), p.inputs['Base Color'])
bp = nd('ShaderNodeBump'); bp.inputs['Strength'].default_value = .5; bp.inputs['Distance'].default_value = .12; L(trees.outputs[0], bp.inputs['Height']); L(bp.outputs[0], p.inputs['Normal'])
cd = nd('ShaderNodeCameraData'); fog = M('SUBTRACT', 1, M('EXPONENT', M('MULTIPLY', cd.outputs['View Distance'], -.014), 0)) ; q = nd('ShaderNodeMath'); q.operation = 'POWER'; q.inputs[0].default_value = 2.718
L(M('MULTIPLY', cd.outputs['View Distance'], -.014), q.inputs[1]); fog = M('SUBTRACT', 1, q.outputs[0]); em = nd('ShaderNodeEmission'); em.inputs[0].default_value = lin('A9BCD3'); em.inputs[1].default_value = .9; ms = nd('ShaderNodeMixShader'); L(fog, ms.inputs[0]); L(p.outputs[0], ms.inputs[1]); L(em.outputs[0], ms.inputs[2]); L(ms.outputs[0], N.nodes['Material Output'].inputs[0])
w = bpy.context.scene.world.node_tree; tc = w.nodes.new('ShaderNodeTexCoord'); s3 = w.nodes.new('ShaderNodeSeparateXYZ'); r = w.nodes.new('ShaderNodeValToRGB'); w.links.new(tc.outputs['Generated'], s3.inputs[0]); w.links.new(s3.outputs[2], r.inputs[0]); w.links.new(r.outputs[0], w.nodes['Background'].inputs[0]); w.nodes['Background'].inputs[1].default_value = .85
e = r.color_ramp.elements; e[0].position = .0; e[0].color = lin('F6D6B4'); e[1].position = .5; e[1].color = lin('3F73B4'); a = e.new(.14); a.color = lin('BFD0E2')
sun = bpy.data.lights.new('s', 'SUN'); sun.energy = 6.0; sun.color = lin('FFD9AE')[:3]; sun.angle = .01; o = bpy.data.objects.new('s', sun); o.rotation_euler = (math.radians(62), 0, math.radians(74)); bpy.context.scene.collection.objects.link(o)
cam((-.5, 1.5, 1.25), (-.3, 12, 2.35), 36); shoot('/tmp/alps.png')
