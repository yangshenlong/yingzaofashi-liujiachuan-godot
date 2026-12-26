extends RefCounted
## Independent procedural meshes for every full-size timber, bearing and board.
## Profiles also drive the section drawing. Faces are wound clockwise for Godot.
const WOOD = preload("res://scripts/wood.gdshader")
var verts = PackedVector3Array()
var normals = PackedVector3Array()
var uvs = PackedVector2Array()
var material: ShaderMaterial

func _tri(a:Vector3,b:Vector3,c:Vector3,normal:Vector3,ua:Vector2,ub:Vector2,uc:Vector2) -> void:
	if (b-a).cross(c-a).dot(normal)>0:
		verts.append_array([a,c,b])
		uvs.append_array([ua,uc,ub])
	else:
		verts.append_array([a,b,c])
		uvs.append_array([ua,ub,uc])
	normals.append_array([normal,normal,normal])

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,normal:Vector3) -> void:
	var n = (b-a).cross(d-a).normalized()
	if n.dot(normal)<0:
		n = -n
	# Distances in board coordinates, mirrored at the centre by splitting the quad.
	var o = (a+b+c+d)*.25
	var uv = Vector2(a.distance_to(b),a.distance_to(d))*.5
	var e = Vector2.ZERO
	_tri(a,b,o,n,e,e,uv)
	_tri(b,c,o,n,e,e,uv)
	_tri(c,d,o,n,e,e,uv)
	_tri(d,a,o,n,e,e,uv)

func _p(v:Vector2,depth:float,crosswise:bool) -> Vector3:
	return Vector3(depth,v.y,v.x) if crosswise else Vector3(v.x,v.y,depth)

func _prism(points:PackedVector2Array,front:float,back:float,crosswise:=false) -> void:
	var plus = Vector3.RIGHT if crosswise else Vector3.BACK
	var triangles = Geometry2D.triangulate_polygon(points)
	assert(not triangles.is_empty(), "Invalid timber outline")
	var sign_f = -1.0 if Geometry2D.is_polygon_clockwise(points) else 1.0
	var face_uv = Vector2(32,32)
	for k in range(0,triangles.size(),3):
		var a = points[triangles[k]]
		var b = points[triangles[k+1]]
		var c = points[triangles[k+2]]
		for z in [front,back]:
			_tri(_p(a,z,crosswise),_p(b,z,crosswise),_p(c,z,crosswise),
				plus if z==front else -plus,face_uv,face_uv,face_uv)
	for i in points.size():
		var a = points[i]
		var b = points[(i+1)%points.size()]
		var edge = (b-a).normalized()
		var n = _p(Vector2(edge.y,-edge.x)*sign_f,0.0,crosswise)
		_quad(_p(a,front,crosswise),_p(a,back,crosswise),_p(b,back,crosswise),_p(b,front,crosswise),n)

func _block(x:float,y:float,z:float,w:float,h:float,d:float) -> void:
	_prism(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),z+d,z)

func _gong(d:Dictionary) -> void:
	var x = d.pivot.x
	var y = d.low
	var r = d.span*.5
	var curved = 20.0 if d.title=="令栱" else (12.0 if d.title=="慢栱" else (14.0 if d.title=="泥道栱" else 16.0))
	var foot = r-curved
	var arr = PackedVector2Array([Vector2(-foot,y), Vector2(foot,y)])
	var count = 5 if d.title=="令栱" else 4
	for i in range(1,count+1):
		var u = float(i)/count
		arr.append(Vector2(foot+curved*sin(u*PI*.5),y+9*(1-cos(u*PI*.5))))
	arr.append_array([Vector2(r,y+15), Vector2(r-14,y+15), Vector2(r-16,y+12),
		Vector2(10,y+12), Vector2(8,y+15), Vector2(-8,y+15), Vector2(-10,y+12),
		Vector2(-r+16,y+12),Vector2(-r+14,y+15),Vector2(-r,y+15)])
	for i in range(count,0,-1):
		var u = float(i)/count
		arr.append(Vector2(-foot-curved*sin(u*PI*.5),y+9*(1-cos(u*PI*.5))))
	_prism(arr,x+5,x-5,true)

func _dou(d:Dictionary) -> void:
	var x = d.pivot.x
	var z = d.pivot.z
	var y = d.bed
	var a = d.width*.5
	var b = d.span*.5
	var k = d.bevel
	var bottom = d.low
	var shoulder = y-d.base/3.0
	var h = d.ear
	var lo:Array = []
	var mid:Array = []
	for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		lo.append(Vector3(x+(a-k)*v.x,bottom,z+(b-k)*v.y))
		mid.append(Vector3(x+a*v.x,shoulder,z+b*v.y))
	for i in 4:
		var j = (i+1)%4
		var normal = (mid[i]+mid[j])*.5-Vector3(x,shoulder,z)
		_quad(lo[i],lo[j],mid[j],mid[i],normal)
	_quad(lo[0],lo[1],lo[2],lo[3],Vector3.DOWN)
	_block(x-a,shoulder,z-b,2*a,y-shoulder,2*b)
	for i in [-1,1]:
		var left = x-a if i<0 else x+5
		if d.title in ["散枓","齐心枓"]:
			_block(left,y,z-b,a-5,h,b*2)
		else:
			for j in [-1,1]:
				_block(left,y,z-b if j<0 else z+5,a-5,h,b-5)

func build(d:Dictionary) -> MeshInstance3D:
	match d.kind:
		"gong":
			_gong(d)
		"dou":
			_dou(d)
		"cap":
			_prism(d.outline,54,-54)
			# Short returns behind the section plane support the upper drawing.
			for z in [33,-41]:
				_block(-5.5,60.0,z,11,13,8)
			for slot in [[-55,-35],[35,55]]:
				_block(slot[0],75.7,-54,slot[1]-slot[0],2.3,108)
		_:
			_prism(d.outline,d.span*.5,-d.span*.5)
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node = MeshInstance3D.new()
	node.mesh=mesh
	node.name="Timber_%02d" % d.id
	node.set_meta("piece",d.id)
	material = ShaderMaterial.new()
	material.shader = WOOD
	var tone = {"gong":"c58b58","dou":"a85e3c","fang":"d9a572","ang":"a1482a",
		"shua":"b37143","cap":"cf9550","nose":"b06831"}.get(d.kind,"ca8f56")
	var base = Color(tone).lightened(.025 * (d.id%4))
	material.set_shader_parameter("base",base)
	material.set_shader_parameter("direction",0 if d.step==1 or d.step==4 else (2 if d.step==2 else 1))
	material.set_shader_parameter("offset",float(d.id)*1.713)
	node.material_override = material
	return node
