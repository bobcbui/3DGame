extends RefCounted
## A pet shares its owner's level. Only a stable species ID is saved.
const Store:=preload("res://scripts/space_inventory.gd")
const SAVE_KEY:="estate_companion"
const RANGE:=20.0
const ENGAGE_TIME:=8.0
const PETS:={
	"star_moth":{"kind":21,"title":"星斑蛾","skill":"星粉闪耀","damage":22,"interval":2.1,
		"caption":"凝聚星粉，发出一束强光。","tint":Color("dec3ff"),"cue":&"starlight"},
	"river_kingfisher":{"kind":54,"title":"碧羽翠鸟","skill":"飞羽连袭","damage":12,"interval":1.25,
		"caption":"拍翼送出飞羽，攻击更频繁。","tint":Color("82ebd7"),"cue":&"bow"},
}

static func damage(id:String,level:int) -> int:
	if not PETS.has(id): return 0
	return roundi(float(PETS[id].damage)*(1.+.03*(clampi(level,1,Store.LEVEL_CAP)-1)))

static func selected(store:Store) -> String:
	var id:Variant=store.preference(SAVE_KEY,"")
	return id if id is String and PETS.has(id) else ""
