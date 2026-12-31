
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini()
from items import Speaker,Drum
def put_(f,loc,s,rot=0):
    b=set(bpy.data.objects);f();r=[o for o in bpy.data.objects if o not in b and o.parent is None][0];r.location=loc;r.scale=(s,s,s)
put_(Speaker,(-1.05,.1,.68),.55);put_(Speaker,(1.05,.1,.68),.55);put_(Drum,(.0,-.62,.42),.34)
make('orang','up','up',True,(0,-.1,.11),0,1.2);WIDE()