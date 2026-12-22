extends Node3D
## Standalone preview or host-driven main encounters. No direct save I/O.
signal command_requested(input: Dictionary)
var bridge: Object
var remote: Dictionary = {}
var timeout := Timer.new()
var pending_action := ""
var playback: Tween
var equipment := CheckButton.new()
var buckler: BoneAttachment3D
var effects := OptionButton.new()
var effect_button: Button
const Fighter = preload("res://fighter.gd")
var hero := Fighter.new()
const ENCOUNTERS := ["p01_main", "p02_main", "p03_main"]
const MODELS := [preload("res://trial.glb"), preload("res://baldo.glb"), preload("res://gilbert.glb")]
const NAMES := ["Trial", "Baldo", "Gilbert"]
var foe := Fighter.new()
var opponent := 0
var camera := preload("res://battle_camera.gd").new()
var status: Label
var attack_button: Button
var guard_button: Button
var reset_button: Button
var hero_hp: int = 100
var foe_hp: int = 100
var busy: bool = false
var active: bool = false
var quality: CheckButton
var fps := preload("res://frame_meter.gd").new()
var fx := preload("res://battle_fx.gd").new()
var skills := {}
var controls := VBoxContainer.new()
var measure: Button
var measuring := false
var title := Label.new()
var env := Environment.new()
var stages: Array[Node3D] = [null, null, null]
var stage_select: OptionButton
var start_button: Button
var back_button: Button
var contract_select: OptionButton
var contract_parts: Array[StandardMaterial3D] = []
var eye_material: StandardMaterial3D
const PREVIEW_COLORS = [Color("#c33045"), Color("#36aaff"), Color("#a855f7")]
const NORMAL_EYE = Color("#594438")

func _ready() -> void:
	var world := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#241c33")
	env.fog_enabled = true
	env.fog_light_color = Color("#251e34")
	env.fog_density = 0.019
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 0.9
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8795b6")
	env.ambient_light_energy = 0.35
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -25, 0)
	light.light_energy = 0.96
	light.light_color = Color("#ffe3ca")
	light.directional_shadow_max_distance = 22
	light.shadow_enabled = true
	add_child(light)
	add_child(camera)
	var stage := preload("res://st01.glb").instantiate()
	stage.name = "ST01"
	add_child(stage)
	stages[0] = stage
	add_child(hero)
	add_child(foe)
	hero.setup(preload("res://hero.glb"), -1)
	foe.setup(MODELS[0], 1)
	var rim := OmniLight3D.new()
	rim.position = Vector3(1, 2.7, -2)
	rim.light_color = Color("#77bbff")
	rim.omni_range = 7
	rim.light_energy = 1.85
	add_child(rim)
	var ember := OmniLight3D.new()
	ember.position = Vector3(-2.4, 1.8, 1.1)
	ember.light_color = Color("#ff4b38")
	ember.omni_range = 4.0
	ember.light_energy = 0.76
	add_child(ember)
	add_child(fx)
	_build_contract_parts()
	buckler = hero.add_buckler()
	timeout.one_shot = true
	timeout.timeout.connect(detach_battle)
	add_child(timeout)
	var ui := CanvasLayer.new()
	add_child(ui)
	camera.setup(ui)
	var footer := CenterContainer.new()
	ui.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer.offset_bottom = -20
	footer.offset_top = -20
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(controls)
	var margin := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#100f1ed9")
	plate.border_color = Color("#d6ab76")
	plate.border_width_left = 3
	plate.set_content_margin_all(12)
	margin.add_theme_stylebox_override("panel", plate)
	ui.add_child(margin)
	margin.position = Vector2(24, 24)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(400, 0)
	margin.add_child(panel)
	title.text = "ST01   /   BLOOD CONTRACT"
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color("#ffd792")
	panel.add_child(title)
	stage_select = OptionButton.new()
	stage_select.add_item("ST01 | Blood Contract", 1)
	stage_select.add_item("ST02 | Crimson Eyes", 2)
	stage_select.add_item("ST03 | Night Predator", 3)
	stage_select.item_selected.connect(_show_stage)
	stage_select.select(0)
	panel.add_child(stage_select)
	contract_select = OptionButton.new()
	contract_select.add_item("Normal", 0)
	contract_select.add_item("Red (test)", 1)
	contract_select.add_item("Blue (test)", 2)
	contract_select.add_item("Violet (test)", 3)
	contract_select.select(0)
	contract_select.item_selected.connect(_apply_contract)
	panel.add_child(contract_select)
	quality = CheckButton.new()
	quality.text = "Low power"
	quality.toggled.connect(func(enabled: bool):
		light.shadow_enabled = not enabled
		rim.visible = not enabled
		ember.visible = not enabled
		fx.low = enabled
		fps.restart(enabled)
		get_viewport().scaling_3d_scale = 0.75 if enabled else 1.0
	)
	var settings := HBoxContainer.new()
	panel.add_child(settings)
	settings.add_child(quality)
	equipment.text = "Bronze buckler (preview)"
	equipment.toggled.connect(func(enabled: bool): buckler.visible = enabled)
	panel.add_child(equipment)
	fps.modulate = Color("#abd4f1")
	panel.add_child(fps)
	measure = _button(settings, "30s FX test  /  No cost", _measure)
	measure.custom_minimum_size.y = 44
	start_button = _button(panel, "Start preview", _start_stage)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 20)
	panel.add_child(status)
	var buttons := HBoxContainer.new()
	controls.add_child(buttons)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	attack_button = _button(buttons, "Attack", _attack)
	guard_button = _button(buttons, "Guard", _guard)
	skills.heavyClaw = _button(buttons, "Twin Claw", _skill.bind("heavyClaw"))
	skills.magic = _button(buttons, "Arc Bolt", _skill.bind("magic"))
	reset_button = _button(buttons, "Reset", _reset)
	back_button = _button(buttons, "Stage select", _back_to_stages)
	var previews := HBoxContainer.new()
	controls.add_child(previews)
	previews.alignment = BoxContainer.ALIGNMENT_CENTER
	for label in ["Time stop", "Rewind", "Acceleration"]:
		effects.add_item(label)
	previews.add_child(effects)
	effect_button = _button(previews, "Preview FX", _preview_time)
	_refresh("Select stage - visual preview only")

	if Engine.has_singleton("LevelBattle"):
		var exit_panel := VBoxContainer.new()
		ui.add_child(exit_panel)
		exit_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		exit_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		exit_panel.offset_right = -24
		exit_panel.offset_top = 24
		_connect_android(Engine.get_singleton("LevelBattle"), exit_panel)
	elif OS.has_feature("android"):
		# Never present the standalone demo in place of a real battle.
		get_tree().quit()

func _connect_android(plugin: Object, panel: Container) -> void:
	bridge = plugin
	_button(panel, "Back to LEVEL ME", func(): bridge.leave(true))
	command_requested.connect(func(input: Dictionary):
		bridge.submitTurn(JSON.stringify(input))
	)
	if not attach_battle(_decode_android(bridge.pollSnapshot())):
		bridge.leave(false)

func _decode_android(text: String) -> Dictionary:
	if text.is_empty() or text == "error":
		return {}
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return {}
	for key in ["generation", "battle", "turn", "request", "hp", "enemyHp"]:
		if typeof(data.get(key)) != TYPE_STRING or not data[key].is_valid_int():
			return {}
		var number: int = data[key].to_int()
		if str(number) != data[key]:
			return {}
		data[key] = number
	return data

func _process(delta: float) -> void:
	if bridge != null and not pending_action.is_empty():
		var response: String = bridge.pollSnapshot()
		if not response.is_empty() and not receive_result(_decode_android(response)):
			bridge.leave(false)

func _build_contract_parts() -> void:
	var mesh := hero.rig.get_child(0) as MeshInstance3D
	var parts := {}
	for i in mesh.mesh.get_surface_count():
		var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		var key := material.resource_name
		if key in ["HairLight", "Seal", "Claw", "Eye"]:
			parts[key] = material.duplicate()
			mesh.set_surface_override_material(i, parts[key])
	eye_material = parts.Eye
	contract_parts.assign([parts.HairLight, parts.Seal, parts.Claw])
	_apply_contract(0)

func _apply_contract(index: int) -> void:
	if active or busy or index < 0 or index > PREVIEW_COLORS.size():
		return
	var normal := index == 0
	var color: Color = NORMAL_EYE if normal else PREVIEW_COLORS[index - 1]
	eye_material.albedo_color = color
	eye_material.emission_enabled = not normal
	eye_material.emission = color
	for i in range(contract_parts.size()):
		var material := contract_parts[i]
		material.albedo_color = (Color("#c33045") if i == 2 else Color("#24232d")) if normal else color
		material.emission_enabled = not normal
		material.emission = color

func _button(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#191425ee") if state == "normal" else Color("#62243e")
		style.border_width_bottom = 3
		style.border_color = Color("#e9bd89")
		if state == "disabled":
			style.bg_color = Color("#1b1720cc")
			style.border_color = Color("#514354")
		if state == "focus":
			style.draw_center = false
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, style)
	button.custom_minimum_size = Vector2(120, 58)
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _refresh(message: String) -> void:
	if remote.get("ended", false):
		status.text = message
	else:
		status.text = "HP %d   |   Enemy HP %d\n%s" % [hero_hp, foe_hp, message]
	hero.visible = active
	foe.visible = active
	fps.visible = active
	measure.visible = active
	measure.disabled = busy or hero_hp <= 0 or foe_hp <= 0
	quality.disabled = busy
	controls.visible = active and not remote.get("ended", false)
	equipment.visible = not active
	effects.visible = active and remote.is_empty()
	effect_button.visible = effects.visible
	effects.disabled = busy or hero_hp <= 0 or foe_hp <= 0
	effect_button.disabled = effects.disabled
	stage_select.visible = not active
	contract_select.visible = not active
	contract_select.disabled = active or busy
	start_button.visible = not active
	attack_button.visible = active
	guard_button.visible = active
	reset_button.visible = active and remote.is_empty()
	back_button.visible = active and remote.is_empty()
	attack_button.disabled = not active or busy or hero_hp <= 0 or foe_hp <= 0
	guard_button.disabled = attack_button.disabled
	for key in skills:
		var label := "Twin Claw" if key == "heavyClaw" else "Arc Bolt"
		var price: String = remote.get(key, "")
		skills[key].text = label if remote.is_empty() else label + "  " + price
		skills[key].disabled = attack_button.disabled or (not remote.is_empty() and price in ["", "Locked"])
	reset_button.disabled = not active or busy
	back_button.disabled = not active or busy
	start_button.disabled = active or busy

func _show_stage(index: int) -> void:
	if active or busy or index < 0 or index >= stage_select.item_count:
		return
	if stages[index] == null:
		var arena := preload("res://battlefield.gd").new()
		arena.name = "ST%02d" % (index + 1)
		arena.build(index == 2)
		add_child(arena)
		stages[index] = arena
	for stage in stages:
		if stage != null:
			stage.visible = stage == stages[index]
	if opponent != index:
		foe.free()
		foe = Fighter.new()
		foe.hide()
		add_child(foe)
		foe.setup(MODELS[index], 1)
		opponent = index
	title.text = stage_select.get_item_text(index).to_upper() + "  /  " + NAMES[index]
	env.background_color = [Color("#241c33"), Color("#210e16"), Color("#101933")][index]
	env.fog_light_color = Color("#251e34") if index == 0 else env.background_color

func _start_stage() -> void:
	if active or busy or stage_select.selected < 0:
		return
	_show_stage(stage_select.selected)
	_apply_contract(contract_select.selected)
	active = true
	_reset()

func _back_to_stages() -> void:
	if not active or busy or not remote.is_empty():
		return
	active = false
	camera.clear_view()
	_refresh("Select stage - visual preview only")

func _attack() -> void:
	if not active or busy or hero_hp <= 0 or foe_hp <= 0:
		return
	if not remote.is_empty():
		_send_command("claw")
		return
	camera.rest()
	busy = true
	_refresh("Attack animation")
	await hero.strike(foe, camera.impact.bind(1, mini(25, foe_hp), quality.button_pressed))
	foe_hp = maxi(0, foe_hp - 25)
	if foe_hp == 0:
		_finish_battle(true)
	else:
		await _counter(false)
	busy = false
	_refresh("Preview victory" if foe_hp == 0 else ("Preview defeat" if hero_hp == 0 else "Attack complete"))

func _guard() -> void:
	if not active or busy or hero_hp <= 0 or foe_hp <= 0:
		return
	if not remote.is_empty():
		_send_command("guard")
		return
	camera.rest()
	busy = true
	_refresh("Guard animation")
	hero.guard()
	await _counter(true)
	busy = false
	_refresh("Preview defeat" if hero_hp == 0 else "Guard complete")

func _counter(guarded: bool) -> void:
	playback = create_tween()
	_queue_counter(guarded, mini(hero_hp, 4 if guarded else 12))
	await playback.finished
	playback = null
	_restore_pose()
	hero_hp = maxi(0, hero_hp - (4 if guarded else 12))
	if hero_hp == 0:
		_finish_battle(false)

func _finish_battle(won: bool) -> void:
	hero.finish(won)
	foe.finish(not won)
	camera.result(won)

func _reset() -> void:
	if not active or busy or not remote.is_empty():
		return
	fps.restart(quality.button_pressed)
	hero_hp = 100
	foe_hp = 100
	hero.recover()
	foe.recover()
	camera.reveal(NAMES[opponent])
	_refresh("Training  /  No save")

# Host entry points. Never run preview damage, reset or rewards while attached.
func attach_battle(snapshot: Dictionary) -> bool:
	if active or busy or not _valid_snapshot(snapshot) or snapshot.ended or snapshot.request != 0:
		return false
	var index := ENCOUNTERS.find(snapshot.encounter)
	stage_select.select(index)
	_show_stage(index)
	remote = snapshot.duplicate()
	fps.restart(quality.button_pressed)
	buckler.hide()
	_apply_contract(0)
	active = true
	hero.recover()
	foe.recover()
	hero_hp = remote.hp
	foe_hp = remote.enemyHp
	if remote.turn == 1:
		camera.reveal(NAMES[opponent])
	_refresh("ST%02d | Turn %d" % [opponent + 1, remote.turn])
	return true

func _valid_snapshot(data: Dictionary) -> bool:
	if typeof(data.get("encounter")) != TYPE_STRING or not data.encounter in ENCOUNTERS:
		return false
	if typeof(data.get("session")) != TYPE_STRING or data.session.is_empty() or typeof(data.get("ended")) != TYPE_BOOL:
		return false
	for key in ["generation", "battle", "turn", "request", "hp", "enemyHp"]:
		if typeof(data.get(key)) != TYPE_INT or data[key] < 0:
			return false
	for key in skills:
		if data.has(key) and typeof(data[key]) != TYPE_STRING:
			return false
	if data.ended:
		return data.turn == 0 and data.enemyHp == 0 and typeof(data.get("won")) == TYPE_BOOL
	return data.turn > 0 and data.hp > 0 and data.enemyHp > 0

func _send_command(action: String) -> void:
	pending_action = action
	camera.rest()
	busy = true
	_refresh("Awaiting battle result")
	timeout.start(10.0)
	command_requested.emit({
		"session": remote.session, "generation": remote.generation,
		"battle": remote.battle, "turn": remote.turn,
		"request": remote.request + 1, "command": action
	})

func receive_result(snapshot: Dictionary) -> bool:
	if remote.is_empty() or pending_action.is_empty() or not _valid_snapshot(snapshot):
		return false
	for key in ["session", "generation", "battle", "encounter"]:
		if snapshot[key] != remote[key]:
			return false
	if snapshot.request != remote.request + 1 or (not snapshot.ended and snapshot.turn != remote.turn + 1):
		return false
	var received := maxi(0, hero_hp - snapshot.hp)
	# A loss clears the battle. Its zero enemyHp is a sentinel, not a hit.
	var dealt := 0
	if pending_action != "guard" and (not snapshot.ended or snapshot.won):
		dealt = maxi(0, foe_hp - snapshot.enemyHp)
	timeout.stop()
	remote = snapshot.duplicate()
	hero_hp = remote.hp
	foe_hp = remote.enemyHp
	var action := pending_action
	pending_action = ""
	_refresh("Final turn" if remote.ended else "ST%02d | Turn %d" % [opponent + 1, remote.turn])
	# Commit the authoritative numbers before visual playback. Detaching cancels only the pose.
	_play(action, dealt, received)
	return true

# Use the same visual path without dispatching game commands or consuming resources.
func _measure() -> void:
	if not active or busy or measure.disabled:
		return
	measuring = true
	camera.rest()
	busy = true
	fps.restart(quality.button_pressed)
	_refresh("FX test  /  No resources used")
	_play("magic")

func _skill(action: String) -> void:
	if not active or skills[action].disabled:
		return
	if not remote.is_empty():
		_send_command(action)
		return
	camera.rest()
	busy = true
	_refresh("Skill preview | HP unchanged")
	_play(action)

func _play(action: String, dealt := 0, received := 0) -> void:
	hero.settled = true
	playback = create_tween()
	var duration := 0.9 if action in ["magic", "heavyClaw"] else 0.55
	if action == "guard":
		hero.guard()
	playback.tween_method(fx.sample.bind(action), 0.0, 1.0, duration)
	playback.parallel().tween_method(func(t: float):
		if action == "guard":
			return
		if dealt > 0 or remote.is_empty() or measuring:
			var hit_time := fx.impact_time(action, t)
			foe.impact(clampf((t - hit_time) / 0.30, 0, 1), false)
		var double := action == "heavyClaw"
		if action != "magic":
			var advance := smoothstep(0.06, fx.impact_time(action, 0), t)
			var retreat := smoothstep(0.72 if double else 0.56, 1.0, t)
			hero.position.x = -2.0 + (advance - retreat) * 2.95
		# Each swing peaks halfway through its pose, at the effect's impact.
		var start := 0.5 if double and t >= 0.5 else 0.0
		var end := 0.5 if double and t < 0.5 else 1.0
		var peak := 0.22 if action == "magic" else fx.impact_time(action, end)
		hero.swing(remap(t, start, peak, 0, 0.5) if t < peak else remap(t, peak, end, 0.5, 1))
	, 0.0, 1.0, duration)
	if dealt > 0:
		var delay := duration * fx.impact_time(action, 1.0)
		playback.parallel().tween_callback(camera.impact.bind(1, dealt, quality.button_pressed)).set_delay(delay)
	if received > 0:
		_queue_counter(action == "guard", received)
	playback.tween_callback(_finish_playback.bind(action))

func _queue_counter(guarded: bool, amount: int) -> void:
	playback.tween_method(_enemy_attack.bind(guarded), 0.0, 1.0, 0.82)
	playback.parallel().tween_callback(camera.impact.bind(-1, amount, quality.button_pressed)).set_delay(0.41)

func _enemy_attack(t: float, guarded: bool) -> void:
	hero.position.x = -2.0
	foe.settled = true
	if opponent == 2:
		foe.swing(minf(1, t * 1.6))
		fx.moon_blades(t, guarded)
	else:
		foe.position.x = 2.0 - 2.95 * foe.step_weight(t)
		foe.swing(t)
		if opponent == 1:
			foe.hammer(t)
			fx.shockwave(t, foe.position.x, guarded)
		else:
			fx.enemy(t, foe.position.x, guarded)
	hero.impact(clampf((t - 0.5) / 0.42, 0, 1), guarded)

func _restore_pose() -> void:
	fx.reset_pose()
	foe.position.x = 2.0
	foe.recover()
	hero.position.x = -2.0
	hero.recover()

func _finish_playback(action: String) -> void:
	_restore_pose()
	playback = null
	if measuring:
		if not fps.completed():
			_play("heavyClaw" if action == "magic" else "magic")
			return
		measuring = false
	busy = false
	if remote.is_empty():
		_refresh("Preview complete")
		return
	if remote.ended:
		_finish_battle(remote.won)
		_refresh("Victory" if remote.won else "Defeat")
	else:
		_refresh("ST%02d | Turn %d" % [opponent + 1, remote.turn])

func detach_battle() -> void:
	if bridge != null:
		bridge.leave(false)
		return
	if remote.is_empty():
		return
	timeout.stop()
	pending_action = ""
	if playback != null:
		playback.kill()
		measuring = false
		playback = null
	_restore_pose()
	remote.clear()
	hero_hp = 100
	foe_hp = 100
	buckler.visible = equipment.button_pressed
	busy = false
	active = false
	camera.clear_view()
	_refresh("Disconnected | Select stage for local preview")

func _preview_time() -> void:
	if not active or busy or not remote.is_empty() or hero_hp <= 0 or foe_hp <= 0:
		return
	camera.rest()
	busy = true
	var mode := effects.selected
	_refresh(effects.get_item_text(mode) + " | FX only")
	var pulse := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.93
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = [Color("#65daff"), Color("#da96ff"), Color("#ffc767")][mode]
	ring.material = material
	pulse.mesh = ring
	add_child(pulse)
	pulse.position = Vector3(foe.position.x if mode == 0 else hero.position.x, 0.08, 0)
	var target := foe if mode == 0 else hero
	target.settled = true
	var tween := create_tween()
	var duration := 0.38 if mode == 2 else 1.2
	tween.tween_method(func(t: float):
		var progress := 1.0 - t if mode == 1 else t
		pulse.scale = Vector3.ONE * (0.3 + progress * 1.7)
		pulse.position.y = 0.08 + sin(t * PI) * 1.5
		if mode != 0:
			hero.position.x = -2.0 + sin(t * PI) * 1.4
			hero.swing(progress)
	, 0.0, 1.0, duration)
	await tween.finished
	pulse.queue_free()
	hero.position.x = -2.0
	target.recover()
	busy = false
	_refresh("FX complete | HP unchanged")
