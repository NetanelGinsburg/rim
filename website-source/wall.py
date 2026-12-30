import bpy,math,sys
from mathutils import noise,Vector
OUT=sys.argv[-1];bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
cols=[(.004,.012,.05),(.008,.05,.3),(.012,.14,.85),(.09,.35,1),(.75,.82,.95),(1,.42,.2),(.02,.1,.6),(.006,.02,.1)]
for k,c in enumerate(cols):
    v=[];f=[];NX,NY=260,60
    for j in range(NY):
        for i in range(NX):
            x=(i/(NX-1)-.5)*26;u=j/(NY-1);top=4.6-k*1.35+1.5*math.sin(x*.23+k*.42+.6)+.5*math.sin(x*.5+k*.8)
            v.append((x,-k*.55+.9*math.sin(u*2.6)-.25*math.sin(x*.4+k),top-u*7))
    for j in range(NY-1):
        for i in range(NX-1):a=j*NX+i;f.append((a,a+1,a+NX+1,a+NX))
    me=bpy.data.meshes.new('w');me.from_pydata(v,[],f);o=bpy.data.objects.new('w',me);S.collection.objects.link(o)
    for q in me.polygons:q.use_smooth=True
    M=bpy.data.materials.new('m');M.use_nodes=True;b=M.node_tree.nodes['Principled BSDF'].inputs;b['Base Color'].default_value=(*c,1);b['Roughness'].default_value=.42;me.materials.append(M)
def area(l,sz,p,c):
    d=bpy.data.lights.new('l','AREA');d.energy=p;d.size=sz;d.color=c;o=bpy.data.objects.new('l',d);o.location=l;o.rotation_euler=(-Vector(l)).to_track_quat('-Z','Y').to_euler();S.collection.objects.link(o)
area((-9,-9,13),5,3200,(1,.95,.9));area((13,-14,5),9,900,(.6,.75,1))
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.004,.01,.04,1)
c=bpy.data.cameras.new('c');c.lens=50;C=bpy.data.objects.new('c',c);S.collection.objects.link(C);S.camera=C;C.location=(0,-24,0);C.rotation_euler=(math.pi/2,0,0)
S.render.engine='CYCLES';p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='METAL';p.get_devices();S.cycles.device='GPU';S.cycles.samples=64;S.cycles.use_denoising=True;S.render.resolution_x=1540;S.render.resolution_y=1000;S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast';S.render.filepath=OUT+'/wall.png';bpy.ops.render.render(write_still=True)
