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

## Host interface (not yet wired to Android)

1. Open a fresh arena. For an active p01_main battle, create a new St01Session with a unique session ID and send its snapshot to attach_battle. Preserve integer types. Never send save files or RNG state.
2. Forward command_requested to submit and deliver the committed response to receive_result. Only claw and guard are supported. The host owns saves, rewards and termination. An ended snapshot closes input and does not infer a winner from HP.
3. On error, timeout, restore or activity exit, close the Dart session and call detach_battle. Wait for any pending controller transaction to settle before attaching again. Use a fresh ID and snapshot. Never replay the pending input. Godot drops the pending request after 10 seconds.
4. Run flutter test test/st01_session_test.dart at the repository root and the Godot smoke commands above. Real transport, device lifecycle and FPS require Android testing.

For Android development builds, `--dart-define=ST01_HOST=true` registers the Flutter receiver on `com.mackywild.level_me/st01`. The default is off. Call `attach` without arguments after ST01 starts, `command` with the Godot request map, and `detach` with the current session ID under the `session` key. Treat busy as a pending write and refresh the snapshot after it settles. Do not retry a command on a transport error. The native Activity and Godot plugin still need to be connected.
