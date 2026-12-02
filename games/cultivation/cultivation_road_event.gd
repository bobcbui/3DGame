extends RefCounted

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const ACTION_RADIUS := 1.9
const ESCORT_RADIUS := 5.2
const ABANDON_RADIUS := 33.0
const CART_SPEED := 1.45
const AMBUSH_SECONDS := Journey.ROAD_SECONDS
const PATH := [Journey.ROAD_AMBUSH, Journey.ROAD_END]
const TRACK_WOLF := Journey.ROAD_SIGIL + Vector2(1.4, -0.6)
const AMBUSH_WOLVES := [Journey.ROAD_AMBUSH + Vector2(-2.05, 0.15), Journey.ROAD_AMBUSH + Vector2(1.85, 0.65)]
const WOLF_SPEC := {"offset": Vector3.ZERO, "guardian": false, "display_name": "循铃霜狼", "health": 60,
	"behavior": "road_wolf", "encounter": "road"}

enum Phase { WAITING, ESCORT, TRACK, DONE }

var phase := Phase.WAITING
var cart := Journey.ROAD_START
var time_left := 0.0
var _leg := 0

func action(player: Vector2) -> String:
	match phase:
		Phase.WAITING:
			if player.distance_squared_to(Journey.ROAD_START) <= ACTION_RADIUS * ACTION_RADIUS:
				return "escort"
			if player.distance_squared_to(Journey.ROAD_TRACK) <= ACTION_RADIUS * ACTION_RADIUS:
				return "track"
		Phase.TRACK:
			if player.distance_squared_to(Journey.ROAD_SIGIL) <= ACTION_RADIUS * ACTION_RADIUS:
				return "dispel"
	return ""

func start(action_id: String) -> void:
	if phase != Phase.WAITING:
		return
	match action_id:
		"escort":
			phase = Phase.ESCORT
		"track":
			phase = Phase.TRACK

func tick(delta: float, player: Vector2, active_wolves: bool) -> String:
	if phase not in [Phase.ESCORT, Phase.TRACK]:
		return ""
	if player.distance_squared_to(Journey.ROAD_START) > ABANDON_RADIUS * ABANDON_RADIUS:
		reset()
		return "abandon"
	if phase != Phase.ESCORT:
		return ""
	if active_wolves:
		time_left = maxf(0.0, time_left - delta)
		if is_zero_approx(time_left):
			reset()
			return "timeout"
		return ""
	time_left = 0.0
	if player.distance_squared_to(cart) > ESCORT_RADIUS * ESCORT_RADIUS:
		return ""
	var destination: Vector2 = PATH[_leg]
	cart = cart.move_toward(destination, CART_SPEED * delta)
	if cart != destination:
		return ""
	_leg += 1
	if _leg == PATH.size():
		reset(true)
		return "complete"
	time_left = AMBUSH_SECONDS
	return "ambush"

func reset(done := false) -> void:
	phase = Phase.DONE if done else Phase.WAITING
	cart = Journey.ROAD_END if done else Journey.ROAD_START
	time_left = 0.0
	_leg = 0

func snapshot() -> Dictionary:
	return {"phase": phase, "cart": cart, "time_left": time_left, "leg": _leg}

func apply_snapshot(state: Dictionary) -> void:
	phase = int(state.phase) as Phase
	cart = state.cart
	time_left = float(state.time_left)
	_leg = int(state.get("leg", 0))
