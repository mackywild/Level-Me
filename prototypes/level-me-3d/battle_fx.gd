extends Node3D
## One reusable effect rig. Movement is sampled from the battle playback tween.
var ribbons: Array[MeshInstance3D] = []
var orb := MeshInstance3D.new()
var flash := OmniLight3D.new()
var low := false

func _ready() -> void:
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

func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat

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
	flash.visible = not low
	flash.light_color = tint
	flash.light_energy = intensity * 3.5
	for i in ribbons.size():
		var band := ribbons[i]
		band.visible = i < (2 if low else 4)
		var radius := 0.28 + 0.06 * i + maxf(0, t - 0.63) * 3.0
		if guard:
			radius = 0.58 + 0.12 * i + 0.1 * intensity
			band.rotation = Vector3(0, 0, PI / 2 + 0.12 * sin(i + t * TAU))
		elif magic:
			band.rotation = Vector3(t * TAU + i, t * PI, i * 0.65)
		else:
			radius = 0.68 + 0.1 * i
			band.rotation = Vector3(0.28, i * 0.12, (t - 0.5) * 2.2 + (1.25 if heavy and i > 1 else -0.65))
		band.scale = Vector3.ONE * radius
		band.material_override.albedo_color = Color(tint, intensity * 0.86)
