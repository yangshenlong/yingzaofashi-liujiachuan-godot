extends RefCounted
## Passive joinery inset. Same meshes, separate camera, no input or scoring.
## Small gaps only in this inset reveal the hidden bearing surfaces.
const DETAILS = {
	"hua": ["华栱底口", Vector3(0,9.5,0), 38, 28, -21, [[43,0]]],
	"nose": ["华头子卷瓣", Vector3(32,31.5,0), 33, 20, 16, [[45,0]]],
	"ang": ["昂背坐枓", Vector3(55,35,0), 48, 16, 11, [[46,0],[22,7]]],
	"shua": ["耍头让昂", Vector3(2,52,0), 48, -12, 18, [[47,0],[46,0]]],
	"chen": ["衬枋头短榫", Vector3(39,71,0), 29, 34, 21, [[44,0]]]
}
var vp:SubViewport
var camera:Camera3D
var parts = {}
var current := ""
var caption := ""

func setup(host:Control, members:Array[MeshInstance3D]) -> void:
	vp = SubViewport.new()
	vp.name = "JointStudy"
	vp.size = Vector2i(640,246)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.handle_input_locally = false
	host.add_child(vp)
	var root = Node3D.new()
	vp.add_child(root)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fff9ee")
	camera.environment.ambient_light_energy = .66
	root.add_child(camera)
	camera.make_current()
	for direction in [Vector3(55,85,65),Vector3(-42,-22,54)]:
		var light = DirectionalLight3D.new()
		light.light_color = Color("fff6e2")
		light.light_energy = .52 if direction.y>0 else .24
		root.add_child(light)
		light.position = direction
		light.look_at(Vector3.ZERO)
	for key in DETAILS:
		for item in DETAILS[key][5]:
			var id:int = item[0]
			if parts.has(id):
				continue
			var piece = MeshInstance3D.new()
			piece.mesh = members[id].mesh
			piece.material_override = members[id].material_override.duplicate()
			piece.visible = false
			root.add_child(piece)
			parts[id] = piece

func show_kind(kind:String) -> void:
	if kind==current:
		return
	current = kind
	if not DETAILS.has(kind):
		caption = ""
		return
	var info = DETAILS[kind]
	caption = info[0]
	for part in parts.values():
		part.visible = false
	for item in info[5]:
		var part = parts[item[0]]
		part.position.y = item[1]
		part.visible = true
	var basis = Basis(Vector3.UP,deg_to_rad(info[3]))*Basis(Vector3.RIGHT,-deg_to_rad(info[4]))
	camera.size = info[2]
	camera.transform = Transform3D(basis,info[1]+basis.z*260.0)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
