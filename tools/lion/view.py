import bpy,sys,math
from mathutils import Vector
def shot(out,target,cams,mat=None,res=(520,520)):
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=20;sc.cycles.device='CPU';sc.render.resolution_x,sc.render.resolution_y=res
    w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.6,.7,.9,1);w.node_tree.nodes['Background'].inputs[1].default_value=.7
    l=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN'));l.data.energy=4;l.rotation_euler=(.9,.2,-.6);bpy.context.collection.objects.link(l)
    c=bpy.data.objects.new('c',bpy.data.cameras.new('c'));bpy.context.collection.objects.link(c);sc.camera=c;c.data.lens=50
    for i,p in enumerate(cams):
        c.location=Vector(target)+Vector(p);c.rotation_euler=(Vector(target)-c.location).to_track_quat('-Z','Y').to_euler();sc.render.filepath=f'{out}{i}.png';bpy.ops.render.render(write_still=True)
