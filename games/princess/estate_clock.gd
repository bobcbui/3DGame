extends RefCounted

const Inventory:=preload("res://scripts/space_inventory.gd")
const DAY_SECONDS:=960.0
const FIRST_HOUR:=16.0
const SAVE_KEY:="estate_clock_epoch"
var _home_hour:=FIRST_HOUR
var _home_tick:=Time.get_ticks_msec()
var _host_hour:=-1.0
var _host_tick:=0

func open(inventory: Inventory) -> void:
	var now:=Time.get_unix_time_from_system()
	var epoch:Variant=inventory.preference(SAVE_KEY,null)
	if not (epoch is int or epoch is float) or not is_finite(float(epoch)) or float(epoch)<=0:
		epoch=now
		inventory.set_preference(SAVE_KEY,epoch)
	_home_hour=fposmod(FIRST_HOUR+(now-float(epoch))*24.0/DAY_SECONDS,24.0)
	_home_tick=Time.get_ticks_msec()
	return_home()

func follow_host(hour: float) -> void:
	if not is_finite(hour) or hour<0.0 or hour>=24.0: return
	_host_hour=hour
	_host_tick=Time.get_ticks_msec()

func return_home() -> void:
	_host_hour=-1.0

func hours() -> float:
	var local:=_host_hour<0.0
	var elapsed:=float(Time.get_ticks_msec()-(_home_tick if local else _host_tick))*.001
	return fposmod((_home_hour if local else _host_hour)+elapsed*24.0/DAY_SECONDS,24.0)

static func caption(hour: float) -> String:
	var minute:=floori(fposmod(hour,24.0)*60)
	var period:="夜晚"
	if minute>=310 and minute<420: period="清晨"
	elif minute>=420 and minute<1020: period="白天"
	elif minute>=1020 and minute<1160: period="黄昏"
	return "%s  %02d:%02d" % [period,minute/60,minute%60]
