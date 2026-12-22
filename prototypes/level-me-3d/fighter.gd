extends Node3D
## The two preview rigs share local X flexion and Z twist axes.
var rig: Skeleton3D
var phase := 0.0
var settled := false
var ending: Tween

func setup(model: PackedScene, side: int) -> void:
	var body := model.instantiate() as Node3D
	add_child(body)
	rig = body.find_child("Skeleton3D") as Skeleton3D
	position.x = side * 2.0
	rotation.y = side * PI / 2

func _process(delta: float) -> void:
	if settled or not visible:
		return
	phase += delta * 2.6
	var breath := sin(phase)
	_bend("Head", 0.055 - breath * 0.02)
	_bend("Spine", -0.08 + breath * 0.025)
	_bend("RightArm", 0.16 + breath * 0.03)
	_bend("LeftArm", 0.3 - breath * 0.03)
	_bend("RightFore", 0.42)
	_bend("LeftFore", 0.6)

func _bend(bone: String, angle: float, twist := 0.0) -> void:
	rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion(Vector3.BACK, twist) * Quaternion(Vector3.RIGHT, angle))

func step_weight(t: float) -> float:
	return smoothstep(0.12, 0.43, t) - smoothstep(0.66, 1.0, t)

func swing(t: float) -> void:
	var wind := smoothstep(0.0, 0.24, t) - smoothstep(0.24, 0.46, t)
	var reach := smoothstep(0.24, 0.49, t) - smoothstep(0.56, 1.0, t)
	var turn := reach - 0.55 * wind
	_bend("RightArm", 0.16 + reach * 1.55 - wind * 0.42, turn * 0.38)
	_bend("RightFore", 0.42 + wind * 0.86 - reach * 0.35)
	_bend("LeftArm", 0.3 - turn * 0.8)
	_bend("Spine", -0.08 - reach * 0.22 + wind * 0.14, turn * 0.45)
	_bend("Head", 0.055 + turn * 0.16)
	_bend("LeftLeg", turn * 0.4)
	_bend("RightLeg", -turn * 0.4)

func strike(target, on_hit: Callable) -> void:
	settled = true
	target.settled = true
	var start := position.x
	var tween := create_tween()
	tween.tween_method(func(t: float):
		swing(t)
		position.x = lerpf(start, target.position.x - 1.05, step_weight(t))
		target.impact(maxf(0, t * 2 - 1), false)
	, 0.0, 1.0, 0.62)
	tween.parallel().tween_callback(on_hit).set_delay(0.31)
	await tween.finished
	position.x = start
	target.recover()
	recover()

func guard() -> void:
	settled = true
	for side in ["Right", "Left"]:
		_bend(side + "Arm", 0.82)
		_bend(side + "Fore", 1.72, 0.46 if side == "Right" else -0.46)

func impact(t: float, guarded: bool) -> void:
	rotation.z = -signf(position.x) * sin(PI * t) * (0.09 if guarded else 0.28)

func recover() -> void:
	if ending != null:
		ending.kill()
		ending = null
	rig.reset_bone_poses()
	rotation.x = 0
	rotation.z = 0
	settled = false

func finish(won: bool) -> void:
	settled = true
	ending = create_tween()
	ending.tween_method(func(t: float):
		if won:
			var reach := smoothstep(0.15, 1.0, t)
			_bend("RightArm", 0.16 + 2.54 * reach, 0.36 * reach)
			_bend("RightFore", 0.42 - 0.22 * reach)
			_bend("Head", 0.23 * reach)
		else:
			_bend("Spine", -0.65 * t)
			_bend("Head", -0.4 * t)
			rotation.x = PI / 2 * t * t
	, 0.0, 1.0, 0.56)

func add_buckler() -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	rig.add_child(attachment)
	attachment.bone_name = "LeftFore"
	var plate := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.245
	disk.bottom_radius = 0.27
	disk.height = 0.065
	disk.radial_segments = 12
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#99774d")
	metal.metallic = 0.7
	disk.material = metal
	plate.mesh = disk
	attachment.add_child(plate)
	plate.position = Vector3(-0.12, 0.09, -0.2)
	plate.rotation.z = PI / 2
	attachment.hide()
	return attachment

# Raise both gauntlets, then drive them down together.
func hammer(t: float) -> void:
	var lift := smoothstep(0, 0.31, t) - smoothstep(0.33, 0.52, t)
	var slam := smoothstep(0.34, 0.5, t) - smoothstep(0.61, 1, t)
	_bend("Spine", -0.08 + lift * 0.25 - slam * 0.53)
	for side in ["Left", "Right"]:
		_bend(side + "Arm", 0.2 + 2.3 * lift + 0.75 * slam)
		_bend(side + "Fore", 0.45 + lift * 0.45 - slam * 0.28)
