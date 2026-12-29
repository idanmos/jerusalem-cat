import sys;sys.path.insert(0,'/home/user/lion')
import bpy;from view import shot
bpy.ops.wm.read_factory_settings(use_empty=True)
import json,struct
d=json.load(open('/tmp/lh/lion_head_1k.gltf'));b=open('/tmp/lh/lion_head.bin','rb').read()
def acc(i,n,f):
    a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];o=v.get('byteOffset',0);return struct.unpack_from('<%d%s'%(a['count']*n,f),b,o)
p=acc(0,3,'f');ct=d['accessors'][3]['componentType'];ix=acc(3,1,'I' if ct==5125 else 'H')
V=[(p[i],-p[i+2],p[i+1]) for i in range(0,len(p),3)];me=bpy.data.meshes.new('h');me.from_pydata(V,[],[ix[i:i+3] for i in range(0,len(ix),3)]);o=bpy.data.objects.new('h',me);bpy.context.collection.objects.link(o)
print(len(V),len(ix)//3,[ (min(v[k] for v in V),max(v[k] for v in V)) for k in range(3)])
bpy.ops.object.select_all(action='DESELECT');bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.remove_doubles(threshold=1e-5);bpy.ops.object.mode_set(mode='OBJECT');bpy.ops.object.shade_smooth()
bpy.ops.wm.save_as_mainfile(filepath='/tmp/lh/head.blend')
z=(min(v[2] for v in V)+max(v[2] for v in V))/2;s=max(max(v[k] for v in V)-min(v[k] for v in V) for k in range(3))*2.2
shot('/tmp/lh/h',(0,0,z),[(0,-s,0),(s*.8,-s*.6,s*.2),(s,0,0)],res=(420,420))
