extends SceneTree
## Drives the actual Control input paths. Run with --script <absolute path>.
var g
var pos=Vector2.ZERO
var checks=0
var failed=0
var mask=0
var out=""

func _initialize() -> void:
	call_deferred("run")

func check(value:bool,note:String) -> void:
	checks+=1
	if not value:
		printerr("CHECK FAILED: ",note, " [",g.step,":",g.history.size(),"]")
		failed+=1

func pause(count:=2) -> void:
	for j in count:
		await process_frame

func move(p:Vector2) -> void:
	var e=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	e.relative=p-pos
	e.button_mask=mask
	pos=p
	root.push_input(e,true)

func button(p:Vector2,down:bool,idx:=MOUSE_BUTTON_LEFT) -> void:
	var e=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=idx
	e.pressed=down
	var bit=1<<(idx-1)
	mask=(mask|bit) if down else (mask & ~bit)
	e.button_mask=mask
	pos=p
	root.push_input(e,true)

func click(p:Vector2) -> void:
	move(p)
	button(p,true)
	button(p,false)

func hit(k:String) -> void:
	check(g.hud.regions.has(k),"control "+k)
	if g.hud.regions.has(k):
		var p=g.hud.regions[k].get_center()
		check(g.hud.hit(p)==k,"covered "+k)
		click(p)
	await pause()

func key(k:int,ctrl:=false) -> void:
	var e=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	e.ctrl_pressed=ctrl
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func anchor(id:int) -> Vector2:
	return g.studio.project(g.plan.pieces[id].pivot)

func drag(k:String,p:Vector2,spin:=false) -> void:
	var item="item/"+k
	check(g.hud.regions.has(item),"drag card "+k)
	if not g.hud.regions.has(item):
		return
	var start=g.hud.regions[item].get_center()
	move(start)
	button(start,true)
	move(start.lerp(p,.66))
	if spin:
		var dest=g.slots()[0]
		button(pos,true,MOUSE_BUTTON_RIGHT)
		move(pos+Vector2(-64,21))
		button(pos,false,MOUSE_BUTTON_RIGHT)
		p=anchor(dest)
		check(g.dragging and not g.orbiting,"rotation keeps drag")
	move(p)
	await pause(1)
	check(g.dragging and g.held==k,"drag active "+k)
	check(g.studio.ghost.visible,"drag mesh "+k)
	button(p,false)
	await pause(2)

func snapshot(name:String) -> void:
	if out!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/"+name+".png")

func finish_step() -> void:
	var wanted=g.plan.needed(g.step,"",g.fitted).size()
	for j in wanted:
		var ids=g.plan.needed(g.step,"",g.fitted)
		if ids.is_empty():
			break
		var i:int=ids.back()
		var title=g.plan.pieces[i].title
		var angle=g.studio.azimuth
		var pitch=g.studio.elevation
		var prev=g.history.size()
		check(g.studio.rect.has_point(anchor(i)),"framed target "+str(i))
		await drag(title,anchor(i))
		check(g.history.size()==prev+1,"single insertion "+title+" at "+str(i))
		if prev==g.history.size():
			break
		var last=g.history.back()
		check(g.inspect==last and g.plan.pieces[last].title==title,"inspection "+title)
		check(g.studio.azimuth==angle and g.studio.elevation==pitch,"no camera jump")
		check(g.studio.members[last].visible,"correct mesh")
		check(g.history.size()==g.fitted.size(),"distinct fits")
	check(g.completed(),"stage completion "+str(g.step))

func joinery_check() -> void:
	# Both ends of the second arm belong to the same selection. The two
	# shuatou halves are one action; the new lining is independently fitted.
	check(g.plan.groups[3]==["华栱","华头子","下昂","耍头","衬枋头"],"five longitudinal cards")
	check(g.plan.pieces[47].profiles.size()==2,"split shuatou")
	check(g.plan.pieces[48].profiles.size()==2,"two folded pairs of boards")
	check(g.plan.pieces[45].profiles.size()==1,"unbroken inner arm and nose")
	var camera_before=g.studio.camera.transform
	await hit("item/衬枋头")
	check(g.study.current=="chen" and g.study.caption!="","study follows held item")
	click(anchor(44))
	await pause()
	check(g.inspect==44 and g.fitted.size()==44,"lining accepted before ang")
	key(KEY_Z,true)
	await pause()
	check(g.held=="衬枋头" and not g.fitted.has(44) and g.fitted.size()==43,"undo one lining")
	key(KEY_ESCAPE)
	await pause()
	check(g.study.caption.is_empty() and g.held=="","clear study")
	await finish_step()
	for sample in [[43,15,10],[45,-46,28],[45,41,25],[46,60,30],[44,42,71],[47,76,50],[47,-76,50]]:
		var id=sample[0]
		var p=g.studio.project(Vector3(sample[1],sample[2],0))
		click(p)
		await pause()
		check(g.inspect==id,"intersect real member "+str(sample))
		check(g.study.current==g.plan.pieces[id].kind,"study follows fitted member")
		check(g.study.vp!=g.studio.vp and g.study.camera!=g.studio.camera,"independent study camera")
		check(g.studio.camera.transform==camera_before and g.history.size()==48,"inspection preserves lesson")
		check(not g.hud.drawing.thick,"no early ink")
	check(g.study.parts[46].mesh==g.studio.members[46].mesh,"study uses playable ang geometry")
	check(g.studio.members[22].mesh.get_aabb().position.y==36.0,"outer second bearing at correct height")
	print("JOINTS_OK study=5 pick_points=7 placement_actions=",g.fitted.size())

func projection_suite() -> void:
	# All orthographic axes, pairs projected on top of one another, and oblique views.
	var offsets=[[0,0],[90,0],[-90,0],[180,0],[38,18],[48,-31],[0,90],[0,-90],[130,38],[1,.6],[89.9,.3],[67.7,-84.3]]
	var n=0
	for pair in offsets:
		g.start(0)
		g.studio.azimuth=deg_to_rad(pair[0])
		g.studio.elevation=deg_to_rad(pair[1])
		g.studio.view()
		for step in range(1,5):
			g.advance()
			check(g.step==step,"step advance "+str(step))
			for title in g.plan.groups[step]:
				g.select(title)
				var count=g.slots().size()
				for k in count:
					var slots=g.slots()
					if slots.is_empty():
						break
					var id=slots[-1]
					var p=anchor(id)
					var front=g.slot_at(p)
					check(front>=0 and g.plan.pieces[front].title==title,"legal "+str(pair)+" "+title)
					check(g.studio.rect.has_point(p),"projected inside "+str(pair))
					var projection=g.studio.camera.unproject_position(g.plan.pieces[id].pivot)
					var real=g.studio.rect.position+projection/Vector2(g.studio.vp.size)*g.studio.rect.size
					check(p.distance_to(real)<.75,"camera aligned "+str(p.distance_to(real)))
					check(g.place(p),"snap "+str(pair)+" "+str(id))
					n+=1
			check(g.completed(),"completed all at "+str(pair))
		check(g.finalised(),"cap in every view")
	print("ANGLE_CASES ",offsets.size()," FIT_EVENTS ",n)

func run() -> void:
	out=OS.get_environment("PUZUO_QA_DIR")
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await pause(5)
	check(g.step==-1 and g.hud.regions.size()==1,"single entrance")
	check(g.plan.stages.map(func(a):return a.size())==[0,14,29,5,1],"stage counts")
	for i in g.plan.pieces.size():
		var d=g.plan.pieces[i]
		check(d.id==i and d.title!="" and not d.note.is_empty(),"named "+str(i))
		check(not Geometry2D.triangulate_polygon(d.outline).is_empty(),"simple polygon "+str(i))
		check(g.studio.members[i].mesh.get_aabb().has_volume(),"solid mesh "+str(i))
		check(g.studio.members[i].mesh.get_surface_count()==1,"one piece surface")
		for path in d.profiles:
			check(Geometry2D.triangulate_polygon(path).size()==3*(path.size()-2),"closed sheet contour "+str(i))
		var mesh=g.studio.members[i].mesh
		check(mesh.get_faces().size()==d.faces.size(),"all joint faces "+str(i))
		check(not d.edges.is_empty(),"wire edges "+str(i))
	await hit("start")
	check(g.step==0 and g.fitted.is_empty() and g.axis,"axes first")
	await hit("help")
	await hit("dismiss")
	check(g.dialog=="","dismiss help")
	await hit("help")
	await hit("licences")
	check(g.notices.visible and "MIT License" in g.notices.text,"licences")
	await hit("close")
	check(not g.notices.visible,"licences closed")
	await hit("advance")
	check(g.step==1,"stage two start")
	await hit("hint")
	check(g.hint and g.held!="","hint suggests an available piece")
	key(KEY_ESCAPE)
	await hit("hint")
	check(not g.hint,"hint toggle")
	key(KEY_ENTER)
	check(g.step==1,"skip forbidden")
	await drag("橑檐枋",anchor(0))
	check(g.history.is_empty() and g.warning!="" and g.held=="橑檐枋","invalid feedback")
	await drag("橑檐枋",anchor(13))
	check(g.history==[13] and g.inspect==13,"eaves first")
	check(not g.studio.ghost.visible,"ghost retired")
	await hit("item/泥道栱")
	click(anchor(0))
	await pause()
	check(g.history==[13,0],"cross layer click")
	await hit("undo")
	check(g.history==[13],"undo one")
	await hit("reset")
	await hit("close")
	check(g.history==[13],"cancel reset")
	await hit("reset")
	await hit("accept")
	check(g.history.is_empty(),"reset one stage")
	await drag("泥道栱",anchor(0),true)
	check(g.history==[0] and absf(g.studio.azimuth)>.1,"simultaneous orbit & fit")
	await drag("橑檐枋",anchor(13))
	check(g.history==[0,13],"reversed order")
	var before=g.studio.camera.transform
	await hit("expand")
	check(g.dialog=="sheet","enlarge sheet")
	await hit("close")
	await hit("fold")
	check(g.folded,"folded")
	await hit("fold")
	check(not g.folded and g.studio.camera.transform==before,"intact angle")
	await hit("camera")
	await hit("item/瓜子栱")
	click(anchor(0))
	await pause()
	check(g.history==[0,13],"occupied rejected")
	key(KEY_ESCAPE)
	await pause()
	click(anchor(13))
	await pause()
	check(g.inspect==13,"real ray eave")
	await finish_step()
	await hit("advance")
	await hit("oblique")
	await finish_step()
	await hit("advance")
	await hit("camera")
	await joinery_check()
	check(not g.finalised(),"no thick line before 5")
	await hit("advance")
	await drag("盖斗板",anchor(0))
	check(g.step==4 and not g.finalised() and g.fitted.size()==48,"wrong cap unchanged")
	await drag("盖斗板",anchor(48))
	check(g.finalised() and g.fitted.size()==49,"correct cap")
	await snapshot("mouse_complete")
	await hit("advance")
	check(g.dialog=="sheet" and g.hud.drawing.thick,"thick after completion")
	await hit("dismiss")
	key(KEY_Z,true)
	await pause()
	check(not g.finalised() and not g.hud.drawing.thick and g.step==4,"thin after undo")
	await finish_step()
	await hit("restart")
	await hit("accept")
	check(g.step==0 and g.fitted.is_empty(),"play again")
	await hit("home")
	check(g.step==-1,"home")
	print("MOUSE_DONE checks=",checks," failures=",failed)
	projection_suite()
	await pause()
	print("QA_END count=",checks," failed=",failed," backend=",DisplayServer.get_name())
	g.free()
	quit(1 if failed>0 else 0)
