
def WIDE():
    for x,c,r,v in((-4.6,'#ffc21e',22,3),(4.6,'#5a7bff',-22,4)):stall((x,3.0,0),r,c,2.2,v)
    for i in(-1,1):string((i*3,1.6,2.35),(i*6.5,1.2,2.7),.3,5,.15,seed=5+i)
    lantern((-2.5,.6,1.9),.2,LC[0],.6);lantern((2.6,.7,2.0),.2,LC[2],.6)
    key((0,0,.7),1.05);camera((0,-5.6,1.15),(0,0,.42),38,2.6,(0,-.2,.7))
mini(L=False)
def f(p):
    x,z=p[...,0],p[...,2];q=np.stack([np.abs(x)-1.12,np.abs(z-.78)-.70],-1);b=np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0)-.08
    Q=np.stack([x,0*x,z],-1);h=np.minimum.reduce([np.linalg.norm(Q-np.array((0,0,.98)),axis=-1)-.33,cap(Q,(0,0,.3),(0,0,.7),.27),cap(Q,(0,0,.6),(-.62,0,1.12),.13),cap(Q,(0,0,.6),(.62,0,1.12),.13),cap(Q,(0,0,.4),(-.2,0,.0),.15),cap(Q,(0,0,.4),(.2,0,.0),.15)])
    return np.maximum(np.maximum(b,-h),np.abs(p[...,1])-.13)
def pw(v):
    c=P0(v,'#ff5fa0');return put(c,np.abs(((v[:,0]+v[:,2])%.5)-.25)-.11,'#ffc21e',.01)
obj(sculpt('wall',[(0,f)],pw,(-1.25,-.2,-.02),(1.25,.2,1.62),.0125,mat('#ffffff',.55,coat=.2,attr=True)),(0,-.05,.11));make('orang','up','up',True,(0,.35,.14),0,1.12);box(mat('#5a7bff',.6),1,.05,1.3,(0,1.1,.7)).scale=(1.6,1,1);WIDE()