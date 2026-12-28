extends RefCounted
## A single orthographic camera serves both navigation and hit projection.
const Timber = preload("res://scripts/timber.gd")
const C = Vector3(0,40,0)
var vp: SubViewport
var surface:TextureRect
var camera:Camera3D
var root:Node3D
var members:Array[MeshInstance3D]=[]
var rect = Rect2()
var azimuth := 0.0
var elevation := 0.0
var zoom := 1.0
var pan := Vector2.ZERO
var intro := true
var active := -1
var ghost: MeshInstance3D
var preview: StandardMaterial3D
var light:DirectionalLight3D
var accent:DirectionalLight3D
var multiplier := 1.0
var compact := false        # phone: a slightly closer default frame for a narrow sketch
var faces:Array = []        # cached get_faces() per member, used by pick()

func setup(host:Control,pattern, fine:=true) -> void:
	vp=SubViewport.new()
	vp.name="TimberRenderer"
	vp.own_world_3d = true
	vp.transparent_bg=true
	# Handheld GPUs keep the edges clean with half the samples.
	vp.msaa_3d=Viewport.MSAA_4X if fine else Viewport.MSAA_2X
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	vp.handle_input_locally=false
	host.add_child(vp)
	surface=TextureRect.new()
	surface.name="TimberImage"
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.texture=vp.get_texture()
	host.add_child(surface)
	root=Node3D.new()
	vp.add_child(root)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.5
	camera.far=950
	root.add_child(camera)
	camera.make_current()
	var env = Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fffbf5")
	env.ambient_light_energy=.56
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	camera.environment=env
	light=_light(Vector3(63,112,56),Color("fff6ec"),.68,true)
	accent=_light(Vector3(-62,30,-58),Color("fbe9d2"),.30,false)
	for d in pattern.pieces:
		var node = Timber.new().build(d)
		root.add_child(node)
		members.append(node)
	# A non-destructive instance of the actual piece follows the cursor.
	ghost=MeshInstance3D.new()
	ghost.name="InHand"
	ghost.visible=false
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview=StandardMaterial3D.new()
	preview.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	preview.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
	preview.render_priority=8
	preview.no_depth_test=true
	preview.roughness=.82
	ghost.material_override=preview
	root.add_child(ghost)

func in_hand(id:int, screen_delta:Vector2=Vector2.ZERO, snaps:=false) -> void:
	if id<0:
		if ghost.visible:
			ghost.visible=false
			request()
		return
	ghost.mesh=members[id].mesh
	ghost.visible=true
	preview.albedo_color=Color("278d76",.73) if snaps else Color("ce8843",.61)
	var basis=camera.transform.basis
	ghost.position=(basis.x*screen_delta.x-basis.y*screen_delta.y)*(camera.size/rect.size.y)
	request()

func _light(origin:Vector3,color:Color,energy:float,shadows:bool) -> DirectionalLight3D:
	var l = DirectionalLight3D.new()
	l.light_energy=energy
	l.light_color=color
	l.shadow_enabled=shadows
	l.shadow_opacity=.67
	l.directional_shadow_max_distance=590
	l.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	l.shadow_bias=.045
	l.shadow_normal_bias=.42
	root.add_child(l)
	l.position=origin
	l.look_at(Vector3.ZERO)
	return l

func resize(r:Rect2,scale_factor:float) -> void:
	if r==rect and multiplier==scale_factor:
		return
	rect=r
	multiplier=scale_factor
	surface.position=r.position
	surface.size=r.size
	vp.size=Vector2i((r.size*scale_factor).round().max(Vector2(4,4)))
	view()

func reset(welcome:=false) -> void:
	intro=welcome
	azimuth=deg_to_rad(38) if welcome else 0.0
	elevation=deg_to_rad(16) if welcome else 0.0
	zoom=1.0
	pan=Vector2.ZERO
	view()

func view() -> void:
	if rect.size.y<1:
		return
	var basis=Basis(Vector3.UP,azimuth)*Basis(Vector3.RIGHT,-elevation)
	var frame_h = maxf(128.0 if compact else 138.0,208.0*rect.size.y/rect.size.x)
	if intro:
		frame_h=maxf(159.0,222.0*rect.size.y/rect.size.x)
	elif absf(elevation)>.15:
		frame_h += 38.0*minf(absf(elevation)*1.7,1.0)
	camera.size=frame_h/zoom
	var shift=(-basis.x*pan.x+basis.y*pan.y)*(camera.size/rect.size.y)
	camera.transform=Transform3D(basis,C+shift+basis.z*340.0)
	request()

func request() -> void:
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func orbit(delta:Vector2) -> void:
	azimuth=wrapf(azimuth-delta.x*.008,-PI,PI)
	elevation=clampf(elevation+delta.y*.008,-PI*.5,PI*.5)
	view()

func slide(delta:Vector2) -> void:
	pan=(pan+delta).clamp(-rect.size*.5,rect.size*.5)
	view()

func magnify(ratio:float) -> void:
	zoom=clampf(zoom*ratio,.62,2.4)
	view()

## Pinch zoom that keeps the model point under the fingers still.
func magnify_at(ratio:float, focus:Vector2) -> void:
	var before=zoom
	zoom=clampf(zoom*ratio,.62,2.4)
	var real=zoom/before
	var d=focus-rect.get_center()
	pan=(pan*real+d*(1.0-real)).clamp(-rect.size*.5,rect.size*.5)
	view()

func project(p:Vector3) -> Vector2:
	# Same orthographic transform as Camera3D, using logical canvas units at any DPI.
	var q=camera.transform.basis.transposed()*(p-C)
	return rect.get_center()+pan+Vector2(q.x,-q.y)*(rect.size.y/camera.size)

func depth(p:Vector3) -> float:
	return (p-C).dot(camera.transform.basis.z)

func sync(fitted:Dictionary,inspect_id:int) -> void:
	for i in members.size():
		members[i].visible=intro or fitted.has(i)
	if active!=-1:
		members[active].material_override.set_shader_parameter("emphasis",0.0)
	active=inspect_id if not intro else -1
	if active!=-1:
		members[active].material_override.set_shader_parameter("emphasis",1.0)
	request()

func pick(screen:Vector2, fitted:Dictionary) -> int:
	# CPU ray vs rendered triangles, no physics-frame lag when changing the camera.
	var basis=camera.transform.basis
	var xy=(screen-rect.get_center()-pan)*(camera.size/rect.size.y)
	var start=C+basis.x*xy.x-basis.y*xy.y+basis.z*340
	var end=start-basis.z*680
	var min_d=INF
	var result=-1
	for i in fitted:
		var mesh = members[i].mesh
		if mesh.get_aabb().intersects_segment(start,end)==null:
			continue
		var tris=_triangles(i)
		for j in range(0,tris.size(),3):
			var hit = Geometry3D.segment_intersects_triangle(start,end,tris[j],tris[j+1],tris[j+2])
			if hit!=null:
				var t=start.distance_squared_to(hit)
				if t<min_d:
					min_d=t
					result=i
	return result

## Triangle soup is read once per piece; a long press or tap on a phone must not
## rebuild forty-nine arrays from the meshes every time.
func _triangles(i:int) -> PackedVector3Array:
	if faces.size()!=members.size():
		faces.resize(members.size())
	if faces[i]==null:
		faces[i]=members[i].mesh.get_faces()
	return faces[i]
