"""وردة العروة: بتلات حقيقية تتفتح على عشر مراحل، ومعها ورقتان"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from lib import *

COLORS = {'red': (0xcf1226, 0x7d0615), 'white': (0xfbf7ee, 0xe3dbbd)}

def petals(o):
    """سطح الوردة المعروف: بتلات ملفوفة على حلزون. o من صفر (برعم) إلى واحد (متفتحة)"""
    n, m = 60, 1500; turns = 8.2
    r = np.linspace(0, 1, n); th = np.linspace(-2 * np.pi * .25, turns * 2 * np.pi, m)
    R, T = np.meshgrid(r, th, indexing='ij')
    k = 3.6
    edge = 1 - .5 * ((5 / 4) * (1 - np.mod(k * T, 2 * np.pi) / np.pi) ** 2 - .25) ** 2
    wide = .80 + 1.05 * o
    phi = (np.pi / 2) * (1 - (1 - np.exp(-T.clip(0) / (6.4 * np.pi))) * 1.0) * (.34 + .72 * o) + .0
    phi = (np.pi / 2) * np.exp(-(turns * 2 * np.pi - T).clip(0) * 0) * (.10 + (.42 + .60 * o) * (T.clip(0) / (turns * 2 * np.pi)) ** (1.25 - .45 * o))
    A, B = 1.95653, 1.27689
    y = A * R ** 2 * (B * R - 1) ** 2 * np.sin(phi)
    q = edge * (R * np.sin(phi) + y * np.cos(phi)); z = edge * (R * np.cos(phi) - y * np.sin(phi))
    wob = 1 + .025 * np.sin(5 * T + 9 * R)
    return q * np.sin(T) * wob, q * np.cos(T) * wob, z

def petal_mat(name):
    a, b = COLORS[name]
    m = cloth('petal', a, rough=.46, spec=.42, sheen=.10, weave=.10, pitch=.55)
    n, L = m.node_tree.nodes, m.node_tree.links; p = n['Principled BSDF']
    p.inputs['Subsurface Weight'].default_value = .16; p.inputs['Subsurface Radius'].default_value = (.12, .03, .02) if name == 'red' else (.1, .08, .05); p.inputs['Subsurface Scale'].default_value = .3
    uv = n.new('ShaderNodeUVMap'); s = n.new('ShaderNodeSeparateXYZ'); r = n.new('ShaderNodeValToRGB')
    L.new(uv.outputs['UV'], s.inputs[0]); L.new(s.outputs['Y'], r.inputs['Fac'])      # عمق البتلة أغمق
    r.color_ramp.elements[0].color = (*lin(b), 1); r.color_ramp.elements[0].position = .02
    r.color_ramp.elements[1].color = (*lin(a), 1); r.color_ramp.elements[1].position = .62
    L.new(r.outputs['Color'], p.inputs['Base Color'])
    return m

def leaf(cx, cy, ang, size, mat):
    u = np.linspace(0, 1, 60); v = np.linspace(-1, 1, 41); U, V = np.meshgrid(u, v, indexing='ij')
    w = .34 * np.sin(np.pi * U ** .82) ** 1.05 * (1 + .035 * np.sin(U * 60))
    X, Y = U, V * w
    Z = .10 * np.sin(np.pi * U) - .26 * np.abs(Y) ** 1.3 * 0 + .15 * np.abs(V) * w * 2 - .012 * np.cos(U * 42 - np.abs(V) * 9) * w * 3
    c, s = np.cos(ang), np.sin(ang)
    grid('leaf', cx + size * (X * c - Y * s), cy + size * (X * s + Y * c), 4 + size * Z, mat)

def build(o, name):
    reset(); world(.30, (.95, .97, 1))
    X, Y, Z = petals(o); k = 21.5 * (.78 + .34 * o)
    Z = Z - Z.min()
    grid('rose', X * k, Y * k * .98 - 1, 5 + Z * k * 1.0, petal_mat(name))
    # قلب الوردة: برعم صغير يملأ الوسط
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 60), np.linspace(0, 1, 20)); rr = (2.6 + 1.9 * o) * b * (1 + .10 * np.sin(3 * a + b * 7))
    grid('heart', rr * np.cos(a), rr * np.sin(a) - 1, 5 + k * (.70 - .25 * o) - b ** 2 * 3.4, cloth('h', COLORS[name][1], rough=.6, spec=.3))
    g = cloth('g', 0x1c4a2a, rough=.5, spec=.4, weave=.15, pitch=1.2)
    leaf(-6, 8, np.radians(128), 31, g); leaf(-9, 3, np.radians(168), 25, g)
    catcher(-60, -60, 120, 120)
    area(-60, -80, 130, 80, 80, 17, at=(0, 0, 10)); area(90, -10, 80, 40, 120, 5, at=(0, 0, 10)); area(0, 90, 120, 120, 60, 2.4, at=(0, 0, 10))

if __name__ == '__main__':
    name, out, scale, samples = sys.argv[1], sys.argv[2], float(sys.argv[3]), int(sys.argv[4])
    for o in map(float, sys.argv[5:]):
        build(o, name); camera(-38, -34, 76, 76, scale); render(f'{out}-{o:.2f}.png', samples)
