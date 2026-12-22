# LEVEL ME 3D visual blockout (DEC-059)

Godot 4.5.1 Compatibility preview, independent from production saves. Standalone combat uses fixed preview HP and damage. It cannot grant rewards or write saves.

Open project.godot and run (F5). Select ST01 and Start preview; Attack / Guard / Reset / Stage select. ST02/03 are placeholders for unmade assets, not actual progression gates. No rewards or persistence.

```sh
godot --headless --path prototypes/level-me-3d --editor --import --quit
godot --headless --path prototypes/level-me-3d --script res://smoke.gd
```

The GitHub workflow runs these checks on the pinned preview version. Headless tests do not verify graphics, Android embedding, Android landscape behavior or FPS. Flutter requests landscape at startup in this PR; all screens require layout/device validation before release. See ../../docs/LEVEL_ME_3D_PIVOT.md.

Contract selector: normal and three temporary colors. Changes eye color, hair strip, right-claw accent and armor strip on the skinned hero preview. No actual demon identity, pupil geometry, save or gameplay changes. Selection is locked during combat.

ST01 uses `st01.glb` v1, an original procedural arena built for this project in Blender 4.3.2. No external textures or models. The arena is centered at the origin with a 5.5 m floor radius and pillars on the far side of the camera view. Import before running the smoke test. Android performance and final art approval are pending.

## ST01 character prototypes

`hero.glb` and `trial.glb` v1 are original Blender 4.3.2 meshes with 11 rigidly weighted bones each. The hero uses the supplied design sheet as visual reference. The enemy design is provisional. No external textures, photographs or third-party meshes are bundled. These are motion tests with procedural poses in `fighter.gd`. Use the stage menu to equip the preview shield and choose rendering quality. Preview FX animates a time skill without consuming a turn.

## Android host

Run `bash tool/bootstrap_android.sh` from the repository root before building. It exports the ST01 pack and adds the Kotlin hosts to Flutter's generated project. Linux x86_64 downloads a checksum-pinned Godot 4.5.1 editor by default. Set GODOT to an existing 4.5.1 executable on other platforms. Repeat after changing the Godot project. The Android library comes from Maven Central.

Start the first main encounter (p01_main), then use 「3D戦闘を開く（試作）」. Attacks and guards affect the real save. Back returns to the ordinary battle UI without retreat. To hide the button and disable the Flutter receiver pass `--dart-define=ST01_HOST=false`.

LevelActivity opens BattleActivity in :st01 with an initial snapshot and Messenger. The LevelBattle plugin forwards claw and guard through com.mackywild.level_me/st01 to Dart. Only committed results update HP. On timeout, exit or an invalid response, return to Flutter. Reopening attaches a new session and never replays pending input.

Device checks still required: open and close twice, attack and guard, return mid-animation, background and resume, kill the child process and verify that HP, turns and rewards match Flutter. Test on a disposable save.
