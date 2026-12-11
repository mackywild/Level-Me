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
	if not _require(not scene.active and not scene.hero.visible and scene.stage_select.is_item_disabled(1) and scene.stage_select.is_item_disabled(2), "Initial stage selection / locked assets"):
		return
	scene.stage_select.select(1)
	scene._start_stage()
	if not _require(not scene.active, "Unmade ST02 must not start"):
		return
	scene.stage_select.select(0)
	scene._start_stage()
	if not _require(scene.active and scene.hero.visible and scene.hero_hp == 100 and scene.foe_hp == 100, "ST01 must start a fresh visual preview"):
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
