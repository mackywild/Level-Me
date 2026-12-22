extends SceneTree
class AndroidStub:
	var snapshot := ""
	var turn := ""
	var exited := false

	func pollSnapshot() -> String:
		var result := snapshot
		snapshot = ""
		return result

	func submitTurn(text: String) -> void:
		turn = text

	func leave(_ok: bool) -> void:
		exited = true

## Fails explicitly rather than depending on debug-only assertions.
func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	var scene: Node = load("res://arena.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.fps.restart(false)
	for i in 1501:
		scene.fps.sample(1 + i * 20000)
	if not _require(scene.fps.text.contains("50.0 FPS avg") and scene.fps.text.contains("p95 20.0 ms"), "30 second timing window"):
		return
	scene.fps.sample(32000000)
	if not _require(scene.fps.samples.size() == 1500, "Stop sampling after the window"):
		return
	var stage := scene.get_node_or_null("ST01") as Node3D
	if not _require(stage != null and stage.is_visible_in_tree(), "ST01 stage loaded"):
		return
	var meshes := stage.find_children("*", "MeshInstance3D", true, false)
	if not _require(not meshes.is_empty(), "ST01 mesh loaded"):
		return
	var floor_mesh := meshes[0] as MeshInstance3D
	if not _require(floor_mesh.mesh != null and floor_mesh.mesh.get_surface_count() > 0 and floor_mesh.is_visible_in_tree(), "ST01 visible geometry"):
		return
	if not _require(not scene.active and not scene.hero.visible and scene.stage_select.item_count == 3, "Initial stage selection"):
		return
	for fighter in [scene.hero, scene.foe]:
		var skin := fighter.rig.get_child(0) as MeshInstance3D
		if not _require(skin.skin != null and fighter.rig.get_bone_count() == 11, "Skinned preview rig"):
			return
	var fx = scene.fx
	var parts: int = fx.get_child_count()
	fx.sample(0.4, "heavyClaw")
	if not _require(fx.cuts[0].visible and not fx.cuts[1].visible and fx.burst.visible, "First slash"):
		return
	fx.sample(0.76, "heavyClaw")
	if not _require(not fx.cuts[0].visible and fx.cuts[1].visible and fx.burst.visible, "Second slash"):
		return
	fx.sample(0.4, "magic")
	if not _require(fx.tail.visible and fx.orb.visible and not fx.cuts[1].visible, "Arc Bolt flight"):
		return
	fx.sample(0.55, "guard")
	if not _require(fx.shield.visible and not fx.tail.visible and fx.burst.multimesh.visible_instance_count == 20, "Guard"):
		return
	scene.quality.button_pressed = true
	fx.sample(0.8, "magic")
	if not _require(fx.burst.visible and fx.burst.multimesh.visible_instance_count == 8 and not fx.flash.visible and not fx.shield.visible and fx.get_child_count() == parts, "Low power impact reuses FX"):
		return
	fx.hide()
	if not _require(is_equal_approx(root.scaling_3d_scale, 0.75), "Low power renders at reduced resolution"):
		return
	scene.quality.button_pressed = false
	if not _require(is_equal_approx(root.scaling_3d_scale, 1.0), "Restore native resolution"):
		return
	for index in [1, 2, 3, 0]:
		scene.contract_select.select(index)
		scene._apply_contract(index)
		var expected: Color = scene.NORMAL_EYE if index == 0 else scene.PREVIEW_COLORS[index - 1]
		if not _require(scene.eye_material.albedo_color == expected and scene.eye_material.emission_enabled == (index != 0), "Eye color and normal reset"):
			return
		for material in scene.contract_parts:
			if not _require(material.emission_enabled == (index != 0) and (index == 0 or material.albedo_color == expected), "Contract surfaces"):
				return
	scene._apply_contract(-1)
	scene._apply_contract(4)
	if not _require(scene.eye_material.albedo_color == scene.NORMAL_EYE, "Invalid preview indices ignored"):
		return
	for index in [1, 2, 1]:
		scene.stage_select.select(index)
		scene._start_stage()
		var selected = scene.stages[index]
		await process_frame
		await process_frame
		if not _require(root.get_visible_rect().encloses(scene.controls.get_global_rect()), "Controls stay on screen after stage switch"):
			return
		if not _require(scene.active and selected.visible and selected.get_child_count() > 4 and not stage.visible, "Preview stage geometry"):
			return
		for other in scene.stages:
			if other != null and not _require(other.visible == (other == selected), "Exclusive stage visibility"):
				return
		scene._back_to_stages()
	scene.equipment.button_pressed = true
	scene.stage_select.select(0)
	scene._start_stage()
	if not _require(scene.active and scene.hero.visible and scene.hero_hp == 100 and scene.foe_hp == 100, "ST01 must start a fresh visual preview"):
		return
	scene._apply_contract(2)
	if not _require(scene.eye_material.albedo_color == scene.NORMAL_EYE, "No contract switch during combat"):
		return
	if not _require(scene.buckler.is_visible_in_tree(), "Preview equipment attached"):
		return
	for key in ["heavyClaw", "magic"]:
		scene._skill(key)
		if not _require(scene.busy and scene.playback != null, "Skill starts"):
			return
		await scene.playback.finished
		if not _require(not scene.fx.visible and scene.hero_hp == 100 and scene.foe_hp == 100, "Skill preview cleans up"):
			return
	for mode in range(3):
		scene.effects.select(mode)
		await scene._preview_time()
		if not _require(not scene.busy and scene.hero_hp == 100 and scene.foe_hp == 100 and scene.hero.position.x == -2.0, "FX preserve battle state"):
			return
	await scene._guard()
	if not _require(scene.hero_hp == 96 and scene.foe_hp == 100 and not scene.busy, "Guard preview"):
		return
	for i in range(4):
		await scene._attack()
	if not _require(scene.foe_hp == 0 and scene.attack_button.disabled and scene.guard_button.disabled and not scene.busy, "Victory disables commands"):
		return
	await scene._attack()
	if not _require(scene.foe_hp == 0, "No repeat command after victory"):
		return
	scene._back_to_stages()
	if not _require(not scene.active and not scene.hero.visible, "Return to stage selection"):
		return
	scene._start_stage()
	if not _require(scene.hero_hp == 100 and scene.foe_hp == 100 and scene.foe.rotation.x == 0 and not scene.foe.settled, "New preview reset"):
		return
	scene.hero_hp = 4
	scene._guard()
	scene._attack()
	scene._reset()
	scene._back_to_stages()
	if not _require(scene.active and scene.busy and scene.hero_hp == 4 and scene.hero.settled, "Commands locked during guard"):
		return
	await scene.playback.finished
	await scene.hero.ending.finished
	if not _require(scene.hero_hp == 0 and scene.foe_hp == 100 and scene.attack_button.disabled and scene.hero.rotation.x > 1.5, "Defeat pose and command lock"):
		return
	scene._reset()
	if not _require(scene.hero.rotation.x == 0 and not scene.hero.settled and scene.hero_hp == 100, "Recover after defeat"):
		return
	scene._back_to_stages()
	var initial := {"encounter":"p01_main", "session":"a", "generation":0, "battle":1, "turn":1, "hp":17, "enemyHp":10, "request":0, "ended":false}
	for bad in ["p02_hunt", "p04_main", "", 2]:
		if not _require(not scene.attach_battle(initial.merged({"encounter":bad}, true)), "Reject unsupported encounter"):
			return
	for index in [1, 2]:
		var start := initial.merged({"encounter":scene.ENCOUNTERS[index]}, true)
		if not _require(scene.attach_battle(start) and scene.stages[index].visible and scene.foe.rig.get_bone_count() == 11, "Attach boss rig"):
			return
		var path: String = scene.foe.get_child(0).scene_file_path
		if not _require(path == ("res://baldo.glb" if index == 1 else "res://gilbert.glb"), "Correct boss model"):
			return
		scene._guard()
		var reply := start.merged({"turn":2, "request":1, "hp":16}, true)
		if not _require(not scene.receive_result(reply.merged({"encounter":"p01_main"}, true)) and scene.hero_hp == 17, "Reject cross-stage reply"):
			return
		if not _require(scene.receive_result(reply), "Accept boss response"):
			return
		scene.playback.custom_step(0.55 + 0.82 * 0.61)
		if index == 1:
			if not _require(scene.foe.position.x < 0 and fx.ribbons[0].visible and not fx.cuts[0].visible, "Baldo ground impact"):
				return
		elif not _require(scene.foe.position.x == 2 and fx.cuts[0].visible and fx.cuts[1].visible, "Gilbert ranged blades"):
			return
		scene.detach_battle()
		if not _require(fx.ribbons[0].position == Vector3.ZERO and fx.orb.position == Vector3.ZERO, "Reset shared effects"):
			return
	var sent: Array[Dictionary] = []
	scene.command_requested.connect(func(input: Dictionary): sent.append(input))
	scene.stage_select.select(2)
	scene._show_stage(2)
	if not _require(scene.attach_battle(initial) and stage.visible and not scene.stages[2].visible, "Host attach"):
		return
	scene._attack()
	scene._guard()
	scene._reset()
	scene._back_to_stages()
	if not _require(scene.active and scene.busy and sent.size() == 1 and sent[0].command == "claw" and scene.foe_hp == 10, "No local damage or duplicate host commands"):
		return
	var result := initial.merged({"turn":2, "request":1, "enemyHp":7}, true)
	for key in ["session", "generation", "battle", "turn", "request", "hp"]:
		var wrong := result.duplicate()
		wrong[key] = "stale" if key == "session" else 99
		if key == "hp":
			wrong[key] = -1
		if not _require(not scene.receive_result(wrong) and scene.busy, "Reject invalid " + key):
			return
	if not _require(scene.receive_result(result) and not scene.receive_result(result) and scene.foe_hp == 7, "Apply committed result exactly once"):
		return
	scene._guard()
	if not _require(scene.busy and sent.size() == 1, "Lock input during committed playback"):
		return
	await scene.playback.finished
	scene._guard()
	if not _require(scene.timeout.time_left > 0 and not scene.buckler.visible, "Host isolated from preview equipment"):
		return
	scene.timeout.start(0.02)
	await create_timer(0.1).timeout
	if not _require(not scene.active and not scene.busy and scene.remote.is_empty(), "Timeout detaches without local damage"):
		return
	var resumed := result.merged({"session":"b", "request":0}, true)
	if not _require(scene.attach_battle(resumed) and not scene.busy, "Reconnect from committed snapshot"):
		return
	scene._guard()
	var hit := resumed.merged({"turn":3, "request":1, "hp":16}, true)
	if not _require(scene.receive_result(hit), "Accept host counter"):
		return
	scene.playback.custom_step(0.55 + 0.82 * 0.58)
	if not _require(scene.busy and scene.foe.position.x < 0 and scene.fx.shield.visible and scene.fx.burst.visible and scene.hero_hp == 16, "Guard counter uses committed HP"):
		return
	scene.detach_battle()
	if not _require(not scene.fx.visible and scene.foe.position.x == 2.0 and not scene.foe.settled and scene.hero.rotation.z == 0, "Interrupt counter cleanly"):
		return
	if not _require(scene.attach_battle(resumed), "Reattach after interruption"):
		return
	scene._guard()
	var ended := resumed.merged({"won":true, "ended":true, "turn":0, "request":1, "enemyHp":0}, true)
	if not _require(not scene.receive_result(result) and scene.receive_result(ended) and scene.attack_button.disabled, "Old response discarded and end locked"):
		return
	scene.detach_battle()
	if not _require(scene.playback == null and not scene.busy and scene.hero.position.x == -2.0, "Cancel playback on disconnect"):
		return
	for won in [true, false]:
		if not _require(scene.attach_battle(initial) and scene.camera.caption.visible, "First turn boss reveal"):
			return
		scene._attack()
		if not _require(not scene.camera.caption.visible, "Input skips reveal"):
			return
		var final := initial.merged({"ended":true, "turn":0, "request":1, "enemyHp":0, "hp":17 if won else 0}, true)
		if not _require(not scene.receive_result(final), "Require explicit outcome"):
			return
		final.won = won
		if not _require(scene.receive_result(final), "Accept final turn"):
			return
		await scene.playback.finished
		var pop = scene.camera.pops[1 if won else -1]
		if not _require(pop.visible and pop.text == ("-10" if won else "-17") and not scene.camera.pops[-1 if won else 1].visible, "Damage follows committed HP"):
			return
		if not _require(scene.camera.caption.text == ("VICTORY" if won else "DEFEAT") and not scene.controls.visible, "Committed outcome"):
			return
		scene.detach_battle()
		if not _require(not pop.visible and not scene.camera.caption.visible and scene.camera.position == scene.camera.HOME, "Clear interrupted presentation"):
			return
	var host := AndroidStub.new()
	var wire := {"encounter":"p03_main", "session":"mobile", "generation":"0", "battle":"9007199254740993",
		"turn":"1", "request":"0", "hp":"17", "enemyHp":"10", "ended":false}
	wire.magic = "MAG 6"
	wire.heavyClaw = "Locked"
	host.snapshot = JSON.stringify(wire)
	var panel := VBoxContainer.new()
	scene.add_child(panel)
	scene._connect_android(host, panel)
	if not _require(scene.active and scene.opponent == 2 and scene.remote.battle == 9007199254740993, "Android 64-bit battle ID"):
		return
	scene._measure()
	scene._attack()
	if not _require(host.turn.is_empty() and scene.measuring and scene.busy, "Benchmark isolates live commands"):
		return
	scene.fps.sample(1)
	scene.fps.sample(30000001)
	await scene.playback.finished
	if not _require(not scene.busy and not scene.measuring and host.turn.is_empty() and scene.foe_hp == 10, "Benchmark leaves host intact"):
		return
	scene._skill("heavyClaw")
	if not _require(host.turn.is_empty() and scene.skills.heavyClaw.disabled, "Reject unavailable skill"):
		return
	scene._skill("magic")
	if not _require(host.turn.contains("magic") and host.turn.contains("9007199254740993") and scene.foe_hp == 10, "Forward exact ID, wait for host"):
		return
	host.snapshot = JSON.stringify(wire.merged({"turn":"2","request":"1","enemyHp":"8"}, true))
	await process_frame
	await process_frame
	if not _require(scene.foe_hp == 8 and not host.exited, "Android snapshot playback"):
		return
	panel.get_child(0).pressed.emit()
	if not _require(host.exited, "Back button closes host"):
		return
	print("3D_SMOKE_OK")
	quit(0)
