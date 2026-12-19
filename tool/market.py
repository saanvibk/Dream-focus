"""Original pixel sprites for the farm market. Run from the repo root with Pillow."""
from PIL import Image, ImageDraw
from math import cos, sin, pi

ink='#492737'
cream='#ffedb5'
wood='#98502d'
gold='#ffb933'

def start(w,h):
    global im,d
    im=Image.new('RGBA',(w,h))
    d=ImageDraw.Draw(im)

def save(name):
    im.save('assets/farm/'+name+'.png')

def oval(x,y,w,h,c,edge=ink):
    d.ellipse((x-w,y-h,x+w,y+h),fill=c,outline=edge)

def plank(x,y,u,v):
    d.rectangle((x,y,u,v),wood,ink)
    d.line((x+1,y+1,u-1,y+1),'#dfa054')
    d.line((x+1,v-1,u-1,v-1),'#753321')

def leaf(x,y):
    for side in (-1,1):
        d.polygon([(x,y),(x+side*8,y-2),(x+side*11,y-9),(x+side*3,y-7)],'#618d25','#264731')
        d.line((x,y,x+side*8,y-6),'#b1d441')

def flower(x,y,r):
    for i in range(10):
        a=i*pi/5
        oval(x+round(r*cos(a)),y+round(r*sin(a)),3,3,'#ffe653','#cd641d')
    oval(x,y,5,5,'#853921')
    for i,j in [(-2,-1),(1,-2),(2,1),(-1,2)]:
        d.point((x+i,y+j),gold)

start(32,32)
leaf(16,12)
oval(16,18,10,9,'#ed3051')
oval(16,24,6,3,cream,None)
d.line((16,26,14,30),ink,2)
oval(12,15,3,2,'#ff9d86',None)
save('radish')
start(32,32)
oval(16,14,8,13,gold)
for x in range(11,22,4):
    for y in range(5,22,4):
        d.rectangle((x,y,x+2,y+2),'#ffef70')
leaf(16,28)
leaf(16,24)
save('corn')
start(32,32)
d.polygon([(4,12),(10,8),(23,8),(28,13),(25,21),(17,30),(12,28),(5,20)],'#ef342b',ink)
leaf(16,13)
for y in range(14,25,4):
    for x in range(8+(y-14)//2,25-(y-14)//2,5):
        d.line((x,y,x,y+1),cream)
save('berry')
start(32,32)
leaf(15,13)
for x in (9,23,16):
    oval(x,19,7,10,'#ff861d')
    oval(x-2,15,2,3,'#ffd454',None)
save('pumpkin')
start(32,32)
leaf(16,11)
for x,y in [(10,15),(22,15),(16,23)]:
    oval(x,y,7,7,'#6545bc')
    oval(x,y-2,5,4,'#aa75ff',None)
    oval(x-2,y-3,2,1,'#f6caff',None)
d.line((26,0,26,10),cream,2)
d.line((22,5,30,5),cream,2)
save('moonberry')
start(32,32)
leaf(16,30)
flower(16,13,9)
save('sunflower')
start(72,66)
oval(35,58,34,6,'#768342',None)
for x in (9,57):
    plank(x,9,x+5,58)
for y in (38,46,54):
    plank(7,y,63,y+7)
for x in (6,60):
    plank(x,39,x+4,62)
for n,color in enumerate(['#df3830','#98bb29','#fabc21']):
    x=10+17*n
    for i in range(3):
        for j in range(2):
            oval(x+3+i*5,33+j*4-(i%2)*2,3,3,color)
            d.point((x+2+i*5,32+j*4-(i%2)*2),cream)
    plank(x-1,39,x+17,43)
for i in range(9):
    x=4+i*7
    a=12+i*5
    red=i%2==0
    color='#cf362b' if red else '#ffedc8'
    d.polygon([(a,4),(a+5,4),(x+7,19),(x+7,23),(x+5,26),(x+1,26),(x,23),(x,19)],color,ink)
    d.line((a+2,6,x+3,18),'#fa6341' if red else 'white',3)
    d.line((x+1,20,x+6,20),'#972723' if red else '#d8a06d')
plank(11,1,58,5)
oval(35,51,10,7,'#ffdd7c')
leaf(35,55)
save('market')
start(44,52)
for x in (9,29):plank(x,30,x+5,50)
for y in (32,23,14):
    d.rectangle((6,y,37,y+9),'#edaf42',ink)
    d.line((7,y+2,35,y+2),cream,2)
d.polygon([(1,15),(22,1),(43,15),(43,18),(1,18)],'#ac4321',ink)
oval(22,36,4,3,ink)
plank(14,39,30,42)
save('hive')
