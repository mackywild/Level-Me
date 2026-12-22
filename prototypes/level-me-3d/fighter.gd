extends Node3D
## The two preview rigs share local X flexion and Z twist axes.
var rig: Skeleton3D
var phase := 0.0
var settled := false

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
	_bend("Spine", -0.08 + breath * 0.025)
	_bend("RightArm", 0.16 + breath * 0.03)
	_bend("LeftArm", 0.3 - breath * 0.03)
	_bend("RightFore", 0.42)
	_bend("LeftFore", 0.6)

func _bend(bone: String, angle: float, twist := 0.0) -> void:
	rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion(Vector3.BACK, twist) * Quaternion(Vector3.RIGHT, angle))

func swing(t: float) -> void:
	var arc := sin(t * PI)
	_bend("RightArm", 0.16 + arc * 1.55, arc * 0.38)
	_bend("RightFore", 0.42 - arc * 0.35)
	_bend("LeftArm", 0.3 - arc * 0.8)
	_bend("Spine", -0.08 - arc * 0.22, arc * 0.45)
	_bend("LeftLeg", arc * 0.4)
	_bend("RightLeg", -arc * 0.4)

func strike(target, guarded: bool) -> void:
	settled = true
	var start := position.x
	var tween := create_tween()
	tween.tween_method(swing, 0.0, 1.0, 0.52)
	tween.parallel().tween_property(self, "position:x", target.position.x + signf(start) * 1.05, 0.26).set_trans(Tween.TRANS_SINE)
	target.settled = true
	tween.parallel().tween_method(target.impact.bind(guarded), 0.0, 1.0, 0.26).set_delay(0.26)
	tween.parallel().tween_property(self, "position:x", start, 0.26).set_delay(0.26)
	await tween.finished
	target.recover()
	recover()

func guard() -> void:
	settled = true
	for side in ["Right", "Left"]:
		_bend(side + "Arm", 0.82)
		_bend(side + "Fore", 1.72, 0.46 if side == "Right" else -0.46)

func impact(t: float, guarded: bool) -> void:
	rotation.x = sin(PI * t) * (0.09 if guarded else 0.34)

func recover() -> void:
	rig.reset_bone_poses()
	rotation.x = 0
	settled = false

func finish(won: bool) -> void:
	settled = true
	if won:
		_bend("RightArm", 2.7)
		_bend("RightFore", 0.2)
		_bend("Head", 0.23)
	else:
		_bend("Spine", -0.65)
		_bend("Head", -0.4)
		rotation.x = PI / 2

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
