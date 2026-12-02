extends RefCounted

const PINE_TOWN_POINT := Vector2(-48, 37)
# Keep the contact and the approach clear of the nearest patrol.
const PINE_MASTER_POINT := PINE_TOWN_POINT + Vector2(3.4, -2.2)

const SITES := {
	"forest": {
		"title": "青篁村", "actor": "唐栖", "point": Vector2(-31, -10), "role": "采药人",
		"tint": Color("aadd91"), "appearance": {
			"name": "唐栖", "bangs": 0, "preset": -1, "face_width": 58.0, "face_length": 51.0,
			"eye_size": 56.0, "smile": 67.0, "hair_length": 64.0, "hair_volume": 58.0,
			"hair_color": "#62514a", "eye_color": "#91aa68", "skin_color": "#f4cfb3", "outfit_color": "#52836d",
		},
	},
	"snow": {
		"title": "霜阶关", "actor": "霍雪声", "point": Vector2(-28, -43), "role": "驻关人",
		"tint": Color("c1e9ff"), "appearance": {
			"name": "霍雪声", "bangs": 1, "preset": -1, "face_width": 43.0, "face_length": 61.0,
			"eye_size": 42.0, "brow": 46.0, "hair_length": 48.0, "hair_volume": 42.0,
			"hair_color": "#a7afc6", "eye_color": "#6f92c4", "skin_color": "#f2dcd6", "outfit_color": "#6881a3",
		},
	},
	"ferry": {
		"title": "镜汀渡", "actor": "叶孤舟", "point": Vector2(31, -8), "role": "渡口舟人",
		"tint": Color("a8efeb"), "appearance": {
			"name": "叶孤舟", "bangs": 0, "preset": -1, "face_width": 54.0, "face_length": 56.0,
			"eye_size": 49.0, "smile": 54.0, "hair_length": 53.0, "hair_volume": 50.0,
			"hair_color": "#383e64", "eye_color": "#6da7b5", "skin_color": "#deb29b", "outfit_color": "#487c8e",
		},
	},
	"marsh": {
		"title": "芦灯驿", "actor": "岑一灯", "point": Vector2(29, -37), "role": "行商",
		"tint": Color("ffce84"), "appearance": {
			"name": "岑一灯", "bangs": 1, "preset": -1, "face_width": 53.0, "face_length": 49.0,
			"eye_size": 57.0, "smile": 73.0, "hair_length": 57.0, "hair_volume": 56.0,
			"hair_color": "#97614e", "eye_color": "#b18659", "skin_color": "#eac1a1", "outfit_color": "#ac7763",
		},
	},
	"forge": {
		"title": "赤砂坊", "actor": "炎知衡", "point": Vector2(-33, 22), "role": "炉师",
		"tint": Color("ffbb8b"), "appearance": {
			"name": "炎知衡", "bangs": 1, "preset": -1, "face_width": 64.0, "face_length": 52.0,
			"eye_size": 45.0, "brow": 56.0, "smile": 42.0, "hair_length": 39.0,
			"hair_color": "#664136", "eye_color": "#ae674c", "skin_color": "#d9a78e", "outfit_color": "#9b4a34",
		},
	},
	"archive": {
		"title": "叠碑坡", "actor": "沈见微", "point": Vector2(-12, 39), "role": "碑官",
		"tint": Color("e6ddb7"), "appearance": {
			"name": "沈见微", "bangs": 0, "preset": -1, "face_width": 45.0, "face_length": 62.0,
			"eye_size": 49.0, "brow": 36.0, "hair_length": 73.0, "hair_volume": 51.0,
			"hair_color": "#666271", "eye_color": "#727b8c", "skin_color": "#efcfc1", "outfit_color": "#7d7665",
		},
	},
	"tea": {
		"title": "听雨坪", "actor": "云满枝", "point": Vector2(15, 45), "role": "茶博士",
		"tint": Color("d3ebb0"), "appearance": {
			"name": "云满枝", "bangs": 0, "preset": -1, "face_width": 55.0, "face_length": 51.0,
			"eye_size": 59.0, "smile": 66.0, "hair_length": 63.0, "hair_volume": 65.0,
			"hair_color": "#786878", "eye_color": "#84945b", "skin_color": "#f0d3ae", "outfit_color": "#739262",
		},
	},
	"steppe": {
		"title": "风纛原", "actor": "贺从野", "point": Vector2(35, 20), "role": "巡路人",
		"tint": Color("dfd0ff"), "appearance": {
			"name": "贺从野", "bangs": 1, "preset": -1, "face_width": 48.0, "face_length": 58.0,
			"eye_size": 47.0, "brow": 53.0, "smile": 51.0, "hair_length": 44.0,
			"hair_color": "#343752", "eye_color": "#9894bf", "skin_color": "#dcab98", "outfit_color": "#565f89",
		},
	},
	"pine_town": {
		"title": "松岫镇", "actor": "骆松庭", "point": PINE_TOWN_POINT, "role": "松岫药商",
		"tint": Color("d9d6a4"), "appearance": {
			"name": "骆松庭", "bangs": 2, "preset": -1, "face_width": 59.0, "face_length": 47.0,
			"eye_size": 48.0, "brow": 46.0, "smile": 70.0, "hair_length": 51.0, "hair_volume": 61.0,
			"hair_color": "#786749", "eye_color": "#9b8057", "skin_color": "#dfb99e", "outfit_color": "#71816a",
		},
	},
}
