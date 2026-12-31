extends Control
## Ink, typography and small line icons shared by the lesson and projection.
const INK=Color("203f3b")
const JADE=Color("24685e")
const FAINT=Color("57736b")
const MUTE=Color("756e5e")
const OCHRE=Color("946330")
const RULE=Color("cbbaa0")
const CIN=Color("a23a26")
const IVORY=Color("fffbef")
const SHEET=Color("fbf6e8")
const PAGE=Color("fffaf0")
const SERIF=preload("res://assets/serif.ttf")
const SANS=preload("res://assets/sans.ttf")
const BRUSH=preload("res://assets/brush.ttf")
const SEAL=preload("res://assets/seal.svg")
var regions:Dictionary={}
var styles:Dictionary={}
var drawn:Dictionary={}         # every control's rect as painted, before the reach grows it
var overflow:Dictionary={}      # controls whose icon and caption are wider than the control
# Touch drawing. On a phone there is no mouse: the pressed state follows the finger,
# and every control is guaranteed a minimum physical size under the fingertip.
var pointer := Vector2(-1e5,-1e5)
var touch := false
var reach := 0.0             # minimum hit size in canvas units, 0 keeps the drawn rect
var unit := 5.5              # canvas units per design unit (5.5 keeps desktop proportions)

func _pointer() -> Vector2:
	return pointer if touch else get_local_mouse_position()

func _reach(r:Rect2) -> Rect2:
	if reach<=0:
		return r
	var grow=Vector2(maxf(0.0,reach-r.size.x),maxf(0.0,reach-r.size.y))*.5
	return r.grow_individual(grow.x,grow.y,grow.x,grow.y)

## Start the frame's list of controls over (a modal sheet does this for the page under it).
func _forget() -> void:
	regions.clear()
	drawn.clear()
	overflow.clear()

## Type size in canvas units: desktop keeps the original pixels, touch scales the
## same size by physical millimetres so it reads the same on every screen.
func _fs(px:int) -> int:
	return int(roundf(px*unit/5.5)) if touch else px

## Line widths and radii scale with type so drawings keep their proportions.
func _u(v:Variant) -> Variant:
	return v*(unit/5.5) if touch else v

func box(r:Rect2,fill:Color,line:=Color.TRANSPARENT,radius:=0,stroke:=1,blur:=0) -> void:
	if radius==0 and blur==0:
		if fill.a>0:
			draw_rect(r,fill)
		if line.a>0:
			draw_rect(r,line,false,stroke,true)
		return
	var key=[fill,line,radius,stroke,blur]
	if not styles.has(key):
		var st=StyleBoxFlat.new()
		st.bg_color=fill
		st.set_corner_radius_all(radius)
		st.border_color=line
		st.set_border_width_all(stroke if line.a>0 else 0)
		st.shadow_color=Color(.22,.14,.04,.105)
		st.shadow_size=blur
		st.shadow_offset=Vector2(0,blur*.32)
		styles[key]=st
	draw_style_box(styles[key],r)

func line(a:Vector2,b:Vector2,col:Color,w:=1.0) -> void:
	draw_line(a,b,col,w,true)

func text(s:String,x:float,y:float,px:int=18,col:Color=INK,font:Font=SANS,w:float=-1,align:int=0) -> void:
	var a=HORIZONTAL_ALIGNMENT_LEFT if align==0 else (HORIZONTAL_ALIGNMENT_CENTER if align==1 else HORIZONTAL_ALIGNMENT_RIGHT)
	var offset=font.get_ascent(px)
	draw_string(font,Vector2(x,round(y+offset)),s,a,w,px,col)

func center(s:String,r:Rect2,px:int=18,col:Color=INK,font:Font=SANS) -> void:
	text(s,r.position.x,r.get_center().y-font.get_height(px)*.5,px,col,font,r.size.x,1)

func para(s:String,x:float,y:float,w:float,px:int=17,col:Color=FAINT,spacing:=6,font:Font=SANS) -> float:
	var row=""
	var yy=y
	for c in s:
		if c=="\n" or (font.get_string_size(row+c,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w and not c in ["，","。","、","？","！","。","）","」"]):
			text(row,x,yy,px,col,font)
			yy+=px+spacing
			row=""
		if c!="\n":
			row+=c
	if row!="":
		text(row,x,yy,px,col,font)
		yy+=px+spacing
	return yy

func polyline_at(origin:Vector2,pts:Array,col:Color,thick:float) -> void:
	var arr=PackedVector2Array()
	for p in pts:
		arr.append(origin+p)
	draw_polyline(arr,col,thick,true)

func diamond(c:Vector2,r:float,col:Color) -> void:
	draw_colored_polygon([c+Vector2.UP*r,c+Vector2.RIGHT*r,c+Vector2.DOWN*r,c+Vector2.LEFT*r],col)

func motif(r:Rect2,col:Color,d:float=15) -> void:
	for i in [-1,1]:
		for j in [-1,1]:
			var p=r.get_center()+r.size*Vector2(i,j)*.5
			var a=-i*Vector2.RIGHT
			var b=-j*Vector2.DOWN
			polyline_at(p,[a*d,Vector2.ZERO,b*d],col,1.3)
			polyline_at(p,[a*d*.60+b*4,(a+b)*4,b*d*.60+a*4],col,1.0)

func icon(key:String,c:Vector2,co:Color,w:float=1.8) -> void:
	var dx=Vector2.RIGHT
	var dy=Vector2.DOWN
	match key:
		"next","back","prev":
			var m=1 if key=="next" else -1
			line(c-dx*10*m,c+dx*10*m,co,w)
			polyline_at(c,[dx*3*m-dy*7,dx*10*m,dx*3*m+dy*7],co,w)
		"zoom_in","zoom_out":
			draw_arc(c-Vector2(2,2),7,0,TAU,30,co,w,true)
			line(c+dx*3+dy*3,c+dx*10+dy*10,co,w)
			line(c+Vector2(-6,-2),c+Vector2(2,-2),co,w)
			if key=="zoom_in":
				line(c+Vector2(-2,-6),c+Vector2(-2,2),co,w)
		"undo","reset":
			draw_arc(c+dx,8,-2.74,1.99,36,co,w,true)
			polyline_at(c,[Vector2(-8,-10),Vector2(-8,-2),Vector2(0,-2)],co,w)
		"check":
			polyline_at(c,[Vector2(-7,0),Vector2(-2,5),Vector2(8,-6)],co,w+1)
		"loupe","frame","expand":
			for i in [-1,1]:
				for j in [-1,1]:
					var p=c+Vector2(i,j)*8.0
					polyline_at(p,[-i*dx*5,Vector2.ZERO,-j*dy*5],co,w)
			if key=="frame":
				draw_circle(c,3,co)
		"close","min":
			for j in [-1,1]:
				var v = Vector2(7,j*7 if key=="close" else 0)
				line(c-v,c+v,co,w)
		"cube":
			var a=Vector2(9,5)
			var b=Vector2(-9,5)
			polyline_at(c,[-a,-a-b,-b,a,b+a,b,-a],co,w)
			polyline_at(c,[-a,Vector2.ZERO,-b],co,w)
			line(c,c+b+a,co,w)
		"axes":
			for d in [-6,0,6]:
				line(c+Vector2(d,-9),c+Vector2(d,9),co,1.35)
				line(c+Vector2(-9,d),c+Vector2(9,d),co,1.35)
		"hint":
			draw_arc(c-Vector2(0,3),7,PI*.31,PI*2.69,30,co,w,true)
			for y in [5,9]:
				line(c+Vector2(-3,y),c+Vector2(3,y),co,w)
		"help":
			draw_arc(c,10,0,TAU,34,co,w,true)
			center("?",Rect2(c-Vector2(10,11),Vector2(20,21)),16,co,SERIF)
		"home":
			polyline_at(c,[Vector2(-11,0),Vector2(0,-9),Vector2(11,0)],co,w)
			polyline_at(c,[Vector2(-8,-1),Vector2(-8,8),Vector2(8,8),Vector2(8,-1)],co,w)
			line(c+Vector2(0,8),c+Vector2(0,1),co,w)
		"side":
			draw_rect(Rect2(c-Vector2(9,7),Vector2(18,14)),co,false,w)
			line(c-Vector2(0,10),c+Vector2(0,10),co,1.3)
		"file":
			draw_rect(Rect2(c-Vector2(8,10),Vector2(16,20)),co,false,w)
			for a in [-5,0,5]:
				line(c+Vector2(-4,a),c+Vector2(4,a),co,1.3)
		"orbit":
			draw_arc(c,8,0,TAU,32,co,1.3,true)
			var arr=PackedVector2Array()
			for i in 31:
				arr.append(c+Vector2.from_angle(TAU*i/30)*Vector2(13,4))
			draw_polyline(arr,co,1.2,true)

func button(id:String,r:Rect2,caption:String,symbol:String="",state:String="",enabled:=true,sz:int=17) -> void:
	if enabled:
		regions[id]=_reach(r)
	drawn[id]=r
	var hot=enabled and r.has_point(_pointer())
	sz=_fs(sz)
	var bg=Color.TRANSPARENT
	var border=Color.TRANSPARENT
	var fg=INK
	if state=="cta" or state=="teal":
		bg=(CIN if state=="cta" else JADE).lightened(.09 if hot else 0.0)
		fg=IVORY
	elif state=="on":
		bg=Color("e2ebe0")
		border=Color("8ba99a")
		fg=JADE
	elif state=="plain":
		fg=(CIN if hot else FAINT)
	else:
		bg=IVORY if not hot else Color("f4eddb")
		border=RULE if not hot else OCHRE
	if not enabled:
		fg=Color("9a978b")
		bg=Color("ece8dc") if state!="plain" else Color.TRANSPARENT
		border=Color(RULE,.45) if state!="plain" else Color.TRANSPARENT
	box(r,bg,border,5,1,0)
	var ofs=0.0
	var face:Font=SERIF if state in ["cta","teal"] else SANS
	if not symbol.is_empty():
		var length=face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
		# The icon spans nine units either side of its centre and the caption box is
		# shifted 13 units, so an icon plus its caption takes the caption and 27 units.
		# A control narrower than that, with a unit to spare at each end, is on record
		# for the layout tests: the phone sketch strip used to let the caption of one
		# key run into the next on a screen narrower than it was laid out for.
		if not caption.is_empty() and length+_u(31.0)>r.size.x:
			overflow[id]=r
		var a=r.get_center()
		if not caption.is_empty():
			a.x-=length*.5+_u(5)
			ofs=_u(13)
			if symbol=="next":
				a.x=r.get_center().x+length*.5+_u(5)
				ofs=-_u(14)
		_icon(symbol,a,fg)
	if not caption.is_empty():
		center(caption,Rect2(r.position+Vector2(ofs,0),r.size),sz,fg,face)
	if state=="cta" and r.size.y>54:
		draw_rect(r.grow(-5),Color("efc48c"),false,1)
		motif(r.grow(-8),Color("f4d5a6"),13)

## Icons drawn at the same physical size as the text next to them.
func _icon(key:String,c:Vector2,co:Color,w:float=1.8) -> void:
	var k=unit/5.5 if touch else 1.0
	if k==1.0:
		icon(key,c,co,w)
		return
	draw_set_transform(c,0.0,Vector2(k,k))
	icon(key,Vector2.ZERO,co,w)
	draw_set_transform(Vector2.ZERO)
