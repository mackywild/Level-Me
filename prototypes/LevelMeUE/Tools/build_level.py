"""Run in a fresh Unreal Editor process with -ExecutePythonScript."""
import math
from pathlib import Path

import unreal as ue

ROOT = Path(ue.Paths.convert_relative_path_to_full(ue.Paths.project_dir()))
DEST = "/Game/ST01"
MAPS = [("Sanctum", "trial"), ("CrimsonEyes", "baldo"), ("NightPredator", "gilbert")]
assets = ue.get_editor_subsystem(ue.EditorAssetSubsystem)
levels = ue.get_editor_subsystem(ue.LevelEditorSubsystem)
actors = ue.get_editor_subsystem(ue.EditorActorSubsystem)
V = ue.Vector


def load_assets(path, *types):
    task = ue.AssetImportTask()
    for key, value in dict(filename=str(path), destination_path=DEST + "/" + path.stem,
                           automated=True, replace_existing=False, save=True).items():
        task.set_editor_property(key, value)
    ue.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    imported = task.get_objects()
    result = []
    for kind in types:
        matches = [obj for obj in imported if isinstance(obj, kind)]
        if len(matches) != 1:
            raise RuntimeError(f"{path}: expected one {kind}, got {matches}")
        result.append(matches[0])
    return result


def spawn(kind, label, location, rotation):
    actor = actors.spawn_actor_from_class(kind, location, rotation)
    actor.set_actor_label(label)
    return actor


def fighter(label, files, side, stage_yaw):
    model, clip = files
    actor = spawn(ue.SkeletalMeshActor, label, V(0, 200 * side, 0),
                  ue.Rotator(yaw=stage_yaw - side * 90))
    mesh = actor.get_component_by_class(ue.SkeletalMeshComponent)
    mesh.set_skeletal_mesh_asset(model)
    mesh.set_animation_mode(ue.AnimationMode.ANIMATION_SINGLE_NODE)
    mesh.override_animation_data(clip, True, True, 0.0, 1.0)
    mesh.set_editor_property("bounds_scale", 3.0)


def build():
    sources = ROOT / "Saved/Source"
    arena = ROOT.parent / "level-me-3d/st01.glb"
    if assets.does_directory_exist(DEST):
        raise RuntimeError("Existing ST01 content. Use a fresh checkout to regenerate.")
    hero = load_assets(sources / "hero.glb", ue.SkeletalMesh, ue.AnimSequence)
    yaw = None
    for index, (level, boss) in enumerate(MAPS, 1):
        path = arena if index == 1 else sources / f"st0{index}.glb"
        stage, = load_assets(path, ue.StaticMesh)
        enemy = load_assets(sources / f"{boss}.glb", ue.SkeletalMesh, ue.AnimSequence)
        if not levels.new_level(DEST + "/" + level):
            raise RuntimeError(f"Could not create {level}")
        floor = spawn(ue.StaticMeshActor, level, V(), ue.Rotator())
        floor.get_component_by_class(ue.StaticMeshComponent).set_static_mesh(stage)
        if yaw is None:
            yaw = stage_rotation(floor)
        floor.set_actor_rotation(ue.Rotator(yaw=yaw), False)
        if floor.get_actor_bounds(False)[0].x < 0:
            raise RuntimeError("Unexpected handedness after import")
        fighter("HERO-001", hero, -1, yaw)
        fighter(boss.title(), enemy, 1, yaw)
        lighting()
        if not levels.save_current_level():
            raise RuntimeError(f"Could not save {level}")
    ue.log("LEVEL_ME_LEVELS_SAVED")


def stage_rotation(floor):
    # ST01 is asymmetric. Align the long axis with UE +Y, using the offset
    # of the bounds centre to distinguish the two ends of the nave.
    center, extent = floor.get_actor_bounds(False)
    if not (2100 < max(extent.x, extent.y) < 2300 and 700 < extent.z < 800):
        raise RuntimeError(f"Unexpected ST01 axes or centimetre scale: {extent}")
    if extent.x > extent.y:
        yaw = 90 if center.x > 0 else -90
    else:
        yaw = 0 if center.y > 0 else 180
    return yaw


def lighting():
    target = V(0, 0, 100)
    eye = V(-685, -410, 275)
    camera = spawn(ue.CameraActor, "Battle camera", eye,
                   ue.MathLibrary.find_look_at_rotation(eye, target))
    camera.set_editor_property("auto_activate_for_player", ue.AutoReceiveInput.PLAYER0)
    camera.get_component_by_class(ue.CameraComponent).set_field_of_view(
        math.degrees(2 * math.atan(math.tan(math.radians(19)) * 16 / 9)))
    for label, loc, color, energy in [
        ("Key", V(-400, -200, 600), (1, .75, .52), 45000),
        ("Moon", V(100, 400, 400), (.19, .5, 1), 30000),
        ("Ember", V(400, 0, 400), (1, .05, .09), 35000),
    ]:
        light = spawn(ue.PointLight, label, loc, ue.Rotator())
        component = light.get_component_by_class(ue.PointLightComponent)
        component.set_mobility(ue.ComponentMobility.MOVABLE)
        component.set_light_color(ue.LinearColor(*color, 1.0), False)
        component.set_intensity(energy)
        component.set_cast_shadows(label == "Key")


build()
