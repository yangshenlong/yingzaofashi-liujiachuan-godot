class_name GlbAssetStore
extends RefCounted

## 场景所有权归调用方。工坊缓存独立原型，整屋索引可直接修改实例。
static func load_scene(abs_path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		push_warning("GLTFDocument failed to load %s (err=%d)" % [abs_path, err])
		return null
	var scene := doc.generate_scene(state)
	if scene is Node3D:
		return scene as Node3D
	if scene != null:
		scene.free()
	return null


static func pick_shape(mesh: Mesh, min_size: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	if shape.shape == null:
		var bounds := mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = bounds.size.max(Vector3.ONE * min_size)
		shape.shape = box
		shape.position = bounds.get_center()
	return shape
