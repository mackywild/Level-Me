extends SceneTree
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
	var stage := scene.get_node_or_null("ST01") as Node3D
	if not _require(stage != null and stage.is_visible_in_tree(), "ST01 stage loaded"):
		return
	var meshes := stage.find_children("*", "MeshInstance3D", true, false)
	if not _require(not meshes.is_empty(), "ST01 mesh loaded"):
		return
	var floor_mesh := meshes[0] as MeshInstance3D
	if not _require(floor_mesh.mesh != null and floor_mesh.mesh.get_surface_count() > 0 and floor_mesh.is_visible_in_tree(), "ST01 visible geometry"):
		return
	if not _require(not scene.active and not scene.hero.visible and scene.stage_select.is_item_disabled(1) and scene.stage_select.is_item_disabled(2), "Initial stage selection / locked assets"):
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
	scene.stage_select.select(1)
	scene._start_stage()
	if not _require(not scene.active, "Unmade ST02 must not start"):
		return
	scene.stage_select.select(0)
	scene._start_stage()
	if not _require(scene.active and scene.hero.visible and scene.hero_hp == 100 and scene.foe_hp == 100, "ST01 must start a fresh visual preview"):
		return
	scene._apply_contract(2)
	if not _require(scene.eye_material.albedo_color == scene.NORMAL_EYE, "No contract switch during combat"):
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
	if not _require(scene.hero_hp == 100 and scene.foe_hp == 100 and scene.foe.rotation.z == 0, "New preview reset"):
		return
	print("3D_SMOKE_OK")
	quit(0)
