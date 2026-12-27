extends RefCounted
## Render the milled surfaces, including internal walls of the joints.
## Godot uses clockwise faces. The cached manifold uses counter-clockwise.
const WOOD = preload("res://scripts/wood.gdshader")
const TONES = {"gong":"c58b58", "dou":"a85e3c", "fang":"d9a572", "ang":"9f4227",
	"shua":"b57345", "cap":"d6a160", "nose":"b7753e", "chen":"9a592e", "hua":"c68b56"}


func _solid(d:Dictionary) -> ArrayMesh:
	var v = PackedVector3Array()
	var raw:PackedFloat32Array = d.vertices
	var faces:PackedInt32Array = d.faces
	for i in range(0,raw.size(),3):
		v.append(Vector3(raw[i],raw[i+1],raw[i+2]))

	# Indexed sharing is used only for edge queries. Each triangle gets
	# flat normals and three signed-independent edge distances for the ink.
	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var uvs = PackedVector2Array()
	var uv2 = PackedVector2Array()
	var near_face = {}
	var distances = PackedFloat32Array()
	distances.resize(faces.size())
	distances.fill(32.0)
	var silhouette = PackedVector3Array()
	for i in range(0,faces.size(),3):
		var a = v[faces[i]]
		var b = v[faces[i+1]]
		var c = v[faces[i+2]]
		var n = (b-a).cross(c-a).normalized()
		verts.append_array([a,c,b])
		normals.append_array([n,n,n])
		for k in 3:
			var j = faces[i+(k+1)%3]
			var h = faces[i+(k+2)%3]
			var key = Vector2i(mini(j,h),maxi(j,h))
			if not near_face.has(key):
				near_face[key] = i+k
				continue
			var other:int = near_face[key]
			near_face.erase(key)
			var prev = normals[other]
			var angle = n.dot(prev)
			if angle>.99998:
				continue
			silhouette.append_array([v[j],v[h],n,prev])
			if angle>.77:
				continue
			var edge = (v[h]-v[j]).normalized()
			for corner in [i+k, other]:
				var p = v[faces[corner]]
				distances[corner] = edge.cross(p-v[j]).length()
	assert(near_face.is_empty(), "Open boundary on "+d.title)
	d.edges = silhouette
	for i in range(0,faces.size(),3):
		var open = Vector3(32.0 if distances[i]==32.0 else 0.0,
				32.0 if distances[i+1]==32.0 else 0.0,32.0 if distances[i+2]==32.0 else 0.0)
		for k in [0,2,1]:
			var e = open
			e[k] = distances[i+k]
			uvs.append(Vector2(e.x,e.y))
			uv2.append(Vector2(e.z,0.0))

	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func build(d:Dictionary) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = _solid(d)
	node.name = "Timber_%02d" % d.id
	node.set_meta("piece",d.id)
	var material = ShaderMaterial.new()
	material.shader = WOOD
	var base = Color(TONES[d.kind]).lightened(.025*(d.id%4))
	material.set_shader_parameter("base",base)
	material.set_shader_parameter("direction",0 if d.step==1 or d.step==4 else (2 if d.step==2 else 1))
	material.set_shader_parameter("offset",float(d.id)*1.713)
	material.set_shader_parameter("is_ang",d.kind=="ang")
	node.material_override = material
	return node
