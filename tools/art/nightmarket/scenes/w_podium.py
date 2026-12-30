market((0,13,4.8),3.8)
WW=[(-1.75,.75,'#dfe4f5'),(-.35,1.12,'#ffc21e'),(1.05,.52,'#e88a4c'),(2.45,.34,'#8f7cf2')]
for x,h,c in WW:
    box(mat(c,.35,coat=.4),1.3,1.3,h,(x,0,h/2),bev=.07);box(mat('#fff4e0',.4,coat=.2),1.36,1.36,.1,(x,0,h),bev=.04)
confetti(150,(-4,-2,1.4),(4.2,2.5,4.2),4)
from bpy_extras.object_utils import world_to_camera_view as wc
key((0,0,1.2),1.1);CC=camera((.35,-7.8,1.75),(.35,0,1.12),30,2.6,(0,-.3,1.3));bpy.context.view_layer.update()
bpy.context.scene.render.resolution_x=1920;bpy.context.scene.render.resolution_y=1080
import json
def q(v):r=wc(bpy.context.scene,CC,Vector(v));return (round(r.x,4),round(1-r.y,4))
json.dump({n:dict(label=q((WW[m][0],-.66,WW[m][1]*.5)),top=q((WW[m][0],-.3,WW[m][1]+.05))) for n,m in((2,0),(1,1),(3,2),(4,3))},open('/tmp/pm/o/w_podium.json','w'))
