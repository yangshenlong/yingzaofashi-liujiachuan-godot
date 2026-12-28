extends "res://scripts/paper.gd"

var lesson
const Sheet=preload("res://scripts/sheet.gd")
var drawing=Sheet.new()

func _thumb_polygon(points:Array,colour:Color,outline:Color) -> void:
	if points.size()<3:
		return
	# The milled profiles carry points a fraction of a pixel apart once a thumbnail
	# is scaled down to a phone card, and the triangulator rejects those. Merge
	# anything closer than a third of a pixel, and fall back to the ink outline alone
	# for a face that is still too cramped to fill.
	var q=PackedVector2Array()
	for i in points.size():
		var p:Vector2=points[i]
		if q.is_empty() or q[-1].distance_to(p)>.34:
			q.append(p)
	while q.size()>2 and q[0].distance_to(q[-1])<=.34:
		q.remove_at(q.size()-1)
	if q.size()<3:
		return
	if not Geometry2D.triangulate_polygon(q).is_empty():
		draw_colored_polygon(q,colour)
	q.append(q[0])
	draw_polyline(q,outline,1.04,true)

func _print_piece(d:Dictionary,at:Vector2,s:float=1.0) -> void:
	# Isometric study of the same profile. Volumes are exaggerated for legibility.
	var top=Color("ecc78f")
	var mid=Color("c68854")
	var dark=Color("965334")
	var ink=Color("79442a")
	var p=[]
	var contours=[]
	var lift=Vector2(-6,-5)*s
	match d.kind:
		"gong":
			var w=clampf(d.span*.34,21,33)
			p=[[-w,-6],[-w+10,-6],[-w+12,-4],[-7,-4],[-5,-6],[-3,-6],[-3,2],[3,2],[3,-6],[5,-6],[7,-4],[w-12,-4],[w-10,-6],[w,-6],[w,0],[w-3,4],[w-8,7],[-w+8,7],[-w+3,4],[-w,0]]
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
			for path in d.profiles:
				for pt in path:
					bounds=bounds.expand(pt)
			var k=minf(60.0/maxf(1,bounds.size.x),24.0/maxf(1,bounds.size.y))
			for path in d.profiles:
				var panel=[]
				for pt in path:
					var q=(pt-bounds.get_center())*Vector2(k,-k)
					panel.append([q.x,q.y])
				contours.append(panel)
	if contours.is_empty():
		contours.append(p)
	for panel in contours:
		_print_profile(d,panel,at,s,lift,top,mid,dark,ink)

func _print_profile(d:Dictionary,p:Array,at:Vector2,s:float,lift:Vector2,top:Color,mid:Color,dark:Color,ink:Color) -> void:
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

func _wire(id:int,accent:Color,alpha:float) -> void:
	# Screen-space edges of the actual fitted part. Reuse the same mesh for
	# split ends, mortises and boards at any camera orientation.
	var d=lesson.plan.pieces[id]
	var camera=lesson.studio
	var view=camera.camera.transform.basis.z
	var edges:PackedVector3Array=d.edges
	var segments=PackedVector2Array()
	for k in range(0,edges.size(),4):
		var near_a=edges[k+2].dot(view)>.0001
		var near_b=edges[k+3].dot(view)>.0001
		if near_a==near_b:
			continue
		var a=camera.project(edges[k])
		var b=camera.project(edges[k+1])
		if camera.rect.has_point(a) and camera.rect.has_point(b) and a.distance_squared_to(b)>.09:
			segments.append(a)
			segments.append(b)
	if not segments.is_empty():
		draw_multiline(segments,Color(accent,alpha),1.65,true)

func axes_legend() -> void:
	var c=lesson.studio
	if not lesson.axis:
		return
	var side=absf(c.azimuth)<.015 and absf(c.elevation)<.015
	if side:
		for i in range(5):
			var p=c.project(Vector3((i-2)*30,99,0))
			var label=lesson.plan.COLUMN[i]
			var ink=CIN if i==2 else FAINT
			var fs=_fs(17)
			var lift=Vector2(0,21)
			var band=Rect2(p-_u(Vector2(40,32)),_u(Vector2(80,28)))
			if touch:
				# Three characters have to fit inside one 30 分 column pitch, and the
				# label hugs the top of the model so it stays clear of the tool strip.
				fs=minf(fs,int(30.0*c.rect.size.y/c.camera.size*.28))
				lift=Vector2(0,fs*1.1)
				band=Rect2(p.x-_u(40),p.y-fs*1.45,_u(80),fs*1.2)
			if c.rect.grow(0).has_point(p-(lift if touch else _u(lift))):
				center(label,band,fs,ink,SERIF)
				diamond(p,_u(3),ink)
		# Once for the whole legend, not once per column: the same stroke painted
		# five times over reads as a thick, fuzzy line.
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
				var tl=c.project(Vector3(d.pivot.x-d.width*.5,d.high,0))
				var br=c.project(Vector3(d.pivot.x+d.width*.5,d.low,0))
				if c.rect.encloses(Rect2(tl,br-tl)):
					var pts=PackedVector2Array()
					for v in d.outline:
						pts.append(c.project(Vector3(v.x,v.y,0)))
					draw_colored_polygon(pts,Color("b79359",.09))
					for j in pts.size():
						draw_dashed_line(pts[j],pts[(j+1)%pts.size()],Color("a38b655e"),_u(1),_u(5))
			if lesson.step==2 and d.title=="散枓" and side:
				continue
			draw_circle(pos,_u(4),Color("fffaed",.89))
			draw_circle(pos,_u(3),Color("857459",.78),false,_u(1.35),true)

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
		line(br[0],br[1],OCHRE,_u(1.14))
		for v in br:
			line(v-_u(Vector2(-3,4)),v+_u(Vector2(3,-4)),OCHRE,_u(1.45))
	var fs=_fs(15)
	var r=Rect2((a+b)*.5-_u(Vector2(31,12)),_u(Vector2(62,24)))
	box(r,Color("faf5e9"))
	center("30 分",r,fs,OCHRE)
	for k in [base,top,mid]:
		line(k+_u(Vector2(5,0)),Vector2(c.project(Vector3(-24,0,0)).x,k.y),Color(RULE,.77),_u(.87))
	var fs2=_fs(16)
	center("材 15",Rect2((base+top)*.5-_u(Vector2(62,13)),_u(Vector2(57,26))),fs2,OCHRE)
	center("栔 6",Rect2((base+mid)*.5-_u(Vector2(61,13)),_u(Vector2(57,26))),fs2,OCHRE)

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
	elif selected.kind=="chen":
		partner="shua"
	elif selected.kind=="shua":
		partner="chen"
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
		var fs=_fs(17)
		var r=Rect2(target-_u(Vector2(46,18)),_u(Vector2(92,36)))
		line(pos,target,JADE,_u(1.65))
		draw_circle(pos,_u(6),IVORY)
		draw_circle(pos,_u(4),JADE)
		box(r,IVORY,JADE,4)
		center(d.title,r,fs,JADE,SERIF)

func targets() -> void:
	var c=lesson.studio
	if lesson.step<1:
		return
	if lesson.inspect>=0 and not lesson.dragging:
		var id=lesson.inspect
		var ip=_anchor(id)
		if c.rect.grow(-18).has_point(ip):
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
		var r=_u(16.0 if strong else 10.0)
		draw_circle(pos,r+_u(2),Color(IVORY,.87),true,-1,true)
		draw_circle(pos,r,Color(co,.25 if strong else .095),true,-1,true)
		draw_circle(pos,r,co,false,_u(1.9),true)
		diamond(pos,_u(4.5 if not hot else 6),co)
		if strong:
			for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				line(pos+v*(r-_u(4)),pos+v*(r+_u(5)),co,_u(1.7))
	if lesson.dragging:
		var mouse=lesson.cursor
		var hot=lesson.hover_slot!=-1
		var id=lesson.hover_slot if hot else lesson.slots()[0]
		# On touch the caption sits above the judged point, which already stands clear
		# of the finger to one side, so the student sees the ring and the name together.
		var r=Rect2(mouse+_u(Vector2(15,-56)),_u(Vector2(172,50)))
		if touch:
			# Above the ring, unless that would cover the tool strip; then below it,
			# and only if the ring is near the bottom edge, to its left.
			var cs=_u(Vector2(196,58))
			var gap=lesson.mm(6.0)
			var at=Vector2(mouse.x-cs.x*.5,mouse.y-cs.y-gap)
			if at.y<c.rect.position.y:
				var below=Vector2(mouse.x-cs.x*.5,mouse.y+gap)
				at=below if below.y+cs.y<=c.rect.end.y else Vector2(mouse.x-cs.x-gap,mouse.y-cs.y*.5)
			r=Rect2(at,cs)
		r.position=r.position.clamp(Vector2(8,8),size-r.size-Vector2(8,8))
		box(r,IVORY,JADE if hot else RULE,5,1,_u(4))
		_print_piece(lesson.plan.pieces[id],r.position+_u(Vector2(33,25)) if not touch else r.position+_u(Vector2(38,30)),.78 if not touch else 1.3)
		center("松手落位" if hot else lesson.held,Rect2(r.position+_u(Vector2(68,0)),_u(Vector2(96,50)) if not touch else _u(Vector2(148,58))),_fs(17),JADE if hot else INK,SERIF)
