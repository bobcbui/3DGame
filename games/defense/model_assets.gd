extends RefCounted

const Rules := preload("res://games/defense/defense_rules.gd")
const UNITS := "res://games/defense/assets/models/units.res#"

static func include_models(entries: Dictionary, _group: String) -> void:
	for kind: String in Rules.TRAPS:
		var trap: Dictionary = Rules.TRAPS[kind]
		for tier in range(1, 4):
			var id := UNITS + "%s_%d_%s" % [kind, tier, trap.color.to_html()]
			if entries.has(id):
				entries[id].title = "%s · %d 阶" % [trap.title, tier]
	for enemy: Dictionary in Rules.ENEMIES.values():
		var id := UNITS + str(enemy.color.to_html())
		if entries.has(id):
			entries[id].title = enemy.title

