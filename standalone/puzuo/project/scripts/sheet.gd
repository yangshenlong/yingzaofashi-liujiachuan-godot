extends RefCounted
## Fixed side view. Independent of the camera basis and of the order of fitting.
var page
var focus:Vector2
var unit:float
var thick:bool
var large:bool
var active:int
var curve:float

func _xy(pt:Vector2) -> Vector2:
	return focus+Vector2(pt.x,40-pt.y)*unit

func _stroke(a:Vector2,b:Vector2,c:Color,w:float) -> void:
	page.line(_xy(a),_xy(b),c,w)

func _ring(poly:PackedVector2Array,c:Color,w:float,fill:Color) -> void:
	var out=PackedVector2Array()
	for p in poly:
		out.append(_xy(p))
	if fill.a>0:
		page.draw_colored_polygon(out,fill)
	out.append(out[0])
	page.draw_polyline(out,c,w,true)

func paint(paper,rect:Rect2,pattern,fitted:Dictionary,selected:int,enlarged:bool,finished:bool,with_grid:=true,weight:=1.0) -> void:
	page=paper
	large=enlarged
	thick=finished
	active=selected
	focus=rect.get_center()
	unit=minf(rect.size.x/189.0,rect.size.y/124.0)
	# Phone windows draw the same sheet larger; weight keeps the lines readable there.
	curve=(1.6 if large else .98)*weight
	var ink=Color("303c39")
	var axis=Color("a6a595") if large else Color("c3bfad")
	var guide=(1.0 if large else .75)*weight
	if with_grid:
		for x in [-60,-30,0,30,60]:
			_stroke(Vector2(x,-15 if x==0 else (11 if abs(x)==30 else 32)),Vector2(x,99),axis,guide)
		for y in [0,15,21,36,42,57,63,78]:
			var l=clampf(19+30*floor((y+6)/21.0),19,77)
			_stroke(Vector2(-l,y),Vector2(l,y),axis,guide)
	# Long members lie behind the section. Cross-sections stay legible in front.
	for kind in ["hua","nose","shua","ang","chen","cap"]:
		for i in pattern.stages[4 if kind=="cap" else 3]:
			var d=pattern.pieces[i]
			if not fitted.has(i) or d.kind!=kind:
				continue
			var co=page.CIN if i==active else ink
			for path in d.profiles:
				_ring(path,co,curve,page.IVORY)
			if kind=="cap":
				for x in [-25,25]:
					_stroke(Vector2(x,78),Vector2(x,79.5),co,curve)
			if kind=="shua":
				for a in [-1,1]:
					_stroke(Vector2(81*a,44),Vector2(82.6*a,57),co,curve*.86)
	var seen={}
	for i in pattern.stages[2]:
		if not fitted.has(i):
			continue
		var d=pattern.pieces[i]
		var label=Vector2i(d.col,d.row)
		# A pair at the transverse ends projects to one mark. Prefer the centre.
		if seen.has(label) and i!=active:
			continue
		seen[label]=true
		var co=page.CIN if i==active else ink
		_ring(d.outline,co,curve,page.IVORY)
		var x=d.pivot.x
		var y=d.bed-d.base/3.0
		_stroke(Vector2(x-d.width*.5,y),Vector2(x+d.width*.5,y),co,curve)
	for i in pattern.stages[1]:
		if not fitted.has(i):
			continue
		var d=pattern.pieces[i]
		var co=page.CIN if i==active else ink
		var cut_width=curve*(2.45 if large else 1.87) if thick else curve
		_ring(d.outline,co,cut_width,Color("fffaf0") if active!=i else Color("f9debf"))
	page=null
