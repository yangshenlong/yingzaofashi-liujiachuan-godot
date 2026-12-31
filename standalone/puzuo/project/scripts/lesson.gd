extends Control
## All interaction paths use place() and the same undo history. No network or saves.
const Pattern = preload("res://scripts/pattern.gd")
const Studio = preload("res://scripts/studio.gd")
const JointStudy = preload("res://scripts/joint_study.gd")
const Hud = preload("res://scripts/desk.gd")
const HandHud = preload("res://scripts/handdesk.gd")
const Device = preload("res://scripts/device.gd")
const Touch = preload("res://scripts/touch.gd")
const SCROLL = preload("res://assets/scroll.png")
const FAR := Vector2(-1e5,-1e5)
## Touch only. A dragged piece is judged this many millimetres to the left of the
## finger, so the ring it snaps to stays visible beside the fingertip. aim() and
## the drop test read the same figure, and so does the touch suite.
const AIM_MM := 13.0
var plan = Pattern.new()
var studio = Studio.new()
var device = Device.new()
var gestures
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
# Touch layouts. Mouse and keyboard never read these.
var pointer := FAR            # where the touching finger is, for pressed-state drawing
var drawer := true            # phone: the piece tray is open
var card := false             # phone: the explanation card is expanded
var mini_hidden := false      # phone: the section sketch is folded away
var mini_at := Vector2(-1,-1) # phone: section sketch position, -1 keeps the home corner
var detail := -1              # phone: the piece shown by the long-press detail sheet
var handle := Rect2()         # phone: the tray handle strip
var page := Rect2()           # phone: the area inside cut-outs and rounded corners
var bar := 0.0                # phone: height of the top bar
var compact := false          # phone: the page is under 58 mm high, the tray folds up (see handdesk.gd)
var suspended := false
var on_handheld := false      # running on Android or iOS, as opposed to a desktop test of a phone layout

func _ready() -> void:
	device.detect(self)
	gestures=Touch.new()
	gestures.lesson=self
	var win=get_window()
	on_handheld=OS.has_feature("android") or OS.has_feature("ios")
	if on_handheld:
		# Android's back gesture is handled here instead of closing the lesson.
		get_tree().quit_on_go_back=false
		# Both landscape ways up. The project setting says the same, but a desktop
		# export writes the desktop's own orientation into the package, so the
		# request is repeated here where the handheld OS is listening. Only on a
		# real handheld: the desktop display server would warn about it.
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if DisplayServer.get_name()!="headless" and not "--resolution" in OS.get_cmdline_args() and not OS.has_feature("editor"):
		var usable=DisplayServer.screen_get_usable_rect(win.current_screen)
		if usable.size.x>=960 and usable.size.y>=620 and win.mode==Window.MODE_WINDOWED:
			var h=clampi(int(usable.size.y*.90),600,960)
			var w=clampi(int(usable.size.x*.88),960,1664)
			win.size=Vector2i(w,h)
			win.position=usable.position+(usable.size-win.size)/2
	if not device.handheld():
		win.min_size=Vector2i(960,600)
	studio.setup(self,plan,not device.handheld())
	study.setup(self,studio.members)
	hud=(HandHud if device.profile==Device.Profile.PHONE else Hud).new()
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
	elif what==NOTIFICATION_APPLICATION_PAUSED:
		# The OS took the screen away: no gesture may resume or fire on return.
		suspended=true
		if gestures:
			gestures.cancel()
		_cancel_motion()
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		suspended=false
		studio.request()
		redraw()
	elif what==NOTIFICATION_WM_SIZE_CHANGED and is_node_ready():
		layout()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		back()

## Android back button: close the topmost thing instead of leaving the lesson.
func back() -> void:
	if notices.visible:
		notices.visible=false
		dialog=""
		redraw()
		return
	if dialog!="":
		action("close")
		return
	if dragging or held!="" or inspect!=-1:
		action("unselect")
		return
	if step>=0:
		action("home")
		return
	get_tree().quit()

func layout() -> void:
	if not is_node_ready():
		return
	device.detect(self)
	if device.profile==Device.Profile.PHONE:
		_phone_layout()
		return
	var pad=maxf(0,(size.x-2000)*.5)
	var end=size.x-pad
	rail=Rect2(end-419,128,385,size.y-162)
	board=Rect2(30+pad,128,rail.position.x-54-pad,size.y-162)
	var r=Rect2(board.position+Vector2(5,41),board.size-Vector2(10,93))
	if step<0:
		r=Rect2(size.x*.409,size.y*.061,size.x*.57,size.y*.826)
	var dpi=clampf(get_viewport().get_final_transform().get_scale().x,1.0,1.6)
	if device.profile==Device.Profile.TABLET:
		dpi=clampf(dpi,1.0,1.5)
	_finish_layout(r,dpi)

## Phone: full-width sketch area, a tray that slides away, everything sized in millimetres.
## The page is laid out for a screen at least 60 mm high. Shorter ones (a small
## phone, or a larger display-size setting, which shrinks the screen as the app
## measures it) switch to the compact tray: see compact below.
func _phone_layout() -> void:
	var gap=mm(1.5)
	var page=device.safe.grow(-gap)
	self.page=page
	compact=page.size.y<mm(58.0)
	var top=mm(9.0 if compact else 10.0)
	bar=top
	var strip=mm(7.0)
	var y=page.position.y+top+gap
	var h=page.size.y-top-gap*2
	var tray_w=clampf(mm(44.0),page.size.x*.26,page.size.x*.44)
	if step<0:
		board=Rect2()
		rail=Rect2()
		handle=Rect2()
		# Title and introduction on the left, the rotating model on the right. The
		# model stops short of the foot, where the two lines of names are written.
		var r=Rect2(page.position+Vector2(page.size.x*.44,0),Vector2(page.size.x*.56,page.size.y-mm(9.5)))
		_finish_layout(r,1.0)
		return
	if drawer:
		rail=Rect2(page.end.x-tray_w,y,tray_w,h)
		handle=Rect2(rail.position.x-strip-gap,y,strip,mm(14.0))
		board=Rect2(page.position.x,y,handle.position.x-gap-page.position.x,h)
	else:
		rail=Rect2()
		handle=Rect2(page.end.x-strip,y,strip,mm(14.0))
		board=Rect2(page.position.x,y,handle.position.x-gap-page.position.x,h)
	# Tool strip on top, a hair of margin below; the sketch itself gets the rest.
	var r=Rect2(board.position+Vector2(mm(1.5),mm(10.0)),board.size-Vector2(mm(3.0),mm(11.0)))
	_finish_layout(r,1.0)

func mm(value:float) -> float:
	return device.mm(value)

func _finish_layout(r:Rect2, scale_factor:float) -> void:
	hud.touch=device.touch
	hud.unit=device.px_per_mm*0.94 if device.touch else 5.5
	hud.reach=device.finger() if device.touch else 0.0
	studio.compact=device.profile==Device.Profile.PHONE
	if device.profile==Device.Profile.PHONE:
		# Inside the sheet the phone layout paints for the licences: under its title,
		# clear of the close icon and of the button in the lower right corner.
		var sheet:Rect2=hud.licence_rect()
		notices.position=sheet.position
		notices.size=sheet.size
		notices.add_theme_font_size_override("font_size",int(maxf(14.0,mm(2.9))))
	else:
		notices.position=size*.5-Vector2(430,208)
		notices.size=Vector2(860,444)
		notices.add_theme_font_size_override("font_size",16)
	studio.resize(r,scale_factor)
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
	var reach=(10.5 if step==2 else 12.0)*scale
	if device.touch:
		# A finger is far blunter than a pointer. A wider ring cannot cause a wrong
		# fit: slot_at() still refuses any position closer to a different empty slot.
		reach=maxf(reach,mm(4.2))
		return clampf(reach,24.0,maxf(48.0,mm(4.2)))
	return clampf(reach,24,48)

## Which part of the page a point belongs to. The gesture layer only sees these names.
## "scroll" is the licence text: a finger there scrolls it instead of pressing.
func zone(p:Vector2) -> String:
	var key=hud.hit(p)
	if dialog!="":
		if key!="" and key!="block":
			return "hud:"+key
		return "scroll" if dialog=="licences" and Rect2(notices.position,notices.size).has_point(p) else ""
	if key.begins_with("item/"):
		return "item:"+key.trim_prefix("item/")
	if key!="" and key!="block":
		return "hud:"+key
	return "board" if (step>=0 and studio.rect.has_point(p)) else ""

## Where a dragged piece is judged: beside the finger rather than under it, so the
## target ring stays visible. The offset is horizontal because the lowest rows sit
## only a few millimetres above the bottom edge of the screen.
## A ring on the right edge of the board pulls the finger just past that edge, so
## the finger may hang over the left or right edge by up to the offset. Further out
## no drop counts, and FAR comes back: the preview and the snap switch off too, so
## the student is never shown a green "松手落位" that the release then refuses.
func aim(p:Vector2) -> Vector2:
	if not device.touch:
		return p
	if not board.grow_individual(mm(AIM_MM),0,mm(AIM_MM),0).has_point(p):
		return FAR
	var q=p+Vector2(-mm(AIM_MM),0)
	return Vector2(clampf(q.x,studio.rect.position.x,studio.rect.end.x),clampf(q.y,studio.rect.position.y,studio.rect.end.y))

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

# ---- Operation primitives driven by the touch gesture layer ----
# Each one reuses the same state the mouse path uses, and every placement still
# goes through place() -> slot_at().

func touch_item_begin(p:Vector2, title:String) -> void:
	if dialog!="":
		return
	select(title)
	from_tray=true
	dragging=true
	down_position=p
	cursor=aim(p)
	hover_slot=slot_at(cursor)
	redraw()

func touch_item_move(p:Vector2) -> void:
	cursor=aim(p)
	hover_slot=slot_at(cursor)
	redraw()

func touch_item_cancel() -> void:
	dragging=false
	from_tray=false
	hover_slot=-1
	studio.in_hand(-1)
	redraw()

func touch_item_end(p:Vector2, cancelled:bool) -> void:
	dragging=false
	from_tray=false
	hover_slot=-1
	studio.in_hand(-1)
	if cancelled:
		redraw()
		return
	var q=aim(p)
	if q!=FAR:
		place(q)
		return
	# Dropped outside the work area: keep the selection so the student can retry.
	warning="构件已移出画板，请重新放置。"
	sync()

## A finger dragged across the licence text scrolls it. The text box never sees
## the touch itself, so nothing in it gets selected.
func scroll_text(delta:Vector2) -> void:
	var bar=notices.get_v_scroll_bar()
	bar.value-=delta.y

func touch_orbit_begin() -> void:
	orbiting=true
	panning=false

func touch_orbit(delta:Vector2) -> void:
	studio.orbit(delta)
	hover_slot=slot_at(aim(cursor)) if held!="" else -1
	redraw()

func touch_camera_begin() -> void:
	orbiting=false
	panning=false
	dragging=false
	from_tray=false
	hover_slot=-1
	studio.in_hand(-1)
	redraw()

func touch_transform(delta:Vector2, ratio:float, focus:Vector2) -> void:
	studio.slide(delta)
	if absf(ratio-1.0)>.001:
		studio.magnify_at(ratio,focus)
	hover_slot=slot_at(aim(cursor)) if held!="" else -1
	redraw()

func touch_camera_end() -> void:
	orbiting=false
	panning=false
	redraw()

## A tap on the sketch area. Returns true when it hit empty space (so a second
## tap may be read as "restore the side view").
func touch_tap(p:Vector2) -> bool:
	if dialog!="" or step<0 or not studio.rect.has_point(p):
		return false
	if held!="":
		place(p)
		return false
	inspect=studio.pick(p,fitted)
	warning=""
	sync()
	return inspect<0

func touch_hold(p:Vector2) -> void:
	if dialog!="" or step<1 or not studio.rect.has_point(p):
		return
	var hit=studio.pick(p,fitted)
	if hit<0:
		return
	detail=hit
	inspect=hit
	held=""
	dialog="detail"
	sync()

func touch_hold_item(title:String) -> void:
	if dialog!="":
		return
	var ids=plan.needed(step,title,fitted)
	if ids.is_empty():
		return
	detail=ids[0]
	dialog="detail"
	_refresh_study()
	redraw()

func gesture_cancelled(was_item:bool, was_camera:bool) -> void:
	_cancel_motion()
	redraw()

func mini_drag_begin() -> void:
	if mini_at.x<0:
		mini_at=hud.mini_rect().position

func move_mini(delta:Vector2) -> void:
	mini_at=hud.mini_rect().position+delta
	redraw()

func mini_drag_end() -> void:
	mini_at=hud.settle_mini().position
	redraw()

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
	_refresh_study()
	redraw()

## Which joint the close-up shows: the piece explained by the open detail sheet,
## otherwise the inspected piece, otherwise the first slot of the held piece.
func _refresh_study() -> void:
	var id = detail if dialog=="detail" else -1
	if id<0 and step==3:
		id = inspect
		if id<0 and held!="":
			var candidates=slots()
			if not candidates.is_empty():
				id=candidates[0]
	study.show_kind(plan.pieces[id].kind if id>=0 else "")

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
	if gestures:
		gestures.tick()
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
		"drawer":
			drawer=not drawer
			layout()
		"card": card=not card
		"mini_fold": mini_hidden=not mini_hidden
		"about": dialog="about"
	_refresh_study()
	redraw()

func _input(event:InputEvent) -> void:
	if not is_instance_valid(hud):
		return
	if device.touch and gestures.handle(event):
		# Touch is never emulated as a mouse, so each gesture is handled exactly once.
		# The drawing reads the finger from the HUD, for pressed states on touch.
		if event is InputEventScreenDrag or (event is InputEventScreenTouch and event.pressed):
			pointer=event.position
			hud.pointer=pointer
			hud.queue_redraw()
		elif gestures.fingers.is_empty() and pointer!=FAR:
			pointer=FAR
			hud.pointer=pointer
			hud.queue_redraw()
		get_viewport().set_input_as_handled()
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
