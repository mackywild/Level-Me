extends SceneTree
## Bake camera-aligned procedural stages into one mesh per level.
# The headless renderer discards MultiMesh instance transforms. Retain the
# procedural transforms before the runtime submits them to the rendering server.
class BakeStage extends "res://battlefield.gd":
	var transforms := {}
	func _box(at: Vector3, size: Vector3, color: String, yaw := 0.0, lit := false) -> void:
		super._box(at, size, color, yaw, lit)
		transforms = batches.duplicate()

func _initialize() -> void:
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	for index in [2, 3]:
		var stage := BakeStage.new()
		stage.build(index == 3)
		var mesh := ArrayMesh.new()
		var groups := stage.transforms.values()
		for part in stage.get_children():
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			if part is MultiMeshInstance3D:
				var group = part.multimesh
				for placement in groups.pop_front():
					surface.append_from(group.mesh, 0, stage.transform * placement)
			else:
				surface.append_from(part.mesh, 0, stage.transform * part.transform)
			surface.generate_normals()
			var mat = part.material_override.duplicate()
			if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				mat.emission_enabled = true
				mat.emission = mat.albedo_color
			mat.resource_name = "Stage%d_%d" % [index, mesh.get_surface_count()]
			surface.set_material(mat)
			surface.commit(mesh)
		var model := MeshInstance3D.new()
		model.name = "Stage%d" % index
		model.mesh = mesh
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var path := output.path_join("st0%d.glb" % index)
		if doc.append_from_scene(model, state) != OK or doc.write_to_filesystem(state, path) != OK:
			quit(1)
			return
		print(path, " surfaces ", mesh.get_surface_count())
		model.free()
		stage.free()
	quit()
