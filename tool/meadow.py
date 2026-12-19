"""Draw the fixed terrain layer for Willow Farm. Run with Python and Pillow."""
from PIL import Image, ImageDraw
from math import sin, cos, hypot
import random

random.seed(412)
r = random.randint
pick = random.choice
im = Image.new("RGB", (1200, 1480), "#a5cc56")
d = ImageDraw.Draw(im)

def box(x,y,w,h,c):
    d.rectangle((600+x,980+y,599+x+w,979+y+h), '#'+c)

def oval(x,y,w,h,c):
    d.ellipse((600+x-w,980+y-h,600+x+w,980+y+h), '#'+c)

def line(x,y,u,v,w,c):
    d.line((600+x,980+y,600+u,980+v), '#'+c,w)

def river(x):
    return round(207-.24*x+20*sin(x/57)+13*sin(x/105))

def path(y):
    return round(-45+16*sin((y-207)/48)) if y>165 else round(-45-72*sin((y+35)/200*3.14))

def onpath(x,y):
    return (y>-53 and abs(x-path(y))<14) or abs(y+35+x*.32)<12 or (x>98 and abs(y-.47*x-11)<11)

# Generate the extra northern terrain independently so the original paths,
# vegetation and riverbanks keep their seeded layout.
state = random.getstate()
for _ in range(2800):
    oval(r(-600,600),r(-980,-500),r(6,34),r(3,13),pick(['a9be58','b6cd64','c8ce62','afc855','c3c75b']))
for _ in range(39500):
    box(r(-600,600),r(-980,-500),r(1,5),1,pick(['91ac45','a5ae41','d8da72','e9dd79','c2d661']))
random.setstate(state)
for _ in range(5700):
    x,y=r(-600,600),r(-500,500)
    oval(x,y,r(6,34),r(3,13),pick(['a9be58','b6cd64','c8ce62','afc855','c3c75b']))
for _ in range(79000):
    x,y=r(-600,600),r(-500,500)
    c=pick(['91ac45','a5ae41','d8da72','e9dd79','c2d661'])
    box(x,y,r(1,5),1,c)
    if r(0,6)==0:
        line(x,y,x-1,y-2,1,c)
        line(x+1,y,x+2,y-3,1,c)
for x in range(-600,600):
    for y in range(-500,500):
        if onpath(x,y):
            box(x,y,1,1,pick(['e6b667','efc477','f2ca7a','f0c379']))
    a=river(x)+r(-2,2)
    for off,h,c in [(-43,88,'639940'),(-40,83,'b3dc58'),(-37,78,'795039'),(-34,71,'b87844'),(-30,65,'805338'),(-26,58,'1b8189'),(-22,51,'28a7ac'),(-14,36,'47c4c1'),(22,6,'78dfca'),(28,2,'cbf6cc')]:
        box(x,a+off,1,h,c)
for _ in range(15000):
    x,y=r(-600,600),r(-500,500)
    if abs(y-river(x))<42: continue
    if onpath(x,y):
        oval(x,y,r(1,4),1,pick(['d79d57','ffdd93','efbb67']))
    elif r(0,17)==0:
        c=pick(['fffcce','ff9941','fff277','ff7290','fffad9'])
        for i in range(5):
            a,b=x+r(-8,8),y+r(-4,4)
            box(a,b,1,4,'529342')
            box(a-1,b,3,2,c)
            box(a,b-1,1,3,c)
            box(a,b,1,1,'ffb643')
for _ in range(1350):
    x=r(-600,600)
    y=river(x)+r(-23,24)
    box(x,y,r(2,12),1,pick(['6adbc9','a8f0db','289dad','3cb9b9']))
for x in range(-600,600,3):
    y=river(x)+pick([-42,37])+r(-4,4)
    if r(0,4)==0:
        oval(x,y,5,3,'446151')
        oval(x,y-1,4,2,'8f9481')
        oval(x-1,y-2,2,1,'d7cd9d')
    else:
        for i in range(4):
            line(x,y,x+r(-4,4),y-r(2,10),1,pick(['32763d','70ae40','b6df50']))
# Plank bridge
for y in range(166,273,6):
    x=path(y)
    box(x-21,y,43,7,'583835')
    box(x-20,y,41,5,'bd6936')
    box(x-20,y,40,3,'eaa455')
    box(x-r(0,17),y,14,1,'ffe084')
    for s in [-1,1]:
        a=x+s*18
        box(a,y-7,3,7,'773931')
        box(a,y-8,2,7,'eb9c47')
        if y%18==4:
            box(a-3,y-13,7,16,'563332')
            box(a-2,y-13,4,15,'ac5b35')
            box(a-2,y-13,5,3,'ffce74')

def tree(x,y,k):
    oval(x,y,round(k*.87),round(k*.33),'679c40')
    oval(x,y,round(k*.59),round(k*.22),'497f40')
    for dx in [-9,0,9]:
        line(x,y-k,x+dx,y,7,'503732')
        line(x-1,y-k,x+dx-1,y,4,'985135')
    palette=pick(['184936 226039 347e39 509f37 83bb38 badb43','18513a 1b6d41 268442 46a53f 7ac648 b7df4d','274a32 3b702d 6b9b2c 90b832 bbcf35 e8e659','11473e 195d45 207943 329349 51b749 89d951']).split()
    y-=int(k*1.36)
    for i in range(105):
        a=r(-k,k)
        b=r(-k,k)
        if hypot(a,b)>k*.86: continue
        t=r(k//6,k//3)
        tone=max(1,min(3,round(2-(a*.6+b)/k)))
        oval(x+a,y+b,t+1,t+1,palette[tone-1])
        oval(x+a,y+b-2,t,t,palette[tone])
        for j in range(10):
            u,v=x+a+r(-t,t),y+b-r(1,t)
            oval(u,v,3,2,palette[tone+1])
            box(u-1,v-2,3,1,palette[tone+2])
    if r(0,4)==0:
        for i in range(8):
            a,b=x+r(-k//2,k//2),y+r(-k//2,k//2)
            oval(a,b,3,3,'912e2d')
            oval(a,b-1,2,2,'f54926')
            box(a-1,b-2,2,1,'ffe396')


# Keep the open clearings beyond the property visible between stands of trees.
for _ in range(2500):
    x,y=r(-600,600),r(-500,500)
    if abs(river(x)-y)<46 or onpath(x,y): continue
    for j in range(7):
        a,b=x+r(-9,9),y+r(-4,4)
        line(a,b,a+r(-3,3),b-r(2,7),1,pick(['87a041','a8aa3b','deca59','efde78']))

def post(x,y):
    oval(x,y,6,2,'7f8737')
    box(x-3,y-19,7,20,'51352a')
    box(x-2,y-18,4,18,'a56738')
    box(x-2,y-18,1,17,'d69747')
    box(x-2,y-19,5,3,'ffd575')

def barrier(x,y,u,v):
    for dy in [-12,-6]:
        line(x,y+dy,u,v+dy,5,'593831')
        line(x,y+dy-1,u,v+dy-1,3,'a36333')
        line(x,y+dy-2,u,v+dy-2,1,'eeb658')
    post(x,y)
    post(u,v)

for y in range(-478,540,49):
    for x in range(-585,615,67):
        a,b=x+r(-20,20),y+r(-17,17)
        if abs(b-river(a))<58 or onpath(a,b) or (abs(a)<250 and -275<b<410): continue
        if r(0,4)<2:
            k=r(17,36)
            # Move displaced trees off canvas to consume the same random
            # draws and keep the rest of the seeded farm unchanged.
            if (abs(a)<=350 and b<=-260) or (abs(a)<488 and -260<b<176):
                a+=im.width+300
            tree(a,b,k)
# Connect each sloping run at a shared post. Leave openings at the road.
def rail_run(side,points):
    for (x,y),(u,v) in zip(points,points[1:]):
        count=max(1,round(hypot(u-x,v-y)/32))
        for i in range(count):
            a=round(x+(u-x)*i/count)
            b=round(y+(v-y)*i/count)
            barrier(side*a,b,side*round(x+(u-x)*(i+1)/count),round(y+(v-y)*(i+1)/count))

for side in [-1,1]:
    rail_run(side,[(24,-211),(220,-183)])
rail_run(-1,[(220,-183),(459,-50),(364,58)])
rail_run(-1,[(322,101),(216,176)])
rail_run(1,[(220,-183),(279,-151)])
rail_run(1,[(326,-126),(461,-46),(340,78)])

for x,y,k in [(-143,-180,33),(-95,-190,22),(122,-189,26),(164,-163,36),
              (-487,31,36),(470,27,33),(-185,153,30),(-135,168,23),(165,89,25),
              (-144,345,39),(135,329,36),(101,343,23)]:
    tree(x,y,k)
state = random.getstate()
for y in range(-960,-500,56):
    for x in range(-580,600,70):
        if abs(x)<320 and y>-600: continue
        if r(0,3)==0: tree(x+r(-12,12),y,r(20,36))
for side in [-1,1]:
    rail_run(side,[(0,-575),(210,-566),(328,-392),(220,-183)])
    for x,y in [(280,-519),(370,-395),(309,-276)]:
        tree(x*side,y,30)
    for i in range(48):
        x=side*r(115,231)
        y=r(-539,-264)
        if abs(x)+1.75*abs(y+400)<237:continue
        for j in range(7):
            a,b=x+r(-8,8),y+r(-4,4)
            box(a,b,1,4,'488338')
            oval(a,b,2,1,pick(['fffadc','ffbb36','f68276']))
for y in range(-270,-35):
    x=round(6*sin(y/31))
    box(x-10+r(-2,2),y,21,1,pick(['e6b667','efc477','f2ca7a']))
for side in [-1,1]:
    for i in range(36):
        x,y=r(185,389),r(-155,55)
        if abs(x-300)+1.7*abs(y-(-58 if side<0 else -22))<134: continue
        if onpath(side*x,y): continue
        for j in range(6):
            a,b=side*x+r(-7,7),y+r(-4,4)
            box(a,b,1,4,'688538')
            oval(a,b,2,1,pick(['fffadc','ffbb36','f68276']))
im.save('assets/farm/meadow.png')
random.setstate(state)

# Independent terrain props, drawn on transparent canvases at map resolution.
def prop(w,h):
    global im,d
    im=Image.new('RGBA',(w,h))
    d=ImageDraw.Draw(im)

def beam(a,b,c,e,w=6):
    d.line((a,b,c,e),'#442d2b',w+2)
    d.line((a,b,c,e),'#8a4b2d',w)
    d.line((a,b-1,c,e-1),'#c48648',w-2)
    d.line((a,b-2,c,e-2),'#e8b963',1)
    for x,y in [(a,b),(c,e)]:
        d.rectangle((x-1,y-1,x+1,y+1),'#4a3634')
        d.point((x,y-1),'#d8c496')

def weeds(x,y,h):
    d.ellipse((x-16,y-5,x+16,y+2),'#778336')
    for i in range(44):
        a=x+r(-12,12)
        b=y+r(-4,1)
        u,v=a+r(-9,9),b-r(4,h)
        shade=pick(['#42662c','#5e8124','#3a532e','#827322'])
        d.polygon([(a-2,b),(a+2,b),(u,v),((u+a)//2-2,v+3)],shade)
        d.line((a,b-2,u,v),pick(['#bda731','#9fc032','#6d9c2d','#d0c443']))
        if i%7==1:
            d.line((u,v,u+1,v-4),'#975529',3)
            d.line((u,v-3,u+1,v-5),'#ffd667',2)

prop(50,38)
weeds(19,29,23)
weeds(31,34,19)
weeds(16,35,10)
im.save('assets/farm/weeds.png')

prop(60,46)
weeds(36,42,14)
for x,y,u,v,w in [(19,32,27,7,7),(25,17,14,11,4),(24,18,38,9,4),(36,10,35,3,3),(19,32,49,39,13)]:
    d.line((x,y,u,v),'#452c27',w+2)
    d.line((x,y,u,v),'#884627',w)
    d.line((x-1,y-1,u-1,v-1),'#bd753d',w//2)
    d.line((x-1,y-2,u-1,v-2),'#e6a451')
d.ellipse((42,31,55,45),'#4b2825')
d.ellipse((44,32,54,43),'#e4a460')
d.ellipse((46,34,52,41),'#8d4826')
d.ellipse((47,35,51,40),'#f3c776')
weeds(15,41,8)
im.save('assets/farm/snag.png')

prop(118,69)
for a,b,c,e in [(9,19,36,40),(37,27,51,32),(58,44,80,58),(88,51,110,61),(71,59,92,48)]:
    beam(a,b,c,e,5)
for x,y in [(8,14),(39,30),(75,49),(110,64)]:
    d.polygon([(x-4,y),(x-3,y-15),(x,y-11),(x+4,y-18),(x+4,y)],'#522d21')
    d.line((x-1,y-11,x-1,y-1),'#b77137',3)
im.save('assets/farm/ruins.png')

# Boarded windows, missing shingles and ivy for the cottage.
prop(119,151)
for x,y in [(41,61),(76,40),(36,71),(44,51),(82,56)]:
    d.polygon([(x-6,y),(x,y-6),(x+6,y-4),(x+4,y+3),(x-3,y+4)],'#49292a')
    d.line((x-4,y+3,x+4,y+2),'#bc6c44',2)
for x,y,w,h in [(27,90,12,16),(68,103,17,26),(58,57,10,12)]:
    d.rectangle((x-w//2,y-h//2,x+w//2,y+h//2),'#372e2c')
    beam(x-w//2-2,y-4,x+w//2+2,y+4,4)
    beam(x-w//2-2,y+5,x+w//2+2,y-5,4)
for x,y in [(17,77),(44,85),(90,66)]:
    for i in range(5):
        a=x+r(-6,6)
        for j in range(r(5,17)):
            b=y+j*2
            a+=r(-1,1)
            d.ellipse((a-2,b,a+2,b+4),'#354326')
            d.ellipse((a-2,b,a+1,b+2),pick(['#7f982a','#a2a239','#426029']))
weeds(22,123,16)
weeds(93,128,13)
im.save('assets/farm/boards.png')
prop(98,159)
beam(68,114,88,106)
beam(70,104,89,119)
beam(26,135,53,120)
weeds(64,147,18)
weeds(36,153,14)
im.save('assets/farm/mill.png')
