"""Bake paired attacks and counters into the four fighter GLBs."""
from pathlib import Path
from math import sin, pi

import bpy
import runpy

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT.parent / "level-me-3d"
OUT = ROOT / "Saved" / "Source"
OUT.mkdir(parents=True, exist_ok=True)


def ramp(t, start, end):
    x = min(1, max(0, (t - start) / (end - start)))
    return x * x * (3 - 2 * x)


def animate(rig, name):
    enemy = name != "hero"
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, 121
    scene.render.fps = 30
    bones = rig.pose.bones
    for frame in range(1, 122):
        t = (frame - 1) / 30
        a = t - (2 if enemy else 0)
        h = t - (0 if enemy else 2)
        step = 0 if name == "gilbert" else ramp(a, .53, .97) - ramp(a, 1.24, 1.85)
        wind = ramp(a, .18, .57) - ramp(a, .57, .94)
        swing = ramp(a, .65, 1) - ramp(a, 1.14, 1.68)
        recoil = ramp(h, 1, 1.13) - ramp(h, 1.13, 1.67)
        breath = sin(t * pi)
        pelvis = bones["Pelvis"]
        pelvis.location = (0, 2.94 * step - .16 * recoil, -.09 * wind - .06 * swing)
        pelvis.keyframe_insert("location", frame=frame)
        turn = swing - .68 * wind
        angles = {
            "Spine": (-.09 - .24 * swing + .32 * recoil + .025 * breath, .41 * turn),
            "Head": (.04 + .18 * swing - .23 * recoil, -.25 * turn),
            "RightArm": (.24 + 1.43 * swing - .5 * wind, .24 * turn),
            "RightFore": (.55 + .81 * wind - .44 * swing, 0),
            "LeftArm": (.38 - .67 * turn, 0),
            "LeftFore": (.72 + .3 * wind, 0),
            "RightLeg": (-.43 * step, 0),
            "LeftLeg": (.48 * step, 0),
            "LeftShin": (-.44 * step, 0),
        }
        if name == "baldo":
            angles["Spine"] = (-.09 + .31*wind - .51*swing + .32*recoil, 0)
            for side in ["Right", "Left"]:
                angles[side+"Arm"] = (.22 + 2.3*wind + .85*swing, 0)
        if name == "gilbert":
            angles["LeftArm"] = (.35 + swing * 1.28, -.33 * turn)
        for joint, (bend, twist) in angles.items():
            bone = bones[joint]
            bone.rotation_mode = "XYZ"
            bone.rotation_euler = (bend, 0, twist)
            bone.keyframe_insert("rotation_euler", frame=frame)
    rig.animation_data.action.name = "Counter" if enemy else "Lunge"


for name in ("hero", "trial", "baldo", "gilbert"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE / (name + ".glb")), bone_heuristic="BLENDER")
    rig, = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    if name == "hero":
        body, = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.find_armature() == rig]
        runpy.run_path(str(ROOT / "Tools/hero.py"))["refine"](body)
    animate(rig, name)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              export_animation_mode="ACTIVE_ACTIONS", export_force_sampling=True)
print("ST01_BAKE_OK")
