extends Control

const Study := preload("res://scripts/alloy_controller.gd")
const ICONS := preload("res://assets/fighters/hearth/rack-icons.png")
const SLOTS := ["daggers", "scythe", "hatchet", "broadsword"]
const LABELS := ["Daggers", "Scythe", "Hatchet", "Broadsword"]
var counts := [2, 1, 1, 1]
var status := ""
var offline := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(490,42)

func present(assist: Study, view: Dictionary, fighting: bool) -> void:
	for i in SLOTS.size(): counts[i] = int(view.stock[SLOTS[i]])
	offline = fighting and int(view.down_age) >= 0
	status = ""
	if offline:
		var tenths := ceili(float(Study.KNOCKDOWN_TICKS - int(view.down_age)) / 6)
		status = "Alloy down  %.1f s" % (tenths * 0.1)
	elif fighting:
		status = assist.instruction.status(assist.rack)
		if status.is_empty() and assist.phase in ["return","offer"] and not str(view.carried).is_empty():
			status = "Returning  ·  " + str(view.carried).capitalize()
	queue_redraw()

func _draw() -> void:
	var cream := Color("ffecc9")
	var spent := Color("939494")
	for i in SLOTS.size():
		var x := float(i * 67)
		var tone := cream if counts[i] > 0 else spent
		var cell := Rect2(x,0,65,43)
		draw_rect(cell,Color("1b1d20e8"))
		draw_texture_rect_region(ICONS,Rect2(x+15,0,35,27),Rect2(i*64,0,64,50),tone)
		draw_string(GuildTheme.SEMIBOLD,Vector2(x,39),LABELS[i],HORIZONTAL_ALIGNMENT_CENTER,65,13,tone)
		if i == 0:
			for charge in 2:
				var pip := Rect2(x+53,5+charge*9,6,6)
				if counts[i] > charge: draw_rect(pip,tone)
				else: draw_rect(pip,spent,false,1.0)
	if not status.is_empty():
		var x := float(SLOTS.size()*67+4)
		var width := GuildTheme.SEMIBOLD.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x + 16
		draw_rect(Rect2(x,4,width,30),Color("1b1d20ef"))
		draw_string(GuildTheme.SEMIBOLD,Vector2(x+8,25),status,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("ffb88d") if offline else cream)
