import bpy,bmesh,math,json,sys
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view as wcv
a=sys.argv[sys.argv.index('--')+1:]; OUT,RES,SPP=a[0],int(a[1]),int(a[2]); FR=[int(x) for x in a[3].split(',')] if a[3]!='q' else []
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
def mat(n,c,m=0,r=.5,e=0,coat=0):
    M=bpy.data.materials.new(n);M.use_nodes=True;b=M.node_tree.nodes['Principled BSDF'].inputs
    b['Base Color'].default_value=(*c,1);b['Metallic'].default_value=m;b['Roughness'].default_value=r;b['Coat Weight'].default_value=coat
    if e:b['Emission Color'].default_value=(*c,1);b['Emission Strength'].default_value=e
    return M
ALU=mat('alu',(.105,.108,.118),1,.36);PAD=mat('pad',(.082,.085,.094),.85,.42);KEY=mat('key',(.011,.011,.013),0,.48);WELL=mat('well',(.008,.008,.009),0,.7);GLASS=mat('glass',(.004,.004,.005),0,.06,0,1);INK=mat('ink',(.8,.82,.85),0,.6,.35);SCR=mat('scr',(.34,.46,.8),0,.4,.55);HOLE=mat('hole',(.004,.004,.004),0,1);GAP=mat('gap',(.02,.02,.022),.4,.6)
def rr(w,h,r,n=10):
    p=[]
    for cx,cy,s in((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
        for i in range(n+1):
            t=math.radians(s+90*i/n);p.append((cx+r*math.cos(t),cy+r*math.sin(t)))
    return p
def slab(n,x,y,w,h,z0,z1,r,m,bev=0,seg=3):
    bm=bmesh.new();f=bm.faces.new([bm.verts.new((x+q[0],y+q[1],z0)) for q in rr(w,h,r)]);g=bmesh.ops.extrude_face_region(bm,geom=[f])
    bmesh.ops.translate(bm,vec=(0,0,z1-z0),verts=[v for v in g['geom'] if isinstance(v,bmesh.types.BMVert)]);bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(n);bm.to_mesh(me);bm.free();o=bpy.data.objects.new(n,me);S.collection.objects.link(o);me.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=seg;b.limit_method='ANGLE';b.angle_limit=math.radians(50);b.harden_normals=False
        for q in me.polygons:q.use_smooth=len(q.vertices)==4
    return o
def cut(o,c):
    m=o.modifiers.new('c','BOOLEAN');m.object=c;m.operation='DIFFERENCE';m.solver='EXACT';c.hide_render=True;c.display_type='WIRE'
W,D=31.26,22.12
base=slab('base',0,-D/2,W,D,-1.05,0,1.15,ALU,.11,4)
KW,KY0,KY1=27.5,-1.75,-12.95
cut(base,slab('c1',0,(KY0+KY1)/2,KW,KY0-KY1,-.16,.5,.32,WELL))
slab('wellfloor',0,(KY0+KY1)/2,KW-.002,KY0-KY1-.002,-.2,-.155,.32,WELL)
TW,TH,TY=13.0,8.0,-17.45
cut(base,slab('c2',0,TY,TW+.09,TH+.09,-.09,.5,.42,GAP));slab('tpfloor',0,TY,TW+.08,TH+.08,-.12,-.085,.42,HOLE)
slab('trackpad',0,TY,TW,TH,-.08,-.012,.38,PAD,.015,2)
bpy.ops.mesh.primitive_cylinder_add(radius=.5,depth=6.2,vertices=48,location=(0,-D-.12,.12),rotation=(0,math.pi/2,0));th=bpy.context.object;cut(base,th)
# keys: (label, width units)
G=.21;U=(KW-.16-13*G)/14.5 # letters row: 13 keys + 1.5
rows=[[('esc',1.5)]+[('F%d'%i,1) for i in range(1,13)]+[('',1)],
[('`',1)]+[(c,1) for c in '1234567890-=']+[('delete',1.5)],
[('tab',1.5)]+[(c,1) for c in 'QWERTYUIOP[]\\'],
[('caps lock',1.8)]+[(c,1) for c in "ASDFGHJKL;'"]+[('return',1.8)],
[('shift',2.35)]+[(c,1) for c in 'ZXCVBNM,./']+[('shift',2.35)],None]
font=bpy.data.fonts.load('/System/Library/Fonts/Helvetica.ttc');sym=bpy.data.fonts.load('/System/Library/Fonts/Apple Symbols.ttf')
LX=-KW/2+.08;RX=KW/2-.08;KH=(KY0-KY1-.16-5*G)/6;CMD=None
def text(t,x,y,s,al='CENTER',f=font):
    c=bpy.data.curves.new('t','FONT');c.body=t;c.size=s;c.align_x=al;c.align_y='CENTER';c.font=f;c.materials.append(INK);o=bpy.data.objects.new('t',c);o.location=(x,y,.004);S.collection.objects.link(o)
def key(l,x0,x1,y0,y1):
    slab('k',(x0+x1)/2,(y0+y1)/2,x1-x0,abs(y1-y0),-.15,0,.2,KEY,.035,2)
    cx,cy=(x0+x1)/2,(y0+y1)/2
    if len(l)==1 and l.strip():text(l,cx,cy,.72)
    elif l.startswith('F'):text(l,cx,cy-.0,.42)
    elif l:
        r=x0>6;text(l,x1-.2 if r else x0+.2,min(y0,y1)+.4,.42,'RIGHT' if r else 'LEFT')
for i,R in enumerate(rows):
    y0=KY0-.08-i*(KH+G);y1=y0-KH
    if R:
        k=(RX-LX-G*(len(R)-1))/sum(w for _,w in R);x=LX
        for l,w in R:key(l,x,x+w*k,y0,y1);x+=w*k+G
    else:
        u=(RX-LX-13*G)/14.5;x=LX
        for l,w in(('fn',1),('control',1),('option',1),('command',1.25),(' ',5),('command',1.25),('option',1)):
            ww=w*u+(4*G if l==' ' else 0);key('' if l==' ' else l,x,x+ww,y0,y1)
            if l=='command':
                text('\u2318',(x+x+ww)/2+(-.3 if x>0 else .3),y0-.42,.6,'CENTER',sym)
                if x>0:CMD=(x,x+ww,y0,y1)
            x+=ww+G
        aw=(RX-x-2*G)/3;h=(KH-.08)/2
        key('',x,x+aw,y1+h,y1);key('',x+aw+G,x+2*aw+G,y0,y0-h);key('',x+aw+G,x+2*aw+G,y1+h,y1);key('',x+2*aw+2*G,RX,y1+h,y1)
# speaker holes
bm=bmesh.new()
for sx in(-1,1):
    for i in range(52):
        for j in range(4):bmesh.ops.create_circle(bm,cap_ends=True,radius=.05,segments=8,matrix=__import__('mathutils').Matrix.Translation((sx*(14.18+j*.2),-2-i*.205-(j%2)*.1,.003)))
me=bpy.data.meshes.new('sp');bm.to_mesh(me);bm.free();me.materials.append(HOLE);S.collection.objects.link(bpy.data.objects.new('sp',me))
# lid
P=bpy.data.objects.new('pivot',None);S.collection.objects.link(P);P.location=(0,.05,.02)
SW=30.2;SH=SW/1.54
lid=[slab('lid',0,-D/2,W,D,.05,.45,1.15,ALU,.09,4),slab('bez',0,-D/2,W-.22,D-.22,.02,.07,1.05,GLASS,.01,1)]
sy=-D+.55+SH/2;lid.append(slab('scr',0,sy,SW,SH,.012,.022,.45,SCR))
for o in lid:o.parent=P
bpy.ops.mesh.primitive_cylinder_add(radius=.27,depth=25,vertices=32,location=(0,.03,-.12),rotation=(0,math.pi/2,0));bpy.context.object.data.materials.append(GAP)
for x in(-11.5,11.5):
  for y in(-3,-19):
    bpy.ops.mesh.primitive_cylinder_add(radius=.8,depth=.16,location=(x,y,-1.1));bpy.context.object.data.materials.append(HOLE)
# floor, lights
bpy.ops.mesh.primitive_plane_add(size=400,location=(0,0,-1.18));bpy.context.object.is_shadow_catcher=True
def area(loc,to,sz,p,c=(1,1,1),sy=None):
    l=bpy.data.lights.new('l','AREA');l.energy=p;l.size=sz;l.color=c
    if sy:l.shape='RECTANGLE';l.size_y=sy
    o=bpy.data.objects.new('l',l);o.location=loc;o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler();S.collection.objects.link(o)
area((-45,-25,48),(0,-8,3),34,30000);area((45,10,42),(0,-8,3),26,18000,(.92,.95,1));area((0,45,42),(0,-10,0),46,26000,(1,1,1),14);area((0,-75,12),(0,0,8),40,7000,(1,1,1),10)
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.8,.84,.9,1);w.node_tree.nodes['Background'].inputs[1].default_value=.55
cam=bpy.data.cameras.new('c');cam.lens=62;cam.sensor_width=36;C=bpy.data.objects.new('c',cam);S.collection.objects.link(C);S.camera=C
S.render.engine='CYCLES';p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='METAL';p.get_devices()
for d in p.devices:d.use=d.type!='CPU'
S.cycles.device='GPU';S.cycles.samples=SPP;S.cycles.use_denoising=True;S.cycles.max_bounces=6;S.render.film_transparent=True;S.render.use_persistent_data=True
S.render.resolution_x=S.render.resolution_y=RES;S.render.image_settings.file_format='PNG';S.render.image_settings.color_mode='RGBA';S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast'
sm=lambda t:t*t*(3-2*t)
L,N=16,46   # 0..15 lid opening, 15..45 camera sweep
def pose(f):
    o=min(1,f/(L-1));e=1-(1-o)**2.2;th=6+102*e;P.rotation_euler=(-math.radians(th),0,0)
    t=sm(max(0,(f-L+1)/(N-L)));mix=lambda a,b:a+(b-a)*t
    el=math.radians(mix(8,49));dist=mix(86,79);T=Vector((0,mix(-6,-4.2),mix(8.2,8.4)))
    C.location=T+Vector((0,-math.cos(el)*dist,math.sin(el)*dist));C.rotation_euler=(T-C.location).to_track_quat('-Z','Y').to_euler();bpy.context.view_layer.update()
def q(pts,M=None):
    r=[]
    for p in pts:
        v=wcv(S,C,(M@Vector(p)) if M else Vector(p));r+=[round(v.x,5),round(1-v.y,5)]
    return r
def quads():
    out=[]
    for f in range(N):
        pose(f);M=P.matrix_world;y0,y1=sy-SH/2,sy+SH/2;x=SW/2
        # seen from the front: top edge of the picture is the lid's far edge from the hinge
        out.append(dict(s=q([(-x,y0,.012),(x,y0,.012),(x,y1,.012),(-x,y1,.012)],M),t=q([(-TW/2,TY+TH/2,-.01),(TW/2,TY+TH/2,-.01),(TW/2,TY-TH/2,-.01),(-TW/2,TY-TH/2,-.01)]),k=q([(CMD[0],CMD[2],.0),(CMD[1],CMD[2],.0),(CMD[1],CMD[3],.0),(CMD[0],CMD[3],.0)])))
    json.dump(out,open(OUT+'/quads.json','w'),separators=(',',':'))
if not FR:quads()
for f in FR:
    pose(f);S.render.filepath=f'{OUT}/f{f:02d}.png';bpy.ops.render.render(write_still=True)
