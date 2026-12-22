"""Build the factory's rotating pixel exhibits. +Y is up, +Z faces the player."""
import json
import math
import struct
import zlib
from contextlib import contextmanager
from functools import lru_cache
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "pixel_top" / "models"

INK, RUBBER, PLATE = "18232f", "293644", "455968"
IRON, SILVER, WHITE = "829ba5", "b9ced1", "ebefdc"
MINT, AMBER, BRASS = "70f5db", "ffbd4c", "d69148"
RUST, RED, CORAL = "8a402e", "c75a37", "e6804b"
JADE, TEAL, FOAM = "416767", "66908b", "99bcb1"
OAK, WOOD, PAPER = "a67550", "cf9963", "e5d3a7"
NAVY, BLUE = "36485c", "647a94"


@lru_cache(None)
def rgb(hexcode):
    return bytes.fromhex(hexcode)


class Model:
    """Bake a fixed light ramp into face colors for a stable palette at sprite scale."""

    def __init__(self):
        self.points = []
        self.indices = []
        self.transforms = []

    @contextmanager
    def turn(self, pivot, angle, axis="y"):
        a = math.radians(angle)
        self.transforms.append((pivot, math.cos(a), math.sin(a), axis))
        yield
        self.transforms.pop()

    def world(self, x, y, z):
        for (px, py, pz), c, s, axis in reversed(self.transforms):
            x, y, z = x-px, y-py, z-pz
            if axis == "y":
                x, z = c*x + s*z, c*z - s*x
            elif axis == "x":
                y, z = c*y - s*z, c*z + s*y
            else:
                x, y = c*x - s*y, c*y + s*x
            x, y, z = x+px, y+py, z+pz
        return x, y, z

    def face(self, vertices, color, shine=0):
        points = [self.world(*p) for p in vertices]
        a, b, c = points[:3]
        u, v = [[p[i]-a[i] for i in range(3)] for p in (b, c)]
        normal = [u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0]]
        length = math.hypot(*normal)
        nx, ny, nz = (n/length for n in normal)
        light = .68 + .38*ny + .175*nz - .08*nx
        light += .085*abs(nx) + .20*max(0, -nz) + .29*max(0, -ny)
        light += shine*max(0, .76*ny + .45*nz - .47*nx)**4
        index = len(self.points)
        for x, y, z in points:
            ramp = light + min(.06, max(-.05, (y-22)*.0018)) - .00055*x
            self.points.append((x, y, z, color, ramp))
        for i in range(1, len(points)-1):
            self.indices.extend((index, index+i, index+i+1))

    def solid(self, outline, y, height, color, bevel=0):
        # Outline is clockwise in the top view. Join concentric rings with flat facets.
        cx = sum(p[0] for p in outline)/len(outline)
        cz = sum(p[1] for p in outline)/len(outline)
        half_w = max(x-cx for x, z in outline)
        half_d = max(z-cz for x, z in outline)
        bevel = min(bevel, height*.42, half_w*.7, half_d*.7)
        def ring(h, inset):
            return [(x-(x-cx)*inset/half_w, h, z-(z-cz)*inset/half_d) for x, z in outline]
        lo, hi = y-height/2, y+height/2
        rings = [ring(lo, bevel), ring(hi, bevel)]
        if bevel:
            rings[1:1] = [ring(lo+bevel, 0), ring(hi-bevel, 0)]
        self.face(rings[0], color)
        self.face(rings[-1][::-1], color)
        for lower, upper in zip(rings, rings[1:]):
            for i in range(len(lower)):
                self.face([lower[i-1], upper[i-1], upper[i], lower[i]], color, .38 if bevel else 0)

    def box(self, x, y, z, w, h, d, paint, bevel=0, clip=0):
        a, b, l, r = x-w/2, x+w/2, z-d/2, z+d/2
        if clip:
            t = min(clip, .45*w, .45*d)
            points = [(a+t, l), (b-t, l), (b, l+t), (b, r-t), (b-t, r), (a+t, r), (a, r-t), (a, l+t)]
        else:
            points = [(a, l), (b, l), (b, r), (a, r)]
        self.solid(points, y, h, paint, bevel)

    def disc(self, x, y, z, radius, h, color, axis="y", sides=12, bevel=0):
        angles = [math.tau*i/sides for i in range(sides)]
        with self.turn((x, y, z), {"x":-90, "y":0, "z":90}[axis], "x" if axis=="z" else "z"):
            self.solid([(x+radius*math.cos(t), z+radius*math.sin(t)) for t in angles], y, h, color, bevel)

    def save(self, name):
        assert 0 < len(self.points) < 65536, name
        mins = [min(v[i] for v in self.points) for i in range(3)]
        maxs = [max(v[i] for v in self.points) for i in range(3)]
        center = [(a+b)*.5 for a, b in zip(mins, maxs)]
        scale = 1.94/math.dist(mins, maxs)
        palette = sorted({p[3] for p in self.points})
        rows = {paint: row for row, paint in enumerate(palette)}
        pos, uv = bytearray(), bytearray()
        for x, y, z, paint, ramp in self.points:
            pos.extend(struct.pack("<3f", *((p-c)*scale for p,c in zip((x,y,z),center))))
            uv.extend(struct.pack("<2f", min(.997, ramp/1.6), (rows[paint]+.5)/len(rows)))
        # Each texture row holds the full light ramp for one enamel color.
        def chunk(kind, data):
            return struct.pack(">I", len(data))+kind+data+struct.pack(">I", zlib.crc32(kind+data))
        pixels = bytearray()
        for paint in palette:
            pixels.append(0)
            for i in range(128):
                pixels.extend(min(255, round(v*(i+.5)/80)) for v in rgb(paint))
        png = b"\x89PNG\r\n\x1a\n"
        png += chunk(b"IHDR", struct.pack(">IIBBBBB", 128, len(rows), 8, 2, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(pixels))+chunk(b"IEND", b"")
        indices = struct.pack(f"<{len(self.indices)}H", *self.indices)
        data = bytearray()
        views = []
        for block in (pos, uv, indices, png):
            views.append(dict(buffer=0, byteOffset=len(data), byteLength=len(block)))
            data.extend(block)
            data.extend(bytes(-len(data)%4))
        count = len(self.points)
        doc = dict(asset={"version":"2.0"}, scene=0, scenes=[{"nodes":[0]}], 
                   nodes = [dict(name=name, mesh=0)], buffers=[dict(byteLength=len(data))], bufferViews=views, 
                   extensionsUsed = ["KHR_materials_unlit"], 
                   materials = [dict(extensions={"KHR_materials_unlit":{}}, pbrMetallicRoughness=dict(baseColorTexture=dict(index=0)))], 
                   samplers = [dict(minFilter=9728, magFilter=9728, wrapS=33071, wrapT=33071)], 
                   images = [dict(bufferView=3, mimeType="image/png")], textures=[dict(sampler=0, source=0)], 
                   meshes = [dict(primitives=[dict(attributes={"POSITION":0, "TEXCOORD_0":1}, indices=2, material=0)])], 
                   accessors = [dict(bufferView=0, componentType=5126, type="VEC3", count=count, 
                                   min = [(v-c)*scale for v, c in zip(mins, center)], 
                                   max = [(v-c)*scale for v, c in zip(maxs, center)]), 
                              dict(bufferView=1, componentType=5126, type="VEC2", count=count), 
                              dict(bufferView=2, componentType=5123, type="SCALAR", count=len(self.indices))])
        header = json.dumps(doc, separators=(", ", ":")).encode()
        header += b" "*(-len(header)%4)
        glb = struct.pack("<4sII", b"glTF", 2, 28+len(header)+len(data))
        glb += struct.pack("<I4s", len(header), b"JSON")+header
        glb += struct.pack("<I4s", len(data), b"BIN\0")+data
        (OUT/(name+".glb")).write_bytes(glb)


def label(m,x,y,z,width=13,top=False):
    with m.turn((x, y, z), -90 if top else 0, "x"):
        m.box(x, y, z, width, 5, .5, RUBBER)
        m.box(x, y, z+.3, width-1, 4, .18, PAPER)
        for i in range(int(width/2)-2):
            m.box(x-width/2+2+i*1.65, y, z+.45, .65, 2+i%2, .17, PLATE)


def stripes(m,x,y,z,count,top=False):
    with m.turn((x, y, z), -90 if top else 0, "x"):
        m.box(x, y, z, count*4+2, 4, .3, RUBBER)
        for i in range(count):
            at = x+4*i-2*(count-1)
            with m.turn((at, y, z), -34, "z"):
                m.box(at, y, z+.2, 2, 4, .22, AMBER)


def cap(m,x,y,z):
    m.disc(x, y, z, 1.55, .5, INK, sides=8)
    m.disc(x, y+.4, z, 1, .5, SILVER, sides=6)


def pull(m,x,y,z,w):
    for side in [-1, 1]:
        m.box(x+side*(w/2-1), y, z+1, 2.4, 3, 3, IRON, .4)
    m.box(x, y, z+2.65, w, 2.3, 2, BRASS, .4)
    m.box(x, y+.7, z+3.6, w-1, .6, .3, AMBER)


def shell(m,w,h,d,color,trim):
    b = m.box
    b(0, 2, 0, w-4, 4, d-3, INK, 1, 3)
    b(0, 5, 0, w+1, 3, d+1, RUBBER, .6, 2)
    b(0, 7, 0, w-3, 1.5, d-3, PLATE)
    b(0, h/2, -d/2+2, w-2, h-5, 3.9, trim, 1)
    b(0, h/2, -d/2-.25, w-13, h-17, .7, color, .24)
    for y in [h*.33, h*.67]:
        b(0, y, -d/2-1, w-22, 2, 1, trim, .3)
    b(0, h/2, -d/2+4, w-5, h-6, 1, RUBBER)
    for x in [-1, 1]:
        b(x*(w/2-2), h/2, 0, 4, h-5, d, color, .7)
        b(x*(w/2+.1), h/2, 0, .6, h-17, d-12, trim)
        b(x*(w/2+.4), h/2, 0, .6, h-20, d-15, color)
        for i in range(3):
            b(x*(w/2+.8), h-13-3*i, 0, .8, 1.4, d*.48, RUBBER)
        for z in [-1, 1]:
            b(x*(w/2-1), h/2, z*(d/2-2), 3, h-4, 4, trim, .6)
    b(0, h-2, 0, w+1, 4, d+1, trim, .8, 2)
    b(0, h, 0, w-4, 1.7, d-4, color, .5, 2)
    for x in [-1, 1]:
        for z in [-1, 1]:
            xx, zz = x*(w/2-3), z*(d/2-3)
            b(xx, h-.6, zz, 7, 3.6, 7, PLATE, .55, 1)
            cap(m, xx, h+1.3, zz)
    label(m, -w*.23, h+1, d*.26, min(16, w*.28), True)


def toolbox(m,opened):
    shell(m, 86, 55, 48, RED, RUST)
    b = m.box
    for z in [-12, 8]:
        b(0, 56, z, 53, 1.3, 2, RUST, .4)
    b(0, 56, 0, 39, 1, 13, RUST, .35, 2)
    b(0, 56.6, 0, 35, .5, 10, RUBBER)
    for x in [-14, 14]:
        b(x, 57, 0, 4, 2, 10, IRON, .6)
    b(0, 57.7, 0, 29, 2, 5, PLATE, .65)
    b(0, 58.2, 0, 22, 2, 6, INK, .8, 1)
    for i in range(3):
        y = 14+14.8*i
        z = 24+(28 if i==2 and opened else 0)
        b(0, y, 23, 78, 15, 2, INK)
        if z>24:
            b(0, y-5, z-18, 74, 2, 35, RUBBER)
            for x in [-36, 36]:
                b(x, y, z-18, 2, 11, 36, RUST, .5)
                b(x*1.04, y-1, z-18, 1.5, 3, 34, SILVER)
            b(0, y-.8, z-17, 2, 9, 29, IRON)
        b(0, y, z, 77, 13.7, 4, RED, .8, 1.5)
        b(0, y+1, z+2, 63, 6, 1, RUST)
        b(0, y+1, z+2.6, 58, 4, .5, INK)
        b(0, y+2, z+3.5, 59, 2, 3, SILVER, .45)
        b(0, y+2, z+5, 39, 2.2, .8, BRASS)
        b(-34, y, z+2.2, 3, 3, .6, PAPER)
    for x in [-39, 39]:
        b(x, 28, 26, 3, 46, 2, PLATE, .35)
        for y in [8, 47]:
            b(x, y, 27.2, 1.4, 1.4, .6, SILVER)


def cabinet(m,tall,opened):
    w, h, d = (50, 111, 42) if tall else (110, 45, 43)
    shell(m, w, h, d, TEAL, JADE)
    b = m.box
    for x in [-1, 1]:
        b(x*w*.34, h+1, 0, 2, 1, d*.49, FOAM, .28)
    for y in ([28, 85] if tall else [23]):
        b(0, y, 0, w-7, 2, d-5, IRON, .4)
        b(0, y, d/2-2, w-8, 2, 1, FOAM)
    if tall:
        m.disc(0, 79, 0, 1, 43, SILVER, "x")
        with m.turn((22, 0, 23), 100 if opened else 0):
            b(0, 57, 23, 44, 100, 3.6, JADE, .55)
            b(0, 57, 25, 40, 96, 1.5, TEAL, .5)
            for y in [18, 22, 26, 86, 90, 94]:
                b(0, y, 26, 24, 2, 1, INK)
                b(0, y+1, 26.6, 25, 1, 1, FOAM)
            b(-15, 54, 26, 7, 23, 1, RUBBER)
            b(-15, 54, 27.5, 3, 16, 3.4, BRASS, .7)
            b(0, 76, 26, 16, 6, .6, PLATE)
            b(0, 76, 26.5, 13, 4, .5, PAPER)
            b(-15, 40, 26, 3, 3, 2, INK)
            b(-15, 40, 27, 1.5, 1.5, 1, AMBER)
            b(0, 60, 21, 31, 78, 1, TEAL)
            for y in [35, 86]:
                b(0, y, 20, 34, 3, 2, FOAM)
        for y in [18, 56, 95]:
            m.disc(22, y, 23, 1.7, 9, SILVER)
    else:
        for y in [7, 41]:
            b(0, y, 24, 104, 2.5, 8, PLATE, .45)
        for side in [1, -1]:
            x = side*25 if not opened or side==1 else 23
            z = 22 if side==1 else 25
            b(x, 24, z, 51, 32, 2.4, JADE, .5)
            b(x, 24, z+1.2, 48, 29, 1, TEAL, .28)
            b(x-side*19, 24, z+2, 5, 15, 1, INK)
            b(x-side*19, 24, z+2.8, 2.2, 12, 1.7, BRASS, .38)
            label(m, x+side*7, 33, z+2)
            for y in [14, 17]:
                b(x+side*6, y, z+2, 22, 1.4, .4, JADE)

def safe(m,opened):
    shell(m, 78, 83, 67, BLUE, NAVY)
    b = m.box
    b(0, 84, 0, 60, 1.2, 38, NAVY, .3, 4)
    b(0, 84.7, 0, 56, .8, 34, BLUE, .3, 3)
    stripes(m, 12, 85.3, 10, 5, True)
    b(0, 44, 0, 70, 3, 56, IRON, .6)
    for x in [-1, 1]:
        b(34*x, 43, 33, 4, 73, 4, INK)
    for y in [8, 78]:
        b(0, y, 33, 71, 3, 4, INK)
    with m.turn((36, 0, 37), 100 if opened else 0):
        b(0, 43, 35, 69, 69, 9, PLATE, 1.2, 3)
        b(0, 43, 40, 64, 64, 3, BLUE, .8)
        b(0, 43, 42, 56, 56, 1, NAVY)
        b(0, 43, 42.6, 53, 53, 1, BLUE)
        for x in [-27, 27]:
            for y in [16, 70]:
                m.disc(x, y, 43, 1.45, 1, SILVER, "z", 6)
        for radius, z, c in [(14, 44, INK), (12, 45, IRON), (10, 46, PLATE), (7, 47, RUBBER)]:
            m.disc(-10, 43, z, radius, 2, c, "z", 20, .4)
        for i in range(3):
            with m.turn((-10, 43, 49), i*120+15, "z"):
                b(-10, 50, 49, 3.5, 16, 3, SILVER, .6)
                b(-10, 56, 49, 5, 7, 5, BRASS, 1)
        m.disc(-10, 43, 50, 4, 4, SILVER, "z", 8, .6)
        b(14, 47, 44, 14, 22, 2, RUBBER, .5)
        b(14, 54, 45.5, 10, 3, 1, MINT)
        for x in [10, 14, 18]:
            for y in [41, 45, 49]:
                b(x, y, 45.5, 2.6, 2.3, 1.3, IRON, .25)
        b(14, 30, 44, 11, 3, 2, AMBER)
        b(0, 43, 30, 54, 50, 3, NAVY, .7)
        for y in [21, 43, 65]:
            m.disc(-29, y, 30, 2.5, 19, SILVER, "x")
            b(-15, y, 28, 19, 4, 2, IRON)
        m.disc(0, 43, 27, 10, 4, PLATE, "z")
    for y in [18, 67]:
        m.disc(36, y, 37, 4, 14, RUBBER)
        m.disc(36, y, 37, 4.4, 10, IRON, bevel=.7)


def crate(m,opened):
    shell(m, 96, 61, 62, "be925b", "755840")
    b = m.box
    for x in [-33, 33]:
        b(x, 62, 0, 7, 3, 58, PLATE, .5)
        b(x, 63.4, 0, 4, 1.2, 55, IRON, .3)
        for z in [-23, 23]:
            cap(m, x, 64, z)
    for z in [-18, -11, -4, 3]:
        b(0, 62, z, 49, 1.3, 3, "996d45", .5)
    stripes(m, 15, 62.3, 17, 5, True)
    for x in [-44, 44]:
        b(x, 33, 32, 5, 51, 4, PLATE, .6)
        b(x, 33, 34, 2, 46, .5, IRON)
    for i in range(2 if opened else 8):
        y = 55-i*6
        b(0, y, 31, 82, 5.9, 3, "b48250", .45)
        b(0, y+1.8, 32.6, 79, .8, .4, "e2b276")
    y = 43 if opened else 7
    b(0, y+1, 32, 82, 5, 5, PLATE, .6)
    for x in [-28, 28]:
        pull(m, x, y+1, 34, 15)
    stripes(m, 0, y+1, 34.6, 5)



def workbench(m):
    b = m.box
    for x in [-48, 48]:
        for z in [-17, 17]:
            b(x, 19, z, 6, 36, 6, TEAL, .8)
            b(x, 2, z, 8, 4, 8, RUBBER, .7)
            b(x, 30, z, 7, 6, 7, JADE, .5)
        b(x, 11, 0, 4, 4, 34, JADE, .45)
    b(0, 12, -17, 96, 6, 3, PLATE)
    b(0, 34, 0, 104, 6, 40, RUBBER, 1)
    for x in [-25, 25]:
        b(x, 34, 21, 48, 6, 3, TEAL, .5)
        pull(m, x, 34, 22, 16)
    b(0, 39, 0, 110, 5, 46, OAK, .8, 2)
    for i, z in enumerate([-18, -9, 0, 9, 18]):
        b(0, 41.7, z, 108, 1, 8.7, [WOOD, "b98252"][i%2], .25)
        for x in [-50, 50]:
            m.disc(x, 42.25, z, .8, .25, PLATE, sides=6)
    b(-26, 42.6, 0, 50, 1, 37, JADE, .4, 2)
    for x in range(-47, -6, 4):
        b(x, 43.2, 15, 1, .25, 3 if x%8==1 else 1.5, FOAM)
    for z in range(-12, 13, 4):
        b(-47, 43.2, z, 1.5, .25, .5, FOAM)
    with m.turn((-32, 44, 0), -39):
        b(-32, 44, 0, 4, 1.7, 25, IRON, .4)
        b(-32, 45, 0, 1.5, .45, 16, SILVER)
        for x in [-35, -29]:
            b(x, 44.4, -12, 3, 2.4, 6, SILVER, .5)
        b(-32, 44.4, -9, 8, 2.4, 3, SILVER, .4)
        m.disc(-32, 44, 12, 4.5, 2.1, SILVER, sides=8, bevel=.3)
        m.disc(-32, 45.1, 12, 2, .35, RUBBER, sides=6)
    with m.turn((-12, 44, 0), -15):
        b(-12, 44, 3, 1.5, 1.6, 21, SILVER, .3)
        b(-12, 45, -7, 5, 4.5, 14, RED, 1, 1.4)
        b(-12, 45, -2, 5.4, 5, 2, RUBBER, .6)
        b(-12, 47.4, -9, 1, .3, 7, CORAL)
    for x, z in [(6, -9), (14, -6), (8, 5)]:
        m.disc(x, 43.5, z, 3.3, 2.5, SILVER, sides=6, bevel=.4)
        m.disc(x, 44.8, z, 1.5, .25, PLATE, sides=8)
    m.disc(33, 44, 1, 13, 4, PLATE, bevel=.6)
    m.disc(33, 46, 1, 11, 3, TEAL, bevel=.7)
    b(33, 51, 2, 13, 8, 23, JADE, 1)
    for z in [-10, 7]:
        b(33, 55, z, 20, 10, 7, TEAL, 1, 1)
        b(33, 59, z, 21, 4, 6, SILVER, .6)
    m.disc(33, 51, 14, 3.5, 10, IRON, "z")
    m.disc(33, 51, 19, 4, 3, PLATE, "z")
    with m.turn((33, 51, 19), 19, "z"):
        b(33, 51, 19, 24, 1.6, 1.6, SILVER)
        for x in [21, 45]:
            m.disc(x, 51, 19, 1.8, 3, IRON, "x")


def file_rack(m):
    b = m.box
    for x in [-53, 53]:
        for z in [-15, 15]:
            b(x, 41, z, 4, 80, 4, JADE, .5)
            b(x, 2, z, 6, 4, 6, RUBBER)
            for y in range(12, 80, 8):
                b(x, y, z+2, 1.4, 3, .4, INK)
    for angle in [-32, 32]:
        with m.turn((0, 40, -16), angle, "z"):
            b(0, 40, -16, 124, 3, 2, PLATE)
    for y in [6, 40, 74]:
        b(0, y, 0, 112, 4, 35, TEAL, .65, 1.5)
        b(0, y, 17.6, 108, 1.4, .6, FOAM)
    colors = [OAK, WOOD, "bd9469", "a5694c", TEAL]
    for row in [0, 1]:
        for i in range(10):
            y = 8+row*34
            x = 9.8*(i-4.5)
            h = 23+((i+2*row)*7)%6
            z = 1+((i+row)%3)
            b(x, y+h/2, z, 9.3, h, 24, colors[(i+row*3)%5], .55)
            b(x, y+h, z, 7, .7, 21, PAPER)
            b(x, y+h-7, z+12, 6, 9, .8, WHITE)
            b(x, y+h-5, z+12.5, 4, 1.8, .35, [RED, JADE, BRASS][(i//3+row)%3])
            b(x, y+h-8, z+12.5, 3, .85, .35, IRON)
            m.disc(x, y+5, z+12, 1.65, 1, INK, "z", 8)
    for x in [-39, -13, 13, 39]:
        b(x, 77, 0, 23, 2, 30, OAK, .45, 1)
        b(x, 79, 0, 21, 3, 27, PAPER, .4)
        b(x, 81, 0, 23, 1, 29, "c39a6a", .35, 1)
        b(x-5, 81, -15, 10, 1.2, 3, BRASS)
        b(x, 81.6, 1, 16, .4, 18, WHITE)
        for j, l in enumerate([8, 12, 9, 11]):
            b(x, 82, j*3-4, l, .45, 1, TEAL)


def service(m):
    b = m.box
    b(0, 2, 0, 104, 4, 60, INK, .8, 4)
    b(0, 5, 0, 102, 3, 58, IRON, .65, 3)
    b(0, 6.5, 0, 96, 2, 52, PLATE, .5, 2)
    b(-13, 8, 0, 62, 2, 45, INK, .5, 2)
    for i in range(9):
        z = -18+i*4.5
        with m.turn((-13, 10, z), -18, "x"):
            b(-13, 10, z, 57, 1.45, 2.55, TEAL, .4)
    for x in [-29, 3]:
        b(x, 8, 0, 2, 2, 39, IRON)
    for z in [-15, 15]:
        m.disc(-44, 9, z, 2.7, 10, SILVER, "z", 10, .5)
    b(32, 8, 0, 24, 2.4, 43, JADE, .6)
    for z in range(-15, 6, 4):
        b(32, 9.2, z, 17, .5, 1.75, RUBBER)
    stripes(m, 32, 9.4, 15, 5, True)
    for x in [-46, 46]:
        for z in [-24, 24]:
            m.disc(x, 8, z, 3, 2, INK)
            m.disc(x, 10, z, 2.4, 4, BRASS, sides=6, bevel=.45)
            b(x, 12, z, 3.5, .5, .8, RUBBER)


def cot(m):
    b = m.box
    for x in [-24, 24]:
        for z in [-51, 51]:
            b(x, 11, z, 4, 21, 4, IRON, .55)
            b(x, 2, z, 5, 4, 5, RUBBER)
        b(x, 14, 0, 4, 6, 106, PLATE, .8)
        b(x, 15, 0, 5, 1.5, 78, IRON)
    for z in [-51, 51]:
        b(0, 14, z, 48, 5, 4, PLATE, .6)
    b(0, 18, 0, 53, 5, 109, IRON, .75, 2)
    b(0, 24, 0, 52, 10, 107, PAPER, 2, 3)
    b(0, 25, 0, 52.6, 1, 107.5, WHITE, 0, 3)
    b(0, 31, -39, 40, 7, 21, "ebddbd", 2.5, 4)
    b(0, 34, -39, 34, 2.4, 16, WHITE, .9, 3)
    for x in [-18, 18]:
        b(x, 34, -39, 1.3, .7, 12, PAPER)
    b(0, 28, 13, 54, 8, 81, JADE, 2, 3)
    b(0, 31, 13, 53, 4, 79, "418280", 1.55, 2)
    b(0, 32, -19, 54, 4, 13, FOAM, 1.3, 1)
    for z in [-16, 44, 47]:
        b(0, 33.5, z, 51, 1.5, 1.5, TEAL)
    for x in [-23, 23]:
        b(x, 33, 15, 1, .8, 57, TEAL)
    for z in [-54, 54]:
        for x in [-25, 25]:
            m.disc(x, 22, z, 1.7, 23, SILVER, bevel=.4)
        m.disc(0, 33, z, 1.65, 51, SILVER, "x", bevel=.4)
        m.disc(0, 33, z, 2, 25, PLATE, "x", bevel=.4)


def cart(m):
    b = m.box
    for x in [-36, 36]:
        for z in [-18, 18]:
            m.disc(x, 7, z, 6, 5, INK, "z", 16, .7)
            m.disc(x, 7, z, 3, 6, IRON, "z")
            m.disc(x, 7, z, 1.5, 7, BRASS, "z", 6)
            b(x, 12, z, 4, 8, 4, PLATE)
    b(0, 16, 0, 100, 6, 53, PLATE, 1, 4)
    b(0, 19, 0, 98, 3, 51, NAVY, .6, 3)
    for x in [-43,43]:
        for z in [-25,25]:
            b(x,17,z,11,8,5,RUBBER,.65,1)
            cap(m,x,21,z)
    for i in range(8):b(-35+i*10,20,0,4,.6,47,IRON)
    for z in [-26.5, 26.5]:
        b(0, 16, z, 69, 2, 1, AMBER)
    for z in [-20, 20]:
        m.disc(-45, 38, z, 1.8, 43, SILVER)
        m.disc(-45, 23, z, 3, 7, PLATE)
    m.disc(-45, 59, 0, 2, 44, IRON, "z")
    m.disc(-45, 59, 0, 2.6, 33, INK, "z")
    for x, z, w, d, h, c in [(-16, 0, 43, 45, 37, OAK), (26, -12, 36, 21, 28, WOOD), (26, 11, 36, 21, 20, "b98b5e")]:
        y = 20.5+h/2
        b(x, y, z, w, h, d, c, .65, 1)
        b(x, y, z, 6, h+.65, d+.7, PAPER)
        b(x, y+h/2+.2, z, w-.5, .5, 1, "825535")
        label(m, x+w*.28, y+h*.1, z+d/2, 11)
        label(m, x+w*.27, y+h*.5+.25, z-d*.22, 11, True)

def drone(m):
    b = m.box
    for x in [-35, 35]:
        for z in [-32, 32]:
            center = (x, 7, z)
            with m.turn((0, 4, 0), math.degrees(math.atan2(x, z))):
                b(0, 3, 23.7, 7, 4, 47, PLATE, 1)
                b(0, 5, 23, 4, 2, 19, IRON, .5)
                b(0, 6, 18, 5, 1.4, 4, AMBER)
            for j in range(20):
                with m.turn(center, 18*j):
                    b(x, 9, z+18, 6, 5, 2.5, PLATE, .45)
                    b(x, 12, z+18, 6, 1.5, 2.7, AMBER if j%5==0 else SILVER, .25)
            for j in range(3):
                with m.turn(center, 120*j+x):
                    b(x, 8, z+9, 4, 1.7, 14, TEAL, .45, 1.2)
                    b(x, 9, z+14, 3, .6, 2, FOAM)
            m.disc(x, 6, z, 5.6, 10, RUBBER, bevel=.7)
            m.disc(x, 11, z, 4.4, 3, IRON, bevel=.6)
            m.disc(x, 13, z, 2.4, 1, AMBER, sides=6)
    b(0, 4, 0, 37, 14, 42, RUBBER, 2, 7)
    b(0, 10, 0, 40, 11, 42, IRON, 2, 8)
    b(0, 14, 0, 29, 9, 39, "a8c6bb", 2, 6)
    for x in [-15, 15]:
        b(x, 15, -1, 5, 3, 24, JADE, .7, 1)
        b(x, 17, 6, 3, 1, 7, MINT)
        b(x, 0, 0, 3, 15, 24, PLATE, 1, 1)
        b(x, -8, 0, 5, 4, 31, INK, .8, 1)
    for z in range(-12, 2, 4):
        b(0, 18.7, z, 16, 1.2, 2.4, PLATE, .35)
    b(0, 19, 9, 19, 1.3, 5, TEAL, .35, 1)
    b(0, 20, 9, 13, .8, 1.8, MINT)
    b(0, 5, 20, 26, 13, 9, PLATE, 1.7, 2)
    for r, z, c in [(8, 24, IRON), (6, 26, INK), (4, 27, "b53235"), (2.7, 28, "ff6549")]:
        m.disc(0, 5, z, r, 2.6, c, "z", 12, .4)
    m.disc(-1, 6, 29.4, 1, .4, WHITE, "z", 8)
    for x in [-10, 10]:
        b(x, 5, 25, 2, 4, 2, AMBER)


def patrol_box(m):
    b = m.box
    for z in [-29, 29]:
        b(0, 11, z, 87, 18, 14, RUBBER, 2, 5)
        for x in [-30, -10, 10, 30]:
            for radius, offset, c in [(8, 7, INK), (6, 8, IRON), (4, 9, PLATE), (2, 10, BRASS)]:
                m.disc(x, 11, z+math.copysign(offset, z), radius, 2, c, "z", 12, .3)
        for x in range(-36, 41, 6):
            b(x, 2, z, 4, 3, 15, PLATE, .5)
        b(0, 22, z, 94, 6, 18, PLATE, 1, 3)
        b(0, 25, z, 82, 3, 17, BRASS, .6, 2)
    b(0, 27, 0, 99, 29, 59, NAVY, 2.4, 6)
    b(0, 38, 0, 102, 12, 62, RUBBER, 1.8, 6)
    b(0, 44, 0, 101, 5, 61, "ce8541", 1.1, 6)
    b(0, 46, 0, 89, 3, 53, "e2a154", .8, 4)
    for x in [-44, 44]:
        b(x, 46, 0, 7, 4, 50, PLATE, .8, 2)
        for z in [-20, 20]:
            cap(m, x, 48, z)
    b(-17, 48, 0, 33, 3, 38, PLATE, .6, 3)
    for z in range(-14, 16, 5):
        b(-17, 50, z, 27, 2, 3, IRON, .6)
    b(18, 48, 0, 31, 2, 33, "b36b31", .55, 3)
    b(18, 49, 0, 27, 2, 29, "d99145", .55, 2)
    stripes(m, 18, 50, 7, 5, True)
    b(0, 34, 31, 58, 15, 6, PLATE, .9, 1.5)
    b(0, 34, 34, 52, 10, 3, INK, .6, 1)
    b(0, 35, 36, 27, 3, 1, "f25a3d")
    b(0, 35, 37, 12, 2, 1, "ffe388")
    for x in [-36, 36]:
        b(x, 35, 31, 9, 12, 4, IRON, .8)
        b(x, 35, 33, 5, 7, 1, RUBBER)
        b(x, 35, 34, 3, 4, 1, AMBER)
        b(x, 32, -31, 10, 11, 4, PLATE, .7)
    for x in [-51, 51]:
        b(x, 26, 0, 4, 20, 41, PLATE, .6)
        for y in [22, 26, 30]:
            b(x*1.045, y, 0, 1, 2, 30, INK)


def scope(m):
    b = m.box
    b(0, 3, 0, 94, 6, 54, RUBBER, 1, 3)
    b(0, 14, 0, 98, 20, 56, PLATE, 2, 3)
    b(0, 24, 0, 100, 4, 58, IRON, 1, 2)
    for x in [-46, 46]:
        for z in [-25, 25]:
            cap(m, x, 26, z)
    for x in [-50, 50]:
        for y in [9, 13, 17]:
            b(x, y, 0, 1.4, 1.8, 30, RUBBER)
    b(-13, 28, -11, 59, 5, 22, NAVY, 1, 3)
    b(-13, 32, -11, 7, 11, 7, RUBBER, .6)
    with m.turn((-13, 41, -10), -22, "x"):
        b(-13, 43, -10, 60, 34, 9, PLATE, 1.3, 2)
        b(-13, 43, -5, 55, 29, 2.5, INK, .7)
        b(-13, 43, -3.5, 50, 25, 1, "15434b")
        for x in range(-33, 9, 5):
            b(x, 43, -2.9, .4, 24, .25, TEAL)
        for y in range(33, 55, 5):
            b(-13, y, -2.9, 49, .4, .25, TEAL)
        for i in range(48):
            y = 43+7*math.sin(i*.32)*(.4+.6*math.sin(i*.07))
            b(-36.5+i, y, -2.5, 1.3, 2.4, .6, MINT)
        b(-13, 43, -15, 29, 19, 3, NAVY, .5)
    for i, c in enumerate([AMBER, MINT, CORAL]):
        z = 13-i*13
        m.disc(31, 27, z, 6, 2, RUBBER)
        m.disc(31, 30, z, 4.6, 6, PLATE, bevel=.8)
        m.disc(31, 33, z, 3, 1, c)
        b(31, 33.6, z-1, .9, .4, 3, INK)
    b(-24, 27, 15, 34, 2, 13, RUBBER, .4)
    for i in range(6):
        for z in [12, 17]:
            b(-36.5+5*i, 29, z, 4, 2, 3.6, FOAM if i<5 else AMBER, .4)
    for x in [-34, -24, -14]:
        m.disc(x, 14, 29, 3.5, 4, INK, "z")
        m.disc(x, 14, 31, 2, 1, SILVER, "z")
    for y in [11, 15, 19]:
        b(22, y, 28, 37, 1.5, 1.5, INK)


def jig(m):
    b = m.box
    b(0, 4, 0, 93, 8, 64, RUBBER, 1, 4)
    b(0, 15, 0, 98, 19, 66, "34546b", 1.5, 3)
    b(0, 24, 0, 101, 6, 69, PLATE, 1, 4)
    b(0, 27, 0, 96, 2, 64, IRON, .65, 3)
    for x in [-42, 42]:
        for z in [-27, 27]:
            cap(m, x, 28, z)
        b(x, 13, 33, 6, 18, 3, PLATE)
    b(0, 14, 33, 42, 11, 3, JADE, .8)
    for y in [11, 14, 17]:
        b(0, y, 35, 35, 1.6, 1, RUBBER)
    stripes(m, -26, 28, 24, 6, True)
    for z in [-14, 14]:
        b(0, 28, z, 85, 2, 6, INK)
        b(0, 29, z, 83, 2, 2, PLATE)
    for r, y, h, c in [(21, 30, 4, NAVY), (18, 34, 5, IRON), (15, 39, 8, TEAL), (16, 44, 3, PLATE), 
                    (13, 46, 2, SILVER), (11, 47, 1.5, INK), (7, 48, 4, BLUE), (4, 50, 3, MINT)]:
        m.disc(0, y, 0, r, h, c, sides=16, bevel=.6)
    for i in range(8):
        with m.turn((0, 0, 0), 45*i):
            b(0, 48, 9, 2.3, 2, 5, IRON, .45)
            cap(m, 0, 32, 19)
            b(0,45.6,14,6,.35,1.2,MINT)
    for sign in [-1, 1]:
        x, z = 32*sign, 14*sign
        b(x, 32, z, 14, 7, 13, RED, .75, 2)
        b(x, 39, z, 10, 12, 9, BRASS, .8)
        b(x-sign*5, 44, z, 20, 5, 7, AMBER, .8)
        b(x-sign*16, 43, z, 4, 9, 8, RUBBER, .6)
        cap(m, x, 46.5, z)
    b(30, 30, -23, 15, 4, 10, RUBBER, .5)
    b(30, 38, -23, 7, 20, 5, IRON, .4)
    b(30, 38, -20.4, 3, 14, .4, BRASS)
    b(30, 52, -23, 24, 16, 5, NAVY, 1, 2)
    b(30,60,-22,18,.65,1.5,MINT)
    b(30, 52, -20, 20, 12, 1, INK)
    for i in range(4):
        b(23+i*4.4, 50, -19, 2.5, 3+i*1.6, 1, MINT)


def mop_cart(m):
    b = m.box
    for x in [-29, 29]:
        for z in [-16, 16]:
            m.disc(x, 5, z, 4.6, 4, RUBBER, "z", 12, .6)
            m.disc(x, 5, z, 2, 5, SILVER, "z")
            b(x, 8, z, 3, 7, 3, PLATE)
    b(0, 12, 0, 74, 6, 46, PLATE, 1.2, 3)
    b(0, 15, 0, 72, 3, 44, TEAL, .7, 3)
    for z in [-17, 17]:
        m.disc(32, 36, z, 1.8, 46, IRON)
    m.disc(32, 59, 0, 2, 37, INK, "z")
    for r, y, h, c in [(16, 19, 5, JADE), (17, 29, 20, TEAL), (18, 40, 4, FOAM), (15, 42, 1, INK), (13, 42.5, .4, "457085")]:
        m.disc(-14, y, 0, r, h, c, sides=16, bevel=.7)
    for z in [-17, 17]:
        m.disc(-14, 35, z, 2.5, 3, SILVER, "z")
    with m.turn((-14, 42, 0), -22, "z"):
        m.disc(-14, 61, 0, 1.6, 45, WOOD)
        m.disc(-14, 80, 0, 2, 9, JADE, bevel=.45)
        m.disc(-14, 44, 0, 4.5, 6, PAPER)
    b(20, 24, 0, 25, 16, 39, PLATE, 1, 2)
    b(20, 32, 0, 26, 3, 40, IRON, .6, 2)
    for z, c in [(-9, JADE), (10, FOAM)]:
        b(20, 37, z, 13, 14, 12, c, 1, 2)
        b(20, 45, z, 7, 5, 7, PAPER, .6)
        b(18, 48, z, 13, 3, 6, RED, .6)
        b(20, 37, z+6.2, 8, 6, .7, WHITE)
    stripes(m, 20, 24, 19.6, 4)


def build():
    for name, make in [("workbench", workbench), ("file-rack", file_rack), ("cot", cot), ("cart", cart), 
                      ("scope", scope), ("robot-jig", jig), ("mop-cart", mop_cart), 
                      ("service", service), ("patrol-drone", drone), ("patrol-box", patrol_box)]:
        model = Model()
        make(model)
        model.save(name)
    for name, make in [("locker-tall", lambda m, o:
        cabinet(m, True, o)), 
                      ("locker-low", lambda m, o:cabinet(m, False, o)), 
                      ("safe", safe), ("crate", crate), ("toolbox", toolbox)]:
        for opened in [False, True]:
            model = Model()
            make(model, opened)
            model.save(name+("-open" if opened else ""))


if __name__=="__main__":
    build()
