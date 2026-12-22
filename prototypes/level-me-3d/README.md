# LEVEL ME 3D visual blockout (DEC-059)

Godot 4.5.1 Compatibility preview, independent from production saves. Placeholder geometry, HP and animations are not actual game rules or generated character assets.

Open project.godot and run (F5). Select ST01 and Start preview; Attack / Guard / Reset / Stage select. ST02/03 are placeholders for unmade assets, not actual progression gates. No rewards or persistence.

```sh
godot --headless --path prototypes/level-me-3d --editor --import --quit
godot --headless --path prototypes/level-me-3d --script res://smoke.gd
```

The GitHub workflow runs these checks on the pinned preview version. Headless tests do not verify graphics, Android embedding, Android landscape behavior or FPS. Flutter requests landscape at startup in this PR; all screens require layout/device validation before release. See ../../docs/LEVEL_ME_3D_PIVOT.md.

Contract selector: normal and three temporary colors. Changes eye color, hair strip, right-claw accent and armor strip on placeholder geometry only. No actual demon identity, pupil geometry, save or gameplay changes. Selection is locked during combat.

ST01 uses `st01.glb` v1, an original procedural arena built for this project in Blender 4.3.2. No external textures or models. The arena is centered at the origin with a 5.5 m floor radius and pillars on the far side of the camera view. Import before running the smoke test. Android performance and final art approval are pending.
