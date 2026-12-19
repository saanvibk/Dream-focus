"""Draw the fixed terrain layer for Willow Farm. Run with Python and Pillow."""
from PIL import Image, ImageDraw
from math import sin, cos, hypot
import random

random.seed(412)
r = random.randint
pick = random.choice
im = Image.new("RGB", (1200, 1000), "#a5cc56")
d = ImageDraw.Draw(im)

def box(x,y,w,h,c):
    d.rectangle((600+x,500+y,599+x+w,499+y+h), '#'+c)

def oval(x,y,w,h,c):
    d.ellipse((600+x-w,500+y-h,600+x+w,500+y+h), '#'+c)

def line(x,y,u,v,w,c):
    d.line((600+x,500+y,600+u,500+v), '#'+c,w)

def river(x):
    return round(207-.24*x+20*sin(x/57)+13*sin(x/105))

def path(y):
    return round(-45+16*sin((y-207)/48)) if y>165 else round(-45-72*sin((y+35)/200*3.14))

def onpath(x,y):
    return (y>-53 and abs(x-path(y))<14) or abs(y+35+x*.32)<12 or (x>98 and abs(y-.47*x-11)<11)

for _ in range(5700):
    x,y=r(-600,600),r(-500,500)
    oval(x,y,r(6,34),r(3,13),pick(['98c552','a8d359','b6d85a','9dcb50']))
for _ in range(79000):
    x,y=r(-600,600),r(-500,500)
    c=pick(['76af46','89b848','cce663','d2e868','badd5b'])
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
    elif r(0,4)==0:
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

for y in range(-480,570,27):
    for x in range(-600,640,38):
        a,b=x+r(-16,16),y+r(-12,12)
        if abs(b-river(a))<52 or onpath(a,b) or (abs(a)<153 and -168<b<336): continue
        if abs(a)>310 or b< -185 or b>370 or r(0,3)==0:
            tree(a,b,r(19,38))
for x,y,k in [(-136,-93,32),(-119,-71,22),(17,-135,26),(141,-42,32),(-168,68,35),(162,97,27),(-145,159,34),(-117,164,22),(120,300,36),(-139,336,43)]:
    tree(x,y,k)
im.save('assets/farm/meadow.png')
