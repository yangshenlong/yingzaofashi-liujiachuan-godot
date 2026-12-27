extends Control
## All interaction paths use place() and the same undo history. No network or saves.
const Pattern = preload("res://scripts/pattern.gd")
const Studio = preload("res://scripts/studio.gd")
const JointStudy = preload("res://scripts/joint_study.gd")
const Hud = preload("res://scripts/desk.gd")
const SCROLL = preload("res://assets/scroll.png")
var plan = Pattern.new()
var studio = Studio.new()
var hud
var study = JointStudy.new()
var step := -1
var fitted:Dictionary = {}
var history:Array[int]=[]
var held := ""
var inspect := -1
var dragging := false
var hover_slot := -1
var orbiting := false
var panning := false
var candidate_click := false
var from_tray := false
var down_position := Vector2.ZERO
var cursor := Vector2.ZERO
var axis := true
var hint := false
var folded := false
var dialog := ""
var warning := ""
var board := Rect2()
var rail := Rect2()
var last_fit_time := -1
var last_fit := -1
var anim := 1.0
var notices:TextEdit
var pressed_button := ""
var hovered := ""
var drag_amount := 0.0

func _ready() -> void:
	var win=get_window()
	if DisplayServer.get_name()!="headless" and not "--resolution" in OS.get_cmdline_args() and not OS.has_feature("editor"):
		var usable=DisplayServer.screen_get_usable_rect(win.current_screen)
		if usable.size.x>=960 and usable.size.y>=620 and win.mode==Window.MODE_WINDOWED:
			var h=clampi(int(usable.size.y*.90),600,960)
			var w=clampi(int(usable.size.x*.88),960,1664)
			win.size=Vector2i(w,h)
			win.position=usable.position+(usable.size-win.size)/2
	win.min_size=Vector2i(960,600)
	studio.setup(self,plan)
	study.setup(self,studio.members)
	hud=Hud.new()
	hud.name="DrawingDesk"
	hud.lesson=self
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notices=TextEdit.new()
	notices.name="Licences"
	notices.editable=false
	notices.visible=false
	notices.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	notices.add_theme_color_override("font_readonly_color",Color("25463f"))
	notices.add_theme_font_size_override("font_size",16)
	add_child(notices)
	resized.connect(layout)
	get_window().focus_exited.connect(_cancel_motion)
	start(-1)

func _notification(what:int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(hud):
		hud.lesson=null

func layout() -> void:
	if not is_node_ready():
		return
	var pad=maxf(0,(size.x-2000)*.5)
	var end=size.x-pad
	rail=Rect2(end-419,128,385,size.y-162)
	board=Rect2(30+pad,128,rail.position.x-54-pad,size.y-162)
	var r=Rect2(board.position+Vector2(5,41),board.size-Vector2(10,93))
	if step<0:
		r=Rect2(size.x*.409,size.y*.061,size.x*.57,size.y*.826)
	var dpi=clampf(get_viewport().get_final_transform().get_scale().x,1.0,1.6)
	notices.position=size*.5-Vector2(430,208)
	notices.size=Vector2(860,444)
	studio.resize(r,dpi)
	redraw()

func start(new_step:int) -> void:
	fitted.clear()
	history.clear()
	step=new_step
	dialog=""
	folded=false
	axis=true
	hint=false
	_clear()
	studio.reset(step<0)
	layout()
	sync()

func _clear() -> void:
	_cancel_motion()
	held=""
	inspect=-1
	hover_slot=-1
	warning=""
	last_fit=-1
	anim=1
	pressed_button=""

func _cancel_motion() -> void:
	dragging=false
	orbiting=false
	panning=false
	from_tray=false
	candidate_click=false
	pressed_button=""
	hover_slot=-1
	if is_instance_valid(hud):
		studio.in_hand(-1)
		hud.queue_redraw()

func completed(s:int=-1) -> bool:
	var n=step if s<0 else s
	return n>=0 and plan.needed(n,"",fitted).is_empty()

func finalised() -> bool:
	return step==4 and completed()

func advance() -> void:
	if step<0:
		start(0)
	elif step<4 and completed():
		step+=1
		_clear()
		sync()
	elif finalised():
		dialog="sheet"
		redraw()

func select(name_of_part:String) -> void:
	if step<1 or plan.needed(step,name_of_part,fitted).is_empty():
		return
	held=name_of_part
	warning=""
	inspect=-1
	last_fit=-1
	hover_slot=-1
	sync()

func slots() -> Array:
	return plan.needed(step,held,fitted) if step>0 and held!="" else []

func _radius() -> float:
	var scale=studio.rect.size.y/studio.camera.size
	return clampf((10.5 if step==2 else 12.0)*scale,24,48)

func slot_at(p:Vector2) -> int:
	if held=="" or step<1 or not studio.rect.has_point(p):
		return -1
	var near_id = -1
	var nearest = _radius()
	var depth = -INF
	for i in slots():
		var pos = plan.pieces[i].pivot
		var dst = p.distance_to(studio.project(pos))
		var dep = studio.depth(pos)
		if dst<nearest-.01 or (absf(dst-nearest)<=.01 and dep>depth):
			near_id=i
			nearest=dst
			depth=dep
	# A different empty slot under the pointer wins over a nearby legal one.
	# Perfectly coincident screen points are resolved by type, then near to far.
	if near_id!=-1:
		for i in plan.stages[step]:
			if plan.pieces[i].title==held and not fitted.has(i):
				continue
			var d=p.distance_to(studio.project(plan.pieces[i].pivot))
			if d+2<nearest:
				return -1
	return near_id

func place(p:Vector2) -> bool:
	var i=slot_at(p)
	_cancel_motion()
	if i<0:
		warning="此处不合。请对准绿色标记重试。"
		redraw()
		return false
	fitted[i]=true
	history.append(i)
	inspect=i
	last_fit=i
	last_fit_time=Time.get_ticks_msec()
	anim=0
	warning=""
	if slots().is_empty():
		held=""
	sync()
	return true

func undo() -> void:
	if history.is_empty():
		return
	_clear()
	var id=history.pop_back()
	step=plan.pieces[id].step
	fitted.erase(id)
	held=plan.pieces[id].title
	sync()

func reset_step() -> void:
	var s=step
	_clear()
	while not history.is_empty() and plan.pieces[history.back()].step==s:
		fitted.erase(history.pop_back())
	studio.reset()
	sync()

func sync() -> void:
	studio.sync(fitted,inspect)
	if step==3:
		var id = inspect
		if id<0 and held!="":
			var candidates=slots()
			if not candidates.is_empty():
				id=candidates[0]
		study.show_kind(plan.pieces[id].kind if id>=0 else "")
	redraw()

func _preview() -> void:
	if not dragging or held.is_empty() or not studio.rect.has_point(cursor) or dialog!="":
		studio.in_hand(-1)
		return
	var targets=slots()
	if targets.is_empty():
		studio.in_hand(-1)
		return
	var i=hover_slot if hover_slot>=0 else targets[0]
	var offset=Vector2.ZERO if hover_slot>=0 else cursor-studio.project(plan.pieces[i].pivot)
	studio.in_hand(i,offset,hover_slot>=0)

func redraw() -> void:
	_preview()
	queue_redraw()
	if is_instance_valid(hud):
		hud.queue_redraw()

func _process(_delta:float) -> void:
	if anim<1:
		anim=minf(1.0,(Time.get_ticks_msec()-last_fit_time)/480.0)
		hud.queue_redraw()

func _draw() -> void:
	draw_texture_rect(SCROLL,Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color("fffaf3",.38 if step<0 else .65))
	if step<0:
		var r=studio.rect
		var centre=r.get_center()
		var rad=minf(r.size.x*.39,r.size.y*.44)
		draw_circle(centre,rad,Color("fff9e7",.27),true,-1,true)
		for k in [1.0,1.024]:
			draw_arc(centre,rad*k,0,TAU,180,Color("b79452",.58),1.15,true)
		for j in 96:
			var n=Vector2.from_angle(j*TAU/96)
			draw_line(centre+n*(rad-((11 if j%8==0 else 4))),centre+n*rad,Color("af8f58",.58),1,true)
		return
	draw_rect(board,Color("fffdf5",.74))
	draw_rect(board,Color("b9a785"),false,1,true)
	draw_rect(board.grow(-6),Color("d7c7a8"),false,1,true)
	if axis:
		_guides()

func _axis_line(a:Vector3,b:Vector3,c:Color,width:float=1.0) -> void:
	var p=studio.project(a)
	var q=studio.project(b)
	var r=studio.rect
	# Clip every projected guide to the work area even at maximum zoom.
	var diff=q-p
	var t0=0.0
	var t1=1.0
	for k in 2:
		if absf(diff[k])<.001:
			if p[k]<r.position[k] or p[k]>r.end[k]:
				return
		else:
			var u=(r.position[k]-p[k])/diff[k]
			var v=(r.end[k]-p[k])/diff[k]
			t0=maxf(t0,minf(u,v))
			t1=minf(t1,maxf(u,v))
	if t0<t1:
		draw_line(p.lerp(q,t0),p.lerp(q,t1),c,width,true)

func _guides() -> void:
	var major=Color("546f67",.74 if step==0 else .51)
	var minor=Color("938973",.64 if step==0 else .44)
	for col in [-2,-1,0,1,2]:
		var x=col*30
		var y0=-13 if col==0 else (10 if abs(col)==1 else 31)
		_axis_line(Vector3(x,y0,0),Vector3(x,99,0),Color("a94430",.8) if col==0 else major,1.5 if col==0 else 1.13)
	for y in [0,15,21,36,42,57,63,78]:
		var half=clampf(24+30*floor((y+6)/21.0),24,75)
		_axis_line(Vector3(-half,y,0),Vector3(half,y,0),major if y%21==0 else minor,1.12)
	if absf(studio.azimuth)>.04 or absf(studio.elevation)>.04:
		for c in range(-2,3):
			var v=Vector3(c*30,0,0)
			_axis_line(v-Vector3.BACK*52,v+Vector3.BACK*52,minor)
			_axis_line(v,Vector3(c*30,abs(c)*21,0),Color(minor,.25))
		for z in [-52,52]:
			_axis_line(Vector3(-60,0,z),Vector3(60,0,z),minor)

func action(key:String) -> void:
	_cancel_motion()
	match key:
		"start","advance": advance()
		"home":
			if fitted.is_empty():
				start(-1)
			else:
				dialog="home"
		"help": dialog="help"
		"mini","expand": dialog="sheet"
		"fold": folded=not folded
		"licences":
			dialog="licences"
			if notices.text.is_empty():
				var data=""
				for file in ["Code-LICENSE","OFL-serif","OFL-sans","OFL-brush","Godot-COPYRIGHT"]:
					data+=file+"\n\n"+FileAccess.get_file_as_string("res://assets/"+file+".txt")+"\n\n"
				notices.text=data
			notices.visible=true
		"close","dismiss":
			notices.visible=false
			dialog=""
		"reset":
			if step>0 and not plan.stages[step].is_empty() and plan.needed(step,"",fitted).size()<plan.stages[step].size():
				dialog="reset"
			else:
				reset_step()
		"accept":
			var prev=dialog
			dialog=""
			if prev=="home":
				start(-1)
			elif prev=="reset":
				reset_step()
			elif prev=="restart":
				start(0)
		"restart": dialog="restart"
		"prev":
			if step>0 and plan.stages[step].all(func(i):return not fitted.has(i)):
				step-=1
				_clear()
				sync()
		"undo": undo()
		"hint":
			hint=not hint
			if hint and held=="" and not completed():
				select(plan.pieces[plan.needed(step,"",fitted)[0]].title)
		"axis": axis=not axis
		"camera": studio.reset()
		"oblique":
			studio.reset()
			studio.azimuth=deg_to_rad(38)
			studio.elevation=deg_to_rad(18)
			studio.view()
		"zoom_in": studio.magnify(1.16)
		"zoom_out": studio.magnify(1/1.16)
		"unselect":
			_clear()
			sync()
	redraw()

func _input(event:InputEvent) -> void:
	if not is_instance_valid(hud):
		return
	if event is InputEventKey and event.pressed:
		_key(event)
	elif event is InputEventMouseMotion:
		_move(event.position,event.relative)
	elif event is InputEventMouseButton:
		cursor=event.position
		if event.pressed:
			_press(event)
		else:
			_release(event)

func _key(event:InputEventKey) -> void:
	var k=event.keycode
	if k==KEY_F11 and not event.echo:
		var w=get_window()
		w.mode=Window.MODE_WINDOWED if w.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		return
	if dialog!="":
		if k==KEY_ESCAPE:
			action("close")
		return
	if k==KEY_ESCAPE:
		if dragging or held!="" or inspect!=-1 or orbiting:
			action("unselect")
		elif step>=0:
			action("home")
		return
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and not event.echo and not dragging:
		advance()
	if step<0:
		return
	if k==KEY_Z and event.ctrl_pressed and not event.echo:
		action("undo")
	elif k==KEY_HOME:
		action("camera")
	elif k==KEY_F1:
		action("help")
	elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var delta=Vector2(float(k==KEY_RIGHT)-float(k==KEY_LEFT),float(k==KEY_DOWN)-float(k==KEY_UP))
		studio.orbit(delta*10)
		hover_slot=slot_at(cursor)
		redraw()

func _move(p:Vector2,delta:Vector2) -> void:
	cursor=p
	if orbiting or panning:
		if panning:
			studio.slide(delta)
		else:
			studio.orbit(delta)
		hover_slot=slot_at(p)
		redraw()
		return
	if from_tray or candidate_click:
		drag_amount=maxf(drag_amount,p.distance_to(down_position))
		if drag_amount>5.0:
			if from_tray:
				dragging=true
			elif candidate_click:
				candidate_click=false
				orbiting=true
	if dragging or held!="":
		hover_slot=slot_at(p)
		_preview()
	var over=hud.hit(p)
	if hovered!=over or dragging or held!="":
		hovered=over
		hud.queue_redraw()
	if orbiting or panning or dragging:
		mouse_default_cursor_shape=Control.CURSOR_DRAG
	else:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if over!="" and over!="block" else Control.CURSOR_ARROW

func _press(e:InputEventMouseButton) -> void:
	var p=e.position
	var key=hud.hit(p)
	if dialog!="" and e.button_index!=MOUSE_BUTTON_LEFT:
		return
	if e.button_index==MOUSE_BUTTON_LEFT:
		down_position=p
		drag_amount=0.0
		if key.begins_with("item/"):
			var title=key.trim_prefix("item/")
			select(title)
			from_tray=true
		elif key!="":
			pressed_button=key
		elif dialog=="" and step>=0 and studio.rect.has_point(p):
			candidate_click=true
	elif step>=0 and studio.rect.has_point(p) and (key=="" or dragging):
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				orbiting=true
				candidate_click=false
			MOUSE_BUTTON_MIDDLE: panning=true
			MOUSE_BUTTON_WHEEL_UP: studio.magnify(1.11)
			MOUSE_BUTTON_WHEEL_DOWN: studio.magnify(1/1.11)
		hover_slot=slot_at(p)
	redraw()

func _release(e:InputEventMouseButton) -> void:
	var p=e.position
	match e.button_index:
		MOUSE_BUTTON_RIGHT:
			orbiting=false
		MOUSE_BUTTON_MIDDLE:
			panning=false
		MOUSE_BUTTON_LEFT:
			var key=hud.hit(p)
			if dragging or (from_tray and p.distance_to(down_position)>5):
				if dialog=="" and studio.rect.has_point(p):
					place(p)
				else:
					_cancel_motion()
			elif pressed_button!="" and pressed_button==key:
				action(key)
			elif candidate_click and dialog=="" and key=="" and studio.rect.has_point(p):
				if held!="":
					place(p)
				else:
					inspect=studio.pick(p,fitted)
					warning=""
					sync()
			_cancel_motion()
	if not dragging and not orbiting and not panning:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if hud.hit(p)!="" else Control.CURSOR_ARROW
	redraw()
