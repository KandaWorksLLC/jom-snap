
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini();e=empty((0,.55,1.0),(0,0,0),1.0);pts=[]
for i in range(11):a=math.pi/2+i*math.pi/5;r=1.05 if i%2==0 else .60;pts.append((r*math.cos(a),0,r*math.sin(a)))
for a,b in zip(pts,pts[1:]):curve(mat('#ffd84a',.3,e=1.5),[a,b],.055,e)
make('tiger','out','out',True,(-.5,-.2,.11),8,.92);make('bear','out','out',True,(.5,-.2,.11),-8,.92);make('kancil','up','up',True,(0,.05,.83),0,.82);WIDE()