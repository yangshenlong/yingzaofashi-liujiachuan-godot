extends RefCounted
## Touch gesture recognition. Raw touch events become intents, and each intent calls one
## of the lesson's operation primitives. This file holds no teaching state and never
## decides where a piece lands: that stays in lesson.slot_at() and lesson.place().
const IDLE := 0
const PENDING := 1     # one finger down, not yet a tap, a hold or a drag
const ORBIT := 2       # one finger rotating the model
const ITEM := 3        # a piece dragged out of the tray
const MULTI := 4       # two fingers panning and pinching
const MINI := 5        # the section sketch window being moved
const SCROLL := 6      # one finger dragging the licence text
const DONE := 7        # the gesture is over, remaining fingers are ignored

const HOLD_MS := 450
const TAP_MS := 400
const DOUBLE_MS := 320

var lesson
var mode := IDLE
var fingers:Dictionary = {}      # touch index -> {start, pos, last, time, zone, moved}
var primary := -1
var camera_fingers:Array = []    # the two touches that drive pan and pinch
var hud_pressed:Dictionary = {}  # touch index -> "hud:<key>" waiting to fire on release
var span := 0.0
var centre := Vector2.ZERO
var last_tap_ms := -100000
var last_tap := Vector2.ZERO
var holding := false

func handle(e:InputEvent) -> bool:
	if e is InputEventScreenTouch:
		if e.pressed:
			_down(e)
		else:
			_up(e)
	elif e is InputEventScreenDrag:
		_motion(e)
	else:
		return false
	return true

## Call every frame so a finger that stays still becomes a long press.
func tick() -> void:
	if mode!=PENDING or primary<0 or not fingers.has(primary) or holding:
		return
	var f=fingers[primary]
	if Time.get_ticks_msec()-f.time<HOLD_MS or f.moved>lesson.device.slop():
		return
	holding=true
	mode=DONE
	var zone:String=f.zone
	if zone=="board":
		lesson.touch_hold(f.pos)
	elif zone.begins_with("item:"):
		lesson.touch_hold_item(zone.trim_prefix("item:"))

func cancel() -> void:
	# The system took the touches away: end the gesture without firing anything.
	var was_item=mode==ITEM
	var was_camera=mode in [ORBIT,MULTI]
	mode=IDLE
	primary=-1
	camera_fingers.clear()
	hud_pressed.clear()
	fingers.clear()
	holding=false
	lesson.gesture_cancelled(was_item,was_camera)

func _down(e:InputEventScreenTouch) -> void:
	var zone:String=lesson.zone(e.position)
	fingers[e.index]={"start":e.position,"pos":e.position,"last":e.position,"time":Time.get_ticks_msec(),"zone":zone,"moved":0.0}
	match mode:
		IDLE:
			if zone=="scroll":
				# Not a press: the finger drags the text as soon as it moves.
				primary=e.index
				mode=SCROLL
			elif zone=="board" or zone.begins_with("item:") or zone=="hud:mini_drag":
				primary=e.index
				mode=PENDING
			else:
				hud_pressed[e.index]=zone
		PENDING,ORBIT:
			if zone=="board":
				camera_fingers=[primary,e.index]
				_begin_multi()
			else:
				hud_pressed[e.index]=zone
		ITEM:
			if zone=="board":
				lesson.touch_item_cancel()
				camera_fingers=[primary,e.index]
				_begin_multi()
			else:
				hud_pressed[e.index]=zone
		_:
			hud_pressed[e.index]=zone

func _begin_multi() -> void:
	mode=MULTI
	span=_distance()
	centre=_midpoint()
	lesson.touch_camera_begin()

func _distance() -> float:
	if camera_fingers.size()<2:
		return 0.0
	return (fingers[camera_fingers[0]].pos as Vector2).distance_to(fingers[camera_fingers[1]].pos)

func _midpoint() -> Vector2:
	return ((fingers[camera_fingers[0]].pos as Vector2)+(fingers[camera_fingers[1]].pos as Vector2))*.5

func _motion(e:InputEventScreenDrag) -> void:
	if not fingers.has(e.index):
		return
	var f=fingers[e.index]
	var delta:Vector2=e.position-f.last
	f.pos=e.position
	f.last=e.position
	f.moved=maxf(f.moved,e.position.distance_to(f.start))
	if mode==MULTI and camera_fingers.has(e.index):
		var now_span=_distance()
		var now_centre=_midpoint()
		if span>4.0:
			lesson.touch_transform(now_centre-centre,now_span/span,centre)
		span=now_span
		centre=now_centre
		return
	if e.index==primary:
		match mode:
			PENDING:
				if f.moved>lesson.device.slop():
					_promote(f)
			ORBIT:
				lesson.touch_orbit(delta)
			ITEM:
				lesson.touch_item_move(e.position)
			MINI:
				lesson.move_mini(delta)
			SCROLL:
				lesson.scroll_text(delta)
	elif hud_pressed.has(e.index) and f.moved>lesson.device.slop():
		hud_pressed.erase(e.index)

func _promote(f:Dictionary) -> void:
	var zone:String=f.zone
	if zone=="board":
		mode=ORBIT
		lesson.touch_orbit_begin()
		# The movement spent inside the slop still counts, so the model follows the
		# finger from where it started instead of jumping after a dead zone.
		lesson.touch_orbit(f.pos-f.start)
	elif zone.begins_with("item:"):
		mode=ITEM
		lesson.touch_item_begin(f.pos,zone.trim_prefix("item:"))
	elif zone=="hud:mini_drag":
		mode=MINI
		lesson.mini_drag_begin()

func _up(e:InputEventScreenTouch) -> void:
	if not fingers.has(e.index):
		return
	var f=fingers[e.index]
	f.pos=e.position
	fingers.erase(e.index)
	var cancelled=e.canceled
	if camera_fingers.has(e.index):
		camera_fingers.erase(e.index)
		if mode==MULTI:
			lesson.touch_camera_end()
			mode=DONE
		_settle()
		return
	if e.index==primary:
		primary=-1
		match mode:
			ITEM:
				lesson.touch_item_end(e.position,cancelled)
			ORBIT:
				lesson.touch_camera_end()
			MINI:
				lesson.mini_drag_end()
			PENDING:
				if not cancelled and Time.get_ticks_msec()-f.time<=TAP_MS:
					_tap(f.pos,f.zone)
		mode=DONE
		_settle()
		return
	if hud_pressed.has(e.index):
		hud_pressed.erase(e.index)
		var zone:String=f.zone
		if not cancelled and f.moved<=lesson.device.slop() and lesson.zone(e.position)==zone:
			if zone.begins_with("item:"):
				lesson.select(zone.trim_prefix("item:"))
			else:
				lesson.action(zone.trim_prefix("hud:"))
	_settle()

func _settle() -> void:
	if fingers.is_empty():
		mode=IDLE
		primary=-1
		holding=false

func _tap(p:Vector2, zone:String) -> void:
	var now=Time.get_ticks_msec()
	if zone=="board":
		if lesson.touch_tap(p):
			if now-last_tap_ms<=DOUBLE_MS and p.distance_to(last_tap)<=lesson.device.slop()*2.0:
				lesson.action("camera")
				last_tap_ms=-100000
			else:
				last_tap_ms=now
				last_tap=p
		else:
			last_tap_ms=-100000
	elif zone.begins_with("item:"):
		lesson.select(zone.trim_prefix("item:"))
	elif zone.begins_with("hud:"):
		lesson.action(zone.trim_prefix("hud:"))
