import math
import numpy as np
import trimesh
from trimesh.transformations import translation_matrix, rotation_matrix

scene = trimesh.Scene()
C = {
    "skin":[245,202,177,255], "hair":[17,18,34,255], "hair2":[31,38,65,255],
    "coat":[12,29,66,255], "coat2":[25,73,130,255], "white":[225,235,250,255],
    "silver":[175,199,225,255], "gold":[224,176,67,255], "blue":[34,160,255,255],
    "glow":[80,210,255,255], "black":[12,15,28,255]
}
def add(mesh, name, color, pos=(0,0,0), rot=None):
    mesh.visual = trimesh.visual.TextureVisuals(material=trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=C[color],
        metallicFactor=0.65 if color in ("silver","gold") else 0.15,
        roughnessFactor=0.3 if color in ("silver","gold","blue") else 0.72))
    transform = translation_matrix(pos)
    if rot is not None:
        transform = transform @ rot
    mesh.apply_transform(transform)
    scene.add_geometry(mesh, node_name=name+str(len(scene.geometry)), geom_name=name+str(len(scene.geometry)))
def sph(name,color,pos,scale):
    mesh=trimesh.creation.icosphere(subdivisions=2,radius=1); mesh.apply_scale(scale); add(mesh,name,color,pos)
def box(name,color,pos,scale):
    add(trimesh.creation.box(extents=scale),name,color,pos)
def cyl(name,color,pos,radius,height,axis=(0,1,0)):
    mesh=trimesh.creation.cylinder(radius=radius,height=height,sections=12)
    a=np.array([0.,0.,1.]); b=np.array(axis,dtype=float); b/=np.linalg.norm(b)
    mesh.apply_transform(trimesh.geometry.align_vectors(a,b)); add(mesh,name,color,pos)
def cone(name,color,pos,radius,height,axis=(0,1,0)):
    mesh=trimesh.creation.cone(radius=radius,height=height,sections=8)
    a=np.array([0.,0.,1.]); b=np.array(axis,dtype=float); b/=np.linalg.norm(b)
    mesh.apply_transform(trimesh.geometry.align_vectors(a,b)); add(mesh,name,color,pos)
# Aether: black spiky hair, blue-violet eyes, dark blue/white coat, silver armor, blue crystals and cape.
for x in [-.22,.22]:
    box("armored_boot","black",(x,.16,-.02),(.34,.28,.55)); box("boot_trim","gold",(x,.29,-.02),(.35,.055,.52))
    box("shin_guard","silver",(x,.58,0),(.27,.58,.28)); box("shin_blue","blue",(x,.58,-.15),(.11,.4,.035))
    cyl("thigh","coat",(x,1.03,0),.18,.62)
sph("torso","coat",(0,1.55,0),(.48,.58,.29))
box("chest_panel","white",(0,1.63,-.265),(.38,.58,.055)); box("inner_blue","coat2",(0,1.66,-.30),(.16,.55,.04))
for x in [-.26,.26]:
    box("long_coat_tail","coat",(x,.96,.03),(.28,1.0,.16)); box("tail_blue_lining","coat2",(x,.96,-.065),(.12,.88,.025))
    cone("tail_tip","blue",(x,.42,.03),.16,.34)
box("belt","gold",(0,1.27,-.31),(.72,.10,.08)); sph("belt_gem","blue",(0,1.27,-.37),(.10,.12,.06))
sph("chest_crystal","glow",(0,1.85,-.32),(.13,.16,.07))
for x in [-.53,.53]:
    sph("shoulder_plate","silver",(x,1.91,0),(.31,.22,.32)); cone("shoulder_spike","silver",(x*1.25,2.05,0),.13,.35,axis=(x*.35,1,0))
    cyl("upper_arm","coat",(x*1.12,1.55,0),.13,.52); sph("gauntlet","silver",(x*1.12,1.27,-.02),(.16,.20,.16))
cyl("neck","skin",(0,2.14,0),.13,.22); sph("face","skin",(0,2.43,-.01),(.28,.37,.25))
sph("hair_cap","hair",(0,2.68,.02),(.34,.24,.30))
for i,(x,y,z,size) in enumerate([(-.26,2.62,-.03,.25),(-.12,2.78,.04,.27),(.06,2.81,.05,.27),(.24,2.68,.02,.25),(-.2,2.48,-.17,.22),(.08,2.51,-.21,.24),(.25,2.55,-.12,.2),(-.05,2.7,.24,.22)]):
    cone("spiky_black_hair","hair" if i%2==0 else "hair2",(x,y,z),.12,size,axis=(x*.5,.4,-1 if z<0 else 1))
for x in [-.17,-.04,.10,.20]:
    cone("front_bang","hair",(x,2.57,-.22),.08,.25,axis=(x*.25,-.5,-1))
for x in [-.11,.11]:
    box("blue_eye","blue",(x,2.46,-.245),(.075,.035,.018))
box("cape_main","coat2",(0,1.22,.25),(.84,1.55,.10)); box("cape_lower","coat",(0,.48,.27),(.95,.48,.09))
cone("cape_crest","glow",(0,1.42,.315),.16,.42,axis=(0,0,1))
cyl("sword_grip","black",(.78,1.23,-.20),.055,.38,axis=(.1,1,0))
box("sword_guard","gold",(.78,1.43,-.20),(.38,.07,.08))
blade=trimesh.creation.box(extents=(.13,1.25,.045))
add(blade,"sword_blade","glow",(.88,.78,-.22),rotation_matrix(math.radians(-18),(0,0,1)))
cone("sword_tip","blue",(1.07,.14,-.22),.075,.25,axis=(.1,-1,0))
for x,y in [(-.58,1.86),(.58,1.86),(0,1.88)]:
    sph("blue_crystal","blue",(x,y,-.18),(.075,.13,.07))
import os
os.makedirs("assets",exist_ok=True)
scene.export("assets/Aether.glb")
print("Generated Aether 3D model:",os.path.getsize("assets/Aether.glb"),"bytes")
