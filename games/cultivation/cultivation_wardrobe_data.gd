extends RefCounted
## Wardrobe item definitions shared by the dressing room and the avatar.

const WishCosmetics := preload("res://games/cultivation/cultivation_wish_cosmetics.gd")
const Wishes := preload("res://games/cultivation/cultivation_wish_data.gd")
const Realms := preload("res://games/cultivation/cultivation_realms.gd")

const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const SLOTS: Array[String] = ["head", "hair", "face", "robe", "waist", "back"]
const SLOT_NAMES := WishCosmetics.SLOT_NAMES
const PRESET_SLOTS := 3
const STARTER: Array[String] = [
	"jade_pin", "cloud_robe", "herbal_gourd", "no_hat", "cloud_cap", "silver_flow", "ink_ponytail",
	"auburn_braid", "night_robe", "bamboo_scroll", "willow_veil", "red_blindfold", "jade_charm", "ink_pouch",
]
const LOOKS := {
	"夜泊行旅": {
		"head": "cloud_cap", "hair": "ink_ponytail", "face": "willow_veil",
		"robe": "night_robe", "waist": "jade_charm", "back": "bamboo_scroll",
	},
	"采药归来": {
		"head": "jade_pin", "hair": "auburn_braid", "robe": "cloud_robe",
		"waist": "ink_pouch", "back": "herbal_gourd",
	},
	"星灯照雪": {
		"head": "frost_crown", "hair": "silver_flow", "face": "fox_mask",
		"robe": "ember_robe", "waist": "star_bells", "back": "star_veil",
	},
}

const EFFECTS := {
	"frost_crown": "冰蓝棱光在发冠两侧缓缓散开。",
	"frost_mantle": "雪屑沿短氅的边缘向后飘落。",
	"snowstride_mantle": "细雪从两肩滑下，护披边缘留下淡蓝光点。",
	"crane_plume": "暖金火星从羽尖迸出，飞远后逐渐变暗。",
	"grove_robe": "浅绿嫩叶从衣褶浮起，在腰侧轻旋。",
	"tide_halo": "清蓝潮珠绕过背环，从环外向上浮散。",
	"fox_mask": "细金砂在衣摆下方轻扬，贴近脚边消散。",
	"star_bells": "浅金亮点在腰侧闪动，回到主城时会响起铜铃。",
	"mirror_glass": "耳侧浮出薄薄的蓝色镜光。",
	"ember_robe": "烟红衣褶间升起几粒橙色余烬。",
	"star_veil": "淡紫星光从长绶之间向外亮起。",
}

const STARTER_APPEARANCE := {
	"jade_pin": {"title": "碧荷发簪", "slot": "head", "description": "新磨的青玉带一点薄荷色，簪头刻着一枚尚未舒开的荷叶。"},
	"cloud_robe": {"title": "云绛交领袍", "slot": "robe", "description": "绛紫交领压住浅梅色衣身，云纹沿襟口弯向腰间。"},
	"herbal_gourd": {"title": "金绳药葫芦", "slot": "back", "description": "琥珀色葫芦裹一圈旧金绳，塞子底下还能闻见晒干的药香。"},
	"no_hat": {"title": "不戴帽饰", "slot": "head", "description": "取下帽饰，发型仍可单独搭配。"},
	"cloud_cap": {"title": "青漆文冠", "slot": "head", "description": "深青发冠用细边围住黑漆冠面，前沿点一颗浅玉珠。"},
	"silver_flow": {"title": "霜缕长发", "slot": "hair", "description": "两鬓以淡蓝束起银白长发，肩后仍留出一缕松发。"},
	"ink_ponytail": {"title": "墨缎高辫", "slot": "hair", "description": "墨蓝长发束在脑后较高处，发带随发尾打成短结。"},
	"auburn_braid": {"title": "朱缨编发", "slot": "hair", "description": "赤褐发束拢作三股，末端缠有一条稍亮的朱绳。"},
	"night_robe": {"title": "渡夜星纹袍", "slot": "robe", "description": "靛色布面压住深蓝交襟，胸前以暗金线连起几颗星。"},
	"bamboo_scroll": {"title": "青竹行简", "slot": "back", "description": "一束细竹简斜挂在背后，竹片还带着林里晒青后的颜色。"},
	"willow_veil": {"title": "岚青纱", "slot": "face", "description": "烟青色细纱垂在鼻下，边沿由一根深绿纱线缀住。"},
	"red_blindfold": {"title": "丹缎眼罩", "slot": "face", "description": "丹色软缎松松扣在双鬓，细结下垂出一截暗红缀带。"},
	"jade_charm": {"title": "双鲤纹玉佩", "slot": "waist", "description": "腰间的浅绿玉扣刻着两条相向的鱼，玉扣下压着一簇短穗。"},
	"ink_pouch": {"title": "紫木香囊", "slot": "waist", "description": "紫棕囊口收着细绳结，布上留有一小段木色缝线。"},
}

const LEGACY_MANTLES := {
	"snowstride_mantle": {
		"title": "踏雪无痕", "slot": "back", "description": "深蓝长披覆着银白细边，三枚冰纹沿肩线向下排开。",
		"source": "在霁雪冰窟避开首领的全部扑击，再开启宝匣。",
	},
	"sealed_mantle": {
		"title": "琥珀披风", "slot": "back", "description": "赭金长线沿着琥珀色布面缝成细边。",
		"source": "首次完成任一秘境的封药挑战并开匣。",
	},
	"lantern_mantle": {
		"title": "月白披风", "slot": "back", "description": "布面浅青透白，披风下沿缝有一盏长灯纹。",
		"source": "首次完成任一秘境的护灯挑战，带完好的灵灯开匣。",
	},
}

static var ITEMS: Dictionary = _build_items()

static func _build_items() -> Dictionary:
	var items := {}
	for id: String in STARTER:
		items[id] = STARTER_APPEARANCE[id].merged({"source": "进入萝莉修仙传时获得。"})
	for realm: String in Wishes.CHOICES:
		for id: String in Wishes.CHOICES[realm]:
			if WishCosmetics.ITEMS.has(id):
				var hint := "%s开匣有机会获得，也可用%d枚%s兑换。" % [
					Realms.SITES[realm].title, Wishes.cost(id), Wishes.TOKEN_NAMES[realm],
				]
				items[id] = WishCosmetics.ITEMS[id].merged({"source": hint})
	items[Sect.SASH] = {"title": "绯樱门佩", "slot": "waist", "description": "五枚绯玉花瓣缀在金扣上，下面垂着一对细穗。", "source": "完成萝莉宗织衣阁的试衣任务后，向绮罗领取。"}
	items["huawu_robe"] = {"title":"花坞绯霞袍","slot":"robe","description":"绯蓼花染的桃红衣身，浅金叶纹沿交襟舒展。","source":"在鹤栖花坞采三束绯蓼花，到染坊染制。"}
	return items.merged(LEGACY_MANTLES)
