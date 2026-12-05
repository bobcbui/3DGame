extends RefCounted

const BOARD := Vector2(-80.4,-229)
const BRIDGE_A := Vector2(-100,-241.4)
const BRIDGE_B := Vector2(-94,-254)
const BRIDGE_EXIT := BRIDGE_B+Vector2(3.5,.7)
const TIMBER := Vector2(343,-102)
const BELL := Vector2(-77,-230)
const CLINIC := Vector2(35,-10)
const TOWER := Vector2(-98,-219.5)
const TRACKS := [Vector2(-96,-247),Vector2(-90,-246),Vector2(-84,-246)]
const LANES := ["西径","中径","东径"]
const SIGNS := ["西径与东径各有一串细长爪印，步距大。快兽会从两翼交替下山。","中径灌木被成排压倒，脚印重叠。兽群会沿中间的窄道成批通过。","东径折枝最多，西径只有零星足迹。前队从东侧进，随后有兽绕向西侧。"]
const JOBS := {"yu":"百工坊 · 看修缮图","lan":"北阵台 · 校验阵位","ning":"北界 · 领取巡山信"}
const HOME := {"yu":Vector2(-90,-226),"lan":Vector2(-84,-239),"ning":Vector2(-94,-238.7)}
const LODGE := Vector2(-94,-228.7)
const NOVICES := {
	"he":{"name":"禾音","role":"渡口医徒","point":CLINIC,"place":"镜汀渡","color":"#7ba78c","wish":"我答应了渡口的船家，每旬回来义诊。山里能给我留这一天吗？","promise":"允准每旬下山义诊","duty":"每旬赴镜汀渡义诊"},
	"qiao":{"name":"乔栎","role":"木行学徒","point":Vector2(339,-101),"place":"鹤栖花坞","color":"#b48465","wish":"北麓那根旧梁是师父留下的。我想亲眼看它重新架起来，再拜入山门。","promise":"约定保留旧梁","duty":"照看北麓旧梁"},
	"su":{"name":"苏弦","role":"守钟人","point":Vector2(72,-61),"place":"松灯寺","color":"#9684bc","wish":"我想学认兽声。开山之后，能让我进观阵楼读真正的守山记录吗？","promise":"允准研读守山录","duty":"整理守山录"},
}
const HOME_PUPILS := {"he":Vector2(-94,-225.5),"qiao":Vector2(-102,-238.5),"su":Vector2(-101,-219.8)}
const FINDS := {
	"yu":{"point":Vector2(350,-98),"place":"鹤栖花坞","name":"旧木绞盘","desc":"凤榆取出卡在齿轮间的木屑。绞盘又能提起水桶，轮毂下面还刻着北麓桥匠的名字。"},
	"lan":{"point":Vector2(850,-84),"place":"松涛瀑","name":"瀑下水纹","desc":"闻岚以灵光描过湿石，三道藏在水痕里的旧阵纹同时亮起。"},
	"ning":{"point":Vector2(903,-92),"place":"断松岭","name":"折枝兽径","desc":"宁霁拨开枝叶，认出了绕过兽穴的小路，把沿途的爪印描进巡山信。"},
}
const ROOMS := {"hall":"同门舍","shop":"百工坊","tower":"观阵楼"}
const LESSONS := {"restore":"回息诀","barrier":"青岚护印","spark":"引星诀"}
const DAY_SECONDS := 240.0
enum Rite { PREPARE, TOUR, TEACH, COMPLETE }
var active := false
var tracked := false
var timber := false
var lifted := false
var inspected := false
var invited: Array[String] = []
var met: Array[String] = []
var visits: Array[String] = []
var finds: Array[String] = []
var follower := ""
var rite := Rite.PREPARE
var pupil := ""
var lesson := ""
var day := 1
var clock := 70.0
var clinic_done := -1
var reviewed := false
var reports := 0
var forecast_read := false
var scouted := false
var last_report := {}

func record() -> Dictionary:
	return {"active":active,"tracked":tracked,"timber":timber,"lifted":lifted,"inspected":inspected,"met":met.duplicate(),"invited":invited.duplicate(),"visits":visits.duplicate(),"finds":finds.duplicate(),"follower":follower,"rite":rite,"pupil":pupil,"lesson":lesson,"day":day,"clock":clock,"clinic_done":clinic_done,"reports":reports,"reviewed":reviewed,"forecast_read":forecast_read,"scouted":scouted,"last_report":last_report.duplicate(true)}

static func ids(data: Variant, allowed: Dictionary) -> Array[String]:
	var result: Array[String]=[]
	if data is Array:
		for id in data:
			if id is String and allowed.has(id) and id not in result: result.append(id)
	return result

func restore(raw: Variant) -> void:
	if not raw is Dictionary or raw.get("active")!=true: return
	active=true
	tracked=raw.get("tracked")==true
	timber=raw.get("timber")==true
	lifted=timber and raw.get("lifted")==true
	inspected=lifted and raw.get("inspected")==true
	met=ids(raw.get("met"),NOVICES)
	invited=ids(raw.get("invited"),NOVICES)
	visits=ids(raw.get("visits"),ROOMS)
	finds=ids(raw.get("finds"),FINDS)
	rite=clampi(int(raw.get("rite",0)),0,Rite.COMPLETE)
	pupil=str(raw.get("pupil",""))
	lesson=str(raw.get("lesson",""))
	var id:=str(raw.get("follower",""))
	if JOBS.has(id) or (rite==Rite.COMPLETE and id in invited): follower=id
	day=maxi(1,int(raw.get("day",1)))
	clock=clampf(float(raw.get("clock",70)),0,DAY_SECONDS-.01)
	clinic_done=int(raw.get("clinic_done",-1))
	reviewed=raw.get("reviewed")==true
	reports=maxi(0,int(raw.get("reports",0)))
	forecast_read=raw.get("forecast_read")==true
	scouted=raw.get("scouted")==true
	if raw.get("last_report") is Dictionary and raw.last_report.get("lanes") is Array and raw.last_report.lanes.size()==3: last_report=raw.last_report

func evening() -> bool: return clock>=DAY_SECONDS*.65
func clinic_day() -> bool: return (day-1)%10==0
func senior_point(id: String) -> Vector2: return LODGE if id=="ning" and not evening() else HOME[id]
func novice_point(id: String) -> Vector2:
	if rite==Rite.COMPLETE and id in invited:
		if id=="he" and clinic_day(): return CLINIC
		return HOME_PUPILS[id]
	if rite in [Rite.TOUR,Rite.TEACH] and id in invited: return BELL+Vector2(-1.3,(invited.find(id)-1)*1.4)
	return NOVICES[id].point

func ready() -> bool:
	return inspected and met.size()==NOVICES.size() and not invited.is_empty() and reviewed and scouted

func step(point: Vector2,words: String) -> Dictionary: return {"point":point,"text":words}
func next_step() -> Dictionary:
	if not active: return step(BOARD,"到宗谱碑筹办首届开山大典。")
	if rite==Rite.COMPLETE: return step(BELL,"开山礼成。可到钟旁重拍合影，或约同门下山。")
	if rite==Rite.TEACH: return step(BELL,"回钟前选一名新弟子，亲授基础术法。")
	if rite==Rite.TOUR:
		for id: String in ROOMS:
			if id not in visits: return step({"hall":Vector2(-97,-229.5),"shop":Vector2(-86,-227.5),"tower":TOWER}[id],"带新弟子参观"+str(ROOMS[id])+"。")
	if not timber: return step(TIMBER,"到鹤栖花坞检查木纹，为北麓旧栈道选料。")
	if not lifted: return step(BRIDGE_A,"在旧栈道南端用引藤诀牵回悬梁。断松岭守林人可传授此术。")
	if not inspected:
		if follower!="yu": return step(HOME.yu,"邀请凤榆同行，请她一起验桥。")
		return step(BRIDGE_B,"与凤榆从南端踏上栈道，走到北端验收。")
	for id: String in NOVICES:
		if id not in met: return step(NOVICES[id].point,"到"+str(NOVICES[id].place)+"听"+str(NOVICES[id].name)+"的心愿。")
	if invited.is_empty(): return step(CLINIC,"至少与一名候选人订下入门约定。")
	if not scouted:
		if not forecast_read: return step(senior_point("ning"),"傍晚在北界向宁霁领巡山信，可在同门舍歇到傍晚。")
		return step(TRACKS[evidence_lane()],"依巡山信察看北界的足迹与折枝。")
	if reports==0: return step(HOME.lan,"找闻岚启动校阵，守完后到观阵楼复盘。")
	if not reviewed: return step(TOWER,"去观阵楼翻阅本轮守山录，再筹备开山礼。")
	return step(BELL,"在钟前核对首批名单，鸣钟开山。")

func evidence_lane() -> int: return reports%3

func visible_evidence(lane_id: int) -> bool:
	return lane_id==evidence_lane() or (evidence_lane()==0 and lane_id==2) or (evidence_lane()==2 and lane_id==0)
func lane(sequence: int) -> int:
	match reports%3:
		0: return [0,2][sequence%2]
		1: return 1
		_: return 0 if sequence%4==3 else 2

func roster() -> String:
	var names:=PackedStringArray()
	for id: String in invited: names.append(NOVICES[id].name)
	return "、".join(names)

func recap() -> String:
	if last_report.is_empty(): return "还没有守山记录。"
	var lines:=PackedStringArray(["最近一战 · "+str(last_report.get("result",""))])
	if last_report.has("layout"): lines.append(last_report.layout)
	for i in 3:
		var lane_data: Dictionary=last_report.lanes[i]
		lines.append("%s　来兽 %d　拦下 %d　漏过 %d　尚在坡上 %d"%[LANES[i],lane_data.sent,lane_data.stopped,lane_data.leaked,maxi(0,lane_data.sent-lane_data.stopped-lane_data.leaked)])
	return "\n".join(lines)

static func photo_path(save: String) -> String:
	return "" if save.is_empty() else save.get_basename()+".opening.png"
