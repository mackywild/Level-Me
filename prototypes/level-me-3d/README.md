# LEVEL ME 3D visual blockout (DEC-059)

Godot 4.5.1 Compatibility preview, independent from production saves. Standalone combat uses fixed preview HP and damage. It cannot grant rewards or write saves.

Open project.godot and run (F5). Select ST01, ST02 or ST03 and Start preview. Use Attack, Guard, Reset or Stage select. No rewards or persistence.

```sh
godot --headless --path prototypes/level-me-3d --editor --import --quit
godot --headless --path prototypes/level-me-3d --script res://smoke.gd
```

The GitHub workflow runs these checks on the pinned preview version. Headless tests do not verify graphics, Android embedding, Android landscape behavior or FPS. Flutter requests landscape at startup in this PR; all screens require layout/device validation before release. See ../../docs/LEVEL_ME_3D_PIVOT.md.

Contract selector: normal and three temporary colors. Changes eye color, hair strip, right-claw accent and armor strip on the skinned hero preview. No actual demon identity, pupil geometry, save or gameplay changes. Selection is locked during combat.

ST01 uses `st01.glb` v2, an original procedural arena built for this project in Blender 4.3.2. No external textures or models. The arena is centered at the origin with a 5.5 m floor radius and pillars on the far side of the camera view. Import before running the smoke test. Android performance and final art approval are pending.

## ST01 character prototypes

`hero.glb` and `trial.glb` v2 are original Blender 4.3.2 meshes with 11 rigidly weighted bones each. The hero uses the supplied design sheet as visual reference. The enemy design is provisional. No external textures, photographs or third-party meshes are bundled. These are motion tests with procedural poses in `fighter.gd`. Use the stage menu to equip the preview shield and choose rendering quality. Preview FX animates a time skill without consuming a turn.

## Android host

Run `bash tool/bootstrap_android.sh` from the repository root before building. It exports the ST01 pack and adds the Kotlin hosts to Flutter's generated project. Linux x86_64 downloads a checksum-pinned Godot 4.5.1 editor by default. Set GODOT to an existing 4.5.1 executable on other platforms. Repeat after changing the Godot project. The Android library comes from Maven Central.

Start a main encounter (p01_main, p02_main or p03_main), then use 「3D戦闘を開く（試作）」. Attacks and guards affect the real save. Back returns to the ordinary battle UI without retreat. To hide the button and disable the Flutter receiver pass `--dart-define=ST01_HOST=false`.

LevelActivity opens BattleActivity in :st01 with an initial snapshot and Messenger. The LevelBattle plugin forwards claw and guard through com.mackywild.level_me/st01 to Dart. Only committed results update HP. On timeout, exit or an invalid response, return to Flutter. Reopening attaches a new session and never replays pending input.

Device checks still required: open and close twice, attack and guard, return mid-animation, background and resume, kill the child process and verify that HP, turns and rewards match Flutter. Test on a disposable save.

## Skill FX and frame timing

In an active Android main battle, Twin Claw and Arc Bolt spend the PHY or MAG shown by Dart. Locked buttons cannot send commands. Normal standalone previews do not write saves.

To measure without spending resources, tap **30s FX test / No cost**. It alternates the same two animations locally and locks battle commands. Wait for the last pose to finish. Record the device model, Android version, resolution, power mode, average FPS and p95 frame time (95% of measured frame intervals were at or below this many milliseconds). Toggle **Low power** and repeat. The target is at least 30 FPS. Use the same device orientation and thermal conditions. Backgrounding restarts the measurement on resume. Frame timing uses Godot frame_post_draw intervals, not GPU-only time or display presentation timestamps. Results stay on screen until the next run, quality change or resume. Android logs include the ST01_PERF tag.

For desktop regression comparisons, import the project then run from the repository root with a real rendering driver:

```sh
godot --path prototypes/level-me-3d --resolution 960x540 --script "$PWD/tool/st01/benchmark.gd"
```

### ST01 art preview

[Ruined sanctuary](../../docs/images/st01-sanctuary.png) · [Second claw strike](../../docs/images/st01-claw.png)

Godot 4.5.1 desktop captures with simulated Android battle data. The hero wears a torn mantle and layered right gauntlet. The trial guardian has a horned helm and glowing visor. Twin Claw uses two timed cuts, Arc Bolt trails light until impact, and Guard projects a hexagonal shield. The same effect nodes are reused across turns. Low power reduces the spark count from 20 to 8 and disables the flash light.

### ST02 and ST03 main battles

- [ST02 Crimson Eyes](../../docs/images/st02-counter.png) places a caged ring under a red eye.
- [ST03 Night Predator](../../docs/images/st03-rooftop.png) overlooks a moonlit skyline.

Baldo and Gilbert are original provisional Blender 4.3.2 models with 11 bones each. The images use mock Android snapshots in desktop Godot. The scenery is generated on first selection and reused. In standalone mode, Guard previews Baldo’s two-handed slam or Gilbert’s ranged twin blades. On Android the counter plays only on a net drop in hero HP in the accepted result. The current snapshot cannot distinguish a fully absorbed hit from no hit, or other sources of HP loss. No extra turn or damage is submitted.

### Battle camera

Start a preview or attach on turn one to see the named opponent. Any battle command skips the opening camera move. Later turns resume at the normal angle. Low power disables hit zoom and shake. Gold and red numbers show net enemy and player HP lost respectively, capped at remaining HP. Twin Claw shows one total at the second impact. Skill-only previews and the benchmark do not invent HP changes.

On completion the Flutter snapshot includes a boolean `won` derived from main encounter clearance. A defeated player's last attack has no remaining enemy HP in the snapshot, so no enemy damage number is inferred. Reset or detach clears the shot and floating numbers.
