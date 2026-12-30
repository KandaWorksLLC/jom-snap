mini();
for x,k,c,r in((-.62,'orang','#1e9bff',6),(.62,'tiger','#ff4d6d',-6)):
    e=empty((x,0,.92),(0,-r,0));w=mat('#ffffff',.4,coat=.3)
    box(mat(c,.6),1.02,.05,1.2,(0,.16,0),bev=.03,parent=e)
    for q in(-1,1):box(w,.1,.16,1.3,(q*.53,-.02,0),bev=.03,parent=e);box(w,1.18,.19,.1 if q>0 else .22,(0,-.02,q*.62),bev=.03,parent=e)
    m=make(k,'up','wave',True,(0,-.02,-.98),0,1.22,r*1.2);m.parent=e
tcam(.9,24)