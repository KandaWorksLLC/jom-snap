mini();b=mat('#ff3f86',.35,e=.4,coat=.5)
for y in(-.35,.3):curve(b,[(-1.35,y,.42),(1.35,y,.42)],.035)
for x in(-1.35,1.35):
    for y in(-.35,.3):cyl(mat('#fff0dc',.4),.07,.08,.75,(x,y,.4));sph(mat('#ffc21e',.3,coat=.6),(x,y,.82),.12)
make('hornbill','up','up',True,(0,-.05,.72),0,1.05,6);tcam(.95,27)