extends RefCounted
## One course, five plates. The identification notes and the mesh data share
## the same stable member IDs. +X goes out to the eaves, Z along the facade.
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
	"沿进深放置五件。华头子与里转华栱是一根木料，随同落位。",
	"将盖斗板拖到上方，系统将自动加粗剖断线。"
]
const CROSS_NOTES = [
	"安在栌枓口内。栱心向上开口，接纳第一道华栱收窄的榫肩。",
	"坐在里一跳的交互枓上，向两边展开，上承里慢栱。",
	"叠在泥道栱上。两端伸得更远，承接上层柱头枋。",
	"坐在外一跳的交互枓上，栱心与承昂的华头子相交。",
	"位于里二跳，上承算桯枋，和檐外的令栱遥相对应。",
	"叠在里瓜子栱上，栱头向两边伸出，上承里罗汉枋。",
	"沿面阔接续，落在壁内慢栱上。正心的槽口让过斜向的昂身。",
	"叠在外瓜子栱上，栱心下部顺昂身开口，两端托住外罗汉枋。",
	"外二跳的枓直接坐在下昂上。这道令栱架在枓口，与耍头相交。",
	"在里侧令栱之上，承接室内平棊。这里与伸入里侧的昂尾相接。",
	"在里一跳的慢栱上，与檐外同层罗汉枋方向平行。",
	"位于柱头枋上方，与衬枋头搭接。原图未画全草栿，本名由同型图例推定。",
	"在外一跳的慢栱上，与衬枋头交接。和里侧罗汉枋沿同一方向展开。",
	"位于檐外最远一跳，由外令栱承托。里侧留卯口，接住衬枋头的短榫。"
]
const LONG_NOTES = {
	"hua":["第一跳 · 里外","底面开口宽二十分、深五分。两颊各收一分，嵌入泥道栱的上口。"],
	"nose":["里转华栱 · 外承昂","一材两用。里端是出跳的华栱，外端是华头子，刻两卷瓣，顺斜面托住下昂。"],
	"ang":["外二跳 · 斜向檐口","昂尾伸入室内，昂腹与华头子斜口咬合。昂背坐枓处削平，昂尖继续外伸。"],
	"shua":["令栱层 · 里外两出","两段耍头顺昂身斜势分开，分别穿过里外令栱。两端的斜杀与昂尖不同。"],
	"chen":["耍头上 · 至橑檐枋","衬枋头在耍头上方。后端顺昂背收住，前端以短榫接入橑檐枋。"],
	"cap":["顶层 · 平板与斜板","两块平板与两块斜板成组落位。粗线标出剖断面，细线保留可见轮廓。"]
}

var pieces: Array[Dictionary] = []
var groups: Array = [[],[],[],[],[]]
var stages: Array = [[],[],[],[],[]]


func _init() -> void:
	# The offline generator trims each joint and projects the resulting solids.
	# Importing a foreign scene, or running solid booleans during play, is unnecessary.
	var source = FileAccess.get_file_as_string("res://assets/joinery.json")
	var data: Array = JSON.parse_string(source)
	assert(data.size() == 49)
	for record in data:
		var id = pieces.size()
		var location = COLUMN[int(record.col)+2]+" · "+ROW[int(record.row)]
		var pos = record.pivot
		var bounds = record.bounds
		var profiles: Array[PackedVector2Array] = []
		for path in record.profiles:
			var points = PackedVector2Array()
			for j in range(0,path.size(),2):
				points.append(Vector2(path[j],path[j+1]))
			profiles.append(points)
		var d = {"id":id, "title":record.name, "kind":record.kind, "step":int(record.step),
			"col":int(record.col), "row":int(record.row), "where":location,
			"pivot":Vector3(pos[0],pos[1],pos[2]), "profiles":profiles, "outline":profiles[0],
			"low":bounds[1], "high":bounds[4], "span":bounds[5]-bounds[2], "width":bounds[3]-bounds[0],
			"vertices":PackedFloat32Array(record.vertices), "faces":PackedInt32Array(record.faces)}
		match d.step:
			1:
				d.note = CROSS_NOTES[id]
			2:
				d.bed = d.row*LIFT
				d.base = d.bed-d.low
				d.note = _bearing_note(d)
			_:
				d.where = LONG_NOTES[d.kind][0]
				d.note = LONG_NOTES[d.kind][1]
		pieces.append(d)
		stages[d.step].append(id)
		if not d.title in groups[d.step]:
			groups[d.step].append(d.title)
	# The tray is a reading order. A student can fit any piece in this step.
	groups[1] = ["泥道栱","瓜子栱","慢栱","令栱","柱头枋","罗汉枋","算桯枋","橑檐枋","压槽枋"]
	groups[2] = ["栌枓","交互枓","齐心枓","散枓"]
	groups[3] = ["华栱","华头子","下昂","耍头","衬枋头"]


func _bearing_note(d:Dictionary) -> String:
	match d.title:
		"栌枓":
			return "位于铺作最下方。十字枓口留四耳，纳入泥道栱和第一道华栱。"
		"散枓":
			d.where += " · "+("近端" if d.pivot.z>0.0 else "远端")
			for lower in pieces:
				if lower.kind=="gong" and lower.row+1==d.row and lower.col==d.col:
					return "置于%s的一端。另一枚在对端，两端枓口沿面阔共同承接上层构件。" % lower.title
			assert(false, "Missing arm below 散枓")
		"齐心枓":
			return "放在横栱当心，与两端的散枓一起承托上方的枋。"
	if d.row == 1 and d.col != 0:
		return "坐在第一道华栱的跳头，托起瓜子栱。转动视角能看到相交的两个方向。"
	if d.row == 2 and d.col == 2:
		return "此枓由下昂直接承托，枓底归平。昂尖从枓心向外伸出二十三分。"
	if d.row == 2 and d.col == -2:
		return "落在里转华栱的尽端，向上承接里令栱。"
	return "开十字口，把两个方向相交的构件接在一起。"


func needed(step:int, title:String, fitted:Dictionary) -> Array:
	var result = []
	for i in stages[step]:
		if (title.is_empty() or pieces[i].title==title) and not fitted.has(i):
			result.append(i)
	return result
