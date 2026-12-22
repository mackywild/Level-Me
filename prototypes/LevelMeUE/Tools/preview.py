"""Reimport exported animation files, check scale, timing and loop closure, render contact."""
from pathlib import Path
import bpy
from mathutils import Vector

root = Path(__file__).resolve().parents[1]
for stage, enemy in enumerate(["trial", "baldo", "gilbert"], 1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    path = root.parent / "level-me-3d/st01.glb" if stage == 1 else root / f"Saved/Source/st0{stage}.glb"
    bpy.ops.import_scene.gltf(filepath=str(path))
    arena, = [o for o in scene.objects if o.type == "MESH"]
    assert arena.dimensions.x > 16 and arena.dimensions.z > 5 and len(arena.data.polygons) > 100
    for name, side in [("hero", -1), (enemy, 1)]:
        before = set(scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(root / f"Saved/Source/{name}.glb"), bone_heuristic="BLENDER")
        objects = set(scene.objects) - before
        rig, = [o for o in objects if o.type == "ARMATURE"]
        mesh, = [o for o in objects if o.type == "MESH" and o.find_armature() == rig]
        assert len(rig.pose.bones) == 11 and 1.7 < mesh.dimensions.z < 2.6
        rig.location.x = 2 * side
        rig.rotation_mode = "XYZ"
        rig.rotation_euler.z = side * 1.570796327

        def pelvis(frame):
            scene.frame_set(frame)
            return rig.matrix_world @ rig.pose.bones["Pelvis"].head

        start = pelvis(0)
        contact = pelvis(30 if side < 0 else 90)
        print(name, start, contact, pelvis(120))
        assert (start - pelvis(120)).length < .001 and abs(start.x - side * 2) < .01
        assert abs(contact.x - (2 if name == "gilbert" else -side * .94)) < .01

    scene.frame_set(0 if stage == 1 else 90)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40 if stage == 1 else 18
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new("Dusk")
    scene.world.color = (.05, .04, .095)


    def point_at(obj, target):
        obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


    for pos, color, watts, size in [
            ((-2, -4, 6), (1, .75, .52), 950, 4),
            ((4, 1, 4), (.19, .5, 1), 1250, 3),
            ((0, 4, 4), (1, .05, .09), 1400, 3)]:
        bpy.ops.object.light_add(type="AREA", location=pos)
        lamp = bpy.context.object
        lamp.data.color, lamp.data.energy, lamp.data.size = color, watts, size
        point_at(lamp, (0, 0, 1))
    bpy.ops.object.camera_add(location=(.95,-1.94,1.48) if stage == 1 else (-4.1,-6.85,2.75))
    scene.camera = bpy.context.object
    scene.camera.data.lens = 53 if stage == 1 else 30
    point_at(scene.camera, (-2, 0, 1.44) if stage == 1 else (0, 0, .96))
    scene.render.filepath = str(root / f"Saved/Stage{stage}.png")
    bpy.ops.render.render(write_still=True)
