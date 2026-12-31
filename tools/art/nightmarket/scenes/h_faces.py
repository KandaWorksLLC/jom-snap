
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini();
for x,k,c,r in((-.62,'orang','#1e9bff',6),(.62,'tiger','#ff4d6d',-6)):
    e=empty((x,0,.92),(0,-r,0));w=mat('#ffffff',.4,coat=.3)
    box(mat(c,.6),1.02,.05,1.2,(0,.16,0),bev=.03,parent=e)
    for q in(-1,1):box(w,.1,.16,1.3,(q*.53,-.02,0),bev=.03,parent=e);box(w,1.18,.19,.1 if q>0 else .22,(0,-.02,q*.62),bev=.03,parent=e)
    m=make(k,'up','wave',True,(0,-.02,-.98),0,1.22,r*1.2);m.parent=e
WIDE()