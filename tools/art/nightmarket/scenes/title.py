
market((-3.4,12,4.2),3.4,z=0)
stage(4.3,2.3,.3)
camera_toy((0,1.05,.11),.82)
for k,x,y,l,r,rt in(('orang',-2.75,.15,'down','wave',14),('tapir',-1.72,-.75,'up','up',8),('tiger',-.62,-1.05,'down','wave',3),('kancil',.55,-1.05,'up','up',-3),('hornbill',1.68,-.75,'up','down',-10),('bear',2.72,.15,'up','up',-14)):make(k,l,r,True,(x,y,.11),rt,1.12)
key((0,0,.8),1.1);camera((0,-8.4,1.75),(0,0,1.42),29,2.4,(0,-1,.8))
