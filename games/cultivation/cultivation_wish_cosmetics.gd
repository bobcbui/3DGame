extends RefCounted

const SLOTS := ["head", "hair", "face", "robe", "waist", "back"]
const SLOT_NAMES := {
	"head": "帽饰", "hair": "发型", "face": "脸饰", "robe": "衣袍", "waist": "腰饰", "back": "背饰",
}
const ITEMS := {
	"frost_crown": {"title": "听雪棱冠", "slot": "head", "description": "细银拱沿束住额发，三片冰棱向晨光展开。"},
	"frost_mantle": {"title": "松霜短氅", "slot": "back", "description": "霜白叠领压着蓝灰氅面，边缘缀有三枚雪纹坠。"},
	"crane_plume": {"title": "丹翎肩屏", "slot": "back", "description": "绯色长翎从一侧肩后舒展，金羽轴在深色翎边间显露。"},
	"grove_robe": {"title": "新篁叠襟", "slot": "robe", "description": "青绿叶裁叠成长襟，竹金细缝从衣肩一路收至腰间。"},
	"tide_halo": {"title": "回汐双环", "slot": "back", "description": "两道错开的青铜潮环绕着玉心，水纹凝在环端。"},
	"fox_mask": {"title": "朱砂游狐面", "slot": "face", "description": "象牙色半面留出双眼，额尖和颊侧各染一笔朱砂。"},
	"star_bells": {"title": "候星铃串", "slot": "waist", "description": "三枚紫铜小铃依次垂在腰侧，铃下垂着绛色绳结。"},
	"mirror_glass": {"title": "凫光镜佩", "slot": "face", "description": "耳侧铜链牵住一枚青镜，细蓝刻线沿着镜片外沿。"},
	"ember_robe": {"title": "含烬长襟", "slot": "robe", "description": "烟绛衣肩连着赤褐长襟，暗金裁边如窑口未熄的余火。"},
	"star_veil": {"title": "望络双绶", "slot": "back", "description": "深浅两条紫绶垂在肩后，金线把绶上的星点连成一列。"},
	"pine_robe": {"title": "松烟印袍", "slot": "robe", "description": "墨松色叠襟围住青灰衣身，交领前压着一枚赭金方印。"},
}
