
market(None);n=9;C=['#ff4d6d','#ffc21e','#1e9bff','#2fcb6b','#a45fe0']
for i in range(9):
    for j in range(4):c=C[(i*2+j*3)%5];box(mat(c,.25,e=.55 if (i+j)%2 else .1,coat=.6),.92,.92,.1,((i-4)*.95,(j-1.2)*.95,.05),bev=.03)
make('tiger','down','down',False,(0,3.0,.1),180,3.1)
cyl(mat('#ff4d6d',.4,coat=.3),1.5,1.55,.22,(0,3.0,.05),bev=.05)
G=.1
person(0,'cheer',(-2.35,0,G));person(1,'cheer',(-1.0,-.4,G),h=1.3);person(2,'wave',(.55,-.1,G));person(3,'cheer',(1.95,-.3,G))
key((0,0,1.2),1.1);light('AREA',(0,-3,6),(0,3,1.6),500,'#fff1dc',2);camera((0,-7.6,1.6),(0,0,1.42),32,2.8,(0,0,1.3))
