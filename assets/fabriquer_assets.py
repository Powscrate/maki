import bpy,bmesh,math,random,json
from mathutils import Vector,Matrix,noise
import os
V=Vector; OUT=os.path.join(os.getcwd(),"assets")+os.sep; os.makedirs(OUT,exist_ok=True); os.makedirs("tex",exist_ok=True)
def lin(c): return tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)
def mix(a,b,t): t=min(max(t,0),1); return tuple(x+(y-x)*t for x,y in zip(a,b))
def reset():
    global G
    bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(7); G=[[],[],[],[]]  # verts,faces,cols,smooth
def mat(name="couleurs",rough=.85,emit=0):
    m=bpy.data.materials.get(name)
    if m: return m
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]
    a=nt.nodes.new("ShaderNodeVertexColor"); a.layer_name="Col"; nt.links.new(a.outputs[0],b.inputs["Base Color"])
    b.inputs["Roughness"].default_value=rough
    if emit: nt.links.new(a.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=emit
    return m
def add(verts,faces,cols,smooth=True):
    n=len(G[0]); G[0]+=[V(v) for v in verts]; G[1]+=[tuple(i+n for i in f) for f in faces]; G[2]+=cols; G[3]+=[smooth]*len(faces)
def build(name,m=None):
    global G
    me=bpy.data.meshes.new(name); me.from_pydata(G[0],[],G[1]); me.update()
    a=me.color_attributes.new("Col",'FLOAT_COLOR','POINT')
    for i,c in enumerate(G[2]): a.data[i].color=(*lin(tuple(min(max(x,0),1) for x in c)),1)
    me.materials.append(m or mat()); me.polygons.foreach_set("use_smooth",G[3])
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); G=[[],[],[],[]]; return o
def shade(c,p,a=.07): n=noise.noise(V(p)*3.1)*a+noise.noise(V(p)*11)*a*.5; return tuple(x+n for x in c)
def tube(pts,radii,col,seg=8,cap=True,smooth=True,rad=None):
    pts=[V(p) for p in pts]; vs=[];fs=[];cs=[]; prev=V((1,0,0))
    for i,(p,r) in enumerate(zip(pts,radii)):
        t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        u=prev-t*prev.dot(t)
        if u.length<1e-3: u=t.orthogonal()
        u.normalize(); prev=u; w=t.cross(u)
        for k in range(seg):
            a=2*math.pi*k/seg; rr=r*(rad(i,a) if rad else 1); q=p+(u*math.cos(a)+w*math.sin(a))*rr
            vs.append(q); cs.append(col(q,i,a) if callable(col) else shade(col,q))
    for i in range(len(pts)-1):
        for k in range(seg):
            a=i*seg+k;b=i*seg+(k+1)%seg; fs.append((a,b,b+seg,a+seg))
    if cap: fs+=[tuple(range(seg))[::-1],tuple((len(pts)-1)*seg+k for k in range(seg))]
    add(vs,fs,cs,smooth)
def blob(c,r,col,sub=2,jit=.18,smooth=False,cf=None):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); bm.verts.index_update()
    vs=[];cs=[]
    for v in bm.verts:
        d=v.co*(1+noise.noise(v.co*1.9+V(c))*jit*2)
        p=V((d.x*r[0],d.y*r[1],d.z*r[2]))+V(c); vs.append(p)
        cs.append(cf(p,v.co) if cf else shade(mix(tuple(x*.68 for x in col),col,v.co.z*.6+.55),p))
    fs=[tuple(x.index for x in f.verts) for f in bm.faces]; bm.free(); add(vs,fs,cs,smooth)
def leaf(base,d,length,width,col,droop=.25,up=V((0,0,1))):
    base=V(base); d=V(d).normalized(); s=d.cross(up)
    if s.length<1e-3: s=V((1,0,0))
    s.normalize()
    mid=base+d*length*.5+up*length*.08; tip=base+d*length-up*length*droop
    add([base,mid+s*width,mid+up*width*.25,mid-s*width,tip],[(0,1,2),(0,2,3),(2,1,4),(3,2,4)],
        [shade(tuple(x*.7 for x in col),base),shade(col,mid),shade(mix(col,(.75,.85,.3),.35),mid),shade(col,mid),shade(mix(col,(.7,.85,.25),.4),tip)],False)
def empty_anim(obj,name,frames,keys):
    ad=obj.animation_data_create(); a=bpy.data.actions.new(obj.name+"_"+name); ad.action=a
    for f in range(0,frames+1,2):
        for path,val in keys(f/frames).items(): setattr(obj,path,val); obj.keyframe_insert(path,frame=f)
    t=ad.nla_tracks.new(); t.name=name; t.strips.new(name,0,a); ad.action=None
STATS={}
def export(name,anim=False):
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    for o in obs: o.data.calc_loop_triangles()
    STATS[name]=sum(len(o.data.loop_triangles) for o in obs if "colonly" not in o.name)
    bpy.context.scene.render.fps=24
    import sys; sys.path.insert(0,os.getcwd()); from tex import texture
    texture(name,[o for o in obs if "colonly" not in o.name])
    bpy.ops.export_scene.gltf(filepath=OUT+name+".glb",export_animations=anim,export_animation_mode='NLA_TRACKS')
BARK=(.56,.39,.28); BARK2=(.70,.52,.38); LEAF=(.25,.55,.20); LEAF2=(.45,.68,.18); WOOD=(.47,.30,.17); STRAW=(.82,.64,.30)
MOSS=(.38,.60,.20); ROCK=(.55,.53,.50)

# ---------- 1. baobab ----------
reset()
prof=[(0,1.85),(.25,1.55),(.7,1.42),(1.5,1.47),(2.5,1.50),(3.5,1.45),(4.5,1.35),(5.4,1.24),(6.0,1.20),(6.35,1.27),(6.5,1.22)]
def ridge(i,a): return 1+.045*math.sin(a*7+.6*math.sin(prof[i][0]))+.02*math.sin(a*13)
def barkcol(q,i,a):
    c=mix(BARK,BARK2,.5+.5*math.sin(a*7+1.6))
    c=mix(tuple(x*.62 for x in c),c,q.z/1.3); return shade(c,q,.1)
tube([(0,0,z) for z,r in prof],[r for z,r in prof],barkcol,40,False,True,ridge)
add([(math.cos(k/40*2*math.pi)*1.22*ridge(10,k/40*2*math.pi),math.sin(k/40*2*math.pi)*1.22*ridge(10,k/40*2*math.pi),6.5) for k in range(40)],[tuple(range(40))],[shade(MOSS,(k*.3,0,6),.12) for k in range(40)],False)
for k in range(7):   # racines
    a=k/7*2*math.pi+.3; d=V((math.cos(a),math.sin(a),0))
    tube([d*1.25+V((0,0,.55)),d*1.85+V((0,0,.18)),d*2.6+V((0,0,-.05))],[.33,.2,.06],tuple(x*.75 for x in BARK),7)
for k in range(8):   # couronne : branches partant du bord, sommet libre au centre
    a=k/8*2*math.pi+.15; d=V((math.cos(a),math.sin(a),0)); h=random.uniform(.0,.35)
    pts=[d*1.0+V((0,0,6.15)),d*1.75+V((0,0,6.75+h*.5)),d*2.35+V((0,0,7.25+h)),d*2.95+V((0,0,7.55+h))]
    tube(pts,[.30,.21,.14,.07],BARK,7)
    side=V((-d.y,d.x,0))*random.choice((-1,1)); tw=pts[2]+side*.6+V((0,0,.45))
    tube([pts[1],pts[2].lerp(tw,.4),tw],[.13,.09,.05],BARK,5)
    for c,r in ((pts[3]+V((0,0,.15)),.85),(tw+V((0,0,.1)),.6)):
        blob(c,(r,r,r*.46),random.choice((LEAF,LEAF2,LEAF)),2,.22)
        for _ in range(14):
            e=V((random.uniform(-1,1),random.uniform(-1,1),random.uniform(-.2,.5))).normalized()
            leaf(c+V((e.x*r*.85,e.y*r*.85,e.z*r*.45)),e,.3,.1,LEAF2)
build("baobab")
tube([(0,0,z) for z,r in prof[2:]],[r*1.02 for z,r in prof[2:]],BARK,20); 
tube([(0,0,0),(0,0,.7)],[1.46,1.46],BARK,20); build("tronc-colonly")
export("baobab_hero")

# ---------- 2. rochers ----------
def rock(name,R,H,seed):
    reset(); random.seed(seed); N=18
    rings=[(0,.80),(H*.22,1.02),(H*.62,.90),(H*.9,1.0),(H,.93)]
    jit=[1+random.uniform(-.14,.12) for _ in range(N)]
    vs=[];cs=[];fs=[]
    for i,(z,s) in enumerate(rings):
        for k in range(N):
            a=k/N*2*math.pi; r=R*s*jit[k]*(1+random.uniform(-.06,.06) if i<3 else 1)
            p=V((math.cos(a)*r,math.sin(a)*r,z+(random.uniform(-.05,.05)*H if 0<i<3 else 0))); vs.append(p)
            cs.append(shade(MOSS if i>=3 else mix(tuple(x*.6 for x in ROCK),ROCK,z/H+random.uniform(-.1,.2)),p,.1))
    for i in range(len(rings)-1):
        for k in range(N):
            a=i*N+k;b=i*N+(k+1)%N; fs.append((a,b,b+N,a+N))
    top=(len(rings)-1)*N
    vs.append(V((0,0,H))); cs.append(mix(MOSS,(.55,.72,.25),.6))
    fs+=[(top+k,top+(k+1)%N,len(vs)-1) for k in range(N)]
    add(vs,fs,cs,False)
    for k in range(16):
        a=random.random()*6.28; r=R*random.uniform(.55,.82)
        for j in range(3): leaf((math.cos(a)*r,math.sin(a)*r,H),(random.uniform(-1,1),random.uniform(-1,1),1.6),.14*R**.5,.025,LEAF2,0,V((1,0,0)))
    for k in range(4):
        a=random.random()*6.28; s=R*random.uniform(.13,.24)
        blob((math.cos(a)*R*1.02,math.sin(a)*R*1.02,s*.5),(s,s,s*.8),ROCK,1,.3)
    build(name)
    add(vs,fs,cs,False); build(name+"-colonly")
    export(name)
rock("rock_platform_01",1.7,1.05,3); rock("rock_platform_02",.95,.8,11)

# ---------- 3. plantes ----------
def frond(base,a,length,rise,col,n=11,w=.2):
    d=V((math.cos(a),math.sin(a),0)); base=V(base)
    def pt(t): return base+d*length*t+V((0,0,rise*math.sin(t*2.3)))
    tube([pt(i/6) for i in range(7)],[.028*(1-i/8) for i in range(7)],tuple(x*.75 for x in col),4,False)
    for i in range(1,n):
        t=i/n; p=pt(t); tg=(pt(min(t+.05,1))-pt(t-.05)).normalized(); s=V((-d.y,d.x,0))
        for sg in (-1,1): leaf(p,s*sg+tg*.8,w*length*(1-t*.6),w*length*.17,col,.3)
    leaf(pt(.96),(pt(1)-pt(.92)),.2*length,.04*length,col,.1)
reset()
for i in range(11): frond((0,0,.05),i*2.4,random.uniform(.8,1.25),random.uniform(.45,.85),random.choice((LEAF,LEAF2,(.18,.48,.24))),12,.25)
build("fougere"); export("plant_tropical_01")
reset()
trunk=[(.0,0,0),(.05,0,.5),(.14,0,1.0),(.27,0,1.5),(.42,0,1.95)]
full=[];rr=[]
for i in range(4):
    for t,r in ((0,.14),(.8,.175),(.95,.13)):
        full.append(V(trunk[i]).lerp(V(trunk[i+1]),t)); rr.append(r*(1-i*.11))
full.append(V(trunk[-1])); rr.append(.09)
tube(full,rr,WOOD,9)
for i in range(10): frond(trunk[-1],i*.63+random.uniform(-.2,.2),random.uniform(1.2,1.6),random.uniform(.2,.55),random.choice((LEAF,LEAF2)),13,.28)
for i in range(3): blob((.42+math.cos(i*2.1)*.14,math.sin(i*2.1)*.14,1.86),(.11,.11,.13),(.45,.28,.12),1,.05,True)
build("palmier")
tube(trunk,[.17,.16,.14,.12,.11],WOOD,6); build("tronc-colonly"); export("plant_tropical_02")

# ---------- 4. nid ----------
reset()
def twig(r,z,a0,span,th,col):
    pts=[];ph=random.random()*6
    for i in range(7):
        a=a0+span*i/6; rr=r+.05*math.sin(i*1.7+ph)
        pts.append((math.cos(a)*rr,math.sin(a)*rr,z+.05*math.sin(i*1.3+ph)))
    tube(pts,[th*(.5+.5*math.sin(math.pi*(i+.5)/7)) for i in range(7)],col,5)
DOOR=-math.pi/2
for i in range(110):
    z=random.uniform(.05,.48); r=.82+z*.3+random.uniform(-.07,.09)
    a0=DOOR+.5+random.random()*(2*math.pi-1.0); span=min(random.uniform(.7,1.4),DOOR+2*math.pi-.45-a0)
    if span>.2: twig(r,z,a0,span,random.uniform(.028,.048),random.choice((WOOD,BARK,BARK2,STRAW)))
blob((0,0,.03),(.95,.95,.11),STRAW,3,.06,True)
for i in range(170):
    a=random.random()*6.28; r=random.random()**.5*.82
    leaf((math.cos(a)*r,math.sin(a)*r,.13),(random.uniform(-1,1),random.uniform(-1,1),.08),.24,.018,STRAW,.05)
for a in (.35,1.57,2.79):
    d=V((math.cos(a),math.sin(a),0)); tube([d*.95,d*1.03+V((0,0,1.1)),d*.72+V((0,0,1.75)),V((0,.12,1.95))],[.08,.065,.05,.04],WOOD,6)
for i in range(150):
    a=random.uniform(.05,3.09); t=random.random()
    r=.98*math.cos(t*1.35); z=1.3+.75*math.sin(t*1.5)
    p=V((math.cos(a)*r,math.sin(a)*r,z+random.uniform(-.05,.05)))
    leaf(p,(math.cos(a),math.sin(a),-.55),.45,.15,random.choice((LEAF,LEAF2,LEAF)),.15)
for x,y in ((.22,.2),(.38,.05),(.2,-.02)): blob((x,y,.23),(.1,.085,.085),(.98,.62,.1),2,.03,True)
build("nid")
add([(math.cos(k/16*6.283)*.9,math.sin(k/16*6.283)*.9,z) for z in (0,.13) for k in range(16)],[tuple(range(16))[::-1],tuple(range(16,32))]+[(k,(k+1)%16,(k+1)%16+16,k+16) for k in range(16)],[STRAW]*32); build("sol-convcolonly")
export("nest_home")

# ---------- 5. pont ----------
reset()
def arch(x): return -.12*(1-(x/2.8)**2)*0
xs=[-2.8+i*.4 for i in range(15)]
def br(q,i,a):
    top=(q.z>-.09)
    c=mix(BARK,MOSS,.85) if top and noise.noise(q*2.3)>-.05 else mix(BARK,BARK2,.5+.5*math.sin(a*5))
    return shade(c,q,.12)
def flat(i,a): return 1+.07*math.sin(a*6+i*.4)+(.14 if i in(0,14) else 0)
vs0=len(G[0])
tube([(x,.07*math.sin(x*1.4),-.36) for x in xs],[.38+.03*math.sin(x*2) for x in xs],br,16,True,True,flat)
for v in G[0]: 
    if v.z>-.06: v.z=-.06+(v.z+.06)*.12
for x,s in ((-1.6,1),(.3,-1),(1.7,1)):
    tube([(x,.07*math.sin(x*1.4)+s*.3,-.35),(x+.25,s*.72,-.2),(x+.35,s*.95,.18)],[.11,.075,.035],BARK,6)
    for i in range(12): leaf((x+.35,s*.95,.18),(random.uniform(-1,1),s*random.uniform(0,1),random.uniform(-.3,.6)),.32,.11,random.choice((LEAF,LEAF2)))
for i in range(7):
    x=random.uniform(-2.4,2.4); s=random.choice((-1,1))
    tube([(x,s*.34,-.35),(x+.04,s*.4,-.75),(x,s*.38,-.9-random.random()*.5)],[.018,.014,.01],LEAF,4)
build("branche")
add([(x,y,z) for x in (-2.8,2.8) for y in (-.3,.3) for z in (-.5,0)],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(1,5,7,3),(0,2,6,4)],[BARK]*8); build("marche-convcolonly")
export("branch_bridge")

# ---------- 6. totem ----------
reset()
tube([(0,0,0),(0,0,.12),(0,0,.14)],[.34,.34,.24],ROCK,9,True,False)
def band(q,i,a): return shade([WOOD,(.85,.35,.15),WOOD,(.15,.55,.55),WOOD,BARK2,WOOD][min(int(q.z*7),6)],q,.06)
tube([(0,0,z) for z in (.12,.28,.3,.42,.44,.56,.58,.9,.95)],[.2,.19,.23,.23,.18,.18,.22,.2,.14],band,9,True,False)
for s in (-1,1):
    blob((s*.085,-.2,.76),(.055,.035,.065),(.97,.95,.85),2,0,True); blob((s*.085,-.235,.755),(.026,.015,.032),(.08,.05,.03),1,0,True)
    leaf((s*.18,0,.66),(s,0,.5),.34,.1,LEAF,.1)
blob((0,-.22,.66),(.04,.045,.035),(.85,.35,.15),1,0); tube([(-.08,-.205,.6),(0,-.22,.575),(.08,-.205,.6)],[.012,.016,.012],(.25,.1,.05),5)
tube([(0,0,.93),(0,0,1.1)],[.04,.03],LEAF,6); build("totem")
for i in range(8):
    a=i/8*2*math.pi; leaf((0,0,0),(math.cos(a),math.sin(a),.45),.34,.11,(.98,.30,.55),0)
for i in range(6):
    a=(i+.5)/6*2*math.pi; leaf((0,0,.02),(math.cos(a),math.sin(a),1.0),.22,.08,(1,.62,.2),0)
fl=build("fleur")
blob((0,0,.06),(.09,.09,.065),(1,.85,.2),2,.05,True); core=build("coeur",mat("lueur",.4,1.4))
core.parent=fl; fl.location=(0,0,1.12)
empty_anim(fl,"idle",48,lambda t:{"rotation_euler":(0,0,t*math.pi/4),"scale":(1,1,1)})
empty_anim(fl,"activate",30,lambda t:{"rotation_euler":(0,0,t*2*math.pi),"scale":(1+.55*math.sin(t*math.pi*.75),)*3})
add([(x,y,z) for x in (-.22,.22) for y in (-.22,.22) for z in (0,1)],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(1,5,7,3),(0,2,6,4)],[WOOD]*8); build("bloc-convcolonly")
export("checkpoint_totem",True)

# ---------- 7. mangue ----------
reset()
def mc(p,n):
    c=mix((1,.83,.13),(1,.50,.05),n.z*.9+.45); c=mix(c,(.86,.14,.10),(n.x*.9+n.z*.5-.25)*1.3); c=mix(c,(.45,.66,.15),(-n.z-.55)*2); return shade(c,p*6,.05)
bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1); bm.verts.index_update()
vs=[];cs=[]
for v in bm.verts:
    x,y,z=v.co; p=V((x*.15*(1+.12*z)+.035*(z*z-.3),y*.115*(1+.1*z),z*.175+.175)); vs.append(p); cs.append(mc(p,v.co))
add(vs,[tuple(a.index for a in f.verts) for f in bm.faces],cs,True); bm.free()
tube([(.02,0,.345),(.028,0,.39),(.045,0,.415)],[.016,.012,.01],WOOD,6)
leaf((.03,0,.39),(1,.2,.35),.22,.065,LEAF,.15); leaf((.03,0,.39),(-.7,-.4,.5),.13,.04,LEAF2,.1)
build("mangue",mat("peau",.35)); export("mango_prop")

# ---------- 8. papillon ----------
reset()
blob((0,0,0),(.022,.085,.022),(.16,.10,.08),2,0,True); blob((0,-.095,.008),(.028,.028,.028),(.16,.10,.08),2,0,True)
for s in (-1,1): tube([(s*.012,-.11,.02),(s*.045,-.16,.075),(s*.055,-.18,.085)],[.0035,.003,.007],(.1,.07,.05),4)
body=build("corps")
def wing(s):
    out=[(0,-.05),(.09,-.15),(.19,-.165),(.21,-.09),(.15,-.01),(.19,.05),(.15,.13),(.07,.12),(0,.04)]
    c=V((.09,-.01,0)); n=len(out)
    vs=[V((s*x,y,0)) for x,y in out]+[V((s*(c.x+(x-c.x)*.72),c.y+(y-c.y)*.72,.002)) for x,y in out]+[V((s*c.x,c.y,.004))]
    cs=[(.08,.05,.09)]*n+[(1,.55,.05) if i<4 else (1,.78,.15) for i in range(n)]+[(1,.9,.45)]
    fs=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]+[(i+n,(i+1)%n+n,2*n) for i in range(n)]
    if s<0: fs=[f[::-1] for f in fs]
    add(vs,fs,cs,False); m=mat("aile",.6); m.use_backface_culling=False
    w=build("aile_"+("d" if s>0 else "g"),m); w.parent=body
    empty_anim(w,"fly",12,lambda t:{"rotation_euler":(0,-s*(.2+.85*math.sin(t*2*math.pi)),0)})
wing(1); wing(-1)
empty_anim(body,"fly",12,lambda t:{"location":(0,0,.025*math.cos(t*2*math.pi))})
export("butterfly",True)
print("STATS",STATS)
