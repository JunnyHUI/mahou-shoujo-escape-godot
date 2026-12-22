"""Bake the equipment viewer's armbinder and its independently visible fittings."""
from collections import defaultdict
from pathlib import Path
from math import cos, sin, pi, tau
import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial

OUT = Path(__file__).resolve().parents[1] / "items/models/armbinder.glb"
parts = defaultdict(list)
palette = {
    "Patent": ([156, 29, 59, 255], .22, .10),
    "Piping": ([104, 19, 46, 255], .36, .05),
    "SidePanel": ([112, 21, 46, 255], .32, .06),
    "Lining": ([59, 30, 42, 255], .78, .0),
    "Harness": ([36, 34, 41, 255], .31, .08),
    "Lace": ([59, 39, 45, 255], .44, .04),
    "Steel": ([202, 198, 202, 255], .23, .82),
    "Stitch": ([155, 105, 105, 255], .66, .0),
}

def sheet(group, material, rings, reverse=False):
    rings = np.array(rings)
    height, width, _ = rings.shape
    faces = []
    for row in range(height - 1):
        for col in range(width - 1):
            a = row * width + col
            faces.extend([(a, a+1, a+width), (a+1, a+width+1, a+width)])
    if reverse:
        faces = [f[::-1] for f in faces]
    parts[group, material].append(trimesh.Trimesh(vertices=rings.reshape(-1, 3), faces=faces, process=False))

def tube(group, material, points, radius, sides=8):
    pts = np.array(points, dtype=float)
    delta = np.gradient(pts, axis=0)
    axis = delta / np.linalg.norm(delta, axis=1)[:, None]
    guide = np.eye(3)[np.argmin(np.abs(axis).max(axis=0))]
    cross = np.cross(axis, guide)
    cross /= np.linalg.norm(cross, axis=1)[:, None]
    up = np.cross(axis, cross)
    angles = np.linspace(0, tau, sides + 1)
    rings = pts[:, None, :] + radius * (np.cos(angles)[None,:,None]*cross[:,None,:] + np.sin(angles)[None,:,None]*up[:,None,:])
    sheet(group, material, rings)

def loop(group, material, x, y, z, width, height, r):
    # Superellipse makes a rounded keeper frame with an open center.
    pts = []
    for angle in np.linspace(0, tau, 41):
        cx, cy = cos(angle), sin(angle)
        pts.append((x+width*np.sign(cx)*abs(cx)**.52, y+height*np.sign(cy)*abs(cy)**.52, z))
    tube(group, material, pts, r)

stations = [-1.32,-1.27,-1.13,-.96,-.84,-.74,-.60,-.25,.10,.36,.56,.63]
widths = [.04,.13,.225,.253,.236,.202,.246,.318,.395,.455,.505,.515]
depths = [.03,.10,.146,.165,.158,.145,.160,.185,.221,.246,.274,.276]
# Round the changes in taper, especially where the wrist closes into the mitt.
profile = np.array([stations, widths, depths]).T
for _ in range(3):
    lo, hi = profile[:-1], profile[1:]
    rounded = np.stack([.75*lo+.25*hi, .25*lo+.75*hi], axis=1)
    profile = np.vstack([profile[0], rounded.reshape(-1, 3), profile[-1]])
stations, widths, depths = profile.T
ys = np.linspace(stations[0], stations[-1], 90)

def shell(y, a, inset=0, folded=True):
    rx, rz = np.interp(y,stations,widths), np.interp(y,stations,depths)
    crease = .010*sin(24*y+1.7*sin(2*a))*(.45+.55*cos(a)**2) if folded else 0
    return np.array([(rx+inset+crease)*sin(a), y, (rz+inset+crease)*cos(a)])

def opening(y):
    return .058 + .142 * np.clip((y+.755)/.105,0,1)

# A red patent shell with a lined hollow opening, a laced placket and turned hems.
angles = np.linspace(0,1,81)
sheet("Sleeve","Patent",[[shell(y, opening(y)+t*(tau-2*opening(y))) for t in angles] for y in ys])
sheet("Sleeve","Lining",[[shell(y,t*tau,-.020) for t in angles] for y in ys], True)
for y in [stations[0],stations[-1]]:
    lip = [shell(y,t*tau) for t in angles]
    tube("Sleeve","Piping",lip,.014)
    sheet("Sleeve","Piping",[[shell(y,t*tau,d) for t in angles] for d in [-.021,0]])
# Close the last few millimetres of the palm end. Only the upper rim is open.
cap = [shell(ys[0], t*tau) for t in angles[:-1]]
parts["Sleeve","Piping"].append(trimesh.Trimesh(
    vertices=[(0,ys[0]-.009,0), *cap],
    faces=[[0,(i+1)%len(cap)+1,i+1] for i in range(len(cap))], process=False))

def panel_edge(y):
    return 2.24 + .33*np.exp(-((y+.62)/.55)**2) - .15*np.exp(-((y-.26)/.27)**2)

for side in [-1,1]:
    tube("Sleeve","Piping",[shell(y,side*opening(y),.005) for y in ys],.010)
    sheet("Sleeve","SidePanel",[[shell(y,side*a,.003) for a in np.linspace(1.53,panel_edge(y),13)]
                                  for y in ys], side < 0)
    tube("Sleeve","Piping",[shell(y,side*1.53,.005) for y in ys],.008)
    tube("Sleeve","Piping",[shell(y,side*panel_edge(y),.004) for y in ys],.006)
    for y in np.linspace(-1.19,.60,59):
        a = side*(opening(y)+.084)
        tube("Sleeve","Stitch",[shell(t,a,.005) for t in [y,y+.016]],.003,5)
        tube("Sleeve","Stitch",[shell(t,side*(panel_edge(t)-.068),.006) for t in [y,y+.016]],.002,5)
    # Wide leather keepers stand clear of the optional cuffs.
    for y in [-.70,.48]:
        spans = [(-.111,0),(-.095,.022),(-.078,.061),(0,.064),(.078,.061),(.095,.022),(.111,0)]
        rows = [[shell(y+d,side*.97+a,r,False) for a in np.linspace(-.10,.10,5)] for d,r in spans]
        sheet("Sleeve","Piping",rows)
        for col in (0,-1):
            tube("Sleeve","Piping",[row[col] for row in rows],.005)
        for d in (-.095,.095):
            p = shell(y+d,side*.97,.024,False)
            loop("Sleeve","Steel",*p,.009,.009,.004)
for y in (.589, .607):
    tube("Sleeve","Piping",[shell(y,t,.004) for t in np.linspace(.20,tau-.20,81)],.004)
eye_y = np.linspace(-.64,.55,10)
for y in eye_y:
    for side in [-1,1]:
        x, _, z = shell(y,side*.27,.013)
        loop("Sleeve","Steel",x,y,z,.018,.017,.0055)
for lo, hi in zip(eye_y,eye_y[1:]):
    for side in [-1,1]:
        a, b = shell(lo,side*.27,.021), shell(hi,-side*.27,.021)
        pts = [(1-t)*a+t*b+[0,0,.017*sin(t*pi)] for t in np.linspace(0,1,8)]
        tube("Sleeve","Lace",pts,.010)
for y in np.linspace(-1.24,-.76,25):
    tip = shell(y,0,.017)
    tube("Sleeve","Steel",[tip+[-.012,0,0],tip+[.012,0,0]],.0045,6)
loop("Sleeve","Steel",0,-.77,shell(-.77,0,.025)[2],.013,.045,.007)

def cuff(group, h, width):
    # A closed strap casts a lip shadow around the patent sleeve.
    cross = [(-width/2,.014),(-width/2,.036),(-width/2+.008,.043),(width/2-.008,.043),(width/2,.036),(width/2,.014),(-width/2,.014)]
    sheet(group,"Harness",[[shell(h+dy,t*tau,offset,False) for t in angles] for dy,offset in cross])
    x, _, z = shell(h,0,.051,False)
    loop(group,"Steel",x,h,z,.083,width*.53,.012)
    tube(group,"Steel",[(x-.010,h-width*.48,z),(x-.010,h+width*.48,z)],.007)
    tube(group,"Steel",[(x-.010,h,z),(x+.074,h,z+.007)],.006)
    for a in [.37,.57,.77]:
        p = shell(h,a,.048,False)
        loop(group,"Steel",*p,.007,.008,.0025)

    for side in [-1,1]:
        tube(group,"Piping",[shell(h+side*(width/2-.009),t*tau,.044,False) for t in angles],.0045)

cuff("UpperBand",.48,.117)
cuff("WristBand",-.70,.099)

STRAP_STEPS = 6

def path(anchors):
    # Cubic Hermite interpolation through the shoulder and its return path.
    a = np.array(anchors)
    tangents = np.gradient(a,axis=0)
    result = []
    for i in range(len(a)-1):
        for t in np.linspace(0,1,STRAP_STEPS,endpoint=False):
            result.append((2*t**3-3*t*t+1)*a[i]+(t**3-2*t*t+t)*tangents[i]+(-2*t**3+3*t*t)*a[i+1]+(t**3-t*t)*tangents[i+1])
    return result+[a[-1]]

# The front of the harness faces +Z. Laces and buckles are on the back of the sleeve.
def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)

def rivet(group, center, normal, radius=.018):
    stud = trimesh.creation.icosphere(subdivisions=1, radius=radius)
    normal = unit(np.asarray(normal, dtype=float))
    stud.vertices -= .48 * (stud.vertices @ normal)[:, None] * normal
    stud.apply_translation(center)
    parts[group, "Steel"].append(stud)

def strap(anchors, studs):
    # Carry an outward direction with the curve so the leather rolls over the shoulder.
    samples = np.array(path(anchors))
    points = samples[:, :3]
    tangent = unit(np.gradient(points, axis=0))
    across = unit(np.cross(tangent, samples[:, 3:6]))
    outward = np.cross(across, tangent)
    edge = across * samples[:, 6:7]
    # A crowned face, a bevel along both sides and a flat lining.
    profile = [(-1,-.005),(-1,.005),(-.89,.009),(0,.012),(.89,.009),
               (1,.005),(1,-.005),(.89,-.009),(-.89,-.009),(-1,-.005)]
    surface = np.stack([points+u*edge+h*outward for u,h in profile], axis=1)
    sheet("Shoulders", "Harness", surface)
    for index in (0, -1):
        rim = surface[index, :-1]
        cap = trimesh.Trimesh(vertices=np.vstack([rim,points[index]]),
                              faces=[[9,i,(i+1)%9] for i in range(9)], process=False)
        if index == 0:
            cap.invert()
        parts["Shoulders", "Harness"].append(cap)

    distances = np.r_[0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
    for side in (-1, 1):
        seam = points + side*.77*edge + .010*outward
        for pos in np.arange(.04, distances[-1]-.025, .031):
            ends = [np.interp([pos, pos+.017], distances, axis) for axis in seam.T]
            tube("Shoulders", "Stitch", np.array(ends).T, .00165, 5)
    for anchor in studs:
        i = anchor*STRAP_STEPS
        rivet("Shoulders", points[i] + outward[i]*.013, outward[i])

# A low, rounded silver link. Each strap doubles back around its own quadrant.
link_y, link_z = .954, .50
tube("Shoulders", "Steel", [(.108*cos(a), link_y+.077*sin(a), link_z)
                            for a in np.linspace(0,tau,65)], .014, 12)
for side in (-1, 1):
    for upper in (True, False):
        dy = 1 if upper else -1
        # Start on the underside of the tab, wrap the ring and emerge on the face.
        anchors = []
        for dist, height, normal, facing, width in [
                (.123,0,0,-1,.039), (.056,-.001,0,-1,.043),
                (0,-.024,0,-1,.040), (-.018,-.017,-.7,-.7,.039),
                (-.025,0,-1,0,.039), (-.018,.017,-.7,.7,.039),
                (0,.024,0,1,.040), (.068,.022,0,1,.046),
                (.125,.019,0,1,.047)]:
            anchors.append([.085+.80*dist, link_y+dy*(.047+.60*dist), link_z+height,
                            .80*normal, dy*.60*normal, facing, width])
        # xyz position, outward direction, half-width.
        if upper:
            anchors.extend([
                [.310,1.185,.415, .16,.45,1,.047],
                [.386,1.285,.213, .24,1,.33,.048],
                [.394,1.304,.015, .29,1,-.16,.049],
                [.363,1.216,-.216, .31,.82,-.62,.049],
                [.326,.999,-.379, .35,.38,-.88,.049],
                [.318,.757,-.462, .41,.17,-1,.053],
                [.324,.628,-.469, .43,0,-1,.058],
                [.326,.565,-.445, .48,0,-1,.056],
                [.322,.535,-.407, .50,0,-1,.039]])
            studs = [7, 15]
        else:
            anchors.extend([
                [.326,.760,.473, .33,.09,1,.050],
                [.502,.668,.375, .78,.08,.72,.051],
                [.624,.595,.187, 1,.04,.25,.050],
                [.622,.578,-.045, 1,0,-.26,.049],
                [.554,.581,-.205, .82,0,-.56,.048],
                [.486,.588,-.335, .85,0,-.62,.051],
                [.439,.587,-.388, .78,0,-.71,.052],
                [.400,.581,-.372, .72,0,-.76,.038]])
            studs = [7, 9, 10, 11, 15]
        strap(np.array(anchors) * [side,1,1,side,1,1,1], studs)

scene = trimesh.Scene()
for (group, name), meshes in parts.items():
    mesh = trimesh.util.concatenate(meshes)
    if group != "Shoulders":
        mesh.apply_transform(trimesh.transformations.rotation_matrix(pi, [0,1,0]))
        mesh.apply_translation([0,0,-.22])
    triangles = mesh.vertices[mesh.faces]
    face_normals = np.cross(triangles[:,1] - triangles[:,0], triangles[:,2] - triangles[:,0])
    normals = np.zeros_like(mesh.vertices)
    for corner in range(3):
        np.add.at(normals, mesh.faces[:,corner], face_normals)
    mesh.vertex_normals = normals / np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    rgba, rough, metal = palette[name]
    srgb = np.array(rgba[:3]) / 255.0
    linear = np.where(srgb <= .04045, srgb/12.92, ((srgb + .055)/1.055)**2.4)
    material = PBRMaterial(name=name,baseColorFactor=np.r_[np.round(linear*255),255].astype(np.uint8),
                           metallicFactor=metal,roughnessFactor=rough,doubleSided=True)
    mesh.visual = trimesh.visual.TextureVisuals(material=material)
    node = group + "_" + name
    scene.add_geometry(mesh,node_name=node,geom_name=node)
scene.export(OUT, include_normals=True)
