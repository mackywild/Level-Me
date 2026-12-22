extends Node3D
## Static scenery in camera-aligned coordinates. Batch repeated masonry by finish.
var batches := {}

func build(rooftop: bool) -> void:
	rotation.y = -0.54
	var floor_disk := CylinderMesh.new()
	floor_disk.top_radius = 5.5
	floor_disk.bottom_radius = 5.6
	floor_disk.height = 0.45
	_place(floor_disk, Vector3(0, -0.225, 0), "313750" if rooftop else "473532")
	var trim := "81cff7" if rooftop else "ff752e"
	for radius in [1.1, 3.65, 5.25]:
		var ring := TorusMesh.new()
		ring.inner_radius = radius - 0.025
		ring.outer_radius = radius + 0.025
		ring.ring_segments = 6
		_place(ring, Vector3.ZERO, trim, true)
	for i in 48:
		var angle := TAU * i / 48
		_box(Vector3(0, 0.008, 3.95).rotated(Vector3.UP, angle),
			Vector3(0.12, 0.02, 0.48 if i % 4 == 0 else 0.18), "b58858", angle)
	if rooftop:
		_skyline()
	else:
		_pit()
	for key in batches:
		var group := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = BoxMesh.new()
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, batches[key][i])
		group.multimesh = batch
		group.material_override = _paint(key.substr(0, 6), key.ends_with("+"))
		add_child(group)
	batches.clear()

func _pit() -> void:
	_box(Vector3(0, 3, -7), Vector3(24, 10, 1), "271a22")
	for i in range(-6, 7):
		var x := i * 1.65
		_box(Vector3(x, 2, -5.8), Vector3(0.38, 7, 0.54), "35252a")
		for j in 5:
			_box(Vector3(x + j * 0.33, 2, -5.7), Vector3(0.06, 6, 0.09), "15111c")
		if i % 2 == 0:
			_box(Vector3(x, 2.45, -5.46), Vector3(0.62, 1.6, 0.24), "18131d")
			for j in 5:
				_box(Vector3(x, 1.95 + j * 0.25, -5.32), Vector3(0.42, 0.12, 0.06), "ff6326", 0, true)
	for i in 4:
		_box(Vector3(0, 0.45 + i * 1.24, -5.53), Vector3(22, 0.14, 0.18), "764034")
	for i in range(-4, 5):
		var x := i * 1.85
		_box(Vector3(x, 0.48, -4.65), Vector3(0.15, 1.45, 0.15), "15111c")
	for y in [0.32, 0.7, 1.08]:
		_box(Vector3(0, y, -4.65), Vector3(17, 0.047, 0.05), "b42322")
	# A crimson eye above the cage.
	for side in [-1, 1]:
		for i in 24:
			var u := i / 23.0
			_box(Vector3(2.6 * u - 1.3, 2.68 + side * 0.48 * sin(PI * u), -5.1),
				Vector3(0.14, 0.075, 0.08), "ff273c", 0, true)

func _skyline() -> void:
	var moon := SphereMesh.new()
	moon.radius = 1.55
	moon.height = 3.1
	_place(moon, Vector3(1.25, 2.7, -17), "bdefff", true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for i in range(-13, 14):
		var x := i * 1.05
		var top := rng.randf_range(0.2, 4.9) if abs(i) > 2 else 0.35
		var z := rng.randf_range(-14, -9)
		_box(Vector3(x, top - 4, z), Vector3(1, 8, 1), "151b34")
		_box(Vector3(x, top + 0.35, z), Vector3(0.048, 0.9, 0.05), "151b34")
		for row in 14:
			for col in 3:
				if rng.randf() < 0.37:
					_box(Vector3(x + (col - 1) * 0.29, top - 0.32 * (row + 1), z + 0.51),
						Vector3(0.14, 0.12, 0.03), "629dc9" if i % 3 else "ffb667", 0, true)
	for i in range(-8, 9):
		_box(Vector3(i, 0.28, -4.9), Vector3(0.16, 1.2, 0.16), "202338")
	_box(Vector3(0, 0.88, -4.9), Vector3(17, 0.09, 0.16), "657490")
	_box(Vector3(0, 0.79, -4.82), Vector3(17, 0.025, 0.02), "81cff7", 0, true)

func _box(at: Vector3, size: Vector3, color: String, yaw := 0.0, lit := false) -> void:
	var key := color + ("+" if lit else "")
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at))

func _paint(color: String, lit: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	if lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _place(mesh: Mesh, at: Vector3, color: String, lit := false) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = _paint(color, lit)
	add_child(part)
