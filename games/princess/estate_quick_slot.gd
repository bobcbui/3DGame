extends "res://games/princess/estate_bar_button.gd"
const HotbarSlot:=preload("res://games/princess/estate_action_slot.gd")
const Craft:=preload("res://games/princess/estate_crafting.gd")
var item:=""
var amount:=-1

func setup(key:Key) -> void:
	super.setup(key)
	name="QuickSlot"+key_label
	accent=Style.GOLD

func show_item(id:String,count:int) -> void:
	if item==id and amount==count: return
	item=id
	amount=count
	art=HotbarSlot.art(id)
	tooltip_text="%s · %s × %d\n恢复 %d 点气血和 30 点耐力\n按 I 在背包中切换食物"%[key_label,Craft.NAMES[id],amount,Craft.FOOD_HEAL[id]]
	queue_redraw()

func _draw() -> void:
	if not art: return
	draw_art(Color.WHITE if amount>0 else Color("a2b0ce88"),.82)
	draw_value(str(amount) if amount<=999 else "999+",Vector2(5,size.y-6),13 if amount<=999 else 11,Style.GOLD if amount>0 else Style.MUTED)
	draw_key()
