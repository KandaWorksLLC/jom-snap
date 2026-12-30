mini();e=empty((0,.55,1.0),(0,0,0),1.0);pts=[]
for i in range(11):a=math.pi/2+i*math.pi/5;r=1.05 if i%2==0 else .60;pts.append((r*math.cos(a),0,r*math.sin(a)))
for a,b in zip(pts,pts[1:]):curve(mat('#ffd84a',.3,e=1.5),[a,b],.055,e)
make('tiger','out','out',True,(-.5,-.2,.11),8,.92);make('bear','out','out',True,(.5,-.2,.11),-8,.92);make('kancil','up','up',True,(0,.05,.83),0,.82);tcam(.92,28)