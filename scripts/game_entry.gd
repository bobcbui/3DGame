extends Resource
## The data and scene needed to display and launch one game from the lobby.

const Lobby := preload("res://scripts/game_lobby.gd")

## Relative former model paths mapped to canonical shared resources. These
## are strings so a lobby card never causes a mesh or scene to load.
@export var moved_models: Dictionary[String, String] = {}
@export var lobby_script: Script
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


func lobby() -> Lobby:
	if not lobby_script: return null
	return lobby_script.new() as Lobby


func validation_error(folder: String) -> String:
	if lobby_script and (lobby_script.get_base_script() != Lobby or lobby_script.resource_path.get_base_dir() != folder):
		return "大厅扩展须在本目录中继承 GameLobby"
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
