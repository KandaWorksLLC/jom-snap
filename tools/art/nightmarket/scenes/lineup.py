dusk();ground('#c98a5a',.5)
for i,k in enumerate(CAST):make(k,'down' if i%2 else 'up','up' if i%3 else 'wave',i%2==0,((i-2.5)*.95,0,0),0)
key((0,0,.4),.6);camera((0,-6.2,1.35),(0,0,.55),18)
