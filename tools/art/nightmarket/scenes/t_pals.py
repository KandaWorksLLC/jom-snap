mini()
for x,c,k,z in((-.92,'#ff4d6d','kancil',.30),(0,'#1e9bff','tiger',.46),(.92,'#ffc21e','bear',.24)):
    y=-.15;cyl(mat(c,.35,coat=.5),.36,.46,.62,(x,y,.42),bev=.05);torus(mat('#fff4e0',.4,coat=.3),.45,.07,(x,y,.74));make(k,'up','up',True,(x,y+.05,z),0,.98)
tcam(.86,27)