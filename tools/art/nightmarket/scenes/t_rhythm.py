mini()
from items import Speaker,Drum
def put_(f,loc,s,rot=0):
    b=set(bpy.data.objects);f();r=[o for o in bpy.data.objects if o not in b and o.parent is None][0];r.location=loc;r.scale=(s,s,s)
put_(Speaker,(-1.05,.1,.68),.55);put_(Speaker,(1.05,.1,.68),.55);put_(Drum,(.0,-.62,.42),.34)
make('orang','up','up',True,(0,-.1,.11),0,1.2);tcam(.78)