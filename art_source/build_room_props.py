"""Room-specific furnishings, fittings and door exhibits. Units match build_pixel_props."""
import math

from build_pixel_props import (
    Model, cap, label, stripes, pull, INK, RUBBER, PLATE, IRON, SILVER, WHITE,
    MINT, AMBER, BRASS, RUST, RED, CORAL, JADE, TEAL, FOAM, OAK, WOOD, PAPER, NAVY, BLUE,
)

PALE = "c9d9cc"
BLUEPRINT = "387697"


def table(m,w=106,d=58,h=40):
    b=m.box
    for x in [-w/2+6,w/2-6]:
        for z in [-d/2+6,d/2-6]:
            b(x,h/2-2,z,6,h-4,6,JADE,.8)
            b(x,2,z,8,4,8,RUBBER,.5)
            b(x,h-10,z,7,4,7,IRON,.4)
        b(x,9,0,5,4,d-9,TEAL,.6)
    b(0,11,-d/2+6,w-11,6,4,PLATE,.6)
    b(0,h-7,0,w-5,6,d-4,RUBBER,1)
    b(0,h-3,0,w,5,d,OAK,.7,2)
    for i in range(5):
        b(0,h-.65,(i-2)*d/5,w-1,1.3,d/5-.6,["c28d5e","b78455"][i%2],.24)
        for j in range(4):
            b((i*27+j*19)%79-39,h+.06,(i-2)*d/5+j*2-3,5+(i+2*j)%8,.2,.58,"d39b6a" if j%2 else OAK)
    for x in [-w/2+3,w/2-3]:
        for z in [-d/2+3,d/2-3]:cap(m,x,h,z)


def paper(m,x,y,z,angle=0):
    with m.turn((x,y,z),angle):
        m.box(x,y+.6,z,16,1,22,PAPER,.3)
        m.box(x,y+1.3,z,15,.5,21,WHITE)
        m.box(x-3,y+1.65,z-7,6,.25,2,TEAL)
        for i in range(5):
            m.box(x-1+i%2,y+1.65,z-3+2.4*i,9+i%2*2,.23,.73,IRON)


def mug(m,x,h,z):
    m.disc(x,h+.7,z,8,1.4,PAPER,bevel=.4)
    m.disc(x,h+7,z,5.8,12,WHITE,bevel=.7)
    m.disc(x,h+13,z,4.6,.3,OAK)
    for y in [h+4,h+10]:m.box(x+7,y,z,5,1.6,2,WHITE)
    m.box(x+9,h+7,z,1.8,7,2,WHITE,.5)


def carton(m,x,y,z,w,d,h,tone=WOOD):
    b=m.box
    b(x,y+h/2,z,w,h,d,tone,.65,1.3)
    b(x,y+h+.07,z,w-2,.24,1.1,OAK)
    b(x-2,y+h+.28,z,4,.46,d,PAPER)
    for s in [-1,1]:
        b(x-2,y+h/2,z+s*d/2,4,h,.46,PAPER)
        b(x+s*(w/2),y+h*.68,z,.55,2.5,8,RUST)
    label(m,x+w*.23,y+h+.3,z-d*.21,min(10,w*.32),True)
    if w>=25:label(m,x+w*.23,y+h*.57,z+d/2+.12,9)


def bearing(m,x,y,z,r,base=IRON):
    disc=m.disc
    for f,h,c in [(1,0,base),(.84,1,PLATE),(.63,1.5,SILVER),(.4,1.8,INK)]:
        disc(x,y+2+h,z,r*f,4,c,sides=16,bevel=.45)


def benches(m,k):
    b=m.box
    table(m,106,58 if k not in ("packing-bench","salvage","prototype") else 64)
    if k=="reader-desk":
        with m.turn((-7,40,0),6):
            b(-7,40.4,0,61,.8,40,WHITE)
            b(-7,41,0,59,.55,38,BLUEPRINT)
            for x in range(-32,20,5):b(x,41.35,0,.4,.15,35,TEAL)
            for z in range(-15,16,5):b(-7,41.35,z,56,.15,.4,TEAL)
            for x,z,w,d in [(-19,-3,16,20),(-3,-5,14,8),(9,4,6,15)]:
                b(x,41.5,z,w,.3,d,PALE)
                b(x,41.7,z,w-2,.25,d-2,BLUEPRINT)
            for x in [-35,22]:m.disc(x,42,0,2,42,PAPER,"z")
        paper(m,36,40,9,-12)
        b(-39,41,15,2,2,17,CORAL,.4)
        m.disc(-38,42,-21,6,4,JADE)
        b(-38,54,-21,3,22,4,IRON,.6)
        b(-27,64,-21,24,3,4,PLATE,.5)
        b(-13,63,-21,21,6,8,TEAL,1,2)
        b(-13,60,-21,19,2,6,WHITE,.5)
    elif k=="sewing-bench":
        b(-13,42,0,58,4,34,JADE,.8,2)
        b(-19,44,-1,39,1,24,RED)
        for i in range(9):b(-32+i*3,44.65,9,1.6,.3,.7,PAPER)
        b(6,56,0,12,25,16,PALE,2,2)
        b(-11,67,0,47,12,14,PALE,1.9,2)
        b(-28,62,0,12,16,15,FOAM,1,2)
        m.disc(-28,50,0,1,11,IRON)
        b(-28,45,1,5,1.5,7,SILVER,.3)
        m.disc(15,67,0,8,5,RUBBER,"x",bevel=1)
        m.disc(-2,67,7,3,2,TEAL,"z")
        for x,z,c in [(32,10,CORAL),(39,-7,JADE),(-9,0,BRASS)]:
            y=73 if x<0 else 40
            for h in [1,14]:m.disc(x,y+h,z,5,2,PAPER,bevel=.4)
            m.disc(x,y+7.5,z,4.5,12,c)
            m.disc(x,y+15,z,1.6,1,RUBBER)
    elif k=="packing-bench":
        carton(m,-26,40,-1,38,34,24)
        paper(m,32,40,4,7)
        # Roll of packing tape and a serrated hand dispenser.
        for radius,y,height,color in [(10,43,6,BRASS),(9,46,1,AMBER),(6,46.4,1,WHITE),(4.8,46.7,1,OAK)]:
            m.disc(6,y,-10,radius,height,color,sides=24,bevel=.25)
        for i in range(5):b(14,44,8+2*i,2,.8,1,IRON)
        b(5,43,12,12,6,9,RED,1)
        b(12,42,12,4,4,10,SILVER,.4)
        b(26,41,-17,25,2,3,PLATE,.6)
    else:
        b(0,41,0,92,2,51,"214458",.6,3)
        for x in range(-40,41,8):b(x,42,0,.45,.25,47,"386777")
        for z in range(-16,17,8):b(0,42,z,88,.25,.45,"386777")
        for x in range(-42,43,4):b(x,42.2,21,1,.5,2+x%3,FOAM)
        if k=="salvage":
            for x,z,r in [(-24,-4,17),(22,9,10),(-2,12,7)]:
                bearing(m,x,42,z,r,BRASS if x<0 else IRON)
                for i in range(8):
                    with m.turn((x,42,z),45*i):m.disc(x+r*.74,47,z,r*.082,1.5,RUBBER,sides=8)
            for x in [7,17,27]:
                m.disc(x,46,-10,3,12,BRASS,"z")
                m.disc(x,46,-4,4,3,IRON,"z",6)
        else:
            for dx in [-14,14]:
                for dz in [-14,14]:
                    with m.turn((-20,44,0),-45 if dx*dz>0 else 45):
                        b(-20+dx*.68,46,0,21,5,4,IRON,.6)
                    bearing(m,-20+dx,42,dz,7,BRASS)
                    m.disc(-20+dx,47.9,dz,2.4,1,MINT)
            b(-20,48,0,22,12,17,NAVY,2,4)
            b(-20,54,0,14,1,7,INK,.35,2)
            b(-20,54.7,0,10,1,2,MINT)
            for x,z,c in [(20,4,RED),(30,7,AMBER)]:
                b((x-10)/2,43.4,z,x+10,2,2,c,.45)
                b(x,43.4,(z-4)/2,2,2,z+5,c,.45)
                m.disc(x,45,-2.5,1.15,5,c)
            b(25,47,-13,33,10,20,RUBBER,1,2)
            b(25,52,-13,27,1,14,"1c4f63")
            for i,h in enumerate([2,4,9,5,7,3,4,8]):
                b(15+i*3,52.6,-9-h/2,1.5,.4,h,MINT)
            for x in [20,30]:m.disc(x,47,-2,2.1,3,IRON,"z")


def machine(m,k):
    b=m.box
    if k=="conveyor":
        for x in [-49,49]:
            for z in [-18,18]:
                b(x,15,z,6,29,6,PLATE,.75)
                b(x,2,z,8,4,8,INK,.6)
        for z in [-21,21]:
            b(0,30,z,114,10,5,NAVY,.7)
            for x in [-43,43]:stripes(m,x,35.2,z,5,True)
            for x in [-40,40]:stripes(m,x,30,z+2.6,5)
        for x in range(-50,51,8):
            m.disc(x,32,0,3.8,40,IRON if x%16==6 else BLUE,"z",16,.55)
            for z in [-24,24]:m.disc(x,32,z,1.6,1,PLATE,"z")
        carton(m,15,36,-2,30,26,23)
        for x in [-30,30]:
            for z in [-21,21]:cap(m,x,35,z)
        b(-18,36,-21,11,3,6,RUBBER,.6)
        b(-18,38,-21,8,1,3,MINT,.35)
        return
    w,d=(126,76) if k=="test-platform" else (73,62)
    b(0,3,0,w-3,6,d-3,RUBBER,1,3)
    b(0,8,0,w,8,d,PLATE,.9,3)
    b(0,12,0,w-3,2,d-3,IRON if k=="scale" else NAVY,.5,3)
    for s in [-1,1]:
        for z in [-d/2+5,d/2-5]:cap(m,s*(w/2-5),13,z)
        for i in range(6):b(s*w/2,8,i*4-10,.6,4,2,INK)
    if k=="test-platform":
        for x in [-40,40]:
            for z in [-22,22]:
                b(x,14,z,24,3,12,PLATE,.6,1)
                for dx in [-7,0,7]:
                    m.disc(x+dx,15.5,z,3.1,1.3,IRON,sides=8)
                    m.disc(x+dx,16.2,z,2,.5,INK,sides=8)
            m.disc(x,17,0,4,32,SILVER,"x",16,.4)
            b(x,19,0,13,13,24,RED,1,1)
            for z in [-6,-2,2,6]:b(x,25.6,z,9,.6,2,RUST)
            stripes(m,x*.46,13.4,28,3,True)
        for y,r,h,c in [(15,28,4,INK),(17,27,2,IRON),(18,24,3,PLATE),(20,16,3,RUBBER),
                        (22,14,3,IRON),(24,10,2,INK),(25,6,1.5,"62deff")]:
            m.disc(0,y,0,r,h,c,sides=32,bevel=.4)
        for i in range(12):
            with m.turn((0,0,0),30*i):
                b(0,19.6,21,8,.55,2,"53c4ee",.2)
                if i%2==0:cap(m,0,18,26)
    if k=="scale":
        b(0,14,-6,59,4,39,RUBBER,.6,3)
        b(0,17,-6,57,4,37,SILVER,.9,3)
        for i in range(-4,5):b(i*6,19,-6,2,1,30,IRON,.2)
        b(0,14,21,42,3,13,PLATE,.7)
        b(-5,16,21,23,1,8,INK)
        for i in range(4):
            b(-13+i*5,16.6,21,3.6,.4,5,MINT)
            b(-13+i*5,17,21,1.8,.4,3,INK)
        for x in [11,17]:m.disc(x,16,21,2.1,2,AMBER if x==11 else RED)
    if k=="motor-stand":
        for x in [-25,25]:
            b(x,16,0,9,6,44,NAVY,.6)
            b(x,24,0,6,14,21,BRASS,.8)
        for x,r,wid,c in [(0,3.8,67,SILVER),(0,14,35,RUBBER),(-17,15,4,IRON),(17,15,4,IRON)]:
            m.disc(x,31,0,r,wid,c,"x",20,.8)
        for x in range(-12,13,4):
            m.disc(x,31,0,15,3.6,"cf6435","x",24,.42)
            m.disc(x,31,0,15.1,.7,CORAL,"x",24)
        for sign in [-1,1]:
            m.disc(25*sign,31,0,7,9,BRASS,"x",12,.7)
            m.disc(30*sign,31,0,5,2,RUBBER,"x",12)
            for z in [-17,17]:cap(m,sign*25,19,z)
        b(0,15,24,23,5,9,PLATE,1)
        for x in [-6,0,6]:m.disc(x,18,24,1.8,2,MINT if x==0 else AMBER)


def house(m,k):
    b=m.box
    if k=="stool":
        for x in [-12,12]:
            for z in [-12,12]:
                b(x,14,z,4,28,4,IRON,.6)
                b(x,2,z,5,4,5,INK,.5)
            b(x,9,0,3,3,24,TEAL)
            b(0,9,x,24,3,3,TEAL)
        for y,r,c in [(27,21,RUBBER),(30,22,OAK),(32,21,WOOD)]:
            m.disc(0,y,0,r,4,c,sides=24,bevel=1)
        for z in [-9,0,9]:
            length=2*math.sqrt(20**2-z**2)-1.5
            b(0,34,z,length,.3,.84,OAK)
            b(0,34,z-.65,length,.3,.46,PAPER)
        for x in [-10,10]:
            for z in [-13,13]:
                m.disc(x,34,z,1.25,.45,RUST,sides=8)
                m.disc(x,34.3,z,.81,.32,BRASS,sides=6)
        m.disc(0,27,0,21.5,1.8,PLATE,sides=32,bevel=.4)
    if k=="tea-table":
        table(m,93,52,24)
        mug(m,-31,24,-9)
        mug(m,23,24,11)
        paper(m,-5,24,6,12)
        b(27,25,-12,21,2.4,13,TEAL,.5)
        label(m,27,26.4,-12,12,True)
    if k=="nightstand":
        b(0,21,0,49,40,43,OAK,1)
        b(0,42,0,52,4,46,WOOD,.7,1)
        for y in [12,31]:
            b(0,y,22,45,16,3,WOOD,.7)
            pull(m,0,y+3,24,14)
        mug(m,9,44,10)
        b(-11,46,0,19,4,23,JADE,.6)
        b(-11,46,0,18,2.4,23.3,PAPER)
        b(-11,48.2,-4,10,.6,3,PAPER)
        b(-18,48,0,1.5,1,23,FOAM)
        for y,r,h,c in [(45,8,2,PLATE),(47,6,2,BRASS),(52,2,10,IRON),(58,7,4,WHITE),(61,9,4,AMBER),(64,6,2,PAPER)]:
            m.disc(10,y,-10,r,h,c,sides=16,bevel=.6)
        for x in [-22,22]:
            for z in [-19,19]:cap(m,x,44,z)
    if k=="wash-sink":
        for x in [-38,38]:
            for z in [-18,18]:b(x,15,z,5,30,5,JADE,.6)
            b(x,10,0,4,3,36,IRON)
        for x in [-21,21]:
            b(x,30,1,42,3,40,IRON,.6)
            b(x,32,1,35,1,33,"72949b",.3,4)
            m.disc(x,32.7,1,4,1,PLATE)
            m.disc(x,33.3,1,2,1,INK)
            m.disc(x,23,1,4,13,PLATE)
            m.disc(x,17,-10,4,24,IRON,"z")
        for x in [-42,0,42]:b(x,36,0,4,12,41,SILVER,.7)
        for z in [-21,21]:b(0,36,z,88,12,6,SILVER,.7)
        b(0,39,-25,88,7,10,IRON,.6)
        m.disc(0,52,-22,2.5,20,PLATE)
        m.disc(0,61,-13,2.4,23,SILVER,"z")
        m.disc(7,61,-3,2.4,15,SILVER,"x")
        m.disc(14,58,-3,2.6,9,IRON)
        m.disc(14,54,-3,2.9,2,SILVER)
        for x in [-16,16]:
            m.disc(x,45,-22,4,6,PLATE)
            m.disc(x,48,-22,3,2,RED if x<0 else MINT)
            b(x,49,-22,4,.7,.8,WHITE)

def stores(m,k):
    b=m.box
    if k in ["stack","pallet"]:
        for x in [-34,0,34]:
            b(x,6,0,9,10,60,OAK,.7)
        for z in [-26,0,26]:b(0,1.5,z,82,3,8,WOOD,.5)
        for i in range(6):
            z=i*10-25
            b(0,12,z,82,4,9,["ac6f45","c87f50","bc784a"][i%3],.6)
            for x in [-34,0,34]:
                m.disc(x,14,z,.94,.45,PLATE)
                b(x,14.27,z,.93,.11,.21,SILVER)
            for j in range(4):
                b(-29+17*j+i%3,14.04,z-2+(i+j)%4,5+(3*i+j)%6,.11,.42,OAK)
    if k in ["stack","carton-stack"]:
        y=14 if k=="stack" else 0
        for x,z,h,w,c in [(-18,0,25,36,OAK),(18,-14,32,33,WOOD),(18,14,21,33,"b89166")]:
            carton(m,x,y,z,w,51 if x<0 else 26,h,c)
        with m.turn((-17,y,-8),8):carton(m,-17,y+25,-8,30,27,21,WOOD)
    if k in ["flat-cartons","folded-cloths"]:
        cloth=k=="folded-cloths"
        w=62 if cloth else 83
        for i in range(6):
            h=5 if cloth else 3
            c=[TEAL,FOAM,WHITE,BLUE][i%4] if cloth else [WOOD,OAK][i%2]
            with m.turn((0,0,0),[2,-3,4,0,-4,1][i]):
                b(0,i*h+h/2,0,w,h,43,c,1.2 if cloth else .5,2)
                if cloth:
                    b(-w*.32,(i+1)*h,0,3,.5,41,PALE)
                    b(0,i*h+2,21.6,w-6,.85,.5,JADE)
                else:
                    for x in [-21,0,21]:b(x,(i+1)*h,0,1,.3,42,OAK)
        if not cloth:
            for x in [-29,30]:
                b(x,9,0,5,19,47,PAPER)
                b(x,19,0,5,1,6,BRASS)
            label(m,11,18.52,-5,14,True)
            for x in [-21,0,21]:
                for z in [-17,17]:b(x,18.38,z,1.25,.22,7,RUST)
    if k=="record-bundles":
        for j in range(3):
            x=29*(j-1)
            for i in range(7+j*2):
                with m.turn((x,0,0),(i*3)%7-3):
                    b(x,1+i*2,0,26,2,40,[PAPER,WHITE,"c9b890"][i%3],.4)
            h=14+j*4
            for z in [-10,10]:
                b(x,h/2,z,28,h+1,3,JADE)
            b(x,h/2,0,3,h+2,42,OAK)
            label(m,x,h+1.4,1,15,True)
    if k=="pipe-bundle":
        for y,n in [(5,5),(14,4),(23,3)]:
            for i in range(n):
                x=2*((i*5)%4)
                z=(i-(n-1)/2)*10
                m.disc(x,y,z,5,85,BLUE if i%2 else "287b85","x",16,.4)
                for s in [-1,1]:
                    m.disc(x+42.5*s,y,z,4.6,.6,SILVER,"x")
                    m.disc(x+42.9*s,y,z,3.6,.5,INK,"x")
        for x in [-24,26]:
            for y,w in [(1,50),(28,30)]:b(x,y,0,5,2,w,AMBER,.4)
            b(x,29,0,7,2,9,PLATE,.35)
            b(x,30,0,4,1,5,IRON)
            for s in [-1,1]:
                with m.turn((x,14,20*s),-20*s,"x"):b(x,14,20*s,5,29,2,BRASS)
    if k=="wire-spool":
        m.disc(0,2,0,28,4,NAVY,sides=32,bevel=.7)
        for y in range(5,32,3):
            m.disc(0,y,0,25,3.1,BRASS if y%2 else RED,sides=32,bevel=.6)
        for r in range(24,9,-3):
            m.disc(0,31+(24-r)*.09,0,r,2,"dd7839" if r%2 else "ae552d",sides=32,bevel=.5)
        for i in range(32):
            with m.turn((0,0,0),i*11.25):
                b(0,33,26,5.6,4,3,PLATE,.35)
        for a in [45,-45]:
            with m.turn((0,0,0),a):
                b(0,35,0,52,3.5,6,PLATE,.55)
                for x in [-19,19]:cap(m,x,37,0)
        for y,r,h,c in [(35,11,5,NAVY),(38,9,2,IRON),(39,7,1,INK)]:
            m.disc(0,y,0,r,h,c,sides=24,bevel=.35)
    if k=="clean-stores":
        b(0,2,0,70,4,53,PLATE,.8,3)
        for x,z,c in [(-22,-10,FOAM),(-1,-10,PALE),(20,-10,CORAL),(-22,12,TEAL)]:
            b(x,16,z,18,25,18,c,2,3)
            b(x+1,17,z+9,10,9,.4,WHITE)
            b(x,18,z+9.4,8,3,.4,BLUE)
            b(x+3,30,z,9,6,4,IRON,1)
            m.disc(x-5,30,z,4,5,RED if x<0 else BLUE,bevel=.5)
        m.disc(9,16,12,13,24,TEAL,bevel=1)
        m.disc(9,28,12,14,2,FOAM)
        m.disc(9,29,12,12,1,JADE)
        b(9,30,12,29,1.4,2,SILVER)


def tray(m,k):
    b=m.box
    cage=k=="return-cage"
    w,d=(98,44) if k=="parts-bins" else (77,58)
    b(0,2,0,w,4,d,RUBBER,.8,2)
    if k=="scrap-stack":
        for i in range(5):
            with m.turn((0,0,0),[7,-5,0,-16,13][i]):
                b(0,5+3*i,0,65-3*i,3,46-i*2,[TEAL,IRON,PLATE,OAK,JADE][i],.6,2)
                b(-12,6.6+3*i,-8,26,.4,4,BRASS)
        for j in range(4):b(-19+j*5,19.4,-10,3,.6,6,AMBER)
        bearing(m,14,19,4,11,IRON)
        bearing(m,-9,19,6,6)
        return
    b(0,4,0,w-2,2,d-2,INK,.4)
    for s in [-1,1]:
        if cage:
            for x in range(-36,37,9):b(x,19,s*28,1.3,34,1.3,IRON)
            for z in range(-27,28,9):b(s*37,19,z,1.3,34,1.3,IRON)
        for y in ([7,16,25,35] if cage else [8]):
            h=2.5 if cage else 10
            b(s*(w/2-1.5),y,0,3,h,d,TEAL,.45)
            b(0,y,s*(d/2-1.5),w,h,3,TEAL,.45)
    if k=="parts-bins":
        b(0,9,0,96,9,2,PLATE)
        for x in [-24,0,24]:b(x,9,0,2,9,41,PLATE)
        for j in range(8):
            x,z=(j%4-1.5)*24,(-1 if j<4 else 1)*10
            for dx,dz in ([(-6,0),(0,1),(6,-1)] if j%3==0 else [(-5,-3),(4,-3),(0,4)]):
                if j%3:
                    m.disc(x+dx,9,z+dz,3.6,7,BRASS if j%2 else IRON,sides=6,bevel=.5)
                    m.disc(x+dx,12.6,z+dz,1.6,.4,INK,sides=8)
                    m.disc(x+dx,5.6,z+dz,4.5,1.1,PLATE,sides=10)
                else:
                    m.disc(x+dx,7.65,z+dz,1.3,11,SILVER,"z")
                    m.disc(x+dx,7.65,z+dz-5,2.7,2,IRON,"z",6)
            if j>=4:label(m,x,8,d/2+.1,12)
    if k=="rotor-tray":
        for x,z,r in [(-15,-4,16),(14,9,11),(20,-12,8),(-19,17,5)]:
            bearing(m,x,5,z,r)
            if r>=11:
                for a in [0,60,120]:
                    with m.turn((x,12,z),a):b(x,11,z,r*1.7,2,3,BRASS,.5)
                for a in range(0,360,45):
                    with m.turn((x,12,z),a):b(x+r*.66,12,z,4,2.4,3,AMBER,.4)
                m.disc(x,14,z,r/4,7,IRON)
                m.disc(x,17.6,z,r/7,.5,INK)
    if k=="offcut-basket" or cage:
        for i in range(10):
            x,z=(i*19%43)-21,(i*13%28)-14
            y=6+i*(2.7 if cage else .6)
            with m.turn((x,y,z),i*31):
                if cage:
                    b(x,y,z,26,5,8,PLATE if i%2 else RUST,.7)
                    bearing(m,x+4,y+2,z,5)
                else:
                    b(x,y,z,24,1.2,13,[RED,OAK,BRASS,RUST,JADE][i%5],.3,3)
                    for j in [-7,0,7]:m.disc(x+j,y+.65,z+3,1,.2,INK,sides=8)
                    b(x,y+.7,z-4,17,.2,1,PAPER)
        if cage:
            label(m,0,29,d/2+1,18)
            bearing(m,6,30,-3,12,BRASS)
            for i in range(10):
                with m.turn((6,30,-3),36*i):b(6,33,9,4,5,4,AMBER,.4)
            for x in [-36,36]:
                for z in [-26,26]:cap(m,x,36,z)


def shelf(m,k):
    b=m.box
    if k=="divider":
        for x in [-41,41]:
            b(x,4,0,8,7,42,PLATE,.8)
            for z in [-17,17]:b(x,7,z,8,2,6,AMBER,.4)
        for x in [-49,0,49]:b(x,38,0,5,74,6,IRON,.55)
        for x in [-24,24]:
            b(x,39,0,45,67,4,JADE,.8)
            for y,c in [(21,TEAL),(54,FOAM)]:
                b(x,y,0,42,28,5,c,.5)
            for y in [36,70]:b(x,y,0,45,3,6,PLATE,.5)
        b(0,74,0,105,5,8,TEAL,.65)
        stripes(m,0,76.7,0,9,True)
        for x in [-43,43]:cap(m,x,76.6,0)
        stripes(m,0,70,3.2,8)
        return
    for x in [-49,49]:
        for z in [-18,18]:
            b(x,40,z,4,80,4,JADE,.5)
            b(x,2,z,6,4,6,PLATE)
            for y in range(10,80,8):b(x,y,z+2.1,1,3,.35,INK)
    for y in [6,41,76]:
        b(0,y,0,104,4,40,TEAL,.65,1)
        b(0,y,20,99,1,1,FOAM)
        for i in range(3):
            x=(i-1)*31
            if k=="rack":
                carton(m,x,y+2,0,29,32,20 if y<76 else 12,[OAK,WOOD,"ae8154"][i])
            else:
                r=13
                b(x,y+2.7,0,26,1.7,29,OAK,.3)
                m.disc(x,y+16,0,r,29,[CORAL,"427887","c59464"][i],"z",20,.5)
                for s in [-1,1]:
                    for a,c in [(12,RUST),(11,OAK),(9,PAPER),(6,WOOD),(4,INK)]:
                        m.disc(x,y+16,s*(14.7+(12-a)*.11),a,.6,c,"z",16)
                b(x,y+29,0,6,1,26,PAPER)
                b(x,y+29.6,-6,3,.4,6,RUST)
        label(m,0,y,20.6,14)


def doors(m,k):
    b=m.box
    if k=="card-reader":
        b(0,5,0,58,10,37,PLATE,1,3)
        b(0,11,0,54,4,34,RUBBER,.8,2)
        b(-9,13,0,28,2,24,JADE,.6)
        b(-9,14,-3,21,1,12,INK)
        b(-9,15,-3,15,1,2,MINT)
        b(-9,15,7,24,2,3,IRON)
        for i in range(9):b(10+i%3*5,14,i//3*6-7,4,2,4,BRASS if i==8 else IRON,.5)
        return
    if k in ["vent","vent_open"]:
        b(0,1,0,80,3,48,INK,.5)
        for i in range(4):
            y=4+6*i
            for s in [-1,1]:
                b(s*39,y,0,4,6,48,PLATE)
                b(0,y,s*23,80,6,4,JADE)
                b(s*39,y+2,0,7,1,48,IRON)
                b(0,y+2,s*23,80,1,7,IRON)
        if k=="vent":
            for x in range(-32,33,8):
                with m.turn((x,26,0),-26,"z"):b(x,26,0,6,4,41,TEAL,.45)
            for x in [-39,39]:
                for z in [-22,22]:cap(m,x,25,z)
        return
    wall=k in ["wall","crevice"]
    w=100 if wall or k=="access-panel" else (61 if k=="hinged-panel" else 89)
    d=14 if wall else 7
    z=d/2
    color={"hinged-panel":RED,"sliding-panel":JADE,"access-panel":BLUE}.get(k,TEAL)
    b(0,43,0,w,86,d,PLATE,.7,1)
    for s in [-1,1]:
        for x in [-w/2+2,w/2-2]:b(x,43,s*z,4,84,3,IRON,.5)
        n=3 if wall else (2 if k=="access-panel" else 1)
        p=(w-9)/n
        for i in range(n):
            x=p*(i-(n-1)/2)
            b(x,45,s*z,p-1,77,3.5,FOAM if wall else TEAL,.75)
            b(x,69,s*(z+1.85),p-1,6,.5,color)
            b(x,12,s*(z+1.9),p-5,9,.6,IRON)
        b(0,4,s*(z+1),w-6,6,2,RUBBER,.45)
        if not wall:
            b(0,60,s*(z+2),w*.58,10,2,PLATE,.5)
            b(0,60,s*(z+3),w*.52,5,.65,INK)
            b(0,61,s*(z+3.4),w*.44,1,.25,BLUE)
    b(0,86,0,w,2,d+2,color,.5)
    for x in [-w*.43,w*.43]:cap(m,x,87,0)
    if wall:
        for x in [-36,35]:
            b(x,87.3,0,8,1,10,JADE,.35,1)
            b(x,87.9,0,6,.45,8,FOAM,.15,1)
            cap(m,x,88,0)
    if k=="crevice":
        for x in [3,6,9]:
            with m.turn((x,87,0),-29):
                b(x,87.3,(6-x)*1.65,2,.7,7,INK)
        x=7
        for i,a in enumerate([-30,39,15,-43,28,-25]):
            with m.turn((x,60-8*i,z+2.1),a,"z"):
                b(x,60-i*8,z+2.1,3,14,1,INK)
            x+=[1,4,-2,-1,0,0][i]
    if not wall:
        stripes(m,0,87.2,0,6,True)
        stripes(m,0,21,z+1.4,7)
        if k=="access-panel":
            for x in [-5,5]:b(x,41,z+2,3,15,4,RUBBER,.6)
            b(0,73,z+2,13,2,2,MINT)
        else:
            pull(m,-w*.31,41,z+2,12)
            m.disc(-w*.31,35,z+2,2.7,2,PLATE,"z")
            for y in [12,68]:m.disc(w/2,y,0,3,13,IRON,bevel=.5)


def build():
    for make,names in [
        (benches,"reader-desk sewing-bench packing-bench prototype salvage"),
        (machine,"conveyor scale motor-stand test-platform"),
        (house,"tea-table nightstand wash-sink stool"),
        (stores,"pallet stack carton-stack flat-cartons folded-cloths record-bundles pipe-bundle wire-spool clean-stores"),
        (tray,"return-cage parts-bins rotor-tray scrap-stack offcut-basket"),
        (shelf,"rack roll-rack divider"),
        (doors,"wall crevice hinged-panel access-panel sliding-panel card-reader vent vent_open"),
    ]:
        for name in names.split():
            model=Model()
            make(model,name)
            model.save(name)


if __name__=="__main__":
    build()
