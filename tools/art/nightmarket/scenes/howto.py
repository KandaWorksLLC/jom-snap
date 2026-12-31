
dusk();ground('#6a3fa0',.35);hills()
for i,(x,c) in enumerate(((-2.25,'#1e9bff'),(0,'#f4504e'),(2.25,'#ffc21e'))):
    cyl(mat('#ffe2b8',.4,coat=.2),1.02,1.05,.16,(x,0,.08),bev=.05);cyl(mat(c,.4,coat=.3),1.1,1.13,.1,(x,0,.05),bev=.04)
person(dict(WHO[1],h=1.45),'grab',(-2.15,0,.16));star((-2.72,-.12,1.92),.25,ring='#1e9bff')
person(dict(WHO[1],h=1.45),flip(POSE['lean']),(-.12,0,.16));durian((-.42,-.05,1.42),.34)
camera_toy((2.25,0,.16),.52)
for a in(-1,1):make('tiger' if a<0 else 'kancil','up','up',True,(2.25+a*.62,-.6,.16),-a*8,.55)
string((-5,1.5,3.1),(0,1.8,3.2),.45,7,.15);string((0,1.8,3.2),(5,1.5,3.1),.45,7,.15,seed=2);string((-6,4,3.5),(6,4,3.5),.5,26,.05,'bulb')
key((0,0,.9),1.0);camera((0,-8.2,1.7),(0,0,.80),33.3,3,(0,0,1))
