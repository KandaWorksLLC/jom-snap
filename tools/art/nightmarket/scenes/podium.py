
market((0,13,4.8),3.8)
WW=[(-1.75,.75,'#ff4d6d',1,'kancil'),(-.35,1.12,'#1e9bff',0,'tapir'),(1.05,.52,'#ffc21e',2,'hornbill'),(2.3,.34,'#2fcb6b',3,'orang')]
for x,h,c,i,k in WW:
    box(mat(c,.35,coat=.4),1.3,1.3,h,(x,0,h/2),bev=.07);box(mat('#fff4e0',.4,coat=.2),1.36,1.36,.1,(x,0,h),bev=.04)
    photo(f'/tmp/pm/o/_p{i}.png',(x,.1,h+.05+.62),.95,(-5,0,(-3,2,-2,3)[i]));make(k,'up','up',True,(x+.44,-.42,h+.05),-6,.62)
trophy((-.93,-.42,1.17),.62)
confetti(150,(-4,-2,1.4),(4.2,2.5,4.2),4)
from bpy_extras.object_utils import world_to_camera_view as wc
key((0,0,1.2),1.1);CC=camera((.25,-7.8,1.75),(.25,0,1.12),30,2.6,(0,-.3,1.3));bpy.context.view_layer.update()
bpy.context.scene.render.resolution_x=1920;bpy.context.scene.render.resolution_y=1080
import json;json.dump({['2','1','3','4'][n]:(lambda q:(q.x,1-q.y))(wc(bpy.context.scene,CC,Vector((WW[m][0],-.66,WW[m][1]*.5)))) for n,m in((0,1),(1,0),(2,2),(3,3))},open('/tmp/pm/o/podium.json','w'))
