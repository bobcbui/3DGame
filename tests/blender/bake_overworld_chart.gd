extends SceneTree
const Chart := preload("res://games/cultivation/cultivation_chart_survey.gd")

func _initialize() -> void:
	Chart.Geo.configure_seed(Chart.Geo.Frontier.Landform.DEFAULT_SEED)
	var map := Chart.render()
	var error := map.save_png("res://games/cultivation/assets/yunling_relief.png")
	print("WORLD_CHART ", map.get_size(), " ", error_string(error))
	quit(error)
