market(None);C=['#ff4d6d','#ffc21e','#1e9bff','#2fcb6b','#a45fe0']
for i in range(13):
    for j in range(5):c=C[(i*2+j*3)%5];box(mat(c,.25,e=.55 if (i+j)%2 else .1,coat=.6),.92,.92,.1,((i-6)*.95,(j-2.1)*.95,.05),bev=.03)
key();camera((0,-7.6,1.55),(0,0,1.36),30)
