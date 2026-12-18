"""Rebuild the miniature from unmodified Godot coordinates. Blender 5.x CLI.
blender -b -t 8 --python build_miljacka.py -- layout.json output-dir
"""
import math, json, sys, random
from pathlib import Path
from collections import defaultdict
import bpy
from mathutils import Vector
from math import sin, cos, pi

layout, out = sys.argv[sys.argv.index("--")+1:]
out = Path(out)
out.mkdir(parents=True, exist_ok=True)
roofs = json.loads(Path(layout).read_text())
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
rng = random.Random(1667)
scene=bpy.context.scene
def srgb(x):
    c=int(x,16)/255
    return c/12.92 if c<.04045 else ((c+.055)/1.055)**2.4
mats={}
def mat(name, hex, rough=.75, glow=0, texture=0, brick=False):
    col=tuple(srgb(hex[i:i+2]) for i in (0,2,4))+(1,)
    m=bpy.data.materials.new(name); m.diffuse_color=col; m.use_nodes=True
    nt=m.node_tree; bs=nt.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=col
    bs.inputs["Roughness"].default_value=rough
    if glow:
        bs.inputs["Emission Color"].default_value=col
        bs.inputs["Emission Strength"].default_value=glow
    if texture:
        tex=nt.nodes.new("ShaderNodeTexCoord")
        noise=nt.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=6.5
        noise.inputs["Detail"].default_value=2
        nt.links.new(tex.outputs["Object"],noise.inputs["Vector"])
        ramp=nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color=tuple(c*.68 for c in col[:3])+(1,)
        ramp.color_ramp.elements[1].color=tuple(min(1,c*1.19+.012) for c in col[:3])+(1,)
        nt.links.new(noise.outputs["Fac"],ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"],bs.inputs["Base Color"])
        b=nt.nodes.new("ShaderNodeBump");b.inputs["Strength"].default_value=texture;b.inputs["Distance"].default_value=.038
        if brick:
            br=nt.nodes.new("ShaderNodeTexBrick");br.inputs["Scale"].default_value=4.8
            br.inputs["Mortar Size"].default_value=.035
            br.inputs["Brick Width"].default_value=.83
            br.inputs["Row Height"].default_value=.36
            br.inputs["Color1"].default_value=tuple(c*.88 for c in col[:3])+(1,)
            br.inputs["Color2"].default_value=tuple(c*1.18 for c in col[:3])+(1,)
            br.inputs["Mortar"].default_value=tuple(c*.47 for c in col[:3])+(1,)
            nt.links.new(tex.outputs["Object"],br.inputs["Vector"])
            nt.links.new(br.outputs["Color"],bs.inputs["Base Color"])
            inv=nt.nodes.new("ShaderNodeInvert")
            nt.links.new(br.outputs["Fac"],inv.inputs["Color"]); nt.links.new(inv.outputs["Color"],b.inputs["Height"])
        else: nt.links.new(noise.outputs["Fac"],b.inputs["Height"])
        nt.links.new(b.outputs["Normal"],bs.inputs["Normal"])
    mats[name]=m
pal={"ochre":"c9a374","cream":"e0cda8","salmon":"b9775e","ivory":"c5b6a1","olive":"8a8d73",
"cornice":"bbac92","foundation":"857c6a","railing":"333d37","wood":"513c31","shutter":"526252",
"zinc":"687778","red":"92543c","red2":"a86145","smoke":"bbab9b","black":"322f2b","blueglass":"58666b",
"cobble":"787368","limestone":"a39882","paving":"aca08b","inlay":"b69075","river":"547471","riverfoam":"90a9aa",
"earth":"60594b","grass":"666944","leaf":"626c49","leafdark":"4c6149","leafgold":"8f8850",
"awning":"6a7156","awningred":"a55f47","door":"44594f","warm":"ed9f4e","light":"ffc985","copper":"a06443",
"coat1":"605248","coat2":"535870","coat3":"864d40","skin":"b98a6e"}
for key,val in pal.items():
    mat(key,val, .29 if key=="river" else .75, .7 if key=="light" else .25 if key=="warm" else 0,
        .22 if key in ("cobble","limestone","paving","inlay") else .10 if key in ("cream","ochre","salmon","ivory","olive","cornice","foundation","red","red2","river","zinc") else 0, key=="cobble")
batches=defaultdict(lambda:([],[]))
rz=50/(46*math.sqrt(2)*math.sqrt(1-.275**2))
def solid(points,faces,material):
    vs,fs=batches[material];offset=len(vs)
    vs.extend((u,-v,z*rz) for u,v,z in points)
    fs.extend(tuple(offset+i for i in reversed(f)) for f in faces)
def box(u,v,z,w,d,h,m):
    if min(w,d,h)<=0:return
    a=u-w/2;b=u+w/2;c=v-d/2;e=v+d/2
    solid([(a,c,z),(b,c,z),(b,e,z),(a,e,z),(a,c,z+h),(b,c,z+h),(b,e,z+h),(a,e,z+h)],
          [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
def hip(u,v,z,w,d,ww,dd,h,m):
    if min(w,d,ww,dd)<=0:return
    solid([(u-w/2,v-d/2,z),(u+w/2,v-d/2,z),(u+w/2,v+d/2,z),(u-w/2,v+d/2,z),
           (u-ww/2,v-dd/2,z+h),(u+ww/2,v-dd/2,z+h),(u+ww/2,v+dd/2,z+h),(u-ww/2,v+dd/2,z+h)],
          [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
def cluster(u,v,z,w,d,h,m,n=9):
    pts=[]
    for j in range(1,5):
        t=pi*j/5
        for k in range(n):
            a=k*2*pi/n
            nudge=1+rng.uniform(-.16,.16)
            pts.append((u+w*cos(a)*sin(t)*nudge,v+d*sin(a)*sin(t)*nudge,z+h*cos(t)))
    pts+=[(u,v,z+h),(u,v,z-h)]
    faces=[(j*n+k,j*n+(k+1)%n,(j+1)*n+(k+1)%n,(j+1)*n+k) for j in range(3) for k in range(n)]
    faces += [(4*n,k,(k+1)%n) for k in range(n)]
    faces += [(4*n+1,3*n+(k+1)%n,3*n+k) for k in range(n)]
    solid(pts,faces,m)
def tree(x,y,z,scale=.8):
    box(x,y,z,.068*scale,.068*scale,.91*scale,"wood")
    for j in range(7):
        a=2.399*j; rad=.29*scale*math.sqrt(j/6)
        cluster(x+cos(a)*rad,y+sin(a)*rad,z+(1.12+.31*(1-j/7))*scale,
                .37*scale,.33*scale,.48*scale,["leafdark","leaf","leafgold"][j%3],8)
def lamp(u,v,z):
    box(u,v,z,.18,.18,.09,"foundation")
    box(u,v,z+.08,.045,.045,1.14,"railing")
    box(u,v,z+1.15,.14,.14,.19,"warm")
    hip(u,v,z+1.32,.21,.21,.05,.05,.12,"railing")
def columns(x,y,z,w,n,face,arched=False):
    for t in range(n):
        off=(t-(n-1)/2)*(w/n)
        if face==0:
            box(x+off,y+.018,z,.54,.12,.79,"cornice")
            box(x+off,y+.089,z+.065,.397,.045,.65,"wood")
            box(x+off,y+.114,z+.106,.34,.025,.553,"warm" if rng.random()<.58 else "blueglass")
            box(x+off,y+.14,z+.112,.023,.023,.53,"wood");box(x+off,y+.142,z+.384,.35,.021,.026,"wood")
            box(x+off,y+.074,z-.01,.64,.23,.075,"cornice")
            if arched:
                hip(x+off,y+.002,z+.73,.65,.14,.29,.10,.16,"cornice")
        else:
            box(x+.018,y+off,z,.12,.54,.79,"cornice")
            box(x+.089,y+off,z+.065,.045,.397,.65,"wood")
            box(x+.114,y+off,z+.106,.025,.34,.553,"warm" if rng.random()<.50 else "blueglass")
            box(x+.14,y+off,z+.112,.023,.023,.53,"wood");box(x+.142,y+off,z+.384,.021,.35,.026,"wood")
            box(x+.074,y+off,z-.01,.23,.64,.075,"cornice")
            if arched:
                hip(x+.002,y+off,z+.73,.14,.65,.10,.29,.16,"cornice")
GROUND=-3.65
RIVER=-7.1
def building(u,v,w,d,top,i,play=True):
    bottom=GROUND
    col=["ochre","salmon","cream","ivory","olive","ochre"][i%6]
    style=i%5
    cap=.42 if style in (0,1,4) and play else .28
    ww=w*(.85 if play else .65);dd=d*(.84 if play else .56)
    h=top-cap-bottom
    box(u,v,bottom,w-.11,d-.11,h,col)
    box(u,v,bottom,w,d,.21,"foundation")
    levels=max(1,min(3,int(h/1.07)))
    for j in range(levels):
        fl=bottom+.37+j*(h-.7)/levels
        columns(u,v+d/2-.054,fl,w-.12,max(1,int(w/.85)),0,style in [1,2])
        columns(u+w/2-.054,v,fl,d-.12,max(1,int(d/.82)),1,style in [1,2])
        if j:
            box(u,v,fl-.115,w+.012,d+.02,.060,"cornice")
    if style in (1,2):
        for sign in [-1,1]:
            box(u+sign*(w/2-.13),v+d/2-.021,bottom+.22,.19,.14,h-.23,"cornice")
            box(u+w/2-.02,v+sign*(d/2-.13),bottom+.22,.14,.18,h-.23,"cornice")
    door_x=u+w*.27
    box(door_x,v+d*.5,bottom+.02,.58,.15,.90,"cornice")
    box(door_x,v+d*.5+.083,bottom+.05,.44,.039,.79,"door")
    box(door_x,v+d*.5+.11,bottom+.54,.25,.02,.21,"warm")
    box(door_x,v+d*.5+.153,bottom+.007,.59,.26,.046,"limestone")
    if style in (1,3) or i==0:
        box(u-w*.18,v+d*.5+.12,bottom+.06,min(1.58,w*.47),.15,.86,"door")
        for j in (-1,0,1):
            x=u-w*.18+j*min(.39,w*.133)
            box(x,v+d*.5+.21,bottom+.21,min(.31,w*.103),.035,.51,"warm")
        hip(u-w*.18,v+d*.5+.32,bottom+.98,min(1.72,w*.52),.68,min(1.66,w*.50),.28,.15,"awning" if i%2==0 else "awningred")
    if style==3 and i%2==0 and w>3:
        xx=u-.35;yy=v+d*.49
        box(xx,yy,bottom+1.35,1.24,.45,1.21,"wood")
        columns(xx,yy+.214,bottom+1.59,1.24,2,0)
        box(xx,yy,bottom+2.56,1.45,.53,.083,"red")
    box(u,v,top-cap-.11,w+.06,d+.08,.135,"cornice")
    box(u,v,top-cap-.17,w+.12,d+.126,.042,"foundation")
    roofmat=("zinc" if style in (0,2) else "red") if play else ("zinc" if i%6==0 else "red")
    hip(u,v,top-cap,w+.045,d+.045,ww,dd,cap-(.041 if play else 0),roofmat)
    if play:
        box(u,v,top-.045,ww,dd,.045,"inlay" if style!=2 else "paving")
        for j in range(1,max(2,round(ww/.43))):
            x=u-ww/2+j*ww/max(2,round(ww/.43))
            box(x,v,top-.001,.009,dd,.003,"cornice")
        for j in range(1,max(2,round(dd/.46))):
            y=v-dd/2+j*dd/max(2,round(dd/.46))
            box(u,y,top-.001,ww,.009,.003,"cornice")
        if i in [0,3,7,10]:
            for s in (-1,1):
                box(u,v+s*(dd*.5+.09),top-.106,ww+.24,.11,.142,"cornice")
                box(u+s*(ww*.5+.09),v,top-.106,.11,dd,.142,"cornice")
    # ridge tile or zinc seam locked to the roof slope, not the walkable plateau.
    if play:
        for edge in (-1,1):
            for j in range(1,max(2,int(w/.3))):
                x=u-w*.49+j*w/max(2,int(w/.3))
                y=v+edge*(d*.50-.025)
                box(x,y,top-cap+.027,.024,.075,.035,"red2" if roofmat=="red" else "railing")
    if i%3!=1:
        xx=u-w*.40;yy=v-d*.35
        if not play or w>=4:
            box(xx,yy,top-cap*.40,.36,.28,.57,"cornice")
            box(xx,yy,top-cap*.40+.56,.44,.36,.055,"foundation")
            for edge in (-1,1): box(xx+.088*edge,yy,top-cap*.40+.61,.095,.095,.14,"red2")
def crowd(x,y,z,coat,heading=0):
    box(x,y,z,.076,.055,.20,"black")
    box(x+.065*cos(heading),y+.065*sin(heading),z,.056,.051,.20,"black")
    box(x,y,z+.17,.134,.105,.251,coat)
    cluster(x,y,z+.471,.056,.051,.07,"skin",8)
    cluster(x,y,z+.512,.062,.060,.034,"wood",8)

# Continuous city floor with a carved river channel, never freestanding tiles.
box(1.1,-10.8,GROUND-.32,68,7.4,.30,"grass") 
box(1.1,24.2,GROUND-.34,68,61.6,.32,"cobble")
box(1.1,-6.98,GROUND-.81,68,3.58,.11,"river")
for y in (-8.75,-5.18):
    box(1.2,y,GROUND-.72,68,.39,.72,"limestone")
    box(1.2,y,GROUND,68,.41,.135,"cornice")
for x in (4.9,19.0,-10.0):
    box(x,-7.0,GROUND-.15,1.68,4.1,.145,"paving")
    for off in (-.83,.83):
        box(x+off,-7,GROUND, .12,4.3,.23,"cornice")
        for step in (-1.6,0,1.6):
            box(x+off,-7+step,GROUND,.22,.23,.30,"limestone")
for j in range(114):
    box(rng.uniform(-25,30),rng.uniform(-8.6,-5.33),GROUND-.690,rng.uniform(.13,.62),.009,.002,"riverfoam")
# Playable buildings are never placed by the decorator; use their exact game footprints.
for r in roofs:
    building(r["u"],r["v"],r["w"],r["d"],r["z"],r["i"])
# Real infill: blocks with deliberate connected longitudinal streets and clear footprint easements.
infill=[]
for v in [-.1,4.45,10.5,15.8,21.7,26.2,32.74,38.1,43.8,49.1]:
    for u in [-16,-11,-5.8,18.2,23.1,28.2]:
        if v<3 and -7<u<0:continue
        w=rng.uniform(2.60,3.62);d=rng.uniform(2.7,3.50)
        if any(abs(r["u"]-u)<(r["w"]+w)/2+.72 and abs(r["v"]-v)<(r["d"]+d)/2+.72 for r in roofs):continue
        # Near-front infill is kept below the jump plane so it cannot read as a target.
        top=rng.uniform(-2.36,-1.34) if u>15 or v>36 else rng.uniform(-1.62,-.90)
        infill.append((u,v,w,d));building(u,v,w,d,top,37+len(infill),False)
# Near embankment: backdrop houses recede behind the main street.
for u in range(-23,26,4):
    v=-11.4+rng.uniform(-.50,.50)
    building(float(u),v,2.85,2.24,rng.uniform(-1.92,-.46),200+u,False)
    tree(u+1.64,-9.88,GROUND,1.10)
for u,v in [(3.34,-2.99),(4.65,1.61),(4.8,6.75),(9.7,8.39),(16.18,11.6),(3.8,13.0),
            (3.7,18.1),(10.0,14.5),(15.6,22.1),(3.15,25.8),(4.85,34.5),(8.5,39.4),
            (-2,-4.25),(7.4,-4.19),(13.4,-4.23),(17.5,-4.24),(21.3,-4.30),(11.6,29.7)]:
    lamp(u,v,GROUND)
for u,v in [(-2.9,-3.5),(3.8,-3.7),(9.55,-3.7),(12.8,-3.8),(16.3,-3.9),(20.5,-3.7),
            (3.5,4.9),(9.1,1.2),(16.3,6.5),(11.05,8.55),(4.0,9.65),(2.8,15.3),
            (15.85,16.2),(10.0,18.0),(2.8,23.8),(16.7,26.3),(12.0,30.5),(11.2,35.3)]:
    box(u,v,GROUND,.64,.61,.056,"earth")
    tree(u,v,GROUND,.77+rng.random()*.42)
for idx,(u,v) in enumerate([(3.47,.0),(3.32,.22),(4.79,3.4),(9.6,3.7),(12.5,7.5),(6.9,8.24),(12.6,-3.8),
                             (15.1,10.8),(6.0,13.9),(10.5,16.25),(7.5,21.08),(3.8,22.0),(9.6,27.04)]):
    crowd(u,v,GROUND,["coat1","coat2","coat3"][idx%3],idx*.41)
for x,y in [(-1.82,2.45),(6.5,2.05),(13.22,6.82),(13.22,7.22),(18.7,14.05)]:
    box(x,y,GROUND+.25,.29,.248,.05,"wood")
    box(x,y,GROUND,.07,.07,.29,"railing")
    for k in range(3): box(x-.10+k*.1,y,GROUND+.30,.052,.052,.13,"copper")
# A muted fixed tram at the far embankment, safely below the gameplay focus.
for track in (-10.07,-9.72):
    box(2,track,GROUND+.001,49,.022,.006,"zinc")
box(1.85,-9.89,GROUND+.095,2.46,.47,.53,"awning")
box(1.85,-9.89,GROUND+.612,2.55,.50,.10,"ivory")
for j in range(7): box(.83+j*.335,-9.63,GROUND+.365,.239,.025,.201,"blueglass")
for mat_name,(vs,fs) in batches.items():
    mesh=bpy.data.meshes.new(mat_name);mesh.from_pydata(vs,[],fs);mesh.update()
    ob=bpy.data.objects.new(mat_name,mesh);scene.collection.objects.link(ob);mesh.materials.append(mats[mat_name])
    if mat_name not in ("cobble","river","riverfoam","leaf","leafdark","leafgold","warm","light","blueglass"):
        be=ob.modifiers.new("Scale-model edge","BEVEL");be.width=.024;be.segments=2;be.affect="EDGES"
        be=ob.modifiers.new("Weighted flat faces","WEIGHTED_NORMAL")
ambient=bpy.data.worlds.new("Overcast blue bounce") if not scene.world else scene.world
scene.world=ambient;ambient.use_nodes=True
ambient.node_tree.nodes["Background"].inputs["Color"].default_value=(.71,.79,1,1)
ambient.node_tree.nodes["Background"].inputs["Strength"].default_value=.33
sun_data=bpy.data.lights.new("Late afternoon, across the river","SUN")
sun_data.energy=2.16;sun_data.angle=.18;sun_data.color=(1.,.82,.63)
sun=bpy.data.objects.new("Late afternoon",sun_data);scene.collection.objects.link(sun);sun.rotation_euler=Vector((.5,.40,-.84)).to_track_quat("-Z","Y").to_euler()
# Exact matching to Godot Iso.project(): x=46(u-v); y=12.65(u+v)-50z.
W=4256;H=2000;cx=-370;cy=478
S=46*math.sqrt(2)
h=(cy/12.65);w=cx/46
f=Vector(((h+w)/2,-(h-w)/2,0))
cam_data=bpy.data.cameras.new("Godot-matched dimetric");cam_data.type="ORTHO";cam_data.ortho_scale=W/S;cam_data.clip_end=350
cam=bpy.data.objects.new("Godot-matched dimetric",cam_data);scene.collection.objects.link(cam);scene.camera=cam
a=math.asin(.275); offset=Vector((cos(a)/math.sqrt(2),-cos(a)/math.sqrt(2),sin(a)))
cam.location=f+offset*110;cam.rotation_euler=(-offset).to_track_quat("-Z","Y").to_euler()
scene.render.engine="CYCLES"; scene.cycles.samples=14; scene.cycles.use_denoising=True
scene.cycles.max_bounces=5
scene.render.resolution_x=W;scene.render.resolution_y=H
scene.render.resolution_percentage=68
scene.render.image_settings.file_format="PNG";scene.render.image_settings.color_mode="RGBA"
scene.render.film_transparent=True
scene.view_settings.view_transform="AgX"
scene.view_settings.look="AgX - Medium High Contrast"
scene.render.filepath=str(out/"miljacka.png")
(out/"plate.json").write_text(json.dumps({"x":cx-W/2,"y":cy-H/2,"width":W,"height":H,"roof_count":len(roofs)}))
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Miljacka-Scale-Model.blend"),compress=True)
bpy.ops.render.render(write_still=True)
