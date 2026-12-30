
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini()
for x,c,k,z in((-.92,'#ff4d6d','kancil',.30),(0,'#1e9bff','tiger',.46),(.92,'#ffc21e','bear',.24)):
    y=-.15;cyl(mat(c,.35,coat=.5),.36,.46,.62,(x,y,.42),bev=.05);torus(mat('#fff4e0',.4,coat=.3),.45,.07,(x,y,.74));make(k,'up','up',True,(x,y+.05,z),0,.98)
WIDE()