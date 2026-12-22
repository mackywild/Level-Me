extends Node3D
## One reusable effect rig. Movement is sampled from the battle playback tween.
var ribbons: Array[MeshInstance3D] = []
var orb := MeshInstance3D.new()
var flash := OmniLight3D.new()
var low := false
var cuts: Array[MeshInstance3D] = []
var burst := MultiMeshInstance3D.new()
var shield: MeshInstance3D
var tail: MeshInstance3D

func _ready() -> void:
	var blade := _crescent()
	for i in 2:
		var cut := _part(blade, Color("#ff5264"))
		cuts.append(cut)
	var chip := PrismMesh.new()
	chip.size = Vector3(0.035, 0.19, 0.035)
	burst.multimesh = MultiMesh.new()
	burst.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	burst.multimesh.mesh = chip
	burst.multimesh.instance_count = 20
	burst.material_override = _glow(Color.WHITE)
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
	add_child(burst)
	var disk := CylinderMesh.new()
	disk.radial_segments = 6
	disk.top_radius = 0.66
	disk.bottom_radius = 0.66
	disk.height = 0.05
	shield = _part(disk, Color("#ffd187"))
	shield.rotation.z = PI / 2
	var cone := CylinderMesh.new()
	cone.top_radius = 0.13
	cone.bottom_radius = 0.0
	cone.height = 1.45
	cone.radial_segments = 10
	tail = _part(cone, Color("#69ecff"))
	tail.rotation.z = -PI / 2
	tail.position.x = -0.73
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	orb.mesh = sphere
	orb.material_override = _glow(Color("#dbfbff"))
	add_child(orb)
	add_child(flash)
	flash.omni_range = 3.2
	for i in 4:
		var ribbon := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.95
		ring.outer_radius = 1.0
		ring.rings = 48
		ring.ring_segments = 6
		ribbon.mesh = ring
		ribbon.material_override = _glow(Color.WHITE)
		add_child(ribbon)
		ribbons.append(ribbon)
	hide()

func _part(shape: Mesh, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = _glow(tint)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

# A tapered blade in the camera-facing plane, shared by both strokes.
func _crescent() -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var u := i / 32.0
		var edge := Vector3(1.08 * (2 * u - 1), 0.43 * sin(PI * u), 0)
		strip.add_vertex(edge)
		strip.add_vertex(edge - Vector3.UP * (0.16 * sin(PI * u)))
	return strip.commit()

func _sparks(t: float, tint: Color) -> void:
	burst.visible = t > 0 and t < 1
	if not burst.visible:
		return
	var count := 8 if low else 20
	burst.multimesh.visible_instance_count = count
	burst.material_override.albedo_color = Color(tint, 1.0 - t)
	for i in count:
		var angle := TAU * i / count
		var dir := Vector3(cos(angle), sin(angle), 0.6 * sin(7.0 * angle))
		var offset := dir * (0.18 + t * (0.75 + 0.23 * (i % 4)))
		offset.y -= 0.55 * t * t
		var basis := Basis(Vector3.BACK, angle - PI / 2).scaled(Vector3.ONE * (1.0 - 0.65 * t))
		burst.multimesh.set_instance_transform(i, Transform3D(basis, offset))

func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat

func impact_time(action: String, t: float) -> float:
	if action == "guard":
		return 0.48
	if action == "magic" or (action == "heavyClaw" and t >= 0.65):
		return 0.68
	return 0.32

func reset_pose() -> void:
	hide()
	orb.position = Vector3.ZERO
	for ring in ribbons:
		ring.position = Vector3.ZERO

func sample(t: float, action: String) -> void:
	var magic := action == "magic"
	var guard := action == "guard"
	var heavy := action == "heavyClaw"
	var tint := Color("#69ecff") if magic else (Color("#ffd187") if guard else Color("#ff355e"))
	var travel := smoothstep(0.15, 0.68, t)
	position = Vector3(-1.48 if guard else 1.88, 1.18, 0)
	if magic:
		position.x = lerpf(-1.42, 1.92, travel)
		position.y += 0.44 * sin(travel * PI)
	var intensity := sin(PI * t)
	visible = intensity > 0.01
	orb.visible = magic and t < 0.72
	tail.visible = magic and t > 0.22 and t < 0.68
	shield.visible = guard
	if guard:
		shield.scale = Vector3.ONE * (0.6 + 0.6 * intensity)
		shield.material_override.albedo_color = Color(tint, intensity * 0.32)
	_sparks((t - impact_time(action, t)) / 0.32, tint)
	for i in cuts.size():
		var phase := (t - (0.14 + i * 0.36)) / 0.45
		var cut := cuts[i]
		cut.visible = not magic and not guard and (i == 0 or heavy) and phase > 0 and phase < 1
		if cut.visible:
			cut.position = Vector3(-0.18, 0.28 - phase * 0.72, 0.38)
			cut.rotation = Vector3(0, -0.54, (0.87 if i == 0 else -0.87) + 0.2 * phase)
			cut.scale = Vector3.ONE * (0.4 + phase)
			cut.material_override.albedo_color = Color("#ff8490", sin(phase * PI))
	flash.visible = not low
	flash.light_color = tint
	flash.light_energy = intensity * 3.5
	for i in ribbons.size():
		var band := ribbons[i]
		band.visible = (magic or guard) and i < (2 if low else 4)
		if not band.visible:
			continue
		var radius := 0.28 + 0.06 * i + maxf(0, t - 0.63) * 3.0
		if guard:
			radius = 0.58 + 0.12 * i + 0.1 * intensity
			band.rotation = Vector3(0, 0, PI / 2 + 0.12 * sin(i + t * TAU))
		else:
			band.rotation = Vector3(t * TAU + i, t * PI, i * 0.65)
		band.scale = Vector3.ONE * radius
		band.material_override.albedo_color = Color(tint, intensity * 0.86)

# Violet charge contracts around the fist, then breaks into crossed blades.
func enemy(t: float, attacker_x: float, guarded: bool) -> void:
	var tint := Color("#c181ff")
	var hit := smoothstep(0.34, 0.5, t)
	position = Vector3(lerpf(attacker_x - 0.36, -1.72, hit), 1.2, 0)
	_boss_hit(t, guarded, tint)
	shield.visible = guarded and t > 0.32 and t < 0.86
	for i in ribbons.size():
		var band := ribbons[i]
		band.visible = i < (1 if low else 3) and t < 0.51
		band.rotation = Vector3(t * TAU, i * 1.1, PI / 2)
		band.scale = Vector3.ONE * (0.72 - t + i * 0.06)
		band.material_override.albedo_color = Color(tint, smoothstep(0, 0.24, t))
	var arc := sin(PI * clampf((t - 0.4) / 0.37, 0, 1))
	for i in cuts.size():
		var blade := cuts[i]
		blade.visible = arc > 0.01
		blade.position = Vector3(0, -0.22, 0.32)
		blade.rotation = Vector3(0, -0.54, 0.84 if i == 0 else -0.84)
		blade.scale = Vector3.ONE * (0.3 + arc)
		blade.material_override.albedo_color = Color(tint, arc)
	flash.light_energy = 4.0 * arc

func _boss_hit(t: float, guarded: bool, tint: Color) -> void:
	visible = t > 0 and t < 0.98
	orb.visible = false
	tail.visible = false
	shield.visible = guarded and t >= 0.5 and t < 0.84
	shield.scale = Vector3.ONE
	shield.material_override.albedo_color = Color("#ffd187", 0.36)
	flash.visible = not low
	flash.light_color = tint
	flash.light_energy = 4 * sin(PI * t)
	_sparks((t - 0.5) / 0.46, Color("#ffd187") if guarded else tint)

func shockwave(t: float, attacker_x: float, guarded: bool) -> void:
	var tint := Color("#ff6522")
	_boss_hit(t, guarded, tint)
	position = Vector3(lerpf(attacker_x, -1.72, smoothstep(0.34, 0.5, t)), 1.0, 0)
	for cut in cuts:
		cut.hide()
	orb.visible = t < 0.5
	orb.position.y = 1.05 * sin(PI * t * 2)
	for i in ribbons.size():
		var ring := ribbons[i]
		var phase := (t - 0.45 - i * 0.055) / 0.4
		ring.visible = phase > 0 and phase < 1 and i < (2 if low else 4)
		if ring.visible:
			ring.position.y = -0.92 + 0.16 * i
			ring.rotation = Vector3.ZERO
			ring.scale = Vector3.ONE * (0.28 + 1.9 * phase)
			ring.material_override.albedo_color = Color(tint, 1 - phase)

func moon_blades(t: float, guarded: bool) -> void:
	var tint := Color("#65daff")
	_boss_hit(t, guarded, tint)
	position = Vector3(lerpf(1.52, -1.72, smoothstep(0.22, 0.5, t)), 1.15, 0)
	for ring in ribbons:
		ring.hide()
	for i in cuts.size():
		var blade := cuts[i]
		var side := 1 if i == 0 else -1
		blade.visible = t < 0.74
		blade.position = Vector3(0, side * (0.18 + 0.28 * sin(t * TAU)), 0.22)
		blade.rotation = Vector3(0, -0.54, side * (t * 5.0 - 1.6))
		blade.scale = Vector3.ONE * (0.28 + smoothstep(0, 0.32, t))
		blade.material_override.albedo_color = Color(tint, 1 - smoothstep(0.5, 0.74, t))
