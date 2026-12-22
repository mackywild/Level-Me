extends SceneTree
## Run against a graphical display. Headless timing cannot measure rendering.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	var scene: Node = load("res://arena.tscn").instantiate() as Node
	root.add_child(scene)
	scene._start_stage()
	for reduced in [false, true]:
		scene.quality.button_pressed = reduced
		for i in 6:
			await process_frame
		scene._measure()
		while scene.measuring:
			await process_frame
		if not scene.fps.completed() or scene.hero_hp != 100 or scene.foe_hp != 100:
			quit(1)
			return
	quit()
