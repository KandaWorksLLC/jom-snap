mini(st=False);box(mat('#fff8ec',.7),2.5,.08,1.75,(0,.55,1.0),bev=.04);box(mat('#a8683a',.6),2.7,.06,1.95,(0,.62,1.0),bev=.05);rr=random.Random(4)
for x,z,q,c in((-.8,1.35,.3,'#ff3b6a'),(.75,1.4,.32,'#1e9bff'),(-.95,.6,.24,'#ffc21e'),(.98,.68,.25,'#2fcb6b'),(0,1.62,.2,'#a45fe0')):
    m=mat(c,.2,coat=.8);sph(m,(x,.5,z),(q,.05,q))
    for k in range(9):a=k*.7+rr.random()*.3;d=q*(1+rr.random()*.55);s=q*(.16+rr.random()*.2);sph(m,(x+d*math.cos(a),.5,z+d*math.sin(a)),(s,.045,s));curve(m,[(x,.5,z),(x+d*math.cos(a),.5,z+d*math.sin(a))],s*.55)
make('bear','up','wave',True,(0,-.3,.11),0,1.15)
for x,c in((-.98,'#ff3b6a'),(1.0,'#1e9bff')):cyl(mat('#f4f4ff',.3,metal=.3),.18,.2,.32,(x,-.45,.27),bev=.02);cyl(mat(c,.15,coat=.9),.165,.165,.03,(x,-.45,.44))
tcam(.85,27)