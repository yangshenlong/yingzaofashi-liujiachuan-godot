extends "res://scripts/illustration.gd"
## Phone layout. The sketch takes most of the screen, the piece tray slides away,
## the section sketch is a movable window and explanations are a collapsible card.
## It shares regions, hit() and button() with the desk, so the lesson and the
## gesture layer never need to know which layout is on screen.
## Every measurement here is written in millimetres and converted with u().
## The sketch background is painted by the lesson underneath the 3D image; this
## layer must never paint an opaque fill over lesson.board.
const TITLES=["识读轴线","横向构件","安放各枓","出跳构件","安放盖斗板"]
var cards:Array[Rect2]=[]   # every card drawn in the tray, spent ones included
var study_at:=Rect2()       # the joint close-up under the cards, empty when there is no room

func hit(p:Vector2) -> String:
	var keys=regions.keys()
	keys.reverse()
	for k in keys:
		if regions[k].has_point(p):
			return k
	return ""

func card_rects() -> Array[Rect2]:
	return cards.duplicate()

func study_box() -> Rect2:
	return study_at

func u(v:float) -> float:
	return lesson.mm(v)

## Left-aligned text centred vertically inside a band.
func _label(s:String, band:Rect2, px:int, col:Color=INK, font:Font=SANS) -> void:
	text(s,band.position.x,band.position.y+(band.size.y-font.get_height(px))*.5,px,col,font)

## The lines para() will draw, so a card can be sized before it is painted.
func _wrap(s:String, w:float, px:int, font:Font=SANS) -> PackedStringArray:
	var out:PackedStringArray=[]
	var row=""
	for c in s:
		if c=="\n" or (font.get_string_size(row+c,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w and not c in ["，","。","、","？","！","。","）","」"]):
			out.append(row)
			row=""
		if c!="\n":
			row+=c
	if row!="":
		out.append(row)
	return out

func _draw() -> void:
	_forget()
	if not lesson:
		return
	if lesson.step<0:
		_front()
		return
	_top()
	_sketch()
	_tray()
	if lesson.dialog!="":
		_modal()

## The title page, written in millimetres for a page at least 61 mm high and 130 mm
## wide. A smaller page scales the whole thing down to fit: as laid out, the start
## button reached 59 mm from the top of the page, and on a phone that measures
## 55 mm it was cut off by the bottom of the screen.
func _front() -> void:
	var pg=lesson.page
	var m=u(1.0)*clampf(minf(pg.size.y/u(61.0),pg.size.x/u(130.0)),.7,1.0)
	var frame=pg.grow(-m*1.5)
	draw_rect(frame,Color("aa915c",.8),false,maxf(1.0,m*.2),true)
	motif(frame.grow(-m*1.2),Color("a58248"),m*7.0)
	var x=frame.position.x+m*5.0
	var y=frame.position.y+m*2.5
	draw_texture_rect(SEAL,Rect2(x,y,m*9,m*9),false)
	text("营造法式",x+m*11.5,y+m*.1,int(m*4.4),INK,SERIF)
	text("大 木 作   /   卷 四   铺 作 制 度",x+m*11.5,y+m*5.1,int(m*3.0),FAINT,SERIF)
	text("补间铺作",x-m*.6,y+m*10.5,int(m*13.5),INK,BRUSH)
	text("宋式斗栱三维绘图",x+m*.4,y+m*27.0,int(m*4.8),INK,SERIF)
	para("从一组定位线出发，逐件安放栱、枋、枓与昂，",x+m*.5,y+m*33.5,m*70,int(m*3.1),FAINT,int(m*1.5))
	para("看一幅侧剖图在手中成形。",x+m*.5,y+m*38.4,m*70,int(m*3.1),FAINT,int(m*1.5))
	button("start",Rect2(x+m*.5,y+m*44.0,m*34,m*11),"开始绘图","next","cta",true,24)
	text("五 步 成 图",x+m*37,y+m*47.6,int(m*3.4),OCHRE,SERIF)
	var rx=pg.position.x+pg.size.x*.44+m*2.0
	var rw=pg.position.x+pg.size.x-m*3.0-rx
	text("补间铺作   ·   五铺作",rx,frame.end.y-m*7.6,int(m*3.8),INK,SERIF,rw,2)
	text("外单抄单下昂    /    里转双抄",rx,frame.end.y-m*2.9,int(m*3.2),FAINT,SANS,rw,2)
	text("v"+str(ProjectSettings.get_setting("application/config/version")),x,y+m*.4,int(m*2.8),FAINT,SANS,frame.end.x-m*2.5-x,2)

func _top() -> void:
	var m=u(1.0)
	var pg=lesson.page
	var step=lesson.step
	var top=Rect2(pg.position,Vector2(pg.size.x,lesson.bar))
	box(top,Color("fffaf0",.97))
	draw_rect(Rect2(top.position+Vector2(0,top.size.y-m*.3),Vector2(top.size.x,m*.3)),Color("bfab86"))
	var x=top.position.x+m*1.5
	draw_texture_rect(SEAL,Rect2(x,top.get_center().y-m*4.0,m*8,m*8),false)
	text("补间铺作",x+m*9.5,top.position.y+m*2.6,int(m*4.4),INK,SERIF)
	x+=m*29.0
	var title="绘图完成" if lesson.finalised() else TITLES[step]
	var total=lesson.plan.stages[step].size()
	var count=total-lesson.plan.needed(step,"",lesson.fitted).size()
	var stage="第 "+lesson.plan.NUMS[step]+" 步"
	if step>0 and not lesson.finalised():
		stage+="    %02d / %02d" % [count,total]
	text(stage,x,top.position.y+m*.8,int(m*2.9),OCHRE,SERIF)
	text(title,x,top.position.y+m*4.2,int(m*3.9),INK,SERIF)
	x+=m*30.0
	var bh=m*7.5
	var by=top.get_center().y-bh*.5
	var bw=m*11.0
	var right=top.end.x-m*1.0
	# The four keys on the right, so the dots know where they have to stop.
	var keys_left=right-(bw*4.0+m*.7*3.0)
	# Five dots stand in for the desktop stage bar. On a narrow page they close
	# ranks, and give way altogether before they reach the keys.
	var dots_x=x+m*1.5
	var room=keys_left-m*.6-dots_x
	var pitch=clampf((room-m*1.05)/4.0,m*2.2,m*3.2)
	if room>=m*(1.05+2.2*4.0):
		for i in 5:
			var passed=i<step or (i==step and lesson.completed())
			var col=JADE if passed else (CIN if i==step else RULE)
			draw_circle(Vector2(dots_x+i*pitch,top.get_center().y),m*(1.05 if i==step else .75),col,true,-1,true)
	button("help",Rect2(right-bw,by,bw,bh),"操作","","plain",true,17)
	right-=bw+m*.7
	button("home",Rect2(right-bw,by,bw,bh),"首页","","plain",true,17)
	right-=bw+m*.7
	var busy=step>0 and not lesson.plan.stages[step].is_empty() and lesson.plan.needed(step,"",lesson.fitted).size()<lesson.plan.stages[step].size()
	button("reset",Rect2(right-bw,by,bw,bh),"重置","","plain",busy,17)
	right-=bw+m*.7
	button("undo",Rect2(right-bw,by,bw,bh),"撤销","","plain",not lesson.history.is_empty(),17)

func _sketch() -> void:
	var m=u(1.0)
	var b=lesson.board
	var s=lesson.studio
	# Decoration only: the panel fill sits under the 3D image and is drawn by the lesson.
	draw_rect(b,Color("b9a785"),false,maxf(1.0,m*.15),true)
	draw_rect(b.grow(-m*.8),Color("d7c7a8"),false,maxf(1.0,m*.12),true)
	motif(b.grow(-m*1.6),Color("af8d52"),m*4.0)
	var side=absf(s.azimuth)<.005 and absf(s.elevation)<.005
	var ty=b.position.y+m*.9
	var bh=m*7.8
	# The strip shares the width out. A key with a caption is never narrower than
	# the icon and two characters it holds (paper.button() measures the same
	# width); on a narrow board the view caption goes first, then the zoom keys
	# (two fingers zoom anyway), then the captions, and what is left shrinks no
	# further than a fingertip. Until the caption was measured, "侧视" ran into
	# "斜视" on any screen narrower than the strip had been laid out for.
	var gap=m*.7
	var avail=b.size.x-m*2.4
	var key=m*7.0
	var fs=_fs(17)
	var text_w=SANS.get_string_size("侧视",HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+_u(29.0)+m*1.0
	var wz=clampf((avail-m*18.0-m*2.0-gap*4)/(3.0*1.35+2.0),key,m*9.0)
	var ww=maxf(wz*1.35,text_w)
	var caption=avail>=wz*2.0+ww*3.0+gap*4+m*18.0+m*2.0
	var zoom=avail>=wz*2.0+ww*3.0+gap*3
	var words=true
	if not zoom:
		ww=(avail-gap*2)/3.0
		if ww<text_w:
			words=false
			ww=clampf(ww,key,m*12.0)
		else:
			ww=minf(ww,m*12.0)
	if caption:
		_label("侧剖视角" if side else "自由视角",Rect2(b.position.x+m*2.0,ty,m*16.0,bh),int(m*3.5),INK,SERIF)
	var right=b.end.x-m*1.2
	if zoom:
		button("zoom_in",Rect2(right-wz,ty,wz,bh),"","zoom_in")
		right-=wz+gap
		button("zoom_out",Rect2(right-wz,ty,wz,bh),"","zoom_out")
		right-=wz+gap
	button("axis",Rect2(right-ww,ty,ww,bh),"轴线" if words else "","" if words else "axes","on" if lesson.axis else "",true,17)
	right-=ww+gap
	button("oblique",Rect2(right-ww,ty,ww,bh),"斜视" if words else "","cube","on" if not side else "",true,17)
	right-=ww+gap
	button("camera",Rect2(right-ww,ty,ww,bh),"侧视" if words else "","side","on" if side else "",true,17)
	axes_legend()
	targets()
	if lesson.inspect>=0 and not lesson.dragging and lesson.held=="":
		_relation()
	if lesson.step>0 or not side:
		_window()
	else:
		_timber_note()
	_notice()

## The band inside the licence sheet where the text scrolls: below the title rule,
## above the button in the lower right corner. _modal() paints the sheet around
## these same measures, and the lesson places the text box on this rect.
func licence_rect() -> Rect2:
	var m=u(1.0)
	var pg=lesson.page
	var dims=pg.size-Vector2(m*10,m*6)
	var r=Rect2(pg.get_center()-dims*.5,dims)
	var top=r.position.y+m*11.4
	var bottom=r.end.y-m*9.6-m*1.5
	return Rect2(r.position.x+m*5.0,top,dims.x-m*12.0,bottom-top)

## 材 15 分 plus 栔 6 分 make one full timber, drawn beside the axes it describes.
func _timber_note() -> void:
	var m=u(1.0)
	var b=lesson.board
	# Bottom right, clear of the dimension marks the axes draw on the left.
	var w=m*5.2
	var x=b.end.x-m*2.5-m*19.0
	var y=b.end.y-m*17.5
	box(Rect2(x,y,w,m*3.2),Color("7fa697"),JADE,2)
	box(Rect2(x,y+m*3.2,w,m*7.6),Color("d7aa70"),OCHRE,2)
	text("栔 6 分",x+w+m*1.6,y-m*.2,int(m*2.9),JADE,SERIF)
	text("材 15 分",x+w+m*1.6,y+m*5.0,int(m*2.9),OCHRE,SERIF)
	text("合为足材 21 分",x-m*1.0,y+m*12.4,int(m*3.1),INK,SERIF)

## Where the section sketch window is, and where it settles after being dragged.
func mini_rect() -> Rect2:
	var m=u(1.0)
	var b=lesson.board
	var r=Rect2(Vector2.ZERO,Vector2(m*21.0,m*19.0))
	r.position=Vector2(b.position.x+m*1.5,b.end.y-m*20.5) if lesson.mini_at.x<0 else lesson.mini_at
	var lo=b.position+Vector2(m*1.5,m*10.5)
	var hi=(b.end-r.size-Vector2(m*1.5,m*1.0)).max(lo)
	r.position=r.position.clamp(lo,hi)
	return r

func settle_mini() -> Rect2:
	var m=u(1.0)
	var b=lesson.board
	var r=mini_rect()
	var lo=b.position+Vector2(m*1.5,m*10.5)
	var hi=(b.end-r.size-Vector2(m*1.5,m*1.0)).max(lo)
	r.position=Vector2(lo.x if r.position.x-lo.x<=hi.x-r.position.x else hi.x,lo.y if r.position.y-lo.y<=hi.y-r.position.y else hi.y)
	return r

func _window() -> void:
	var m=u(1.0)
	var b=lesson.board
	var folded=Rect2(b.position.x+m*1.5,b.end.y-m*10.0,m*17.0,m*7.6)
	if lesson.mini_hidden:
		button("mini_fold",folded,"侧剖图","file")
		return
	var r=mini_rect()
	# Never sit under the finger or over a mark the student is aiming at.
	if lesson.dragging and r.grow(m*1.5).has_point(lesson.cursor):
		return
	if lesson.held!="" and lesson.slots().any(func(id):return r.grow(m*2.0).has_point(_anchor(id))):
		button("mini_fold",folded,"侧剖图","file")
		return
	regions["mini"]=r
	box(r,Color("fffdf4"),RULE,5,1,m*.6)
	text("侧剖图",r.position.x+m*1.2,r.position.y+m*.9,int(m*2.9),INK,SERIF)
	var bs=m*4.8
	button("expand",Rect2(r.end.x-m*.8-bs,r.position.y+m*.4,bs,bs),"","expand","plain")
	button("mini_fold",Rect2(r.end.x-m*1.4-bs*2,r.position.y+m*.4,bs,bs),"","min","plain")
	line(r.position+Vector2(m*.8,m*5.6),Vector2(r.end.x-m*.8,r.position.y+m*5.6),Color(RULE,.6),maxf(1.0,m*.12))
	drawing.paint(self,Rect2(r.position+Vector2(m*1.0,m*6.2),r.size-Vector2(m*2.0,m*7.0)),lesson.plan,lesson.fitted,lesson.inspect,false,lesson.finalised(),true,1.6)
	regions["mini_drag"]=Rect2(r.position,Vector2(r.size.x-m*12.0,m*5.6))

## A band along the bottom of the sketch, clear of the section window.
func _band(w:float, h:float) -> Rect2:
	var m=u(1.0)
	var b=lesson.board
	var y=b.end.y-m*1.0-h
	var options=[Rect2(b.end.x-m*1.5-w,y,w,h),Rect2(b.position.x+m*1.5,y,w,h),Rect2(b.get_center().x-w*.5,b.position.y+m*10.5,w,h)]
	var mini=Rect2() if lesson.mini_hidden else mini_rect()
	for c in options:
		if mini.size.x<=0 or not c.grow(m*1.0).intersects(mini):
			return c
	return options[0]

func _notice() -> void:
	var m=u(1.0)
	var h=m*8.4
	var fs=int(m*3.2)
	if lesson.warning!="":
		var msg=lesson.warning
		var w=minf(SANS.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+m*4.0,lesson.board.size.x-m*3.0)
		var r=_band(w,h)
		box(r,Color("fff1dd",.96),Color("d8ac7c"),5,1,m*.6)
		_label(msg,r.grow_individual(m*2,0,m*2,0),fs,CIN)
	elif lesson.held!="":
		var msg="已选  "+lesson.held
		var tw=SANS.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var r=_band(tw+m*12.0,h)
		box(r,Color("e3efe7",.96),Color("93b3a3"),5)
		_label(msg,Rect2(r.position+Vector2(m*2,0),Vector2(tw+m*2,h)),fs,JADE)
		button("unselect",Rect2(r.end.x-m*7.4,r.position.y+m*.5,m*7.0,m*7.4),"","close","plain")
	elif lesson.inspect>=0 and not lesson.dragging:
		_card()

## Name, position and explanation of the piece last placed or tapped.
func _card() -> void:
	var m=u(1.0)
	var d=lesson.plan.pieces[lesson.inspect]
	var fs=int(m*3.0)
	var b=lesson.board
	var w=minf(m*92.0,b.size.x-m*3.0)
	if not lesson.mini_hidden:
		# Right of the section window when that leaves a readable card, so neither
		# the window nor the model has to give way to the explanation.
		var beside=b.end.x-m*1.5-mini_rect().end.x-m*1.5
		if beside>=m*50.0:
			w=minf(w,beside)
	var tw=w-m*16.0
	var rows=_wrap(d.note,tw,fs)
	var shown=rows if lesson.card else rows.slice(0,1)
	var h=m*10.4+shown.size()*(fs+m*1.3)
	var r=_band(w,h)
	box(r,Color("fffbef",.97),JADE,6,1,m*.6)
	box(Rect2(r.position+Vector2(m*1.1,m*1.1),Vector2(m*10.6,m*10.6)),Color("f5f0df"),Color("e0d5bb"),4)
	_print_piece(d,r.position+Vector2(m*6.4,m*7.7),m*.2)
	text(d.title,r.position.x+m*13.2,r.position.y+m*1.1,int(m*4.0),CIN,SERIF)
	_label(d.where,Rect2(r.position.x+m*13.2,r.position.y+m*5.9,tw-m*10.0,m*3.4),fs,MUTE)
	para("".join(shown) if shown.size()==1 else d.note,r.position.x+m*13.2,r.position.y+m*9.8,tw,fs,INK,int(m*1.3))
	button("card",Rect2(r.end.x-m*9.8,r.position.y+m*1.1,m*8.6,m*7.6),"展开" if not lesson.card else "收起","","plain",true,17)

func _tray() -> void:
	var m=u(1.0)
	var r=lesson.rail
	var step=lesson.step
	cards.clear()
	study_at=Rect2()
	if not lesson.drawer:
		_handle(lesson.handle,"prev","构件")
		return
	box(r,Color("fffaf0",.97),Color("bfab86"),6,1,m*1.2)
	var x=r.position.x+m*2.0
	var w=r.size.x-m*4.0
	var y=r.position.y+m*1.0
	var title="绘图完成" if lesson.finalised() else TITLES[step]
	var total=lesson.plan.stages[step].size()
	var count=total-lesson.plan.needed(step,"",lesson.fitted).size()
	text(title,x,y,int(m*3.8),INK,SERIF)
	# The handle beside the tray folds it, so the title line only carries the lesson tools.
	var bs=m*7.0
	var tools=Rect2(r.end.x-m*1.6-bs,y+m*.4,bs,bs)
	# On a short tray the fifth row of cards leaves no room for the forward button
	# at the foot, so once the stage is complete the button takes the place of the
	# tools instead, and the cards keep the whole tray. The next stage's name then
	# reads in the title bar, once the student has gone on.
	var head=lesson.compact and lesson.completed() and not lesson.finalised()
	if lesson.finalised():
		button("restart",tools,"重练","","plain",true,17)
	elif head:
		button("advance",Rect2(tools.position.x-m*11.0,tools.position.y,m*18.0,bs),"下一步","next","cta",true,16)
	elif lesson.completed():
		pass
	else:
		button("about",tools,"讲解","","plain",true,17)
		if step>0:
			tools.position.x-=bs+m*.5
			button("hint",tools,"","hint","on" if lesson.hint else "",true,17)
	y+=m*7.8
	draw_rect(Rect2(x,y,w,m*.35),Color("e0d6c2"))
	if total>0:
		draw_rect(Rect2(x,y,w*count/total,m*.35),JADE)
	y+=m*1.6
	var bottom=r.end.y-m*1.0
	if step==0 or lesson.finalised():
		# A forward button sits at the foot of the tray, so the text stops above it.
		bottom=r.end.y-m*10.6
		_first(x,y,w,bottom) if step==0 else _finish(x,y,w,bottom)
	elif not lesson.finalised():
		# A compact tray has no height for five rows of cards: they go three abreast.
		var cols=3 if lesson.compact else 2
		study_at=_study_rect(x,y,w,bottom,cols,lesson.completed() and not head) if step==3 else Rect2()
		if study_at.size.x>0:
			bottom=study_at.position.y-m*1.2
		_grid(x,y,w,bottom,cols)
		_study(study_at)
	# The forward button only exists once there is somewhere to go; until then the
	# cards may use the whole tray.
	if not head:
		var btn=Rect2(x,r.end.y-m*9.2,w,m*8.0)
		if step==0:
			button("advance",btn,"开始放置栱与枋","next","cta",true,19)
		elif lesson.finalised():
			button("advance",btn,"查看完整侧剖图","expand","cta",true,19)
		elif lesson.completed():
			button("advance",btn,"下一步  ·  "+lesson.plan.NAMES[step+1],"next","cta",true,18)
	_handle(lesson.handle,"next","隐藏")

## Height of the tray cards' smallest size. Every card is spent once the stage is
## complete, so they may then give up touch size to make room for the forward button.
func _card_least() -> float:
	return u(4.6) if lesson.completed() else u(6.0)

## The joint close-up sits under the cards in the fourth stage, as the desk shows
## it in the spare tray cell. It takes what is left once the cards keep their
## smallest height, and yields entirely when that is less than a readable strip.
func _study_rect(x:float,y:float,w:float,bottom:float,cols:int,foot:bool) -> Rect2:
	var m=u(1.0)
	if foot:
		bottom-=m*9.2
	var rows=ceili(lesson.plan.groups[lesson.step].size()/float(cols))
	var spare=bottom-y-(_card_least()*rows+m*.3*(rows-1))-m*1.4
	var caption=m*3.6
	var h=clampf(spare-caption,0.0,w*246.0/640.0)
	if h<m*8.0:
		return Rect2()
	var sw=h*640.0/246.0
	return Rect2(x+w*.5-sw*.5,bottom-caption-h,sw,h)

## Not a control: it only mirrors the piece held or inspected, or explains itself.
func _study(r:Rect2) -> void:
	if r.size.x<=0:
		return
	var m=u(1.0)
	var caption=lesson.study.caption
	box(r.grow(m*.5),Color("f5f0df"),Color("d6c5a6"),3)
	if caption.is_empty():
		center("选中构件后看榫卯局部",r,int(m*2.6),MUTE,SERIF)
	else:
		draw_texture_rect(lesson.study.vp.get_texture(),r,false)
	center("局部 · "+caption if not caption.is_empty() else "榫卯局部",Rect2(r.position.x,r.end.y+m*.7,r.size.x,m*3.0),int(m*2.6),OCHRE,SERIF)

func _handle(h:Rect2, arrow:String, caption:String) -> void:
	if h.size.x<=0:
		return
	var m=u(1.0)
	box(h,Color("fffaf0",.97),Color("bfab86"),5,1,m*.5)
	_icon(arrow,Vector2(h.get_center().x,h.position.y+m*3.8),JADE,1.8)
	text(caption,h.position.x,h.position.y+m*7.0,int(m*2.8),JADE,SERIF,h.size.x,1)
	regions["drawer"]=_reach(h)

## The cards, `cols` abreast. Two abreast, a thumbnail beside its name, is the
## layout; three abreast, the thumbnail over the name, is the compact tray's, too
## short for five rows (the second stage has nine kinds of piece). Spent cards are
## not controls, so once the stage is complete and the forward button waits at the
## foot, they may be shorter.
func _grid(x:float,y:float,w:float,bottom:float,cols:int) -> void:
	var m=u(1.0)
	var s=lesson.step
	var order=lesson.plan.groups[s]
	if lesson.completed() and not lesson.compact:
		# The forward button takes the foot of the tray; spent cards stay above it.
		bottom-=m*9.2
	var gap=m*.3
	var rows=ceili(order.size()/float(cols))
	var ch=clampf((bottom-y-gap*(rows-1))/rows,_card_least(),m*15.0)
	var cw=(w-gap*(cols-1))/cols
	cards.clear()
	for i in order.size():
		var label=order[i]
		var ids=lesson.plan.needed(s,label,lesson.fitted)
		var all=lesson.plan.needed(s,label,{})
		var fit=ids.is_empty()
		var active=label==lesson.held
		var r=Rect2(x+(i%cols)*(cw+gap),y+floori(i/float(cols))*(ch+gap),cw,ch)
		cards.append(r)
		var hot=not fit and r.has_point(_pointer())
		if not fit:
			regions["item/"+label]=r
		box(r,Color("e8f1e8") if active else (Color("f3efe3") if fit else Color("fffdf6")),JADE if active else (OCHRE if hot else Color("d6c5a6")),5,m*.4 if active else maxf(1.0,m*.18))
		var iw=minf(cw*.36,m*9.0)
		var k=minf(iw/64.0,(ch-m*1.6)/23.0)
		var at=Vector2(r.position.x+iw*.5+m*1.2,r.get_center().y+m*.8)
		if cols==3:
			# Over the name, centred. A 栱 print is 72 units wide and stands 28 high.
			k=minf((cw-m*1.0)/72.0,(ch-m*4.4)/28.0)
			at=Vector2(r.get_center().x,r.position.y+m*.3+14.0*k)
		_print_piece(lesson.plan.pieces[all[0]],at,k)
		if cols==3:
			center(label,Rect2(r.position.x,r.end.y-m*3.8,r.size.x,m*3.4),int(m*3.3),FAINT if fit else INK,SERIF)
		else:
			_label(label,Rect2(r.position.x+iw+m*1.8,r.position.y,cw-iw-m*2.0,ch),int(m*3.3),FAINT if fit else INK,SERIF)
		if fit:
			box(r.grow(-m*.2),Color("f9f7ed",.5),Color.TRANSPARENT,5)
			_icon("check",at,JADE,1.2)
		elif all.size()>1:
			text("×"+str(ids.size()),r.position.x+m*.4,r.position.y+m*.1,int(m*2.4),JADE,SANS,cw-m*.8 if cols==3 else iw+m*1.6,2)

func _first(x:float,y:float,w:float,bottom:float) -> void:
	var m=u(1.0)
	para(lesson.plan.INSTRUCTIONS[0],x,y,w,int(m*3.3),INK,int(m*1.5))

func _finish(x:float,y:float,w:float,bottom:float) -> void:
	# No thumbnail here: the sketch already shows the model, the section window
	# and the button that opens the full sheet.
	var m=u(1.0)
	text("五步成图",x,y,int(m*5.6),CIN,BRUSH)
	var end=para("盖斗板已就位。粗线标出被剖切的断面，细线保留可见轮廓和定位关系。",x,y+m*8.0,w,int(m*3.1),INK,int(m*1.4))
	# The second note gives way to the forward button on a short tray; the full
	# sheet it opens says the same thing.
	var fs=int(m*2.9)
	var note="图中五件横材沿面阔放置，断面彼此留白。可回到画台转动木件，对照侧剖图查看。"
	var rows=_wrap(note,w,fs)
	if end+m*1.4+rows.size()*(fs+int(m*1.3))<=bottom:
		para(note,x,end+m*1.4,w,fs,FAINT,int(m*1.3))

func _modal() -> void:
	var state=lesson.dialog
	_forget()
	regions["block"]=Rect2(Vector2.ZERO,size)
	draw_rect(Rect2(Vector2.ZERO,size),Color("152823",.5))
	var m=u(1.0)
	var pg=lesson.page
	var dims=Vector2(m*96,m*34)
	match state:
		"sheet":
			dims=Vector2(minf(pg.size.x-m*4,(pg.size.y-m*4)*1.56),pg.size.y-m*4)
		"help":
			dims=pg.size-Vector2(m*10,m*4)
		"licences":
			dims=pg.size-Vector2(m*10,m*6)
		"about":
			dims=Vector2(m*124,m*46)
		"detail":
			dims=Vector2(m*118,m*42)
	var r=Rect2(pg.get_center()-dims*.5,dims)
	box(r,PAGE,RULE,6,1,m*2)
	draw_rect(r.grow(-m*1.4),RULE,false,maxf(1.0,m*.15),true)
	motif(r.grow(-m*2.0),OCHRE,m*4.0)
	var x=r.position.x+m*5.0
	var y=r.position.y+m*3.0
	var w=dims.x-m*10.0
	var fs=int(m*3.1)
	button("dismiss",Rect2(r.end.x-m*7.5,r.position.y+m*1.5,m*6.0,m*6.0),"","close","plain")
	var title={"licences":"软件与字体许可","help":"操作与图例","sheet":"补间铺作  ·  侧剖图","reset":"重置当前阶段","home":"返回首页","restart":"再练一次","detail":"构件说明","about":TITLES[lesson.step]}[state]
	text(title,x,y,int(m*4.6),INK,SERIF)
	line(Vector2(x,y+m*6.4),Vector2(x+w,y+m*6.4),RULE,maxf(1.0,m*.15))
	y+=m*8.4
	# Body text never runs under the button in the lower right corner.
	var back=Rect2(r.end.x-m*25.0,r.end.y-m*9.6,m*20.0,m*7.6)
	var body=w-m*27.0
	if state=="sheet":
		_label("室内",Rect2(x,y,m*20,m*3.6),int(m*3.1),FAINT,SERIF)
		text("檐外",x+w-m*20,y,int(m*3.1),FAINT,SERIF,m*20,2)
		drawing.paint(self,Rect2(x,y+m*4.2,w,r.end.y-m*9.2-y-m*4.2),lesson.plan,lesson.fitted,-1,true,lesson.finalised(),true,2.2)
		var note="盖斗板就位，剖断线已加粗。" if lesson.finalised() else "第 "+lesson.plan.NUMS[lesson.step]+" 步 "+lesson.plan.NAMES[lesson.step]+" · 落位后同步补线"
		_label(note,Rect2(x,r.end.y-m*8.2,body,m*5.2),int(m*3.1),JADE,SERIF)
		button("close",back,"返回画台","back","teal",true,18)
	elif state=="licences":
		button("close",back,"返回画台","back","teal",true,18)
	elif state=="help":
		button("licences",Rect2(r.end.x-m*29.5,r.position.y+m*1.5,m*21.0,m*6.0),"软件与字体许可","","plain",true,16)
		var rows=[
			["安放构件","点选构件盘中的构件，再点图中圆形标记落位，也可直接拖过去。横向构件可跨层放置。"],
			["观察细节","单点拖动空白处旋转，双点开合缩放，双点同向拖动平移。连点两下空白处回到侧视。"],
			["辨认构件","停在当前视角继续拖放。点已装构件看讲解，点空白处收起；要取消待放构件，点「已选」旁的 ×。按住不放看细部说明。"],
			["侧剖图","图纸窗口可放大、收起，按住窗口上端拖动可换位置。图中五件横材各有位置。"],
			["控制进度","右上角可撤销与重置本步。构件盘右上角有本步讲解。本练习不保存进度。"],
			["图样说明","据《营造法式》卷四及同型图例绘制。统一足材，榫卯和板件作教学简化，压槽枋为同型推定。"]
		]
		# Each column flows: the long licence note ends the left column.
		var col_w=(w-m*5.0)*.5
		var hfs=int(m*3.2)
		var flow=[rows[0],rows[1],rows[5],rows[2],rows[3],rows[4]]
		var cursors=[y,y]
		for i in flow.size():
			var cx=x+(i%2)*(col_w+m*5.0)
			var cy:float=cursors[i%2]
			text(flow[i][0],cx,cy,hfs,CIN,SERIF)
			cursors[i%2]=para(flow[i][1],cx,cy+m*4.3,col_w,int(m*2.8),INK,int(m*.9))+m*1.3
	elif state=="about":
		var end=para(lesson.plan.INSTRUCTIONS[lesson.step],x,y,body,int(m*3.5),INK,int(m*1.6))
		var extra=""
		if lesson.step==0:
			extra="材高十五分，加栔六分，合为足材。本图层距取二十一分，出跳间距取三十分。
本图按足材统一练习，省去单材与足材的选择。先看轴线，再按图放置。"
		elif lesson.step==2:
			extra="同一侧视位置可有前后两枚散枓。转至斜视观察，或在同一标记逐枚放置。"
		elif lesson.step==4:
			extra="落位后自动加粗剖断线：粗线标出被剖切的断面，细线保留可见轮廓和定位关系。"
		elif lesson.step==1:
			extra="十四个断面自下到上各为一、三、五、五，每个断面对应一件独立的三维横向构件。"
		if extra!="":
			para(extra,x,end+m*1.5,body,int(m*3.2),OCHRE,int(m*1.4))
		button("close",back,"返回画台","back","teal",true,18)
	elif state=="detail" and lesson.detail>=0:
		var d=lesson.plan.pieces[lesson.detail]
		box(Rect2(x,y,m*16,m*16),Color("f5f0df"),Color("e0d5bb"),4)
		_print_piece(d,Vector2(x+m*8,y+m*9.5),m*.3)
		text(d.title,x+m*19.0,y,int(m*5.2),CIN,SERIF)
		var room=w-m*19.0
		if lesson.study.DETAILS.has(d.kind):
			# A piece with a fitted joint gets its close-up beside the name.
			var sw=minf(m*42.0,room*.46)
			draw_texture_rect(lesson.study.vp.get_texture(),Rect2(x+w-sw,y,sw,sw*246.0/640.0),false)
			room-=sw+m*2.0
		_label(lesson.plan.NAMES[d.step]+"   ·   "+d.where,Rect2(x+m*19.0,y+m*7.0,room,m*4.0),int(m*3.0),MUTE)
		var by=y+m*19.0
		line(Vector2(x,by-m*1.5),Vector2(x+w,by-m*1.5),RULE,maxf(1.0,m*.15))
		para(d.note,x,by,body,int(m*3.4),INK,int(m*1.5))
		button("close",back,"返回画台","back","teal",true,18)
	else:
		var note="将清除本步已放置的构件，前面各步保持不变。"
		if state=="home":
			note="返回首页后，本次练习的放置进度将清空。"
		elif state=="restart":
			note="将从定位轴线重新开始，本次成图会被清除。"
		para(note,x,y,w,fs,INK,int(m*1.4))
		button("close",Rect2(x+w-m*31.0,r.end.y-m*11.0,m*14.0,m*8.5),"取消")
		button("accept",Rect2(x+w-m*15.5,r.end.y-m*11.0,m*15.5,m*8.5),{"home":"返回首页","reset":"重置本步","restart":"重新开始"}.get(state,"继续"),"","cta",true,18)
