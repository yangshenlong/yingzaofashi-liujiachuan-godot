extends RefCounted
## This is a section drawing exercise, not a fabrication model.
## +X points out toward the eaves, +Y is up, Z is parallel to the façade.
## Lengths are in 分. The 30 分 grid is this diagram's teaching convention.

const NAMES = ["定位轴线", "栱与枋", "枓的绘制", "栱与昂", "盖斗板"]
const NUMS = ["壹","贰","叁","肆","伍"]
const COLUMN = ["里二跳","里一跳","正心","外一跳","外二跳"]
const ROW = ["第一层","第二层","第三层","顶层"]
const PITCH = 30.0
const LIFT = 21.0
const TIMBER = 15.0
const CENTER = Vector3(0,40,0)
const INSTRUCTIONS = [
	"正心在中央，左为室内，右为檐外。\n先沿五道竖轴辨认里外各跳。",
	"拖动横向构件到对应轴位。每件独立落位，可先放任意一层。",
	"按承托位置安放各枓。转到斜视，可看清栱心和两端的区别。",
	"沿进深方向补齐足材和昂。观察华头子怎样承托下昂。",
	"将盖斗板拖到上部中央，系统将自动加粗剖断线。"
]
var pieces: Array[Dictionary] = []
var groups: Array = [[],[],[],[],[]]
var stages: Array = [[],[],[],[],[]]

func _init() -> void:
	# Position in the drawing, name, transverse length, what the drawing teaches.
	_cross(0,0,"泥道栱",62,"安在栌枓口内，沿面阔横放，与第一道华栱相交。")
	_cross(-1,1,"瓜子栱",62,"坐在里一跳的交互枓上，向两边展开，上承里慢栱。")
	_cross(0,1,"慢栱",92,"叠在泥道栱上。两端伸得更远，承接上层柱头枋。")
	_cross(1,1,"瓜子栱",62,"坐在外一跳的交互枓上，与华头子所在一层相交。")
	_cross(-2,2,"令栱",72,"位于里二跳，上承算桯枋，和檐外的令栱遥相对应。")
	_cross(-1,2,"慢栱",92,"叠在里瓜子栱上，栱头向两边伸出，上承里罗汉枋。")
	_cross(0,2,"柱头枋",116,"在正心沿面阔连续布置，落在壁内慢栱上方。")
	_cross(1,2,"慢栱",92,"叠在外瓜子栱上，两端承接散枓，向上托住外罗汉枋。")
	_cross(2,2,"令栱",72,"外二跳的枓直接坐在下昂上。这道令栱架在枓口，与耍头相交。")
	_cross(-2,3,"算桯枋",116,"在里侧令栱之上，承接室内平棊。沿面阔展开，可与檐外对看。")
	_cross(-1,3,"罗汉枋",116,"在里一跳的慢栱上，与檐外同层罗汉枋方向平行。")
	_cross(0,3,"压槽枋",116,"位于柱头枋之上。原图未画全草栿，本名由同型图例推定。")
	_cross(1,3,"罗汉枋",116,"在外一跳的慢栱上。和内侧罗汉枋相对，均沿面阔布置。")
	_cross(2,3,"橑檐枋",116,"位于檐外最远一跳，由外令栱承托。靠檐一侧稍低，形成斜顶。")
	_dou(0,0,0,"栌枓","位于铺作最下方，十字枓口容纳泥道栱与第一道华栱。")
	for row in [1,2,3]:
		for col in range(-mini(row,2),mini(row,2)+1):
			if row == 3 and col == 0:
				continue
			var label = "交互枓" if row < 3 else "齐心枓"
			var msg = "开十字口，把两个方向相交的构件接在一起。"
			if row == 1 and col != 0:
				msg = "坐在第一道华栱的跳头，托起瓜子栱。转动视角能看到相交的两个方向。"
			elif row == 2 and col == 2:
				msg = "此枓由下昂直接承托，枓心定在外二跳。昂尖还要伸出一段。"
			elif row == 2 and col == -2:
				msg = "落在第二道里转华栱的尽端，向上承接里令栱。"
			elif row == 3:
				msg = "放在横栱当心，与两端的散枓一起承托上方的枋。"
			_dou(col,row,0,label,msg)
	# Each outboard bearing is a real distinct piece, including its depth.
	for i in range(9):
		var lower = pieces[i]
		if lower.kind != "gong":
			continue
		for side in [1,-1]:
			var z = (lower.span * .5 - 6.0) * side
			_dou(lower.col,lower.row+1,z,"散枓","置于%s的一端。另一枚在对端，两端枓口沿面阔共同承接上层构件。" % lower.title)
	_long("华栱","第一跳 · 里外","从栌枓口向里外各出一跳，跳头各承一枚交互枓。","hua",Vector2(0,8),
		[-36,15,-36,9,-34,5,-30,2,-24,0,24,0,30,2,34,5,36,9,36,15,22,15,22,21,8,21,8,15,-8,15,-8,21,-22,21,-22,15])
	_long("里转华栱","第二跳 · 向里","第二道的里侧继续出跳，支承里二跳的交互枓与令栱。","inner",Vector2(-47,28),
		[-66,36,-66,31,-64,27,-61,24,-55,21,-3,21,0,25,0,36,-8,36,-8,42,-22,42,-22,36,-38,36,-38,42,-52,42,-52,36])
	_long("华头子","第二道 · 向外","第二道向外做成华头子。末端短挑，顺着斜势托住下昂。","nose",Vector2(40,26),
		[0,21,36,21,42,22,46,25,47,28.7,45,29.1,29,35.79,24,36,0,36])
	_long("下昂","外二跳 · 斜向檐口","昂身下有华头子，昂背直接托住外二跳的枓。昂尖越过枓心，不再加一跳。","ang",Vector2(60,30),
		[-34,78,-22,78,52,36,67,36,69,31,74,25,84,17,82,15,69,20,60,26,45,29,-34,62])
	_long("耍头","令栱层 · 贯穿里外","在令栱所在层沿进深伸出。留意端头的斜杀与下方昂尖的不同。","shua",Vector2(77,51),
		[-85,55,-81,46,-77,43,-70,42,70,42,77,43,81,46,85,55,81,57,68,57,68,60,52,60,52,57,38,57,38,63,22,63,22,57,-22,57,-22,63,-38,63,-38,57,-52,57,-52,60,-68,60,-68,57,-81,57])
	_long("盖斗板","顶层 · 正心两侧","盖斗板收住两侧空隙。粗线表示被剖到的断面，细线保留构件的可见轮廓。","cap",Vector2(0,61),
		[-25,78,-21,78,-4,60,4,60,21,78,25,78,6,57,-6,57],4)
	# Order in the tray is independent of the legal order of placement.
	groups[1] = ["泥道栱","瓜子栱","慢栱","令栱","柱头枋","罗汉枋","算桯枋","橑檐枋","压槽枋"]
	groups[2] = ["栌枓","交互枓","齐心枓","散枓"]

func _register(d:Dictionary) -> void:
	d.id = pieces.size()
	pieces.append(d)
	stages[d.step].append(d.id)
	if not d.title in groups[d.step]:
		groups[d.step].append(d.title)

func _cross(col:int, row:int, title:String, span:float, note:String) -> void:
	var x = col * PITCH
	var y = row * LIFT
	var half_width = 5.0
	var height = TIMBER
	if title == "压槽枋":
		y = 73.0
		half_width = 9.0
		height = 18.0
	if title == "橑檐枋":
		height = 18.0
	var outline = PackedVector2Array([Vector2(x-half_width,y),Vector2(x+half_width,y),
		Vector2(x+half_width,y+height-(3 if title == "橑檐枋" else 0)),Vector2(x-half_width,y+height)])
	_register({"step":1,"title":title,"col":col,"row":row,"span":span,
		"where":COLUMN[col+2]+" · "+ROW[row],"note":note,"kind":("gong" if title.ends_with("栱") else "fang"),
		"pivot":Vector3(x,y+height*.5,0),"outline":outline,"low":y,"high":y+height,"width":half_width*2})

func _dou(col:int, row:int, z:float, title:String, note:String) -> void:
	var x = col * PITCH
	var y = row * LIFT
	var large = title == "栌枓"
	var half = 16.0 if large else (9.0 if title=="交互枓" else (7.0 if title=="散枓" else 8.0))
	var ear = 8.0 if large else 4.0
	var base = 12.0 if large else 6.0
	var bevel = 4.0 if large else 2.0
	var outline = PackedVector2Array()
	for pt in [Vector2(-half,ear),Vector2(-5,ear),Vector2(-5,0),Vector2(5,0),Vector2(5,ear),Vector2(half,ear),
			Vector2(half,-base/3),Vector2(half-bevel,-base),Vector2(-half+bevel,-base),Vector2(-half,-base/3)]:
		outline.append(pt+Vector2(x,y))
	var loc = COLUMN[col+2]+" · "+ROW[row]
	if z != 0.0:
		loc += " · "+("近端" if z>0.0 else "远端")
	_register({"step":2,"title":title,"where":loc,"note":note,"kind":"dou","col":col,"row":row,
		"pivot":Vector3(x,y-base*.5,z),"outline":outline,"width":half*2,"ear":ear,"base":base,
		"bevel":bevel,"low":y-base,"bed":y,"span":32.0 if large else 16.0})

func _long(title:String, loc:String, note:String, kind:String, pivot:Vector2, xy:Array, step:int=3) -> void:
	var arr = PackedVector2Array()
	for j in range(0,xy.size(),2):
		arr.append(Vector2(xy[j],xy[j+1]))
	_register({"step":step,"kind":kind,"title":title,"where":loc,"note":note,
		"pivot":Vector3(pivot.x,pivot.y,0),"outline":arr,"span":108.0 if kind=="cap" else 10.0})

func needed(step:int, title:String, fitted:Dictionary) -> Array:
	var result = []
	for i in stages[step]:
		if (title.is_empty() or pieces[i].title==title) and not fitted.has(i):
			result.append(i)
	return result
