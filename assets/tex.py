import bpy,numpy as np,math
from PIL import Image
from scipy.ndimage import distance_transform_edt
SIZE={'baobab_hero':2048,'mango_prop':512,'butterfly':512}
def hsh(i,j,k):
    h=(i*374761393+j*668265263+k*1442695041)&0xffffffff
    h=((h^(h>>13))*1274126177)&0xffffffff
    return ((h^(h>>16))&0xffff)/65535.0
def noise(p):
    f=np.floor(p); t=p-f; t=t*t*(3-2*t); i=f.astype(np.int64); r=0
    for dx in (0,1):
        for dy in (0,1):
            for dz in (0,1):
                w=(t[:,0] if dx else 1-t[:,0])*(t[:,1] if dy else 1-t[:,1])*(t[:,2] if dz else 1-t[:,2])
                r=r+w*hsh(i[:,0]+dx,i[:,1]+dy,i[:,2]+dz)
    return r
def fbm(p,o=4):
    s=0; a=.5
    for k in range(o): s=s+a*noise(p*2**k+k*17.3); a*=.5
    return s/(1-.5**o)
# kinds : 0 peinture 1 écorce 2 roche 3 feuille/mousse 4 paille 5 mangue 6 aile
def surface(k,p,along):
    """renvoie (hauteur en m, teinte multiplicative, rugosité)"""
    if k==1:
        s=np.array([16.,16.,16.]); s[along]=2.6
        r=1-np.abs(fbm(p*s)*2-1); g=fbm(p*40,3); h=.030*r**2+.006*g
        return h, .55+.55*r+.25*(g-.5), .92-.12*r
    if k==2:
        n=fbm(p*3.5,5); c=np.clip(1-np.abs(fbm(p*2.2+9)-.5)*22,0,1); sp=noise(p*70)
        return .045*n-.018*c+.004*sp, .65+.65*n-.3*c+.18*(sp-.5), .88-.15*n
    if k==3:
        n=fbm(p*11,4); g=noise(p*90)
        return .010*n+.003*g, .70+.50*n+.22*(g-.5), .62+.25*g
    if k==4:
        r=noise(p*np.array([55.,9.,55.])); q=noise(p*np.array([9.,55.,55.])+5); g=np.maximum(r,q)
        return .007*g, .55+.65*g, .8+0*g
    if k==5:
        n=fbm(p*22,4); d=np.clip((noise(p*110)-.72)*5,0,1)
        return -.0012*d+.0008*n, .9+.2*n-.22*d, .32+.2*n+.2*d
    if k==6:
        n=fbm(p*90,3); v=np.clip(1-np.abs(np.sin(np.arctan2(p[:,1]+.01,np.abs(p[:,0]))*7))*4,0,1)*np.clip(np.hypot(p[:,0],p[:,1])*12,0,1)
        return .0008*v, 1.05-.5*v+.2*(n-.5), .55+.2*v
    n=fbm(p*9,4); g=noise(p*60)
    return .004*n+.001*g, .84+.30*n+.08*(g-.5), .70+.2*n
def classify(name,c):
    r,g,b=c
    if name=='mango_prop' and r>.6: return 5
    if name=='butterfly' and r>.6: return 6
    if max(c)-min(c)<.09 and max(c)<.8: return 2
    if g>r and g>b: return 3
    if name=='nest_home' and r>.68 and g>.48 and b<.45: return 4
    if r>g>b and r<.82 and r-b<.45: return 1
    return 0
def srgb(x): return np.where(x<=.0031308,12.92*x,1.055*np.power(np.maximum(x,0),1/2.4)-.055)

def texture(name,objs):
    S=SIZE.get(name,1024); along=0 if name=='branch_bridge' else 2
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.003,scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.003)
    bpy.ops.object.mode_set(mode='OBJECT')
    col=np.zeros((S,S,3)); nor=np.zeros((S,S,3)); orm=np.zeros((S,S,3)); mask=np.zeros((S,S),bool)
    buckets={}
    for o in objs:
        me=o.data; me.calc_loop_triangles()
        uv=me.uv_layers.active.data; ca=me.color_attributes['Col'].data
        off=np.array(o.matrix_world.translation)
        for t in me.loop_triangles:
            U=np.array([uv[l].uv[:] for l in t.loops])*S
            P=np.array([me.vertices[v].co[:] for v in t.vertices])+off
            C=np.array([ca[v].color[:3] for v in t.vertices])
            N=np.array([me.corner_normals[l].vector[:] for l in t.loops])
            d1,d2=U[1]-U[0],U[2]-U[0]; det=d1[0]*d2[1]-d1[1]*d2[0]
            if abs(det)<1e-9: continue
            lo=np.floor(U.min(0)-1).astype(int).clip(0,S-1); hi=np.ceil(U.max(0)+1).astype(int).clip(0,S-1)
            X,Y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1))
            q=np.stack((X.ravel()+.5,Y.ravel()+.5),1)-U[0]
            b1=(q[:,0]*d2[1]-q[:,1]*d2[0])/det; b2=(d1[0]*q[:,1]-d1[1]*q[:,0])/det
            B=np.stack((1-b1-b2,b1,b2),1); inside=(B>=-.02).all(1)
            if not inside.any(): inside=B.min(1)>=B.min(1).max()-1e-9
            B=B[inside]; px=X.ravel()[inside]; py=Y.ravel()[inside]
            e1,e2=P[1]-P[0],P[2]-P[0]
            T=(e1*d2[1]-e2*d1[1])/det; Bt=(e2*d1[0]-e1*d2[0])/det
            n=B@N; n/=np.linalg.norm(n,axis=1)[:,None]
            T=T-n*(n@T)[:,None]; T/=np.linalg.norm(T,axis=1)[:,None]+1e-12
            sign=np.sign(np.cross(n,T)@Bt)[:,None]; bt=np.cross(n,T)*np.where(sign==0,1,sign)
            k=classify(name,srgb(C.mean(0)))
            buckets.setdefault(k,[]).append((px,py,B@P,B@C,T,bt))
    for k,l in buckets.items():
        px,py,p,c,T,bt=(np.concatenate([x[i] for x in l]) for i in range(6))
        h,tint,rough=surface(k,p,along); e=.006 if k<5 else .0015
        du=(surface(k,p+T*e,along)[0]-h)/e; dv=(surface(k,p+bt*e,along)[0]-h)/e
        nn=np.stack((-du,-dv,np.ones_like(du)),1); nn/=np.linalg.norm(nn,axis=1)[:,None]
        col[py,px]=np.clip(srgb(c)*tint[:,None],0,1); nor[py,px]=nn*.5+.5
        orm[py,px]=np.stack((np.ones_like(rough),np.clip(rough,0,1),np.zeros_like(rough)),1); mask[py,px]=True
    idx=distance_transform_edt(~mask,return_distances=False,return_indices=True)
    imgs={}
    for key,a,q in (('albedo',col,90),('normal',nor,92),('orm',orm,85)):
        a=a[idx[0],idx[1]][::-1]          # ligne 0 = haut de l'image
        path="tex/%s_%s.jpg"%(name,key)
        Image.fromarray((a*255+.5).astype(np.uint8)).save(path,quality=q)
        im=bpy.data.images.load(path); im.colorspace_settings.name='sRGB' if key=='albedo' else 'Non-Color'; im.pack(); imgs[key]=im
    mats={}
    def make(old):
        if old.name in mats: return mats[old.name]
        emit=old.name.startswith('lueur')
        m=bpy.data.materials.new(name+("_lueur" if emit else "_pbr")); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]
        def tx(k):
            t=nt.nodes.new("ShaderNodeTexImage"); t.image=imgs[k]; return t
        a=tx('albedo'); nt.links.new(a.outputs[0],b.inputs["Base Color"])
        nm=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tx('normal').outputs[0],nm.inputs["Color"]); nt.links.new(nm.outputs[0],b.inputs["Normal"])
        sp=nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(tx('orm').outputs[0],sp.inputs[0])
        nt.links.new(sp.outputs[1],b.inputs["Roughness"]); nt.links.new(sp.outputs[2],b.inputs["Metallic"])
        if emit: nt.links.new(a.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=1.4
        m.use_backface_culling=False   # feuilles et ailes visibles des deux côtés
        mats[old.name]=m; return m
    for o in objs:
        o.data.materials[0]=make(o.data.materials[0])
        o.data.color_attributes.remove(o.data.color_attributes['Col'])
