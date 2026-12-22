extends Camera3D
## Presentation only. Commands can interrupt a reveal without delaying the turn.
const HOME := Vector3(-4.1, 2.75, 6.85)
const AIM := Vector3(0, 0.96, 0)
var shot: Tween
var caption := Label.new()
var pops := {}
var rises := {}

func setup(ui: CanvasLayer) -> void:
	fov = 38
	current = true
	ui.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_bottom = -158
	caption.offset_top = -158
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 39)
	caption.add_theme_color_override("font_outline_color", Color("#120b19"))
	caption.add_theme_constant_override("outline_size", 10)
	for side in [-1, 1]:
		var number := Label3D.new()
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.no_depth_test = true
		number.font_size = 76
		number.pixel_size = 0.0045
		number.outline_size = 16
		number.outline_modulate = Color("#180d19")
		get_parent().add_child(number)
		pops[side] = number
	clear_view()

func _frame(eye: Vector3, target: Vector3) -> void:
	position = eye
	look_at(target)

func rest() -> void:
	if shot != null:
		shot.kill()
		shot = null
	caption.hide()
	_frame(HOME, AIM)

func clear_view() -> void:
	rest()
	for rise in rises.values():
		rise.kill()
	rises.clear()
	for number in pops.values():
		number.hide()

func reveal(boss: String) -> void:
	clear_view()
	caption.text = boss.to_upper()
	caption.modulate = Color("#ffda93")
	caption.show()
	_frame(Vector3(-1.2, 1.48, 2.95), Vector3(2, 1.26, 0))
	shot = create_tween()
	shot.tween_method(func(t: float):
		var ease := smoothstep(0.24, 1, t)
		var eye := Vector3(-1.2, 1.48, 2.95).lerp(HOME, ease)
		eye.x += 0.38 * sin(PI * t)
		_frame(eye, Vector3(2, 1.26, 0).lerp(AIM, ease))
		caption.modulate.a = 1 - smoothstep(0.45, 0.86, t)
	, 0.0, 1.0, 1.65)
	shot.tween_callback(caption.hide)

func impact(side: int, amount: int, reduced: bool) -> void:
	if amount <= 0:
		return
	rest()
	var number: Label3D = pops[side]
	number.text = "-%d" % amount
	number.modulate = Color("#ff7878" if side < 0 else "#ffe092")
	number.position = Vector3(1.95 if side > 0 else -1.02, 2.08, 0)
	number.show()
	if rises.has(side):
		rises[side].kill()
	var rise := number.create_tween()
	rises[side] = rise
	rise.tween_method(func(t: float):
		number.position.y = 2.08 + 0.55 * t
		number.modulate.a = 1 - smoothstep(0.56, 1, t)
	, 0.0, 1.0, 0.72)
	rise.tween_callback(number.hide)
	if reduced:
		return
	shot = create_tween()
	shot.tween_method(func(t: float):
		var strength := sin(PI * sqrt(t))
		var recoil := 0.045 * sin(5 * PI * t) * (1 - t)
		_frame(HOME.lerp(AIM, 0.09 * strength) + Vector3.UP * recoil,
			AIM + Vector3.RIGHT * side * 0.52 * strength)
	, 0.0, 1.0, 0.42)

func result(won: bool) -> void:
	rest()
	caption.text = "VICTORY" if won else "DEFEAT"
	caption.modulate = Color("#ffdc88" if won else "#ff737c")
	caption.modulate.a = 0
	caption.show()
	var x := -2.0 if won else 2.0
	shot = create_tween()
	shot.tween_method(func(t: float):
		var ease := smoothstep(0, 1, t)
		_frame(HOME.lerp(Vector3(-x * 1.1, 1.62, 3.6), ease),
			AIM.lerp(Vector3(x, 1.12, 0), ease))
		caption.modulate.a = smoothstep(0.2, 0.78, t)
	, 0.0, 1.0, 0.95)
