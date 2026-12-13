extends Resource
## The data and scene needed to display and launch one game from the lobby.

@export var listed := true
@export var lobby_order := 1000
@export var title: String
@export var genre: String
@export var description: String
@export var button_text: String
@export var button_name: StringName
@export var accent: Color
@export var cover: Texture2D
@export_file("*.tscn") var scene_path: String


func validation_error(folder: String) -> String:
	if title.strip_edges().is_empty() or button_text.strip_edges().is_empty():
		return "缺少标题或按钮文字"
	var id := String(button_name)
	if id.is_empty() or id != id.validate_node_name() or id.strip_edges() != id:
		return "按钮标识无效"
	if not cover: return "缺少封面"
	if scene_path.get_base_dir() != folder or scene_path.simplify_path() != scene_path:
		return "入口场景须位于本游戏目录"
	if scene_path.get_extension() != "tscn" or not ResourceLoader.exists(scene_path, "PackedScene"):
		return "找不到入口场景"
	return ""
