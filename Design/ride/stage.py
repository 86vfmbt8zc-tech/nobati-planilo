import sys, math, random; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from kit import *
# قطار مرّ والعدسة مفتوحة: خطوط ضوء على سكة تنحني، ورصيف مبلول يعكسها
def track(off, z, near=-3.5, far=46, n=150):
    P = []
    for i in range(n):
        y = near + (far - near) * (i / (n - 1)) ** 1.7; bend = 5.2 * (max(0, y) / 30) ** 2
        P.append((off + bend, y, z))
    return P
def go(w, h, name, close=False):
    random.seed(5); reset(w, h, 48, False); bg(.01, .03, .05, .25)
    floor = mat('floor', '07090A', 0, .16, .6); edge = mat('edge', 'E8B93A', 0, .5)
    import bmesh
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 60, -.02)); bpy.context.object.data.materials.append(floor)
    lines = []
    for k in range(26): z = .95 + .034 * k + random.uniform(-.01, .01); lines.append((random.uniform(-.03, .03), z, random.choice(['FFE2AE', 'FFEFD2', 'FFD591']), random.uniform(.6, 4.2), random.uniform(.003, .011)))
    for k in range(5): lines.append((0, .42 + .035 * k, '2FD3C2', random.uniform(3, 7), .010))
    for k in range(3): lines.append((0, 2.05 + .03 * k, 'FFFFFF', random.uniform(2, 6), .007))
    for k in range(3): lines.append((.02, .22 + .03 * k, 'FF4632', random.uniform(2, 5), .008))
    for o, z, c, p, r in lines: tube(track(.55 + o, z), r, mat('e', 'FFFFFF', 0, .5, 0, c, p))
    for side in (1.1, 2.3): tube(track(side, .02), .03, mat('rail', '8A9496', 1, .25))
    for k in range(7): area((-2.6 + 5.2 * ((2 + 6 * k) / 30) ** 2, 2 + 6 * k, 3.3), (-1.5, 2 + 6 * k, 0), .5, 12, 'CFE8FF')
    s = bpy.context.scene
    cam((-1.55, -3.4, 1.25) if not close else (-1.9, -3.0, 1.35), (3.5, 12, .95) if not close else (4.6, 9, 1.18), 25 if not close else 42)
    r = s.render; r.use_border = True; r.use_crop_to_border = True; r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = .137, .766, 0, .95
    shoot(f'/tmp/{name}.png')
go(2080, 2034, 'stage')
