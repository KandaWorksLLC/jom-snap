import sys
from PIL import Image
L=sys.argv[1:];s=Image.new('RGB',(2000,200*((len(L)+9)//10)),'#8fb0d8')
for i,n in enumerate(L):
    try:q=Image.open(f'/tmp/pm/i/{n}.png').convert('RGBA').resize((200,200));s.paste(q,(i%10*200,i//10*200),q)
    except Exception as e:print(n,e)
s.save('/tmp/pm/sheet.png')
