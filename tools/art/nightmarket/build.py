import json,sys,os,html
from PIL import Image
O='/tmp/pm/o/';PUB=len(sys.argv)>1
U=json.load(open('/tmp/pm/ui/urls.json')) if PUB else {}
def img(n): return U[n] if PUB else '/out/web/'+n
PC=['#1587E8','#E8375A','#FFC21A','#1FA957'];PT=['#fff','#fff','#20254A','#fff']
NM=['Dad','Mia','Mum','Leo'];BD=['tapir','kancil','hornbill','orang']
INK='#20254A';RED='#F23B2F'
def heads(n,c):
    r=[]
    for i in range(c):
        m=Image.open(f'{O}{n}.m{i}.png').convert('L').resize((1920,1080));b=m.getbbox()
        hc=m.crop((b[0],b[1],b[2],b[3]))
        r.append(((b[0]+b[2])/2,b[1],b))
    return r
IC={'pause':'<rect x="5" y="4" width="5" height="16" rx="2"/><rect x="14" y="4" width="5" height="16" rx="2"/>','play':'<path d="M7 4.5v15a1.5 1.5 0 0 0 2.3 1.3l11.5-7.5a1.5 1.5 0 0 0 0-2.6L9.300 3.200A1.500 1.500 0 0 0 7 4.500z"/>',
'check':'<path d="M5 12.500l4.500 4.500L19 7.500" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>','left':'<path d="M15 5l-7 7 7 7" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>','right':'<path d="M9 5l7 7-7 7" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>',
'again':'<path d="M19 12a7 7 0 1 1-2.200-5.100M17.500 3v4.500H13" fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round"/>','grid':'<rect x="4" y="4" width="7" height="7" rx="2"/><rect x="13" y="4" width="7" height="7" rx="2"/><rect x="4" y="13" width="7" height="7" rx="2"/><rect x="13" y="13" width="7" height="7" rx="2"/>',
'skip':'<path d="M5 5v14l9-7zM16 5h3.500v14H16z" stroke="currentColor" stroke-width="1.500" stroke-linejoin="round"/>','sound':'<path d="M4 9v6h4l5 4V5L8 9z" stroke="currentColor" stroke-width="1.500" stroke-linejoin="round"/><path d="M16.500 8.500a5 5 0 0 1 0 7M19 6a8.500 8.500 0 0 1 0 12" fill="none" stroke="currentColor" stroke-width="2.200" stroke-linecap="round"/>','people':'<circle cx="8.500" cy="8" r="3.500"/><circle cx="16.500" cy="9" r="2.800"/><path d="M2.500 19c0-4 2.500-6 6-6s6 2 6 6zM16 19h5.500c0-3.500-2-5.500-5-5.500-.7 0-1.300.1-1.900.3C15.600 15 16 17 16 19z"/>',
'cam':'<path d="M4 7h3.500L9 4.500h6L16.500 7H20a1.500 1.500 0 0 1 1.500 1.500V18a1.500 1.500 0 0 1-1.500 1.500H4A1.500 1.500 0 0 1 2.500 18V8.500A1.500 1.500 0 0 1 4 7z"/><circle cx="12" cy="13" r="3.600" fill="#fff"/>','hand':'<path d="M7 11V6.200a1.600 1.600 0 0 1 3.200 0V10 4.600a1.600 1.600 0 0 1 3.200 0V10 6a1.600 1.600 0 0 1 3.200 0v5-2.200a1.500 1.500 0 0 1 3 0V15c0 4-2.600 6.500-6.300 6.500-3 0-4.700-1.300-6.200-4L4 12.800c-.9-1.500 1-3 2.300-1.700z"/>'}
def ic(n,s,c='currentColor'): return f'<svg aria-hidden="true" width="{s}" height="{s}" viewBox="0 0 24 24" fill="currentColor" style="color:{c};flex:none;display:block">{IC[n]}</svg>'
def buddy(i,s,ring=True): return f'<div style="width:{s}px;height:{s}px;border-radius:50%;background:{PC[i]};overflow:hidden;flex:none;box-sizing:border-box;border:{max(3,s//18)}px solid #fff"><img src="{img("b_"+BD[i]+".png")}" alt="{BD[i]} buddy" style="width:100%;height:100%;object-fit:cover;display:block;transform:scale(1.08) translateY(6%)"></div>'
def ring(s,p,c,w=16,track='rgba(255,255,255,.55)'):
    r=(s-w)/2;C=2*3.14159*r
    return f'<svg aria-hidden="true" width="{s}" height="{s}" viewBox="0 0 {s} {s}" style="position:absolute;inset:0;transform:rotate(-90deg)"><circle cx="{s/2}" cy="{s/2}" r="{r}" fill="none" stroke="{track}" stroke-width="{w}"/><circle cx="{s/2}" cy="{s/2}" r="{r}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-dasharray="{C*p:.0f} {C:.0f}"/></svg>'
def pointer(x,y,i=0,p=.62,s=132): return f'<div style="position:absolute;left:{x-s/2}px;top:{y-s/2}px;width:{s}px;height:{s}px"><div style="position:absolute;inset:0;border-radius:50%;background:#fff;box-shadow:0 10px 24px rgba(20,25,60,.35)"></div>{ring(s,p,PC[i],14,"#D9DDEE")}<div style="position:absolute;left:19px;top:19px">{buddy(i,s-38)}</div></div>'
def bg(n,alt): return f'<img src="{img(n)}" alt="{alt}" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover">'
SH='box-shadow:0 12px 0 rgba(24,28,70,.16)'
def tag(i,x,y,extra=''): return f'<div style="position:absolute;left:{x:.0f}px;top:{y:.0f}px;transform:translate(-50%,-100%);display:flex;align-items:center;gap:12px;background:{PC[i]};color:{PT[i]};border-radius:60px;padding:6px 26px 6px 6px;font-size:36px;white-space:nowrap">{buddy(i,62)}{NM[i]}{extra}</div>'
def pop(x,y,t,c='#fff',tc=INK,s=64): return f'<div style="position:absolute;left:{x:.0f}px;top:{y:.0f}px;transform:translate(-50%,-50%) rotate(-5deg);background:{c};color:{tc};border-radius:28px;padding:2px 26px 6px;font-size:{s}px;box-shadow:0 8px 0 rgba(24,28,70,.22)">{t}</div>'
def score(ps): return '<div style="position:absolute;right:48px;top:44px;display:flex;gap:16px">'+''.join(f'<div style="display:flex;align-items:center;gap:14px;background:#fff;border-radius:60px;padding:7px 30px 7px 7px;{SH}">{buddy(i,74).replace("border:4px solid #fff","border:0")}<span style="font-size:50px;line-height:1">{v}</span></div>' for i,v in ps)+'</div>'
def rounds(n,name,t=6): return f'<div style="position:absolute;left:48px;top:44px;background:#fff;border-radius:44px;padding:0 34px;height:88px;display:flex;align-items:center;gap:26px;{SH}"><span style="font-size:38px">{name}</span><div role="img" aria-label="Round {n} of {t}" style="display:flex;gap:10px">'+''.join(f'<span style="width:{40 if k==n-1 else 20}px;height:20px;border-radius:10px;background:{RED if k==n-1 else (INK if k<n-1 else "#D5D9EA")}"></span>' for k in range(t))+'</div></div>'
def joom(n,y=930):
    s='<span>J</span>'+''.join(f'<svg aria-hidden="true" width="92" height="92" viewBox="0 0 92 92" style="margin:0 -2px"><circle cx="46" cy="46" r="42" fill="#fff"/><circle cx="46" cy="46" r="31" fill="{"#20254A" if k<n else "#C9CEE3"}"/><circle cx="46" cy="46" r="19" fill="{"#3E63E8" if k<n else "#DDE1F0"}"/><circle cx="38" cy="38" r="7" fill="#fff"/></svg>' for k in range(6))+'<span>m</span>'
    return f'<div role="img" aria-label="Jooom, the snapshot is coming" style="position:absolute;left:0;right:0;top:{y}px;display:flex;justify-content:center"><div style="display:flex;align-items:center;gap:6px;background:{RED};color:#fff;border-radius:70px;padding:0 48px 4px;height:124px;font-size:104px;line-height:1;box-shadow:0 12px 0 #B3221B">{s}</div></div>'
def logo(w):
    def L(t,x,y,r,f): return f'<text x="{x}" y="{y}" transform="rotate({r} {x} {y})" text-anchor="middle" fill="{f}">{t}</text>'
    letters=[('J',150,250,-6),('m',470,250,4)];l2=[('S',694,268,-5),('n',841,268,3),('a',985,268,-3),('p',1128,268,3),('!',1240,262,8)]
    g=''.join(L(*a,'{A}') for a in letters)+''.join(L(*a,'{B}') for a in l2)
    def lay(a,b,st,sw,dy=0,cam=''): return f'<g transform="translate(0 {dy})" stroke="{st}" stroke-width="{sw}" stroke-linejoin="round">{g.replace("{A}",a).replace("{B}",b)}<circle cx="292" cy="190" r="74" fill="{a}"/></g>'
    lens='<circle cx="292" cy="190" r="76" fill="#F23B2F"/><circle cx="292" cy="190" r="56" fill="#fff"/><circle cx="292" cy="190" r="45" fill="#20254A"/><circle cx="292" cy="190" r="29" fill="#3E63E8"/><circle cx="278" cy="175" r="11" fill="#fff"/>'
    return f'<svg role="img" aria-label="Jom Snap!" width="{w}" height="{w*400/1360:.0f}" viewBox="0 0 1360 400" style="display:block;overflow:visible;font-family:\'M PLUS Rounded 1c\',sans-serif;font-weight:900;font-size:230px">'+lay('#1B2150','#1B2150','#1B2150',62,14)+lay('#1B2150','#1B2150','#1B2150',62)+lay('#fff','#fff','#fff',34)+lay('#F23B2F','#FFB400','none',0)+lens+'</svg>'
S={}
# ---------- title
S['Main']=('Title',1920,1080,bg('title.jpg','Six Malaysian animals wave from a night market stage in front of a giant red camera')+f'''
<h1 style="position:absolute;left:445px;top:44px;margin:0">{logo(1030)}</h1>
<a href="Players.dc.html" style="position:absolute;left:50%;bottom:44px;transform:translateX(-50%);display:flex;align-items:center;gap:22px;background:#fff;color:{INK};border-radius:80px;padding:16px 56px 18px 24px;font-size:52px;white-space:nowrap;box-shadow:0 12px 0 rgba(24,28,70,.25)"><span style="width:84px;height:84px;border-radius:50%;background:{RED};display:flex;align-items:center;justify-content:center">{ic("hand",54,"#fff")}</span>Raise a hand to play</a>''')
# ---------- players
def players():
    h=heads('players',4);s=bg('players.jpg','The living room camera picture with four outlined players and one person watching')
    s+=f'<h1 style="position:absolute;left:48px;top:44px;margin:0;background:#fff;border-radius:44px;padding:10px 40px 16px;font-size:60px;line-height:1.2;{SH}">Who’s playing?</h1>'
    for i in range(4): s+=tag(i,h[i][0],h[i][1]-26)
    w=heads('players',5)[4];s+=f'<div style="position:absolute;left:{w[0]+14:.0f}px;top:{w[1]-22:.0f}px;transform:translate(-50%,-100%);background:#fff;color:#545B7D;border-radius:40px;padding:6px 26px 9px;font-size:30px">Watching</div>'
    s+='<div style="position:absolute;left:48px;bottom:44px;display:flex;gap:18px">'
    for i in range(4): s+=f'<div style="width:316px;box-sizing:border-box;display:flex;align-items:center;gap:16px;background:#fff;border-radius:44px;padding:16px 18px;{SH}">{buddy(i,98)}<div style="flex:1"><div style="font-size:42px;line-height:1.1">{NM[i]}</div><div style="font-size:26px;color:#3C4468;font-weight:800">{BD[i].capitalize()}</div></div><span style="width:44px;height:44px;border-radius:50%;background:#1FA957;display:flex;align-items:center;justify-content:center">{ic("check",30,"#fff")}</span></div>'
    s+=f'</div><a href="Pick.dc.html" style="position:absolute;right:48px;bottom:44px;height:130px;box-sizing:border-box;display:flex;align-items:center;gap:20px;background:{RED};color:#fff;border-radius:65px;padding:0 52px 6px;font-size:56px;box-shadow:0 12px 0 #B3221B">Let’s play!</a>'
    s+=pointer(1850,880,0,.7);return s
# ---------- picker
G=[('party','Party Mix'),('dodge','Dodge & Grab'),('tug','Tug of War'),('statue','Statue Tag'),('wall','Hole in the Wall')]
def pick():
    s=bg('hero.jpg','A tiger and a mousedeer pull a rope against a bear and a hornbill over a mud pit, with an animal crowd cheering')
    s+=f'''<div style="position:absolute;left:48px;top:44px;width:680px;box-sizing:border-box;background:#fff;border-radius:56px;padding:24px 44px 34px;{SH}"><h1 style="margin:0;font-size:80px;line-height:1.05;letter-spacing:-1px">Tug of War</h1><p style="margin:6px 0 18px;font-size:34px;line-height:1.3;font-weight:800;color:#3C4468">Drag the other team into the mud!</p><div style="display:flex;gap:14px"><span style="display:flex;align-items:center;gap:10px;background:#E9ECF7;border-radius:40px;padding:8px 24px 10px 18px;font-size:30px">{ic("people",36)}1 to 4</span><span style="display:flex;align-items:center;gap:10px;background:{INK};color:#fff;border-radius:40px;padding:8px 26px 10px;font-size:30px">New</span></div></div>'''
    s+='<div style="position:absolute;right:48px;top:44px;display:flex;align-items:center;gap:10px;background:#fff;border-radius:60px;padding:10px 14px;'+SH+'">'+''.join(buddy(i,76) for i in range(4))+'</div>'
    s+=f'<button aria-label="More games to the left" style="position:absolute;left:36px;bottom:112px;width:112px;height:112px;border-radius:50%;border:0;background:#fff;display:flex;align-items:center;justify-content:center;{SH}">{ic("left",64,INK)}</button><button aria-label="More games to the right" style="position:absolute;right:36px;bottom:112px;width:112px;height:112px;border-radius:50%;border:0;background:#fff;display:flex;align-items:center;justify-content:center;{SH}">{ic("right",64,INK)}</button>'
    s+='<div style="position:absolute;left:176px;right:176px;bottom:44px;height:370px;display:flex;align-items:flex-end;justify-content:space-between">'
    hr={'dodge':'HowTo.dc.html','tug':'TugLive.dc.html','statue':'StatueLive.dc.html'}
    for k,n in G:
        on=k=='tug';w,h=(400,300) if on else (270,204)
        t='a' if k in hr else 'div';a=f' href="{hr[k]}"' if k in hr else ''
        s+=f'<{t}{a} style="display:block;width:{w}px;color:{INK};background:#fff;border-radius:{48 if on else 38}px;padding:{12 if on else 9}px;box-sizing:border-box;box-shadow:{"0 0 0 12px "+PC[0]+",0 24px 40px rgba(24,28,70,.35)" if on else "0 12px 0 rgba(24,28,70,.16)"}"><img src="{img("t_"+k+".jpg")}" alt="" style="display:block;width:100%;height:{h-56 if on else h-50}px;object-fit:cover;object-position:50% 60%;border-radius:{36 if on else 30}px"><div style="text-align:center;font-size:{44 if on else 28}px;line-height:1.2;padding:{8 if on else 7}px 0 {6 if on else 6}px;white-space:nowrap">{html.escape(n)}</div></{t}>'
    return s+'</div>'+pointer(1172,700,0,.62)
# ---------- how to
def howto():
    s=bg('howto.jpg','Three round stages: a child reaching for a star, the same child leaning away from an angry durian in a red and white ring, and a red camera')
    s+=f'<div style="position:absolute;left:0;right:0;top:44px;text-align:center"><h1 style="display:inline-block;margin:0;background:#fff;color:{INK};border-radius:60px;padding:4px 60px 14px;{SH};font-size:84px;line-height:1.2">Dodge &amp; Grab</h1></div>'
    pts=[(408,'Grab your stars','Your color, +2 each',PC[0]),(960,'Dodge the durians','A bump costs points',RED),(1512,'Freeze for the snap','Hold still and smile',INK)]
    for x,a,b,c in pts: s+=f'<div style="position:absolute;left:{x-250}px;width:500px;top:800px;text-align:center"><div style="display:inline-block;background:#fff;border-radius:44px;padding:16px 34px 22px;{SH}"><div style="font-size:42px;line-height:1.2;white-space:nowrap">{a}</div><div style="font-size:32px;font-weight:800;color:#3C4468;white-space:nowrap">{b}</div></div></div>'
    s+=f'<a href="DodgeLive.dc.html" style="position:absolute;left:50%;transform:translateX(-50%);bottom:28px;display:flex;align-items:center;gap:18px;color:#fff;font-size:44px"><span style="position:relative;width:96px;height:96px;display:flex;align-items:center;justify-content:center;font-size:54px">{ring(96,.62,"#fff",10,"rgba(0,0,0,.22)")}<span style="position:relative;top:-3px">3</span></span>Get ready</a>'
    return s
def dodge(n):
    h=heads('dodge',3);s=bg(n,'Three outlined players dodge durians in red and white rings and reach for stars')
    s+=rounds(3,'Dodge &amp; Grab')+score([(0,14),(1,11),(2,9)])
    b=h[0][2];s+=pop(b[0]+225,b[1]-10,'+2',PC[0],'#fff',72)
    return s+joom(3)
def tug():
    s=bg('tug.jpg','Two teams of two pull a rope across a mud pit in front of an animal crowd')
    s+=f'<div style="position:absolute;left:48px;top:44px;display:flex;align-items:center;gap:10px;background:{PC[0]};color:#fff;border-radius:64px;padding:10px 40px 12px 12px;font-size:48px;box-shadow:0 12px 0 rgba(24,28,70,.22)">{buddy(0,84)}{buddy(1,84)}<span style="margin-left:10px">Blue</span></div>'
    s+=f'<div style="position:absolute;right:48px;top:44px;display:flex;align-items:center;gap:10px;background:{PC[1]};color:#fff;border-radius:64px;padding:10px 12px 12px 40px;font-size:48px;box-shadow:0 12px 0 rgba(24,28,70,.22)"><span style="margin-right:10px">Red</span>{buddy(3,84)}{buddy(2,84)}</div>'
    s+=f'<div style="position:absolute;left:805px;top:36px;width:310px;height:310px"><div style="position:absolute;inset:0;border-radius:50%;border:12px solid rgba(255,255,255,.6);box-sizing:border-box"></div><div style="position:absolute;inset:30px;border-radius:50%;border:12px solid #fff;box-sizing:border-box"></div><div style="position:absolute;inset:52px;border-radius:50%;background:{RED};color:#fff;display:flex;align-items:center;justify-content:center;font-size:78px;box-shadow:0 10px 0 #B3221B"><span style="position:relative;top:-4px">Pull!</span></div></div>'
    # win track
    s+=f'<div role="img" aria-label="Blue is ahead" style="position:absolute;left:560px;width:800px;bottom:56px;height:60px"><div style="position:absolute;inset:14px 0;border-radius:20px;background:linear-gradient(90deg,{PC[0]} 0 39%,{PC[1]} 39%);border:6px solid #fff;box-sizing:content-box;margin:-6px"></div><div style="position:absolute;left:39%;top:-18px;width:96px;height:96px;margin-left:-48px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center;box-shadow:0 8px 0 rgba(24,28,70,.25)"><div style="width:44px;height:52px;background:#FFC21A;border-radius:8px"></div></div></div>'
    return s
def statue():
    h=heads('statue',4);s=bg('statue.jpg','Four outlined players dance on a glowing floor in front of a giant tiger that has its back turned')
    s+=rounds(2,'Statue Tag')+score([(0,6),(1,7),(2,4),(3,7)])
    s+=f'<div style="position:absolute;left:48px;bottom:36px;display:flex;align-items:center;gap:0;background:#fff;border-radius:44px;padding:10px 38px 10px 10px;{SH}"><div style="width:136px;height:136px;border-radius:36px;background:#FFC21A;overflow:hidden"><img src="{img("coach.png")}" alt="The move to copy: both arms up" style="width:100%;height:100%;object-fit:contain"></div><div style="padding-left:22px"><div style="font-size:50px;line-height:1.1">Arms up!</div><div style="display:flex;gap:10px;margin-top:10px">'+''.join(f'<span style="width:34px;height:34px;border-radius:50%;background:{RED if k<3 else "#D5D9EA"}"></span>' for k in range(4))+'</div></div></div>'
    for i in (0,1,3): s+=pop(h[i][0],h[i][1]-44,'+1',PC[i],PT[i],58)
    s+=f'<div style="position:absolute;right:48px;bottom:36px;background:{INK};color:#fff;border-radius:52px;padding:20px 44px 26px;font-size:46px;box-shadow:0 12px 0 rgba(10,10,40,.3)">Tiger’s not looking. Dance!</div>'
    return s
def snap():
    s=f'<div style="position:absolute;inset:0;background:{RED}"></div><svg aria-hidden="true" width="1920" height="1080" viewBox="0 0 1920 1080" style="position:absolute;inset:0"><g fill="none" stroke="#D92D22" stroke-width="70"><circle cx="960" cy="470" r="620"/><circle cx="960" cy="470" r="800"/><circle cx="960" cy="470" r="980"/></g></svg>'
    s+=f'<div style="position:absolute;left:330px;top:34px;width:1260px;height:812px;background:#fff;border-radius:26px;transform:rotate(-1.6deg);box-shadow:0 30px 60px rgba(80,0,0,.4)"><img src="{img("dodge.jpg")}" alt="The snapshot: three players frozen mid-dodge" style="position:absolute;left:28px;top:28px;width:1204px;height:677px;object-fit:cover;border-radius:10px"><h1 style="position:absolute;left:40px;bottom:18px;margin:0;font-size:62px;line-height:1">Snap!</h1><div style="position:absolute;right:40px;bottom:22px;font-size:38px;font-weight:800;color:#3C4468">Round 3</div></div>'
    s+=pop(1200,150,'Bump! −3',RED,'#fff',54).replace('box-shadow','border:6px solid #fff;box-shadow')
    L=[(0,'1 star, no bumps','+6'),(1,'No bumps','+4'),(2,'1 star, 1 bump','+1')]
    s+='<div style="position:absolute;left:48px;right:48px;bottom:40px;display:flex;gap:24px">'
    for i,t,v in L: s+=f'<div style="flex:1;display:flex;align-items:center;gap:20px;background:#fff;border-radius:52px;padding:16px 36px 16px 18px;box-shadow:0 12px 0 #B3221B">{buddy(i,104)}<div style="flex:1"><div style="font-size:42px;line-height:1.1">{NM[i]}</div><div style="font-size:30px;font-weight:800;color:#3C4468;white-space:nowrap">{t}</div></div><div style="font-size:74px;line-height:1;color:{"#C4231A" if v[0]!="+" else INK}">{v}</div></div>'
    s+='</div><a href="Winner.dc.html" aria-label="Next: the winner" style="position:absolute;right:48px;top:44px;width:112px;height:112px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center;box-shadow:0 12px 0 #B3221B">'+ic('right',64,INK)+'</a>'
    return s
def winner():
    s=bg('podium.jpg','The players’ snapshots stand on a winners’ podium with their animal buddies, a gold trophy and confetti')
    s+=f'<div style="position:absolute;left:0;right:0;top:32px;text-align:center"><h1 style="display:inline-block;margin:0;background:#fff;color:{INK};border-radius:60px;padding:4px 60px 14px;{SH};font-size:96px;line-height:1.2">Dad wins!</h1></div>'
    for x,y,v in PTS: s+=f'<div style="position:absolute;left:{x}px;top:{y}px;transform:translate(-50%,-50%);font-size:62px;line-height:1">{v}</div>'
    s+='<div style="position:absolute;left:0;right:0;bottom:40px;display:flex;justify-content:center;gap:28px">'
    for n,i,h,on in [('Play again','again','HowTo.dc.html',1),('Next stage','play','HowTo.dc.html',0),('Pick a game','grid','Pick.dc.html',0)]:
        s+=f'<a href="{h}" style="display:flex;align-items:center;gap:20px;height:128px;box-sizing:border-box;border-radius:64px;padding:0 56px 4px 40px;font-size:50px;background:{RED if on else "#fff"};color:{"#fff" if on else INK};box-shadow:0 12px 0 {"#B3221B" if on else "rgba(40,10,80,.35)"}">{ic(i,58)}{n}</a>'
    return s+'</div>'+pointer(470,878,0,.4)
PTS=[(960,650,'42'),(560,700,'38'),(1330,730,'31'),(1660,770,'27')]
_p=json.load(open(O+'podium.json'));PTS=[(_p[k][0]*1920,_p[k][1]*1080,v) for k,v in (('2','42'),('1','38'),('3','31'),('4','27'))]
def sw(on,big=False):
    # picture switch: game world | real room
    o='';n=[('dodge.jpg','Game world'),('roomdodge.jpg','Real room')]
    for k,(im,a) in enumerate(n):
        h=176 if big else 74
        o+=f'<button aria-pressed="{"true" if k==on else "false"}" style="border:0;font:inherit;padding:6px 6px 0;border-radius:26px;background:#fff;color:{INK};position:relative;box-shadow:{"0 0 0 5px "+PC[0] if k==on else "0 5px 0 rgba(24,28,70,.12)"}"><img src="{img(im)}" alt="" style="display:block;width:100%;height:{h}px;object-fit:cover;object-position:40% 60%;border-radius:20px"><span style="display:flex;align-items:center;justify-content:center;height:{56 if big else 36}px;font-size:{22 if big else 17}px">{a}</span>'
        if k==on:o+=f'<span style="position:absolute;right:-6px;top:-8px;width:36px;height:36px;border-radius:50%;background:{PC[0]};display:flex;align-items:center;justify-content:center;border:3px solid #fff">{ic("check",22,"#fff")}</span>'
        o+='</button>'
    return f'<div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px">{o}</div>'
PB='<div style="position:absolute;inset:0;background:#E6EAF6"></div>'
def remote():
    b=lambda i,t,c='#fff',tc=INK,sh='rgba(24,28,70,.12)':f'<button style="border:0;font:inherit;display:flex;align-items:center;justify-content:center;gap:10px;height:72px;border-radius:28px;background:{c};color:{tc};font-size:18px;white-space:nowrap;box-shadow:0 5px 0 {sh}">{ic(i,28)}{t}</button>'
    s=PB+'<div style="position:absolute;left:20px;right:20px;top:58px;display:flex;flex-direction:column;gap:16px">'
    s+=f'<div style="display:flex;align-items:center;gap:14px;background:#fff;border-radius:32px;padding:8px;box-shadow:0 5px 0 rgba(24,28,70,.12)"><img src="{img("t_dodge.jpg")}" alt="" style="display:block;width:104px;height:78px;object-fit:cover;border-radius:24px"><div><h1 style="margin:0;font-size:26px;line-height:1.2">Dodge &amp; Grab</h1><div style="font-size:17px;font-weight:800;color:#3C4468">Round 3 of 6, on the TV</div></div></div>'
    s+=f'<button style="border:0;font:inherit;height:96px;border-radius:48px;background:{RED};color:#fff;font-size:34px;display:flex;align-items:center;justify-content:center;gap:14px;box-shadow:0 8px 0 #B3221B">{ic("pause",42)}Pause</button>'
    s+='<div style="background:#fff;border-radius:32px;padding:14px 12px 12px;display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:4px;box-shadow:0 5px 0 rgba(24,28,70,.12)">'
    for i in range(4):
        ok=i!=1
        s+=f'<button style="border:0;background:none;font:inherit;color:{INK};padding:0;display:flex;flex-direction:column;align-items:center;gap:5px"><span style="{"" if ok else "opacity:.4"}">{buddy(i,58)}</span><span style="font-size:17px;line-height:1.1">{NM[i]}</span><span style="font-size:14px;line-height:1.2;border-radius:14px;padding:3px 10px 4px;background:{"#DDF3E4" if ok else RED};color:{"#0F5C2C" if ok else "#fff"}">{"Seen" if ok else "Find me"}</span></button>'
    s+='</div>'+sw(0)
    s+='<div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:14px">'+b('skip','Skip round')+b('grid','Pick a game')+b('people','Players')+b('check','End match')+'</div>'
    s+=f'<div style="background:#fff;border-radius:28px;padding:13px 22px;display:flex;align-items:center;gap:16px;box-shadow:0 5px 0 rgba(24,28,70,.12)">{ic("sound",30,INK)}<div style="flex:1;height:16px;border-radius:9px;background:#D5D9EA;position:relative"><div style="width:62%;height:100%;border-radius:9px;background:{INK}"></div><div style="position:absolute;left:62%;top:-12px;width:40px;height:40px;margin-left:-20px;border-radius:50%;background:#fff;border:6px solid {INK};box-sizing:border-box"></div></div></div>'
    return s+'</div>'
def settings():
    s=PB+f'<div style="position:absolute;left:20px;right:20px;top:58px;display:flex;flex-direction:column;gap:18px"><div style="display:flex;align-items:center;gap:14px"><button aria-label="Back" style="border:0;width:56px;height:56px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center;box-shadow:0 5px 0 rgba(24,28,70,.12)">{ic("left",32,INK)}</button><h1 style="margin:0;font-size:34px;line-height:1.2">Settings</h1></div>'
    s+=f'<div><h2 style="margin:0 4px 12px;font-size:24px;line-height:1.2">Where you play</h2>{sw(0,True)}<p style="margin:14px 4px 0;font-size:17px;line-height:1.4;font-weight:800;color:#3C4468">Game world puts you inside the night market. Real room keeps your room behind you.</p></div>'
    def row(i,a,c): return f'<div style="background:#fff;border-radius:28px;min-height:76px;box-sizing:border-box;padding:10px 20px;display:flex;align-items:center;gap:14px;font-size:20px;box-shadow:0 5px 0 rgba(24,28,70,.12)">{ic(i,30,INK)}<span style="flex:1">{a}</span>{c}</div>'
    tg=f'<span role="img" aria-label="On" style="width:68px;height:40px;border-radius:20px;background:#1FA957;position:relative"><span style="position:absolute;right:4px;top:4px;width:32px;height:32px;border-radius:50%;background:#fff"></span></span>'
    st=f'<span style="display:flex;align-items:center;gap:12px"><button aria-label="Shorter" style="border:0;font:inherit;font-size:26px;width:44px;height:44px;border-radius:50%;background:#E9ECF7;color:{INK};line-height:1">−</button><span style="font-size:22px">3 s</span><button aria-label="Longer" style="border:0;font:inherit;font-size:26px;width:44px;height:44px;border-radius:50%;background:#E9ECF7;color:{INK};line-height:1">+</button></span>'
    s+=row('people','Body outlines',tg)+row('play','Hold to pick',st)+row('sound','Music and voice',tg)
    return s+'</div>'
def phonepick():
    A=[('party','Party Mix'),('tug','Tug of War'),('dodge','Dodge &amp; Grab'),('statue','Statue Tag'),('wall','Hole in the Wall'),('laser','Laser Grid'),('boss','Boss Battle'),('save','Super Save'),('pals','Pop-Up Pals'),('potato','Hot Potato'),('band','Rubber Band Jump'),('mirror','Mirror Me'),('team','Team Shape'),('paint','Paint Splat'),('faces','Funny Faces')]
    s='<div style="position:absolute;inset:0;background:#E6EAF6"></div><div style="position:absolute;left:18px;right:18px;top:60px"><h1 style="margin:0 4px 12px;font-size:34px;line-height:1.2">Pick a game</h1><div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px">'
    for k,n in A: s+=f'<button style="border:0;font:inherit;color:{INK};padding:6px 6px 0;background:#fff;border-radius:24px;box-shadow:0 5px 0 rgba(24,28,70,.12);height:128px;display:flex;flex-direction:column"><img src="{img("t_"+k+".jpg")}" alt="" style="display:block;width:100%;height:78px;object-fit:cover;object-position:50% 60%;border-radius:19px"><span style="flex:1;width:100%;display:flex;align-items:center;justify-content:center;font-size:14px;line-height:1.1;text-align:center">{n}</span></button>'
    return s+'</div></div>'
S['Players']=('Who’s playing?',1920,1080,players());S['Pick']=('Pick a game',1920,1080,pick());S['HowTo']=('How to play',1920,1080,howto())
S['DodgeLive']=('Dodge & Grab, game world',1920,1080,dodge('dodge.jpg')+'<a href="Snap.dc.html" aria-label="Go to the snapshot" style="position:absolute;left:560px;top:920px;width:800px;height:150px"></a>')
S['DodgeRoom']=('Dodge & Grab, real room',1920,1080,dodge('roomdodge.jpg'))
S['TugLive']=('Tug of War',1920,1080,tug());S['StatueLive']=('Statue Tag',1920,1080,statue());S['Snap']=('The snapshot and points',1920,1080,snap());S['Winner']=('Winner',1920,1080,winner())
S['PhoneRemote']=('Phone while the TV plays',390,844,remote());S['PhoneSettings']=('Phone settings',390,844,settings());S['PhonePick']=('Phone game list',390,844,phonepick())
F='https://fonts.googleapis.com/css2?family=M+PLUS+Rounded+1c:wght@800;900&amp;display=swap'
for k,(t,w,h,b) in S.items():
    root=f'<div style="position:relative;width:{w}px;height:{h}px;overflow:hidden;font-family:\'M PLUS Rounded 1c\',\'Arial Rounded MT Bold\',sans-serif;font-weight:900;color:{INK}">{b}</div>'
    css='body{margin:0}a{color:inherit;text-decoration:none}a:hover{color:inherit}button{cursor:pointer}'
    if PUB:
        doc=f'<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>{html.escape(t)}</title>\n<script src="./support.js"></script>\n</head>\n<body>\n<x-dc>\n<helmet>\n<link rel="stylesheet" href="{F}">\n<style>{css}</style>\n</helmet>\n{root}\n</x-dc>\n<script type="text/x-dc" data-dc-script data-props=\'{{"$preview":{{"width":{w},"height":{h}}}}}\'>\nclass Component extends DCLogic {{ renderVals() {{ return {{}}; }} }}\n</script>\n</body>\n</html>\n'
        open(f'/tmp/pm/ui/c/{k}.dc.html','w').write(doc)
    else:
        ff=''.join(f"@font-face{{font-family:'M PLUS Rounded 1c';font-weight:{q};src:url(/font/m-plus-rounded-1c-latin-{q}-normal.woff2)}}" for q in (800,900))
        os.makedirs('/tmp/pm/ui/www/p',exist_ok=True);open(f'/tmp/pm/ui/www/p/{k}.html','w').write(f'<!doctype html><meta charset=utf-8><style>{ff}{css}</style>{root}')
json.dump({k:[v[0],v[1],v[2]] for k,v in S.items()},open('/tmp/pm/ui/screens.json','w'))
