extends "res://scripts/illustration.gd"
const STAGES=["识读轴线","横向构件","安放各枓","出跳构件","安放盖斗板"]

func hit(p:Vector2) -> String:
	var keys=regions.keys()
	keys.reverse()
	for k in keys:
		if regions[k].has_point(p):
			return k
	return ""

func _draw() -> void:
	regions.clear()
	if not lesson:
		return
	if lesson.step<0:
		_front()
		return
	_header()
	_board()
	_rail()
	if lesson.dialog!="":
		_modal()

func _front() -> void:
	var w=size.x
	var h=size.y
	var l=w*.085
	var y=h*.245
	var gold=Color("ac864c")
	var scale=clampf(minf(w/1500,h/900),.92,1.3)
	var frame=Rect2(25,24,w-50,h-48)
	draw_rect(frame,Color("aa915c",.8),false,1,true)
	motif(frame.grow(-6),Color("a58248"),38)
	draw_texture_rect(SEAL,Rect2(66,59,46,46),false)
	text("营造法式",126,61,26,INK,SERIF)
	line(Vector2(251,68),Vector2(251,96),gold)
	text("大 木 作",270,67,19,FAINT,SERIF)
	text("宋  式  建  筑     /     三  维  绘  图",w-430,69,17,FAINT,SERIF,355,2)
	line(Vector2(l,y),Vector2(l+45,y),gold,1.5)
	diamond(Vector2(l+50,y),4,gold)
	text("卷 四   ·   铺 作 制 度",l+67,y-16,21,OCHRE,SERIF)
	text("补间铺作",l-10,y+17*scale,int(108*scale),INK,BRUSH)
	var y2=y+180*scale
	text("宋式斗栱三维绘图",l+1,y2,32,INK,SERIF)
	var pitch=34
	for j in 2:
		text(["从一组定位线出发，逐件安放栱、枋、枓与昂，","看一幅侧剖图在手中成形。"][j],l+2,y2+68+j*pitch,20,FAINT)
	button("start",Rect2(l+2,y2+177,244,68),"开始绘图","next","cta",true,26)
	text("五 步 成 图",l+273,y2+196,18,OCHRE,SERIF)
	text("补间铺作   ·   五铺作",w*.506,h*.848,19,INK,SERIF,w*.37,1)
	text("外单抄单下昂    /    里转双抄",w*.506,h*.89,16,FAINT,SANS,w*.37,1)
	text("v"+str(ProjectSettings.get_setting("application/config/version")),65,h-84,16,FAINT)

func _header() -> void:
	var w=size.x
	var x=lesson.board.position.x
	draw_texture_rect(SEAL,Rect2(x+2,38,48,48),false)
	text("补间铺作",x+64,36,32,INK,SERIF)
	text("三 维 绘 图",x+66,80,14,FAINT)
	var left=x+244
	var right=lesson.rail.end.x-234
	var stride=(right-left)/5.0
	for i in 5:
		var active=lesson.step==i
		var done=lesson.step>i or (i==4 and lesson.finalised())
		var cx=left+i*stride+stride*.5
		var p=Vector2(cx,47)
		if i<4:
			var c=Color("618d7c") if i<lesson.step else RULE
			draw_line(p+Vector2(25,0),p+Vector2(stride-25,0),c,1.3,true)
			diamond(p+Vector2(stride*.5,0),3,c)
		var col=CIN if active else (JADE if done else MUTE)
		draw_circle(p,19,col if active or done else IVORY,true,-1,true)
		draw_circle(p,19,col if active or done else RULE,false,1.2,true)
		if active:
			draw_arc(p,22,0,TAU,60,Color(CIN,.45),1,true)
		if done:
			icon("check",p,IVORY,1.65)
		else:
			center(lesson.plan.NUMS[i],Rect2(cx-23,25,46,42),20,IVORY if active else MUTE,SERIF)
		center(lesson.plan.NAMES[i],Rect2(cx-stride*.5,73,stride,31),20 if active else 18,col,SERIF)
	button("help",Rect2(lesson.rail.end.x-210,40,98,42),"操作","help","plain")
	button("home",Rect2(lesson.rail.end.x-96,40,96,42),"首页","home","plain")
	line(Vector2(lesson.rail.end.x-104,52),Vector2(lesson.rail.end.x-104,71),RULE)

func _board() -> void:
	var r=lesson.board
	var x=r.position.x
	var y=r.position.y
	var right=r.end.x
	var bottom=r.end.y
	var s=lesson.studio
	motif(r.grow(-10),Color("af8d52"),24)
	var side=absf(s.azimuth)<.005 and absf(s.elevation)<.005
	var bar=y+18
	diamond(Vector2(x+35,bar+21),5,CIN)
	text("侧剖视角" if side else "自由视角",x+50,bar+4,22,INK,SERIF)
	text("室内   /   檐外" if side else "可绕轴旋转",x+166,bar+9,15,FAINT)
	button("camera",Rect2(right-423,bar,101,40),"侧视","side","on" if side else "")
	button("oblique",Rect2(right-315,bar,93,40),"斜视","cube","on" if not side else "")
	button("axis",Rect2(right-215,bar,94,40),"轴线","axes","on" if lesson.axis else "")
	button("zoom_out",Rect2(right-114,bar,40,40),"","zoom_out")
	button("zoom_in",Rect2(right-69,bar,40,40),"","zoom_in")
	axes_legend()
	targets()
	var a=bottom-44
	line(Vector2(x+31,a-13),Vector2(right-31,a-13),Color(RULE,.7))
	_icon("orbit",Vector2(x+47,a+9),FAINT,1.5)
	text("单点拖动旋转    ·    双点开合缩放与平移    ·    连点两下回侧视" if touch else "拖动空白处旋转    ·    滚轮缩放    ·    中键平移",x+72,a-3,16,FAINT)
	button("undo",Rect2(right-236,a-9,88,38),"撤销","undo","plain",not lesson.history.is_empty(),16)
	button("reset",Rect2(right-147,a-9,124,38),"重置本步","reset","plain",true,16)
	if lesson.step>0 or not side:
		_miniature()
		if lesson.inspect>=0 and not lesson.dragging and lesson.held=="":
			_relation()
	if lesson.warning!="":
		var alpha=Rect2(r.get_center().x-181,bottom-119,362,44)
		box(alpha,Color("fff1dd"),Color("d8ac7c"),6,1,3)
		center(lesson.warning,alpha,17,CIN)
	elif lesson.held!="" and not lesson.dragging:
		var msg="已选  "+lesson.held+"    ·    点选落位或拖放"
		var w=clampf(SANS.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+72,288,391)
		var flag=Rect2(r.get_center().x-w*.5,bottom-118,w,42)
		box(flag,Color("e3efe7"),Color("93b3a3"),6)
		center(msg,Rect2(flag.position,flag.size-Vector2(36,0)),16,JADE)
		button("unselect",Rect2(flag.end.x-41,flag.position.y+1,40,40),"","close","plain")

func _miniature() -> void:
	var br=lesson.board
	var x=br.position.x+25
	var y=br.end.y-235
	if lesson.folded:
		button("fold",Rect2(x,br.end.y-114,135,41),"侧剖图","file")
		return
	var r=Rect2(x,y,223,161)
	# Keep the drawing visible, but clear the pointer path to every fit point.
	if lesson.dragging and r.grow(8).has_point(lesson.cursor):
		return
	if lesson.held!="" and lesson.slots().any(func(id):return r.grow(14).has_point(_anchor(id))):
		button("fold",Rect2(x,br.end.y-114,135,41),"侧剖图","file")
		return
	regions["mini"]=r
	box(r,Color("fffdf4"),RULE,5,1,4)
	text("侧剖图",x+12,y+7,17,INK,SERIF)
	button("expand",Rect2(x+140,y+1,40,35),"","expand","plain")
	button("fold",Rect2(x+178,y+1,40,35),"","min","plain")
	line(Vector2(x+11,y+35),Vector2(x+212,y+35),Color(RULE,.6))
	drawing.paint(self,Rect2(x+6,y+40,211,115),lesson.plan,lesson.fitted,lesson.inspect,false,lesson.finalised())

func _rail() -> void:
	var r=lesson.rail
	var x=r.position.x+24
	var w=r.size.x-48
	var y=r.position.y+19
	var step=lesson.step
	var total=lesson.plan.stages[step].size()
	var count=total-lesson.plan.needed(step,"",lesson.fitted).size()
	box(r,Color("fffaf0",.95),Color("bfab86"),6,1,8)
	var title=["识读轴线","横向构件","安放各枓","出跳构件","安放盖斗板"][step]
	if lesson.finalised():
		title="绘图完成"
	diamond(Vector2(x+6,y+21),5,CIN)
	text(title,x+22,y,27,INK,SERIF)
	if step>0:
		text("%02d / %02d" % [count,total],x+w-114,y+8,18,CIN,SERIF,114,2)
	var track=Rect2(x,y+53,w,2)
	draw_rect(track,Color("e0d6c2"))
	if total>0:
		draw_rect(Rect2(track.position,Vector2(w*count/total,2)),JADE)
	y+=70
	if step==0:
		_first(x,y,w)
	elif lesson.finalised():
		_finish(x,y,w)
	else:
		_tray(x,y,w)
	var btn=Rect2(x,r.end.y-82,w,58)
	if step==0:
		button("advance",btn,"开始放置栱与枋","next","cta",true,21)
	elif lesson.finalised():
		button("advance",btn,"查看完整侧剖图","expand","cta",true,21)
	elif lesson.completed():
		button("advance",btn,"下一步  ·  "+lesson.plan.NAMES[step+1],"next","cta",true,20)
	else:
		button("hint",Rect2(x,r.end.y-78,w,52),"收起落位提示" if lesson.hint else "查看落位提示","hint","on" if lesson.hint else "",true,18)

func _first(x:float,y:float,w:float) -> void:
	para(lesson.plan.INSTRUCTIONS[0],x,y,w,18,INK,10)
	y+=86
	var r=Rect2(x,y,w,175)
	box(r,Color("f5f0df"),Color("e0d5bb"),4)
	var c=r.get_center()+Vector2(-44,0)
	var a=c-Vector2(31,65)
	box(Rect2(a,Vector2(62,37)),Color("7fa697"),JADE)
	box(Rect2(a+Vector2(0,37),Vector2(62,93)),Color("d7aa70"),OCHRE)
	for i in [0,37,130]:
		line(a+Vector2(65,i),a+Vector2(91,i),OCHRE)
	line(a+Vector2(83,0),a+Vector2(83,130),OCHRE)
	text("栔   6 分",a.x+100,a.y+5,18,JADE,SERIF)
	text("材  15 分",a.x+100,a.y+68,18,OCHRE,SERIF)
	text("足材",a.x-65,a.y+46,23,INK,SERIF)
	y+=200
	text("一材加一栔",x,y,23,INK,SERIF)
	para("材高十五分，加栔六分，合为足材。本图层距取二十一分，出跳间距取三十分。",x,y+43,w,17,FAINT,9)
	var bottom=lesson.rail.end.y
	line(Vector2(x,bottom-184),Vector2(x+w,bottom-184),RULE)
	para("本图按足材统一练习，省去单材与足材的选择。先看轴线，再按图放置。",x,bottom-164,w,16,MUTE,8)

func _tray(x:float,y:float,w:float) -> void:
	var s=lesson.step
	var m=lesson.plan
	var order=m.groups[s]
	var columns=3 if s==1 else (1 if s==4 else 2)
	var h=96 if s==1 else (112 if s==2 else (92 if s==3 else 129))
	var col_w=(w-8*(columns-1))/columns
	para(m.INSTRUCTIONS[s],x,y,w,17,FAINT,8)
	y+=68
	for i in order.size():
		var label=order[i]
		var ids=m.needed(s,label,lesson.fitted)
		var all=m.needed(s,label,{})
		var fit=ids.is_empty()
		var active=label==lesson.held
		var r=Rect2(x+(i%columns)*(col_w+8),y+floori(i/float(columns))*(h+8),col_w,h)
		var hot=r.has_point(_pointer()) and not fit
		var bg=Color("e8f1e8") if active else (Color("f3efe3") if fit else Color("fffdf6"))
		if not fit:
			regions["item/"+label]=r
		box(r,bg,JADE if active else (OCHRE if hot else Color("d6c5a6")),5,2 if active else 1)
		var p=r.get_center()
		_print_piece(m.pieces[all[0]],p-Vector2(0,10),1.65 if s==4 else (1.0 if s==1 else 1.17))
		center(label,Rect2(r.position.x,r.end.y-36,r.size.x,29),18 if s!=4 else 22,FAINT if fit else INK,SERIF)
		if fit:
			box(r.grow(-1),Color("f9f7ed",.44),Color.TRANSPARENT,5)
			draw_circle(r.position+Vector2(col_w-16,16),10,JADE)
			_icon("check",r.position+Vector2(col_w-16,16),IVORY,.5)
		elif all.size()>1:
			text("×"+str(ids.size()),r.end.x-46,r.position.y+3,14,JADE,SANS,38,2)
	if s==3:
		# The unused tray cell displays the joint without creating a sixth action.
		var frame=study_rect(x,y,w)
		if not lesson.study.caption.is_empty():
			draw_texture_rect(lesson.study.vp.get_texture(),frame,false)
		elif touch:
			center("选中构件后看榫卯局部",frame,15,MUTE,SERIF)
		if not lesson.study.caption.is_empty():
			center("局部 · "+lesson.study.caption,Rect2(frame.position+Vector2(-4,62),Vector2(frame.size.x+8,28)),15,OCHRE,SERIF)
		elif touch:
			center("榫卯局部",Rect2(frame.position+Vector2(-4,62),Vector2(frame.size.x+8,28)),15,OCHRE,SERIF)
	if s==2:
		para("同一侧视位置可有前后两枚散枓。转至斜视观察，或在同一标记逐枚放置。",x,y+249,w,16,OCHRE,6)
	elif s==4:
		line(Vector2(x,y+170),Vector2(x+w,y+170),RULE)
		text("图线对照",x,y+192,21,INK,SERIF)
		for i in 2:
			var k=y+251+36*i
			line(Vector2(x,k),Vector2(x+69,k),INK,1.3+2.5*i)
			text(["定位线与可见轮廓","被剖切的断面轮廓"][i],x+91,k-14,17,INK)
	_detail(x,lesson.rail.end.y-237,w)

## The joint close-up in the tray's spare cell, fourth stage. Not a control.
func study_rect(x:float,y:float,w:float) -> Rect2:
	var col_w=(w-8)*.5
	return Rect2(x+col_w+12,y+2*(92+8),col_w-8,60)

func study_box() -> Rect2:
	var r=lesson.rail
	return study_rect(r.position.x+24,r.position.y+19+70+68,r.size.x-48)

## Every card of the tray, spent ones included, where _tray() paints it.
func card_rects() -> Array[Rect2]:
	var out:Array[Rect2]=[]
	var s=lesson.step
	var order=lesson.plan.groups[s]
	var columns=3 if s==1 else (1 if s==4 else 2)
	var h=96 if s==1 else (112 if s==2 else (92 if s==3 else 129))
	var x=lesson.rail.position.x+24
	var col_w=((lesson.rail.size.x-48)-8*(columns-1))/columns
	var y=lesson.rail.position.y+19+70+68
	for i in order.size():
		out.append(Rect2(x+(i%columns)*(col_w+8),y+floori(i/float(columns))*(h+8),col_w,h))
	return out

func _detail(x:float,y:float,w:float) -> void:
	line(Vector2(x,y),Vector2(x+w,y),RULE)
	y+=15
	if lesson.inspect!=-1:
		var d=lesson.plan.pieces[lesson.inspect]
		text(d.title,x,y,23,CIN,SERIF)
		text(d.where,x+71,y+6,15,MUTE,SANS,w-71,2)
		para(d.note,x,y+41,w,17,INK,8)
	elif lesson.held!="":
		var ids=lesson.slots()
		var d=lesson.plan.pieces[ids[0]]
		text(d.title,x,y,23,JADE,SERIF)
		text("已选中",x+104,y+5,16,FAINT,SANS,w-104,2)
		var caption="拖到青色标记处松开鼠标。落位后可查看构件的名称和承托关系。"
		if touch:
			caption="拖到青色标记处松开，或直接点选标记落位。落位后可查看构件的名称和承托关系。"
		if lesson.hint or lesson.warning!="":
			caption="可放位置   "+d.where+"。"+d.note
		para(caption,x,y+41,w,16,INK,7)
	else:
		text("构件小识",x,y,22,INK,SERIF)
		para("从上方选取构件，拖到图中落位。放好后可点选木件，再看它与相邻构件的关系。" if not touch else "点选上方构件，再点图中标记落位，或直接拖过去。放好后点一下木件看讲解，按住不放看细部说明。",x,y+42,w,16,FAINT,8)

func _finish(x:float,y:float,w:float) -> void:
	text("五步成图",x,y,34,CIN,BRUSH)
	para("盖斗板已就位。粗线标出被剖切的断面，细线保留可见轮廓和定位关系。",x,y+60,w,17,INK,8)
	var area=Rect2(x,y+134,w,193)
	box(area,IVORY,RULE,3)
	drawing.paint(self,area.grow(-7),lesson.plan,lesson.fitted,-1,false,true)
	button("restart",Rect2(x,y+343,w,46),"再练一次","reset")
	_detail(x,lesson.rail.end.y-237,w)

func _modal() -> void:
	var state=lesson.dialog
	regions.clear()
	var screen=Rect2(Vector2.ZERO,size)
	regions["block"]=screen
	draw_rect(screen,Color("152823",.47))
	var dims = Vector2(570,310)
	if state=="sheet":
		dims=Vector2(minf(size.x-120,(size.y-90)*1.56),size.y-86)
	elif state=="help":
		dims=Vector2(792,680)
	elif state=="licences":
		dims=Vector2(960,680)
	elif state=="detail":
		dims=Vector2(640,430)
	var r=Rect2((size-dims)*.5,dims)
	box(r,PAGE,RULE,6,1,16)
	draw_rect(r.grow(-9),RULE,false,1)
	motif(r.grow(-13),OCHRE,23)
	var x=r.position.x+48
	var y=r.position.y+33
	var w=dims.x-96
	button("dismiss",Rect2(r.end.x-78,y-2,46,44),"","close","plain")
	var title={"licences":"软件与字体许可","help":"操作与图例","sheet":"补间铺作  ·  侧剖图","reset":"重置当前阶段","home":"返回首页","restart":"再练一次","detail":"构件说明","about":STAGES[lesson.step]}[state]
	text(title,x,y,31,INK,SERIF)
	line(Vector2(x,y+64),Vector2(x+w,y+64),RULE)
	y+=92
	if state=="sheet":
		text("室内",x,y,20,FAINT,SERIF)
		text("檐外",x+w-110,y,20,FAINT,SERIF,110,2)
		drawing.paint(self,Rect2(x,y,w,r.end.y-119-y),lesson.plan,lesson.fitted,-1,true,lesson.finalised())
		var cy=r.end.y-79
		var note="盖斗板就位，剖断线已加粗。" if lesson.finalised() else "第 "+lesson.plan.NUMS[lesson.step]+" 步    "+lesson.plan.NAMES[lesson.step]+"     ·     落位后同步补线"
		text(note,x,cy,18,JADE,SERIF)
		button("close",Rect2(r.end.x-214,cy-11,165,50),"返回画台","back","teal",true,18)
	elif state=="licences":
		button("close",Rect2(r.end.x-212,r.end.y-86,160,49),"返回画台","back","teal",true,19)
	elif state=="help":
		button("licences",Rect2(x-8,r.end.y-86,145,49),"软件与字体许可","","plain",true,16)
		var rows=[
			["安放构件","从构件盘拖到圆形标记，或先选构件，再点落位。横向构件可跨层放置。"],
			["观察细节","拖空白处或按住右键旋转，滚轮缩放，中键平移。方向键也可旋转，Home 回侧视。"],
			["辨认构件","停在当前视角继续拖放。按 Esc 取消选择，再点任一已装构件查看讲解。"],
			["侧剖图","左下角图纸可放大或收起。图中五件横材各有位置，沿面阔放置，断面彼此留白。"],
			["控制进度","按 Ctrl + Z 撤销，回车进入下一步。F11 切换全屏。本练习不保存进度。"],
			["图样说明","据《营造法式》卷四及同型图例绘制。统一足材，榫卯和板件作教学简化，压槽枋为同型推定。"]
		]
		if touch:
			rows=[
				["安放构件","点选构件盘中的构件，再点图中圆形标记落位，也可直接拖过去。横向构件可跨层放置。"],
				["观察细节","单点拖动空白处旋转，双点开合缩放，双点同向拖动平移。连点两下空白处回到侧视。"],
				["辨认构件","停在当前视角继续拖放。点已装构件看讲解，点空白处收起；要取消待放构件，点「已选」旁的 ×。按住不放看细部说明。"],
				["侧剖图","左下角图纸可放大或收起。图中五件横材各有位置，沿面阔放置，断面彼此留白。"],
				["控制进度","右下角可撤销与重置本步。本练习不保存进度。"],
				["图样说明","据《营造法式》卷四及同型图例绘制。统一足材，榫卯和板件作教学简化，压槽枋为同型推定。"]
			]
		for row in rows:
			text(row[0],x,y,20,CIN,SERIF)
			para(row[1],x+125,y,w-125,17,INK,8)
			y+=73
		button("close",Rect2(r.end.x-212,r.end.y-86,160,49),"返回画台","back","teal",true,19)
	elif state=="detail" and lesson.detail>=0:
		# Long press: the full record of one piece, in the teaching text's own words.
		var d=lesson.plan.pieces[lesson.detail]
		box(Rect2(x,y,86,86),Color("f5f0df"),Color("e0d5bb"),4)
		_print_piece(d,Vector2(x+43,y+52),1.5)
		text(d.title,x+108,y+2,30,CIN,SERIF)
		var room=w-108
		if lesson.study.DETAILS.has(d.kind):
			# A piece with a fitted joint gets its close-up beside the name.
			var sw=minf(250.0,room*.4)
			draw_texture_rect(lesson.study.vp.get_texture(),Rect2(x+w-sw,y,sw,sw*246.0/640.0),false)
			room-=sw+16
		text(lesson.plan.NAMES[d.step]+"   ·   "+d.where,x+108,y+50,17,MUTE,SANS,room)
		var bottom=y+112
		line(Vector2(x,bottom-18),Vector2(x+w,bottom-18),RULE)
		para(d.note,x,bottom,w,19,INK,10)
		button("close",Rect2(r.end.x-212,r.end.y-86,160,49),"返回画台","back","teal",true,19)
	elif state=="about":
		# The stage's own introduction. The tray already shows it on this layout, so
		# the sheet only answers the action if something asks for it.
		para(lesson.plan.INSTRUCTIONS[lesson.step],x,y,w,20,INK,10)
		button("close",Rect2(r.end.x-212,r.end.y-86,160,49),"返回画台","back","teal",true,19)
	else:
		var note="将清除本步已放置的构件，前面各步保持不变。"
		if state=="home":
			note="返回首页后，本次练习的放置进度将清空。"
		elif state=="restart":
			note="将从定位轴线重新开始，本次成图会被清除。"
		para(note,x,y,w,19,INK,9)
		button("close",Rect2(x+w-315,r.end.y-96,138,50),"取消")
		var caption={"home":"返回首页","reset":"重置本步","restart":"重新开始"}.get(state,"继续")
		button("accept",Rect2(x+w-161,r.end.y-96,161,50),caption,"","cta",true,18)
