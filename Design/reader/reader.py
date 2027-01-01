"""قارئ التذاكر تحت بطاقة المواصلات: جسم معدني وزجاج أسود، محسوب بالضوء في Blender (pip install bpy).
كل ضوء فيه صورة وحده، فيلوّنه التطبيق ويحرّكه:  python3 reader.py body|ring|waves|check|bar مجلد"""
import os, sys, math; sys.dont_write_bytecode = True; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
OUT = sys.argv[2] if len(sys.argv) > 2 else '/tmp'
def waves(m, s, x0, y0, z, r=.02):
    for R in (.20, .36, .52):
        tube([(x0 + s * (R * math.cos(t) - .36), y0 + s * R * math.sin(t), z) for t in [math.radians(-42 + 84 * k / 24) for k in range(25)]], r * s * 2, m)
def hidden():           # لا يُرى، ويحجب ما وراءه
    m = bpy.data.materials.new('h'); m.use_nodes = True; n = m.node_tree; n.links.new(n.nodes.new('ShaderNodeHoldout').outputs[0], n.nodes['Material Output'].inputs[0]); return m
def pad(part):
    body = part == 'body'; reset(1083, 1059, 72 if body else 24, True); bg(.5, .7, .8, .012)
    alu = mat('alu', '9AA5A8', 1, .30) if body else hidden(); glass = mat('glass', '030506', 0, .09, 1) if body else alu
    slab(3.50, 3.62, .62, .42, .07, alu); slab(3.30, 3.42, .53, .06, .02, glass, .035)
    L = mat('l', 'FFFFFF', 0, .5, 0, 'FFFFFF', 30); R = 1.14
    if not body: bpy.context.scene.view_settings.view_transform = 'Standard'
    if part == 'ring': tube([(R * math.cos(t), R * math.sin(t), .045) for t in [2 * math.pi * k / 160 for k in range(160)]], .032, L, True)
    if part == 'waves': waves(L, 1.35, .05, 0, .05, .021)
    if part == 'check': tube([(-.44, .0, .05), (-.13, -.32, .05), (.47, .38, .05)], .055, L)
    if body:
        area((-2.4, 3.6, 3.2), (0, 0, 0), 2.6, 46, 'DDEFF5', .7); area((3.2, .6, 2.2), (0, 0, 0), .5, 20, 'BFE6E6', 3.2); area((0, -4, 2.6), (0, 0, 0), 3.5, 9, 'FFFFFF', .5)
        area((-1.6, 5.4, 9.6), (0, 0, 0), 6.5, 62, 'E6F3F5', 2.2); area((0, 1, 11), (0, 0, 0), 7, 60, 'CFE3E8')
    cam((0, -3.9, 10.2), (0, -.06, 0), 92); shoot(f'{OUT}/{part}.png')
def bar():
    reset(1083, 300, 96, True); bg(.5, .7, .8, .012)
    slab(3.58, .86, .43, .34, .07, mat('alu', 'A3AEB0', 1, .26)); slab(3.44, .72, .36, .05, .02, mat('glass', '030506', 0, .08, 1), .03)
    area((-1.5, 2.6, 2.4), (0, 0, 0), 3.4, 30, 'DDEFF5', .45); area((3, -.6, 1.6), (0, 0, 0), .4, 10, 'BFE6E6', 2); area((0, -3, 2), (0, 0, 0), 4, 5, 'FFFFFF', .4)
    area((-1.2, 3.0, 9.6), (0, 0, 0), 7.5, 120, 'E6F3F5', 1.1); area((0, 1, 11), (0, 0, 0), 7, 60, 'CFE3E8')
    cam((0, -2.0, 9.6), (0, -.045, 0), 90); shoot(f'{OUT}/bar.png')
bar() if sys.argv[1] == 'bar' else pad(sys.argv[1])
