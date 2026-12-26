extends "res://scripts/paper.gd"

var lesson
const Sheet=preload("res://scripts/sheet.gd")
var drawing=Sheet.new()

func _thumb_polygon(points:Array,colour:Color,outline:Color) -> void:
	if points.size()<3:
		return
	var p=PackedVector2Array(points)
	draw_colored_polygon(p,colour)
	p.append(p[0])
	draw_polyline(p,outline,1.04,true)

func _print_piece(d:Dictionary,at:Vector2,s:float=1.0) -> void:
	# Isometric study of the same profile. Volumes are exaggerated for legibility.
	var top=Color("ecc78f")
	var mid=Color("c68854")
	var dark=Color("965334")
	var ink=Color("79442a")
	var p=[]
	var lift=Vector2(-6,-5)*s
	match d.kind:
		"gong":
			var w=clampf(d.span*.34,21,33)
			p=[[-w,-6],[-w+10,-6],[-w+12,-4],[-7,-4],[-5,-6],[5,-6],[7,-4],[w-12,-4],[w-10,-6],[w,-6],[w,0],[w-3,4],[w-8,7],[-w+8,7],[-w+3,4],[-w,0]]
		"dou":
			p=[[-15,-9],[-6,-9],[-6,-3],[6,-3],[6,-9],[15,-9],[15,1],[11,8],[-11,8],[-15,1]]
			if d.title=="散枓":
				s*=.81
			elif d.title=="栌枓":
				s*=1.25
		"fang":
			p=[[-29,-6],[29,-6],[29,7],[-29,7]]
			if d.title=="橑檐枋":
				p[0]=[-29,-9]
			if d.title=="压槽枋":
				p=[[-25,-9],[25,-9],[25,9],[-25,9]]
		_:
			var bounds=Rect2(d.outline[0],Vector2.ZERO)
			for pt in d.outline:
				bounds=bounds.expand(pt)
			var k=minf(60.0/maxf(1,bounds.size.x),24.0/maxf(1,bounds.size.y))
			for pt in d.outline:
				var q=(pt-bounds.get_center())*Vector2(k,-k)
				p.append([q.x,q.y])
	var a=[]
	var b=[]
	for v in p:
		var pt=at+Vector2(v[0],v[1]-.125*v[0])*s-lift*.5
		a.append(pt)
		b.append(pt+lift)
	_thumb_polygon(b,top,ink)
	for i in p.size():
		var j=(i+1)%p.size()
		var diff=a[j]-a[i]
		if absf(diff.cross(lift))<.01:
			continue
		_thumb_polygon([a[i],a[j],b[j],b[i]],dark if absf(diff.y)>absf(diff.x) else top,ink)
	_thumb_polygon(a,mid,ink)
	if d.kind=="dou":
		line(a[-1],a[6],ink)
	if d.kind in ["fang","gong"]:
		line(at+Vector2(-14,5)*s,at+Vector2(21,.7)*s,Color("a26340"),.85)

func _anchor(id:int) -> Vector2:
	return lesson.studio.project(lesson.plan.pieces[id].pivot)

func _wire(id:int,accent:Color,alpha:float,delta:Vector2=Vector2.ZERO) -> void:
	var d=lesson.plan.pieces[id]
	var a=PackedVector2Array()
	var b=PackedVector2Array()
	var f=lesson.studio.rect
	for pos in d.outline:
		var left=lesson.studio.project(Vector3(pos.x,pos.y,d.pivot.z+d.span*.5))+delta
		var right=lesson.studio.project(Vector3(pos.x,pos.y,d.pivot.z-d.span*.5))+delta
		if not f.has_point(left) or not f.has_point(right):
			return
		a.append(left)
		b.append(right)
	if absf(lesson.studio.camera.transform.basis.z.z)>.004:
		draw_colored_polygon(a,Color(accent,alpha*.19))
	if a[0].distance_to(b[0])>2:
		for i in a.size():
			line(a[i],b[i],Color(accent,alpha*.56),1)
		b.append(b[0])
		draw_polyline(b,Color(accent,alpha*.62),1.5,true)
	a.append(a[0])
	draw_polyline(a,Color(accent,alpha),2,true)

func axes_legend() -> void:
	var c=lesson.studio
	if not lesson.axis:
		return
	var side=absf(c.azimuth)<.015 and absf(c.elevation)<.015
	if side:
		for i in range(5):
			var p=c.project(Vector3((i-2)*30,94,0))
			var label=lesson.plan.COLUMN[i]
			if c.rect.grow(0).has_point(p-Vector2(0,21)):
				var ink=CIN if i==2 else FAINT
				center(label,Rect2(p-Vector2(40,32),Vector2(80,28)),17,ink,SERIF)
				diamond(p,3,ink)
		if lesson.step==0:
			_dimensions()
	if lesson.step>0 and not lesson.completed():
		for i in lesson.plan.stages[lesson.step]:
			if lesson.fitted.has(i):
				continue
			var d=lesson.plan.pieces[i]
			var pos=c.project(d.pivot)
			if not c.rect.grow(-9).has_point(pos):
				continue
			if lesson.step==1 and side:
				var tl=c.project(Vector3(d.outline[-1].x,d.high,0))
				var br=c.project(Vector3(d.outline[1].x,d.low,0))
				if c.rect.encloses(Rect2(tl,br-tl)):
					draw_rect(Rect2(tl,br-tl),Color("b79359",.09))
					var pts=[tl,Vector2(br.x,tl.y),br,Vector2(tl.x,br.y)]
					for j in 4:
						draw_dashed_line(pts[j],pts[(j+1)%4],Color("a38b655e"),1,5)
			if lesson.step==2 and d.pivot.z!=0 and side:
				continue
			draw_circle(pos,4,Color("fffaed",.89))
			draw_circle(pos,3,Color("857459",.78),false,1.35,true)

func _dimensions() -> void:
	var c=lesson.studio
	var a=c.project(Vector3(-60,85,0))
	var b=c.project(Vector3(-30,85,0))
	var base=c.project(Vector3(-54,15,0))
	var top=c.project(Vector3(-54,0,0))
	var mid=c.project(Vector3(-54,21,0))
	if not c.rect.grow(-14).has_point(a) or not c.rect.grow(-20).has_point(top):
		return
	for br in [[a,b],[base,top],[base,mid]]:
		line(br[0],br[1],OCHRE,1.14)
		for v in br:
			line(v-Vector2(3,-4),v+Vector2(3,-4),OCHRE,1.45)
	var r=Rect2((a+b)*.5-Vector2(31,12),Vector2(62,24))
	box(r,Color("faf5e9"))
	center("30 分",r,15,OCHRE)
	for k in [base,top,mid]:
		line(k+Vector2.RIGHT*5,Vector2(c.project(Vector3(-24,0,0)).x,k.y),Color(RULE,.77),.87)
	center("材 15",Rect2((base+top)*.5-Vector2(62,13),Vector2(57,26)),16,OCHRE)
	center("契 6",Rect2((base+mid)*.5-Vector2(61,13),Vector2(57,26)),16,OCHRE)

func _relation() -> void:
	# The outer second bearing is supported by the ang itself, not by its tip.
	var selected=lesson.plan.pieces[lesson.inspect]
	var partner=""
	if selected.kind=="ang":
		partner="nose"
	elif selected.kind=="dou" and selected.col==2 and selected.row==2 and selected.pivot.z==0:
		partner="ang"
	elif selected.kind=="nose":
		partner="ang"
	else:
		return
	for i in lesson.plan.stages[3]:
		var d=lesson.plan.pieces[i]
		if d.kind!=partner or not lesson.fitted.has(i):
			continue
		var pos=_anchor(i)
		var screen=lesson.studio.rect
		var target=pos+Vector2(85,66)
		if target.x+55>screen.end.x:
			target.x=pos.x-85
		if target.y+24>screen.end.y-50:
			target.y=pos.y-66
		if not screen.grow(-37).has_point(pos) or not screen.grow(-50).has_point(target):
			return
		var r=Rect2(target-Vector2(46,18),Vector2(92,36))
		line(pos,target,JADE,1.65)
		draw_circle(pos,6,IVORY)
		draw_circle(pos,4,JADE)
		box(r,IVORY,JADE,4)
		center(d.title,r,17,JADE,SERIF)

func targets() -> void:
	var c=lesson.studio
	if lesson.step<1:
		return
	if lesson.inspect>=0 and not lesson.dragging:
		var id=lesson.inspect
		var ip=_anchor(id)
		if c.rect.grow(-18).has_point(ip):
			_wire(id,CIN,.93)
			if lesson.anim<1 and id==lesson.last_fit:
				var a=lesson.anim
				draw_circle(ip,17+a*32,Color(CIN,1-a),false,2.4,true)
	if lesson.held=="":
		return
	var marked=[]
	for i in lesson.slots():
		var pos=_anchor(i)
		var hot=i==lesson.hover_slot
		if not c.rect.grow(-8).has_point(pos):
			continue
		if not hot and marked.any(func(p):return p.distance_to(pos)<10):
			continue
		marked.append(pos)
		if (lesson.hint or lesson.warning!="" or hot) and not (hot and lesson.dragging):
			_wire(i,JADE,.96 if hot else .65)
		var strong=lesson.hint or hot or lesson.warning!=""
		var co=JADE if not hot else Color("0f7a60")
		var r=16.0 if strong else 10.0
		draw_circle(pos,r+2,Color(IVORY,.87),true,-1,true)
		draw_circle(pos,r,Color(co,.25 if strong else .095),true,-1,true)
		draw_circle(pos,r,co,false,1.9,true)
		diamond(pos,4.5 if not hot else 6,co)
		if strong:
			for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				line(pos+v*(r-4),pos+v*(r+5),co,1.7)
	if lesson.dragging:
		var mouse=lesson.cursor
		var hot=lesson.hover_slot!=-1
		var id=lesson.hover_slot if hot else lesson.slots()[0]
		var r=Rect2(mouse+Vector2(15,-56),Vector2(172,50))
		r.position=r.position.clamp(Vector2(8,8),size-r.size-Vector2(8,8))
		box(r,IVORY,JADE if hot else RULE,5,1,4)
		_print_piece(lesson.plan.pieces[id],r.position+Vector2(33,25),.78)
		center("松手落位" if hot else lesson.held,Rect2(r.position+Vector2(68,0),Vector2(96,50)),17,JADE if hot else INK,SERIF)
