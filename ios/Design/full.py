import sys; sys.path.insert(0,'/home/claude/suit/art')
import tie; from lib import *
tie.X0, tie.Y0, tie.W, tie.H = -200, -40, 400, 160
tie.build(1.0); 
for o in list(bpy.data.objects):
    if o.name.startswith('shirt'): bpy.data.objects.remove(o)
camera(-200, -40, 400, 160, 3); render('/home/claude/suit/out/bow.png', 48)
