extends Resource
## The data and scene needed to display and launch one game from the lobby.

@export var title: String
@export var genre: String
@export var description: String
@export var button_text: String
@export var button_name: StringName
@export var accent: Color
@export var cover: Texture2D
@export_file("*.tscn") var scene_path: String
