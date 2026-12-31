"""زر القميص: حجر مقبّب في إطار فضي. لكل قماش حجره"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from lib import *
STONES = {'black': 0x050506, 'navy': 0x0b2a78, 'wine': 0x6d0716, 'green': 0x064a30, 'grey': 0x4a4d55, 'ivory': 0xf4eee4}

def build(name):
    reset(); world(.25 if name != 'black' else .10)
    a = np.linspace(0, 2 * np.pi, 161); pale = name == 'ivory'
    R = np.r_[np.linspace(0, 1, 40)]; T, S = np.meshgrid(a, R)
    r = 8.0 * S; z = 3.4 + 4.0 * np.sqrt(np.clip(1 - S ** 2 * .96, 0, 1))
    st = cloth('stone', STONES[name], rough=.06 if not pale else .22, spec=.8, coat=1. if not pale else .7)
    if pale:
        p = st.node_tree.nodes['Principled BSDF']; p.inputs['Subsurface Weight'].default_value = .3; p.inputs['Subsurface Scale'].default_value = .04
        p.inputs['Thin Film Thickness'].default_value = 340; p.inputs['Thin Film IOR'].default_value = 1.6
    grid('stone', r * np.cos(T), r * np.sin(T), z, st)
    m = bpy.data.materials.new('silver'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (.80, .81, .84, 1); b.inputs['Metallic'].default_value = 1; b.inputs['Roughness'].default_value = .16
    q = np.linspace(0, 2 * np.pi, 41); T, Q = np.meshgrid(a, q)
    rr = 9.0 + 1.25 * np.cos(Q); grid('rim', rr * np.cos(T), rr * np.sin(T), 3.2 + 1.7 * np.sin(Q), m)
    catcher(-60, -60, 120, 120)
    area(-22, -30, 42, 26, 20, 1.5, at=(0, 0, 4)); area(36, 14, 40, 10, 44, .55, at=(0, 0, 4)); area(0, -50, 60, 90, 30, 1.0, at=(0, 0, 0))

if __name__ == '__main__':
    out, scale, samples = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
    for n in sys.argv[4:]: build(n); camera(-15, -15, 30, 30, scale); render(f'{out}-{n}.png', samples)
