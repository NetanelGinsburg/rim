import bpy,math,sys,random
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];OUT=a[0];FR=[int(x) for x in a[1].split(',')] if a[1]!='all' else list(range(49))
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene;random.seed(4)
def mat(n,c,r=.5,m=0,e=0):
    M=bpy.data.materials.new(n);M.use_nodes=True;b=M.node_tree.nodes['Principled BSDF'].inputs;b['Base Color'].default_value=(*c,1);b['Roughness'].default_value=r;b['Metallic'].default_value=m
    if e:b['Emission Color'].default_value=(*c,1);b['Emission Strength'].default_value=e
    return M
WH=mat('w',(.82,.82,.84),.35);BK=mat('b',(.02,.02,.025),.4);OR=mat('o',(.85,.22,.04),.5);ST=mat('s',(.22,.24,.27),.5,.6);BL=mat('bl',(.02,.13,.85),.4);SM=mat('sm',(.9,.88,.86),1);FI=mat('f',(1,.42,.08),.5,0,28);FC=mat('fc',(1,.85,.55),.5,0,60)
R=bpy.data.objects.new('R',None);LO=bpy.data.objects.new('LO',None)
for e in(R,LO):S.collection.objects.link(e)
def cyl(r,z0,z1,m,p,x=0,y=0,r2=None,v=48):
    bpy.ops.mesh.primitive_cone_add(vertices=v,radius1=r,radius2=r if r2 is None else r2,depth=z1-z0,location=(x,y,(z0+z1)/2));o=bpy.context.object;o.data.materials.append(m);o.parent=p
    for q in o.data.polygons:q.use_smooth=len(q.vertices)==4
    return o
cyl(.75,0,6.4,WH,LO);cyl(.76,5.6,6.4,BK,LO);cyl(.76,.0,.5,BK,LO);cyl(.765,2.6,3.5,BL,LO)
for s in(-1,1):
    cyl(.42,.1,4.6,OR,LO,s*1.18);cyl(.42,4.6,5.7,OR,LO,s*1.18,0,.03);cyl(.3,-.3,.1,BK,LO,s*1.18,0,.2)
cyl(.55,-.4,0,BK,LO,0,0,.3);cyl(.75,6.4,9,WH,R);cyl(.765,8.3,8.7,BL,R);cyl(.75,9,11,WH,R,0,0,.05);cyl(.4,6.0,6.4,BK,R,0,0,.2)
fl=[cyl(.07,-4.5,-.35,FI,LO,x,0,w,24) for x,w in((0,.42),(-1.18,.28),(1.18,.28))]+[cyl(.03,-2.6,-.35,FC,LO,x,0,w*.6,24) for x,w in((0,.42),(-1.18,.28),(1.18,.28))]
f2=[cyl(.02,2.6,6.0,mat('f2',(.35,.6,1),.5,0,14),R,0,0,.42,24)]
# tower and pad
def box(x,y,z,sx,sy,sz,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=bpy.context.object;o.scale=(sx,sy,sz);o.data.materials.append(m)
PAD=mat('pad',(.3,.29,.28),.9);box(0,0,-1.2,9,7,.8,PAD)
for x in(-3.9,-2.7):
    for y in(-.6,.6):box(x,y,5,.14,.14,12,ST)
for k in range(9):box(-3.3,0,k*1.4-.4,1.35,1.35,.1,ST)
box(-2.2,0,7.6,1.3,.35,.25,ST);box(-2.2,0,4.4,1.3,.35,.25,ST);box(-3.3,0,12,.1,.1,3,OR)
# earth
RE=900
def ball(r,n,seg=256):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=seg//2,radius=r,location=(0,0,-RE-1.6),rotation=(math.pi/2,0,0));o=bpy.context.object;o.name=n
    for q in o.data.polygons:q.use_smooth=True
    return o
E=ball(RE,'earth',512);M=mat('e',(.02,.1,.3),.5);E.data.materials.append(M);nt=M.node_tree;tc=nt.nodes.new('ShaderNodeTexCoord');nz=nt.nodes.new('ShaderNodeTexNoise');nz.inputs['Scale'].default_value=.011;nz.inputs['Detail'].default_value=11;nt.links.new(tc.outputs['Object'],nz.inputs['Vector']);cr=nt.nodes.new('ShaderNodeValToRGB');nt.links.new(nz.outputs[0],cr.inputs[0]);cr.color_ramp.elements[0].position=.47;cr.color_ramp.elements[0].color=(.012,.075,.22,1);cr.color_ramp.elements[1].position=.62;cr.color_ramp.elements[1].color=(.22,.17,.08,1);q=cr.color_ramp.elements.new(.49);q.color=(.07,.16,.045,1);nt.links.new(cr.outputs[0],nt.nodes['Principled BSDF'].inputs['Base Color'])
nz.inputs['Scale'].default_value=.013
gr=nt.nodes  # keep land around the pad
CL=ball(RE+44,'cl',384);C=bpy.data.materials.new('c');C.use_nodes=True;CL.data.materials.append(C);nt=C.node_tree;tc=nt.nodes.new('ShaderNodeTexCoord');nz=nt.nodes.new('ShaderNodeTexNoise');nz.inputs['Scale'].default_value=.02;nz.inputs['Detail'].default_value=9;nz.inputs['Roughness'].default_value=.62;nt.links.new(tc.outputs['Object'],nz.inputs['Vector']);cr=nt.nodes.new('ShaderNodeValToRGB');nt.links.new(nz.outputs[0],cr.inputs[0]);cr.color_ramp.elements[0].position=.5;cr.color_ramp.elements[1].position=.66;b=nt.nodes['Principled BSDF'].inputs;b['Base Color'].default_value=(.95,.95,.97,1);b['Roughness'].default_value=1;nt.links.new(cr.outputs[0],b['Alpha'])
# smoke
puffs=[]
for i in range(150):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=1);o=bpy.context.object;o.data.materials.append(SM)
    for q in o.data.polygons:q.use_smooth=True
    t=bpy.data.textures.new('t','CLOUDS');t.noise_scale=.55;d=o.modifiers.new('d','DISPLACE');d.texture=t;d.strength=.55;d.texture_coords='GLOBAL';puffs.append((o,random.random(),random.uniform(0,6.28),random.uniform(.5,1)))
sun=bpy.data.lights.new('s','SUN');sun.energy=4.2;sun.angle=.02;sun.color=(1,.95,.88);so=bpy.data.objects.new('s',sun);so.rotation_euler=(math.radians(52),math.radians(14),math.radians(38));S.collection.objects.link(so)
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True;n=w.node_tree;bg=n.nodes['Background'];tc=n.nodes.new('ShaderNodeTexCoord');sp=n.nodes.new('ShaderNodeSeparateXYZ');n.links.new(tc.outputs['Generated'],sp.inputs[0]);sky=n.nodes.new('ShaderNodeValToRGB');mr=n.nodes.new('ShaderNodeMapRange');mr.inputs[1].default_value=-.5;mr.inputs[2].default_value=.7;n.links.new(sp.outputs['Z'],mr.inputs[0]);n.links.new(mr.outputs[0],sky.inputs[0])
vo=n.nodes.new('ShaderNodeTexVoronoi');vo.inputs['Scale'].default_value=120;n.links.new(tc.outputs['Generated'],vo.inputs['Vector']);st=n.nodes.new('ShaderNodeMath');st.operation='LESS_THAN';st.inputs[1].default_value=.045;n.links.new(vo.outputs['Distance'],st.inputs[0]);sm=n.nodes.new('ShaderNodeMath');sm.operation='MULTIPLY';n.links.new(st.outputs[0],sm.inputs[0]);ad=n.nodes.new('ShaderNodeMix');ad.data_type='RGBA';n.links.new(sm.outputs[0],ad.inputs[0]);n.links.new(sky.outputs[0],ad.inputs[6]);ad.inputs[7].default_value=(1,1,1,1);n.links.new(ad.outputs[2],bg.inputs[0])
cam=bpy.data.cameras.new('c');cam.clip_end=4000;CO=bpy.data.objects.new('c',cam);S.collection.objects.link(CO);S.camera=CO
S.render.engine='CYCLES';p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='METAL';p.get_devices()
for d in p.devices:d.use=d.type!='CPU'
S.cycles.device='GPU';S.cycles.samples=24;S.cycles.use_denoising=True;S.cycles.max_bounces=4;S.cycles.transparent_max_bounces=6;S.render.use_persistent_data=True;S.render.resolution_x=640;S.render.resolution_y=360;S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast'
L=lambda a,b,t:a+(b-a)*max(0,min(1,t));sm3=lambda t:(lambda t:t*t*(3-2*t))(max(0,min(1,t)))
mixc=lambda a,b,t:tuple(L(x,y,t) for x,y in zip(a,b))+(1,)
for i in FR:
    u=max(0,(i-7)/41);alt=0 if i<=7 else 1.2*(i-7)+190*u**2.6;tilt=sm3((u-.18)/.7)*58;sep=max(0,(i-33)/15)
    x=0+sm3((u-.2)/.8)*60
    base=Vector((x,0,alt-.1));rot=(0,math.radians(tilt),0)
    R.location=base;R.rotation_euler=rot;ax=Vector((math.sin(rot[1]),0,math.cos(rot[1])))
    LO.location=base-ax*(sep*15)+Vector((0,0,-sep*4));LO.rotation_euler=(sep*.5,rot[1]+sep*.9,0)
    on=5<=i<33
    for f in fl:f.hide_render=not on;f.scale=(1+u*1.2,1+u*1.2,1.0+.12*((i*7)%3))
    for f in f2:f.hide_render=i<36
    for o,k,an,sz in puffs:
        age=(i-5)/9-k*.9
        if age<=0 or i>26:o.hide_render=True;continue
        o.hide_render=False;g=min(1,age)**.5;rad=(1.5+age*7)*sz;o.location=(math.cos(an)*rad*1.5,math.sin(an)*rad*.7+1.5,-.6+k*1.2+age*.8*sz);q=(.5+g*1.7)*sz;o.scale=(q,q,q*.85)
    s=sm3((alt-10)/105)
    e=sky.color_ramp.elements;e[0].color=mixc((.5,.66,.86),(.02,.05,.13),s);e[1].color=mixc((.07,.2,.55),(.0008,.001,.004),s);sm.inputs[1].default_value=max(0,s-.75)*3.2;bg.inputs[1].default_value=L(1,.6,s)
    c=base+ax*4.6;dist=L(19,25,u*1.5);el=L(-.03,.34,(u-.12)*1.3)
    cam.lens=32;CO.location=c+Vector((L(5,-3,u),-dist*math.cos(el),dist*math.sin(el)+L(.2,0,u)));look=c+Vector((0,0,L(.2,-1.5,u)));CO.rotation_euler=(look-CO.location).to_track_quat('-Z','Y').to_euler()
    S.render.filepath=f'{OUT}/r{i:02d}.png';bpy.ops.render.render(write_still=True)
