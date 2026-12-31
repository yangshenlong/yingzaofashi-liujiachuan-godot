extends SceneTree
## Touch suite. Synthesised ScreenTouch and ScreenDrag events go through the real
## _input path, the gesture layer and the same place() the mouse uses. No piece is
## fitted by calling place() directly: every fit below comes from touches.
## Run once per layout, after input_test.gd:
##   godot --path project --resolution 1280x576 --script tools/touch_test.gd -- --puzuo-profile=phone --puzuo-dpi=236
##   godot --path project --resolution 1600x960 --script tools/touch_test.gd -- --puzuo-profile=tablet --puzuo-dpi=152
var g
var checks=0
var failed=0
var fits=0
var out=""
var tag=""
var pos:Dictionary={}
var finger:=Vector2.ZERO

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): printerr("CHECK FAILED: suite timed out"); quit(2))
	call_deferred("run")

func check(value:bool,note:String) -> void:
	checks+=1
	if not value:
		printerr("CHECK FAILED: ",note," [",g.step,":",g.history.size(),"]")
		failed+=1

func pause(count:=2) -> void:
	for j in count:
		await process_frame

func wait(seconds:float) -> void:
	await create_timer(seconds).timeout

func shot(name:String) -> void:
	if out=="" or DisplayServer.get_name()=="headless":
		return
	await pause(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/"+tag+"_"+name+".png")

# ---- synthetic touches, one helper per event type ----
func down(i:int,p:Vector2) -> void:
	pos[i]=p
	var e=InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=true
	root.push_input(e,true)

func drag(i:int,p:Vector2) -> void:
	var e=InputEventScreenDrag.new()
	e.index=i
	e.position=p
	e.relative=p-pos[i]
	pos[i]=p
	root.push_input(e,true)

func up(i:int,p:Vector2,cancelled:=false) -> void:
	var e=InputEventScreenTouch.new()
	e.index=i
	e.position=p
	e.pressed=false
	e.canceled=cancelled
	pos.erase(i)
	root.push_input(e,true)

func tap(p:Vector2) -> void:
	down(0,p)
	await pause(1)
	up(0,p)
	await pause(3)

func hit(k:String) -> void:
	check(g.hud.regions.has(k),"control "+k)
	if g.hud.regions.has(k):
		await tap(g.hud.regions[k].get_center())

func centre(k:String) -> Vector2:
	return g.hud.regions[k].get_center()

func anchor(id:int) -> Vector2:
	return g.studio.project(g.plan.pieces[id].pivot)

## A drop of `title` at q would snap to nothing: q is outside every ring the piece
## still has. (slot_at() answers -1 for everything while nothing is held, so the
## rings are measured here instead.)
func off_slot(title:String,q:Vector2) -> bool:
	for i in g.plan.needed(g.step,title,g.fitted):
		if q.distance_to(anchor(i))<g._radius():
			return false
	return true

## A point inside the sketch well away from the model, the section window and the
## column labels: top right, just under the tool strip.
func blank() -> Vector2:
	var r=g.studio.rect
	return Vector2(r.end.x-g.mm(5.0),r.position.y+g.mm(9.0))

## One finger on empty sketch space turns the model. Pass the turn in millimetres:
## a fixed pixel count is shorter than the slop (3 mm) on a small board, and the
## finger is then read as a tap.
func orbit(delta:Vector2) -> void:
	var p=blank()
	check(g.zone(p)=="board","orbit starts on empty sketch "+str(p)+" zone="+g.zone(p))
	down(0,p)
	await pause(1)
	for k in range(1,7):
		drag(0,p+delta*k/6.0)
		if k==1:
			await pause(1)
	await pause(1)
	check(not g.dragging and g.held=="","orbit drags nothing")
	up(0,p+delta)
	await pause(3)

## Two fingers: pan by shift, zoom by the ratio of the final to the initial span.
## Both start on empty sketch: the centre is moved off any window or card that a
## narrower board brings under a fingertip.
func pinch(shift:Vector2,ratio:float) -> void:
	var span=g.mm(30.0)
	var c=g.studio.rect.get_center()
	for q in [c,c+Vector2(g.mm(8),g.mm(-5)),c+Vector2(-g.mm(8),g.mm(-5)),c+Vector2(0,g.mm(-8)),c+Vector2(g.mm(8),g.mm(-8)),c+Vector2(0,g.mm(6))]:
		if g.zone(q-Vector2(span*.5,0))=="board" and g.zone(q+Vector2(span*.5,0))=="board":
			c=q
			break
	var a=c-Vector2(span*.5,0)
	var b=c+Vector2(span*.5,0)
	check(g.zone(a)=="board" and g.zone(b)=="board","both fingers start on empty sketch")
	var grow=span*(ratio-1.0)*.5
	var end_a=a+shift+Vector2(-grow,0)
	var end_b=b+shift+Vector2(grow,0)
	down(0,a)
	await pause(1)
	down(1,b)
	await pause(1)
	for k in range(1,7):
		drag(0,a.lerp(end_a,k/6.0))
		drag(1,b.lerp(end_b,k/6.0))
		if k==1:
			await pause(1)
	await pause(2)
	up(0,end_a)
	await pause(1)
	up(1,end_b)
	await pause(3)

## Press a tray card and carry the piece to its place. The finger stops 13 mm to the
## right of the ring: the lesson judges the point beside the finger, not under it.
func carry(title:String,dest:Vector2) -> void:
	var key="item/"+title
	check(g.hud.regions.has(key),"card "+title)
	if not g.hud.regions.has(key):
		return
	var start=centre(key)
	finger=dest+Vector2(g.mm(13.0),0)
	down(0,start)
	await pause(1)
	for k in range(1,9):
		drag(0,start.lerp(finger,k/8.0))
		if k==1:
			await pause(1)
	drag(0,finger)
	await pause(2)

## Let go where the finger is, or somewhere else to drop outside the sketch.
func release(cancelled:=false,at:=Vector2(-1,-1)) -> void:
	up(0,finger if at.x<0 else at,cancelled)
	await pause(3)

## Drag a card all the way to dest and let go. Returns the history length before.
func place_by_drag(title:String,dest:Vector2,shot_name:="") -> int:
	var before=g.history.size()
	await carry(title,dest)
	if shot_name!="":
		await shot(shot_name)
	check(g.dragging and g.held==title,"drag active "+title)
	check(g.studio.ghost.visible,"3D preview in hand "+title)
	# The ring, the judged point and the preview all stand clear of the fingertip.
	var clear=g.cursor.distance_to(finger)/g.mm(1.0)
	check(clear>=11.0,"finger clear of target "+str(snappedf(clear,.1))+" mm")
	check(g.hover_slot>=0,"snap feedback shown "+title)
	check(g.studio.preview.albedo_color.is_equal_approx(Color("278d76",.73)),"jade snap colour")
	check(dest.distance_to(finger)/g.mm(1.0)>=11.0,"target ring clear of finger")
	check(not g.orbiting and not g.panning,"drag does not orbit")
	await release()
	return before

## The alternative: tap the card, then tap the ring.
func place_by_taps(title:String,dest:Vector2) -> int:
	var before=g.history.size()
	await tap(centre("item/"+title))
	check(g.held==title,"card selects "+title)
	await tap(dest)
	await pause(2)
	return before

## Fit every remaining piece of the stage, mixing both methods, top down (so the
## horizontal members go in out of order and across layers).
func finish_stage() -> void:
	var wanted=g.plan.needed(g.step,"",g.fitted).size()
	var n=0
	for j in wanted:
		var ids=g.plan.needed(g.step,"",g.fitted)
		if ids.is_empty():
			break
		var i:int=ids.back()
		var title=g.plan.pieces[i].title
		var dest=anchor(i)
		var az=g.studio.azimuth
		var el=g.studio.elevation
		var zm=g.studio.zoom
		var pn=g.studio.pan
		check(g.studio.rect.has_point(dest),"framed "+str(i))
		var before:int
		if j%3==2:
			before=await place_by_taps(title,dest)
		else:
			before=await place_by_drag(title,dest)
		check(g.history.size()==before+1,"one insertion "+title+" at "+str(i))
		if g.history.size()==before:
			break
		var last:int=g.history.back()
		check(last==i,"landed on the aimed slot "+title)
		check(g.inspect==last,"explanation follows fit "+title)
		check(g.studio.azimuth==az and g.studio.elevation==el and g.studio.zoom==zm and g.studio.pan==pn,"no camera change on snap")
		check(g.studio.members[last].visible,"mesh visible "+title)
		check(g.history.size()==g.fitted.size(),"distinct fits")
		check(g.pressed_button=="" and not g.candidate_click and not g.orbiting and not g.panning,"no emulated mouse left behind")
		n+=1
	check(g.completed(),"stage complete "+str(g.step))
	fits+=n

## Every control on screen, nothing important covered, touch targets large enough.
func layout_check(note:String) -> void:
	var screen=Rect2(Vector2.ZERO,g.size)
	for k in g.hud.regions:
		var r:Rect2=g.hud.regions[k]
		check(screen.grow(1).encloses(r),note+" on screen "+k+" "+str(r))
		if k in ["block","mini","mini_drag"]:
			continue
		var least=g.mm(6.0) if k.begins_with("item/") else g.mm(7.0)
		var small=minf(r.size.x,r.size.y)/g.mm(1.0)
		check(small>=least/g.mm(1.0),note+" touch size "+k+" "+str(snappedf(small,.1))+" mm")
	# An icon and its caption stay inside the key that holds them. On a screen
	# narrower than the strip was laid out for, "侧视" used to run into "斜视".
	for k in g.hud.overflow:
		check(false,note+" icon and caption spill out of "+str(k)+" "+str(g.hud.overflow[k]))
	check(g.hud.overflow.is_empty(),note+" every key holds its icon and caption")
	var strip=g.hud.drawn.keys().filter(func(k):return k in ["zoom_in","zoom_out","axis","oblique","camera"])
	for a in strip.size():
		for b in range(a+1,strip.size()):
			check(not g.hud.drawn[strip[a]].intersects(g.hud.drawn[strip[b]]),note+" sketch keys overlap "+str(strip[a])+" "+str(strip[b]))
	if g.step>=0:
		check(not g.board.intersects(g.rail) and not g.board.intersects(g.handle),note+" board clear of tray")
		check(not g.studio.rect.intersects(g.rail) and not g.studio.rect.intersects(g.handle),note+" sketch clear of tray")
		check(g.board.encloses(g.studio.rect),note+" sketch inside board")
		var cards=g.hud.regions.keys().filter(func(k):return k.begins_with("item/"))
		for a in cards.size():
			var ra:Rect2=g.hud.regions[cards[a]]
			check(g.rail.encloses(ra),note+" card inside tray "+cards[a])
			if g.hud.regions.has("advance"):
				check(not ra.intersects(g.hud.regions["advance"]),note+" card under button "+cards[a])
			for b in range(a+1,cards.size()):
				check(not ra.intersects(g.hud.regions[cards[b]]),note+" cards overlap "+cards[a]+" "+cards[b])

## The bundled fonts are subsets: any character they lack draws as an empty box.
## Wood tones of a thumbnail: orange or brown, never the paper, the ink or the jade.
func wood(c:Color) -> bool:
	return c.r>.45 and c.r>c.g+.06 and c.g>c.b+.04

## How many sampled pixels of a rect are wood: a card must show the piece it names.
func wood_count(r:Rect2) -> int:
	await pause(2)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var n=0
	for y in range(0,int(r.size.y),3):
		for x in range(0,int(r.size.x),3):
			var q=px(r.position+Vector2(x,y))
			if q.x<0 or q.y<0 or q.x>=img.get_width() or q.y>=img.get_height():
				continue
			if wood(img.get_pixel(int(q.x),int(q.y))):
				n+=1
	return n

## Every card of the tray, spent ones included, shows its piece, stays inside the
## tray and, once the stage is complete, clear of the forward button under it.
func cards_check(note:String) -> void:
	var cards=g.hud.card_rects()
	var order=g.plan.groups[g.step]
	check(cards.size()==order.size(),note+" every card drawn")
	for a in cards.size():
		check(await wood_count(cards[a])>8,note+" card shows its piece "+str(order[a]) if a<order.size() else note+" card shows its piece "+str(a))
		check(g.rail.encloses(cards[a]),note+" card inside tray "+str(a))
		if g.hud.regions.has("advance"):
			check(not cards[a].intersects(g.hud.regions["advance"]),note+" card clear of forward button "+str(a))
		for b in range(a+1,cards.size()):
			check(not cards[a].intersects(cards[b]),note+" cards overlap "+str(a)+" "+str(b))

## Controls work in canvas units; the screen holds window pixels. The stretch
## transform between them is not the identity on a phone-sized window.
func px(p:Vector2) -> Vector2:
	return root.get_final_transform()*p

## A coarse fingerprint of what is on screen inside a rect, to tell two joints apart.
func signature(r:Rect2) -> int:
	if r.size.x<=0:
		return 0
	await pause(3)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var at=px(r.position)
	var area=Rect2i(Vector2i(at),Vector2i(r.size*root.get_final_transform().get_scale())).intersection(Rect2i(Vector2i.ZERO,img.get_size()))
	var h=0
	for y in range(0,area.size.y,3):
		for x in range(0,area.size.x,3):
			var c=img.get_pixel(area.position.x+x,area.position.y+y)
			h=hash([h,c.r8,c.g8,c.b8])
	return h

## The colour on screen at a canvas position, once everything queued has been drawn.
func pixel(p:Vector2) -> Color:
	await pause(2)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var q=px(p)
	return img.get_pixel(clampi(int(q.x),0,img.get_width()-1),clampi(int(q.y),0,img.get_height()-1))

## The ink of a slot mark: jade at rest, a deeper green while the piece hovers over it.
func inked(c:Color,hex:String) -> bool:
	var d=c-Color(hex)
	return d.r*d.r+d.g*d.g+d.b*d.b<.004

## Mean colour of a rect on screen, to tell a pressed control from a resting one.
func tint(r:Rect2) -> Color:
	await pause(2)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var area=Rect2i(Vector2i(px(r.position)),Vector2i(r.size*root.get_final_transform().get_scale())).intersection(Rect2i(Vector2i.ZERO,img.get_size()))
	var sum=Vector3.ZERO
	var n=0
	for y in range(0,area.size.y,2):
		for x in range(0,area.size.x,2):
			var c=img.get_pixel(area.position.x+x,area.position.y+y)
			sum+=Vector3(c.r,c.g,c.b)
			n+=1
	return Color(sum.x/n,sum.y/n,sum.z/n) if n>0 else Color.BLACK

## Press a control and hold it: its drawing must change under the finger before
## anything fires, or a student cannot tell the touch landed. Then let go, which
## fires it like any tap.
func press(key:String,note:String) -> void:
	check(g.hud.regions.has(key),"control "+key)
	if not g.hud.regions.has(key):
		return
	var r:Rect2=g.hud.regions[key]
	var resting=await tint(r)
	down(0,r.get_center())
	var under=await tint(r)
	var changed=Vector3(under.r,under.g,under.b).distance_to(Vector3(resting.r,resting.g,resting.b))
	check(changed>.004,note+" changes colour under the finger "+str(snappedf(changed,.3)))
	check(g.hud.pointer.distance_to(r.get_center())<1.0,note+" is drawn at the finger")
	up(0,r.get_center())
	await pause(3)

## The vertical 材 15 dimension line of the first stage: the ink it carries across
## its width, in screen pixels, at one position of the line. However the renderer
## antialiases it, one stroke of a line weighs its own width.
func stroke_weight(p:Vector2,width:float) -> float:
	await pause(2)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var reach=int(ceil(width*2.0))+3
	var q=px(p)
	var v=Vector3(Color("946330").r,Color("946330").g,Color("946330").b)
	var bg=(img.get_pixel(int(q.x)+reach*2,int(q.y))+img.get_pixel(int(q.x)-reach*2,int(q.y)))*.5
	v-=Vector3(bg.r,bg.g,bg.b)
	var total=0.0
	for k in range(-reach,reach+1):
		var c=img.get_pixel(int(q.x)+k,int(q.y))
		total+=clampf((Vector3(c.r,c.g,c.b)-Vector3(bg.r,bg.g,bg.b)).dot(v)/v.dot(v),0.0,1.0)
	return total

## The same line weighed at eight sub-pixel positions and averaged. Measured on this
## renderer: one stroke carries its own width (a hair more for a line thinner than
## about 1.3 px), and the stroke repeated five times carries a third to a half
## more again. The limit sits between the two with room on either side.
func stroke_check() -> void:
	var s=g.studio
	var a=s.project(Vector3(-54,15,0))
	var b=s.project(Vector3(-54,0,0))
	check(s.rect.has_point(a) and s.rect.has_point(b),"dimension line on screen")
	if not (s.rect.has_point(a) and s.rect.has_point(b)):
		return
	var sc=root.get_final_transform().get_scale().x
	var width=1.14*g.hud.unit/5.5*sc
	var step=1.0/sc/8.0
	var ink=0.0
	for i in 8:
		ink+=await stroke_weight(s.project(Vector3(-54,7.5,0)),width)
		s.slide(Vector2(step,0))
		g.sync()
	g.action("camera")
	var mean=ink/8.0
	var limit=maxf(width*1.2,width+0.35)
	print("STROKE_INK mean=",snappedf(mean,.05)," line=",snappedf(width,.05)," limit=",snappedf(limit,.05))
	check(mean<limit,"dimension line painted once: "+str(snappedf(mean,.2))+" px of ink for a "+str(snappedf(width,.2))+" px line, limit "+str(snappedf(limit,.2)))

## What the student sees around a target while a piece is held and while it is
## dragged there: the marks are painted, the hovered one turns deep green and a
## caption appears above it. State alone cannot show any of this.
func marks_check(dest:Vector2) -> void:
	check(inked(await pixel(dest),"24685e"),"slot mark painted at the target")
	var above=Rect2(dest+Vector2(-g.mm(20.0),-g.mm(16.0)),Vector2(g.mm(40.0),g.mm(11.0)))
	var before=await signature(above)
	await carry("橑檐枋",dest)
	check(g.hover_slot==13,"piece hovers over the top member")
	check(inked(await pixel(dest),"0f7a60"),"hovered mark turns deep green")
	check(before!=await signature(above),"drop caption painted above the mark")
	await release(true)

## The fourth stage carries the joint close-up the desk shows in its spare tray
## cell. It follows the held card, the open detail sheet and the fitted piece,
## and nothing here changes the lesson: no fit, no camera move, no ink.
func study_check() -> void:
	var box=g.hud.study_box()
	var camera=g.studio.camera.transform
	check(g.study.current=="" and g.study.caption.is_empty(),"no joint shown while nothing is selected")
	check(g.plan.needed(3,"华头子",{}).size()==1 and g.plan.needed(3,"里转华栱",{}).is_empty(),"inner arm and nose are one card")
	await tap(centre("item/华头子"))
	check(g.held=="华头子" and g.study.current=="nose" and g.study.caption=="华头子卷瓣","joint follows the held card")
	var nose=await signature(box)
	await hit("unselect")
	check(g.study.current=="","unselect clears the joint")
	await tap(centre("item/下昂"))
	check(g.held=="下昂" and g.study.current=="ang","joint follows the next card")
	if box.size.x>0:
		check(g.rail.encloses(box),"joint inset inside the tray")
		for k in g.hud.regions.keys().filter(func(k):return k.begins_with("item/")):
			check(not box.intersects(g.hud.regions[k]),"joint inset clear of card "+k)
		check(nose!=await signature(box),"joint inset shows the current joint")
	# Hold on the card: the detail sheet names the piece and shows its joint large.
	var card=centre("item/下昂")
	down(0,card)
	await wait(0.6)
	up(0,card)
	await pause(3)
	check(g.dialog=="detail" and g.detail==46 and g.study.current=="ang","hold on a card opens its detail and joint")
	await shot("14_study")
	await hit("close")
	check(g.dialog=="" and g.held=="下昂" and g.study.current=="ang","closing the sheet keeps the held card's joint")
	await hit("unselect")
	check(g.held=="" and g.study.current=="","joint gone with the selection")
	check(g.studio.camera.transform==camera and g.history.size()==43,"joint view leaves the lesson untouched")

func audit_text() -> void:
	var sans:Font=load("res://assets/sans.ttf")
	var serif:Font=load("res://assets/serif.ttf")
	var missing=0
	var seen=""
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"):
			continue
		var src=FileAccess.get_file_as_string("res://scripts/"+f)
		var i=0
		while i<src.length():
			var c=src[i]
			if c=="#":
				while i<src.length() and src[i]!="\n":
					i+=1
			elif c=='"':
				i+=1
				while i<src.length() and src[i]!='"':
					if src[i]=="\\":
						i+=1
					else:
						var cp=src.unicode_at(i)
						if cp>=0x80 and not sans.has_char(cp) and not serif.has_char(cp):
							missing+=1
							seen+=src[i]
					i+=1
			i+=1
	check(missing==0,"font subset covers all UI text; missing: "+seen)
	print("TEXT_AUDIT missing=",missing)

func run() -> void:
	out=OS.get_environment("PUZUO_QA_DIR")
	tag=OS.get_environment("PUZUO_QA_TAG")
	if out!="":
		DirAccess.make_dir_recursive_absolute(out)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await pause(6)
	var phone=g.device.forced=="phone"
	check(g.device.touch and g.device.profile==(2 if phone else 1),"layout "+g.device.forced)
	check(not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"),"touch is not emulated as mouse")
	check(not ProjectSettings.get_setting("input_devices/pointing/android/enable_pan_and_scale_gestures"),"system pan/scale emulation off")
	# A desktop run reports the desktop's own orientation for this key, so the
	# configuration is read from the file the package is built from.
	check(FileAccess.get_file_as_string("res://project.godot").contains("handheld/orientation=4"),"sensor landscape in project.godot")
	check(g.plan.stages.map(func(a):return a.size())==[0,14,29,5,1],"stage counts")
	audit_text()
	layout_check("front")
	await shot("01_front")
	check(g.hud.regions.size()==1,"single entrance")
	await press("start","start button")
	check(g.step==0 and g.fitted.is_empty(),"start by touch")
	layout_check("axes")
	await stroke_check()
	await shot("02_axes")
	await hit("advance")
	check(g.step==1,"stage two")
	layout_check("tray")
	await shot("03_tray")
	# A card answers the finger the way a button does.
	await press("item/令栱","tray card")
	check(g.held=="令栱","card pressed and released selects it")
	await hit("unselect")
	check(g.held=="","card press leaves nothing held")
	if phone:
		# Push the model towards the lower left and pick a low, left-hand piece:
		# the section window must step aside from the mark the student is aiming at.
		await pinch(Vector2(-g.mm(28.0),g.mm(9.0)),1.0)
		await tap(centre("item/瓜子栱"))
		var aimed=g.hud.regions.has("mini") and g.hud.mini_rect().grow(g.mm(2.0)).has_point(anchor(1))
		check(g.held=="瓜子栱" and not aimed,"section window never covers the aimed mark")
		await shot("03b_window_clears")
		await hit("unselect")
		await pinch(Vector2(g.mm(28.0),-g.mm(9.0)),1.0)
	# ---- one finger turns the model, two fingers zoom and pan, nothing is fitted ----
	var blank_p=blank()
	await orbit(Vector2(-70,25))
	check(absf(g.studio.azimuth)>.2 and g.studio.elevation>.05,"one finger orbits")
	check(g.history.is_empty(),"orbit fits nothing")
	check(not inked(await pixel(anchor(13)),"24685e"),"no slot mark before a piece is chosen")
	var z0=g.studio.zoom
	var pan0=g.studio.pan
	await pinch(Vector2(-40,10),1.3)
	check(g.studio.zoom>z0,"pinch zooms")
	check(g.studio.pan!=pan0,"two fingers pan")
	check(g.history.is_empty(),"pinch fits nothing")
	await tap(centre("item/橑檐枋"))
	check(g.held=="橑檐枋","card tap selects")
	await pinch(Vector2(30,-8),0.8)
	check(g.held=="橑檐枋" and g.history.is_empty(),"pinch keeps selection, fits nothing")
	await hit("unselect")
	check(g.held=="","unselect by touch")
	check(not inked(await pixel(anchor(13)),"24685e"),"slot mark gone with the selection")
	# ---- the marks and the caption are painted, not merely switched on ----
	await tap(centre("item/橑檐枋"))
	await marks_check(anchor(13))
	check(g.history.is_empty(),"examining the marks fits nothing")
	await hit("unselect")
	# ---- a ring right at the edge of the sketch: the finger hangs over the edge ----
	# The judged point stands 13 mm left of the finger, so the finger leaves the board
	# when the ring is on its right edge. What turns green must then still fit, and a
	# finger further out must not be shown a snap it cannot use.
	g.studio.slide(Vector2(g.studio.rect.end.x-g.mm(3.0)-anchor(0).x,0))
	g.sync()
	check(g.studio.rect.has_point(anchor(0)) and not g.board.has_point(anchor(0)+Vector2(g.mm(13.0),0)),"ring moved to the right edge")
	var edge=g.history.size()
	await place_by_drag("泥道栱",anchor(0))
	check(g.history.size()==edge+1 and g.history.back()==0,"released with the finger over the edge, the piece fits")
	await hit("undo")
	await hit("unselect")
	check(g.history.is_empty() and g.held=="","edge fit undone")
	await carry("泥道栱",anchor(0)+Vector2(g.mm(12.0),0))
	check(g.hover_slot==-1 and not g.studio.ghost.visible,"no snap offered while the finger is far off the board")
	await release()
	check(g.history.is_empty() and g.warning!="" and g.held=="泥道栱","finger far off the board drops nothing")
	# The warning band takes the place of the selected band and its button, so the
	# back key is what clears the selection here.
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(g.held=="" and g.warning=="","back key clears the selection after a refused drop")
	g.action("camera")
	check(g.studio.pan==Vector2.ZERO,"side view restored")
	# ---- double tap on empty space restores the side view ----
	# The turn is written in millimetres: a fixed 50 px is shorter than the slop
	# (3 mm) on a small board, and the finger would be read as a tap.
	await orbit(Vector2(g.mm(4.0),-g.mm(1.2)))
	check(absf(g.studio.azimuth)>.2 or absf(g.studio.elevation)>.05,"rotated before reset")
	await tap(blank_p)
	await tap(blank_p)
	check(g.studio.azimuth==0 and g.studio.elevation==0 and g.studio.zoom==1 and g.studio.pan==Vector2.ZERO,"double tap restores side view")
	check(g.held=="" and g.inspect==-1,"double tap selects nothing")
	# ---- in the side view: misses, cancel, drop outside, second finger ----
	var before=g.history.size()
	var wrong=Vector2((anchor(0).x+anchor(1).x)*.5,(anchor(0).y+anchor(2).y)*.5)
	# On a small board the 4.2 mm rings reach the midpoint between four slots, so
	# "wrong" is the first of these points that no ring of the piece covers.
	var r=g.studio.rect
	for q in [wrong,Vector2(r.position.x+g.mm(6.0),r.position.y+g.mm(6.0)),Vector2(r.end.x-g.mm(6.0),r.position.y+g.mm(6.0)),blank_p]:
		if r.has_point(q) and off_slot("泥道栱",q):
			wrong=q
			break
	check(off_slot("泥道栱",wrong),"test point is not a slot")
	await carry("泥道栱",wrong)
	await release()
	check(g.history.size()==before and g.warning!="" and g.held=="泥道栱","wrong place refused, piece kept")
	check(not g.studio.ghost.visible and not g.dragging,"preview retired after miss")
	await carry("泥道栱",anchor(0))
	await release(true)
	check(g.history.size()==before and g.held=="泥道栱" and not g.dragging,"cancelled drag places nothing")
	await carry("泥道栱",anchor(0))
	await release(false,centre("item/瓜子栱"))
	check(g.history.size()==before and g.held=="泥道栱" and g.warning!="","drop outside board keeps piece")
	await carry("泥道栱",anchor(0))
	check(g.dragging,"drag before second finger")
	var q=g.studio.rect.get_center()
	down(1,q)
	await pause(1)
	check(not g.dragging and g.held=="泥道栱" and not g.studio.ghost.visible,"second finger cancels drag")
	drag(1,q+Vector2(30,0))
	await pause(1)
	up(1,q+Vector2(30,0))
	await pause(1)
	up(0,finger)
	await pause(3)
	check(g.history.size()==before,"two-finger gesture never fits")
	await hit("unselect")
	# ---- fits at a rotated view, both methods, lowest row included ----
	await orbit(Vector2(g.mm(3.0),g.mm(1.2)))
	check(g.studio.elevation!=0 and g.studio.azimuth!=0,"rotated view")
	await shot("04_rotated")
	var b0=await place_by_drag("橑檐枋",anchor(13),"04b_dragging")
	check(g.history.size()==b0+1 and g.history==[13],"drag fit at rotated view")
	var b1=await place_by_taps("泥道栱",anchor(0))
	check(g.history.size()==b1+1 and g.history==[13,0],"tap-tap fit, cross layer, lowest row")
	await shot("05_placed")
	# ---- tap a fitted piece: explanation; hold: detail sheet ----
	await tap(anchor(13))
	check(g.inspect==13 and g.held=="" and g.dialog=="","tap inspects")
	down(0,anchor(13))
	await wait(0.6)
	up(0,anchor(13))
	await pause(3)
	check(g.dialog=="detail" and g.detail==13 and g.history.size()==2,"hold opens detail")
	await shot("06_detail")
	await hit("close")
	check(g.dialog=="","detail closes")
	# ---- back key peels one layer at a time ----
	await tap(centre("item/柱头枋"))
	check(g.held=="柱头枋","selected for back test")
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(g.held=="" and g.step==1,"back clears selection")
	# ---- undo restores model and drawing ----
	await hit("undo")
	check(g.history==[13] and not g.fitted.has(0) and not g.studio.members[0].visible,"undo removes piece")
	check(not g.hud.drawing.thick,"drawing thin before cap")
	# ---- application pause cancels a drag in flight ----
	await carry("泥道栱",anchor(0))
	check(g.dragging,"drag before pause")
	g.notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
	check(not g.dragging and g.suspended and not g.studio.ghost.visible,"pause cancels drag")
	g.notification(MainLoop.NOTIFICATION_APPLICATION_RESUMED)
	check(not g.suspended,"resume")
	up(0,finger,true)
	await pause(2)
	await hit("unselect")
	check(g.history==[13],"pause placed nothing")
	# ---- finish stage two out of order, then the other stages at other angles ----
	await carry("泥道栱",anchor(0))
	await release()
	check(g.history.size()==2 and g.fitted.has(0),"refit after cancel")
	var placed0=fits
	await finish_stage()
	check(fits-placed0==12,"remaining twelve by touch")
	check(g.history.size()==14,"fourteen horizontal members")
	await cards_check("done")
	layout_check("done")
	await shot("07_stage2_done")
	await hit("advance")
	check(g.step==2,"stage three")
	layout_check("dou")
	await shot("08_stage3")
	await orbit(Vector2(g.mm(3.4),-g.mm(1.0)))
	await finish_stage()
	check(not g.finalised(),"no thick line yet")
	await cards_check("dou done")
	await hit("advance")
	check(g.step==3,"stage four")
	check(g.plan.groups[3]==["华栱","华头子","下昂","耍头","衬枋头"],"five longitudinal cards")
	layout_check("ang")
	await cards_check("ang")
	await shot("08b_stage4")
	await study_check()
	await orbit(Vector2(-g.mm(3.0),g.mm(1.3)))
	await finish_stage()
	check(g.study.current==g.plan.pieces[g.inspect].kind,"joint follows the fitted piece")
	await cards_check("ang done")
	await shot("08c_stage4_done")
	await hit("advance")
	check(g.step==4 and g.study.current=="","stage five")
	layout_check("cap")
	await shot("09_stage5")
	await orbit(Vector2(g.mm(3.0),-g.mm(1.2)))
	var h=g.history.size()
	await carry("盖斗板",anchor(13))
	await release()
	check(g.history.size()==h and not g.finalised() and not g.hud.drawing.thick and g.step==4,"cap in the wrong place leaves line thin")
	await place_by_taps("盖斗板",anchor(48))
	check(g.finalised() and g.fitted.size()==49 and g.hud.drawing.thick,"cap fitted, line thick")
	check(fits+3==49 and g.history.size()==49,"forty-nine pieces by touch")
	await shot("10_complete")
	# ---- section sketch: enlarge, fold, move ----
	await hit("mini")
	check(g.dialog=="sheet","tap enlarges sketch")
	await shot("11_sheet")
	await hit("close")
	if phone:
		var at0=g.mini_at
		var h0=centre("mini_drag")
		var shift=Vector2(-g.mm(20.0),-g.mm(8.0))
		down(0,h0)
		await pause(1)
		for k in range(1,7):
			drag(0,h0+shift*k/6.0)
		await pause(1)
		up(0,h0+shift)
		await pause(3)
		check(g.mini_at!=at0 and g.dialog=="" and g.history.size()==49,"sketch window moves")
		layout_check("moved")
		await hit("mini_fold")
		check(g.mini_hidden and not g.hud.regions.has("mini"),"sketch folds")
		await hit("mini_fold")
		check(not g.mini_hidden,"sketch unfolds")
		var wide=g.board.size.x
		await hit("drawer")
		check(not g.drawer and g.board.size.x>wide,"tray folds, sketch widens")
		layout_check("tray folded")
		await shot("12_tray_folded")
		await hit("drawer")
		check(g.drawer and g.board.size.x==wide,"tray unfolds")
	else:
		await hit("fold")
		check(g.folded,"sketch folds")
		await hit("fold")
		check(not g.folded,"sketch unfolds")
	await hit("help")
	check(g.dialog=="help","help opens")
	await shot("13_help")
	# ---- licences: the text sits inside the sheet and scrolls under a finger ----
	await hit("licences")
	check(g.dialog=="licences" and g.notices.visible,"licences open by touch")
	await pause(4)
	var sheet=Rect2(g.notices.position,g.notices.size)
	check(Rect2(Vector2.ZERO,g.size).encloses(sheet),"licence text on screen")
	if g.hud.regions.has("dismiss") and g.hud.regions.has("close"):
		check(not sheet.intersects(g.hud.regions["dismiss"]),"licence text clear of the close icon")
		check(not sheet.intersects(g.hud.regions["close"]),"licence text clear of the back button")
		check(sheet.position.y>=g.hud.regions["dismiss"].end.y,"licence text starts below the title")
	var bar:ScrollBar=g.notices.get_v_scroll_bar()
	check(bar.max_value-bar.page>g.mm(20.0),"licence text is long enough to scroll")
	var v0=bar.value
	var from=sheet.get_center()
	down(0,from)
	await pause(1)
	for k in range(1,7):
		drag(0,from+Vector2(0,-g.mm(20.0))*k/6.0)
	up(0,from+Vector2(0,-g.mm(20.0)))
	await pause(3)
	check(bar.value>v0,"finger drag scrolls the licence text "+str(snappedf(bar.value-v0,.1)))
	check(g.dialog=="licences" and g.finalised() and g.history.size()==49,"scrolling changes nothing else")
	await shot("13b_licences")
	await hit("dismiss")
	check(g.dialog=="","licences close by touch")
	# ---- undo after completion, then replay ----
	await hit("undo")
	check(not g.finalised() and not g.hud.drawing.thick and g.step==4,"undo after cap")
	await place_by_taps("盖斗板",anchor(48))
	check(g.finalised(),"cap again")
	await hit("restart")
	check(g.dialog=="restart","restart asks")
	await hit("accept")
	check(g.step==0 and g.fitted.is_empty(),"play again")
	# ---- window size change keeps the layout sound ----
	var old=root.size
	root.size=Vector2i(int(old.x*.78),int(old.y*.82))
	await pause(8)
	layout_check("resized")
	root.size=old
	await pause(8)
	layout_check("restored")
	g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(g.step==-1,"back on a fresh lesson goes home")
	print("TOUCH_DONE profile=",g.device.forced," fits=",fits," checks=",checks," failures=",failed," backend=",DisplayServer.get_name())
	g.free()
	quit(1 if failed>0 else 0)
