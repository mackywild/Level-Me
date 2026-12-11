extends Node3D
## Non-production visual blockout. Local preview values only; no save I/O.
var hero: Node3D
var foe: Node3D
var status: Label
var attack_button: Button
var guard_button: Button
var reset_button: Button
var hero_hp: int = 100
var foe_hp: int = 100
var busy: bool = false
var active: bool = false
var stage_select: OptionButton
var start_button: Button
var back_button: Button

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0b0c11")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8795b6")
	env.ambient_light_energy = 0.35
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -25, 0)
	light.light_energy = 0.85
	light.shadow_enabled = true
	add_child(light)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(-5.4, 3.6, 7.6)
	camera.look_at(Vector3(0, 0.8, 0))
	camera.current = true
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 5.5
	floor_mesh.bottom_radius = 5.5
	floor_mesh.height = 0.3
	_mesh(self, floor_mesh, Vector3(0, -0.2, 0), Color("#303443"))
	for i in range(12):
		var angle: float = TAU * float(i) / 12.0
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.38, 1.8, 0.38)
		_mesh(self, pillar, Vector3(cos(angle) * 5, 0.85, sin(angle) * 5), Color("#54596d"))
	hero = _fighter(Vector3(-2, 0, 0), Color("#24232d"), Color("#c33045"))
	foe = _fighter(Vector3(2, 0, 0), Color("#4b5a70"), Color("#70c1e8"))
	foe.rotation.y = PI
	var ui := CanvasLayer.new()
	add_child(ui)
	var margin := MarginContainer.new()
	ui.add_child(margin)
	margin.position = Vector2(24, 24)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(400, 0)
	margin.add_child(panel)
	var title := Label.new()
	title.text = "LEVEL ME | 3D prototype"
	title.add_theme_font_size_override("font_size", 28)
	panel.add_child(title)
	stage_select = OptionButton.new()
	stage_select.add_item("ST01 | Blood Contract (preview)", 1)
	stage_select.add_item("ST02 | Locked - asset pending", 2)
	stage_select.add_item("ST03 | Locked - asset pending", 3)
	stage_select.set_item_disabled(1, true)
	stage_select.set_item_disabled(2, true)
	stage_select.select(0)
	panel.add_child(stage_select)
	start_button = _button(panel, "Start preview", _start_stage)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 20)
	panel.add_child(status)
	var buttons := HBoxContainer.new()
	panel.add_child(buttons)
	attack_button = _button(buttons, "Attack", _attack)
	guard_button = _button(buttons, "Guard", _guard)
	reset_button = _button(buttons, "Reset", _reset)
	back_button = _button(buttons, "Stage select", _back_to_stages)
	_refresh("Select ST01 - visual preview only")

func _mesh(parent: Node3D, shape: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.65
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance

func _fighter(at: Vector3, armor: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	var torso := BoxMesh.new()
	torso.size = Vector3(0.64, 0.8, 0.36)
	_mesh(root, torso, Vector3(0, 1.15, 0), armor)
	var head := SphereMesh.new()
	head.radius = 0.23
	head.height = 0.46
	_mesh(root, head, Vector3(0, 1.85, 0), Color("#b6adb1"))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.23, 0.7, 0.23)
	_mesh(root, arm, Vector3(-0.48, 1.1, 0), armor)
	_mesh(root, arm, Vector3(0.48, 1.1, 0), accent)
	var leg := BoxMesh.new()
	leg.size = Vector3(0.26, 0.65, 0.3)
	_mesh(root, leg, Vector3(-0.18, 0.35, 0), armor)
	_mesh(root, leg, Vector3(0.18, 0.35, 0), armor)
	return root

func _button(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(120, 58)
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _refresh(message: String) -> void:
	status.text = "HP %d   |   Enemy HP %d\n%s" % [hero_hp, foe_hp, message]
	hero.visible = active
	foe.visible = active
	stage_select.visible = not active
	start_button.visible = not active
	attack_button.visible = active
	guard_button.visible = active
	reset_button.visible = active
	back_button.visible = active
	attack_button.disabled = not active or busy or hero_hp <= 0 or foe_hp <= 0
	guard_button.disabled = attack_button.disabled
	reset_button.disabled = not active or busy
	back_button.disabled = not active or busy
	start_button.disabled = active or busy

func _start_stage() -> void:
	if active or busy or stage_select.get_selected_id() != 1:
		return
	active = true
	_reset()

func _back_to_stages() -> void:
	if not active or busy:
		return
	active = false
	_refresh("Select ST01 - visual preview only")

func _attack() -> void:
	if not active or busy or hero_hp <= 0 or foe_hp <= 0:
		return
	busy = true
	_refresh("Attack animation")
	var tween := create_tween()
	tween.tween_property(hero, "position:x", -0.3, 0.22)
	tween.tween_property(hero, "position:x", -2.0, 0.22)
	await tween.finished
	foe_hp = maxi(0, foe_hp - 25)
	if foe_hp == 0:
		foe.rotation.z = -PI / 2
	else:
		await _counter(12)
	busy = false
	_refresh("Preview victory" if foe_hp == 0 else ("Preview defeat" if hero_hp == 0 else "Attack complete"))

func _guard() -> void:
	if not active or busy or hero_hp <= 0 or foe_hp <= 0:
		return
	busy = true
	_refresh("Guard animation")
	await _counter(4)
	busy = false
	_refresh("Preview defeat" if hero_hp == 0 else "Guard complete")

func _counter(damage: int) -> void:
	var tween := create_tween()
	tween.tween_property(foe, "position:x", 0.3, 0.22)
	tween.tween_property(foe, "position:x", 2.0, 0.22)
	await tween.finished
	hero_hp = maxi(0, hero_hp - damage)
	if hero_hp == 0:
		hero.rotation.z = PI / 2

func _reset() -> void:
	if not active or busy:
		return
	hero_hp = 100
	foe_hp = 100
	hero.rotation.z = 0
	foe.rotation.z = 0
	_refresh("Visual blockout")
