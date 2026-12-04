extends Control

const KEYS := ["1","2","3","4"]
const SECOND := ["R","T","Y","U"]
const PAD := ["X","Y","LB","RB"]
const NAMES := ["Daggers","Scythe","Hatchet","Broadsword"]
var queue: Array[String] = []
var player := 0
var pad := false
var remaining := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func present(order: Array[String], owner: int, gamepad: bool, time_left: float) -> void:
	queue = order
	player = owner
	pad = gamepad
	remaining = time_left
	show()
	queue_redraw()

func _draw() -> void:
	var width := minf(size.x*.87,756)
	var x := (size.x-width)*.5
	var y := size.y-108
	var accent := Color("#78c8cf") if player==1 else Color("#ffaa5e")
	draw_rect(Rect2(x,y,width,88),Color("#16151af5"))
	draw_rect(Rect2(x,y,width*remaining,3),accent)
	var cell := (width-24)/4
	var font := GuildTheme.SEMIBOLD
	for i in 4:
		var left := x+12+i*cell
		var filled := i<queue.size()
		var r := Rect2(left+2,y+10,cell-5,35)
		draw_rect(r,Color("#493a34") if filled else Color("#28272a"))
		if filled: draw_rect(Rect2(r.position,Vector2(3,r.size.y)),accent)
		draw_string(font,r.position+Vector2(10,24),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,15,accent)
		draw_string(font,r.position+Vector2(26,25),queue[i].capitalize() if filled else "—",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#fff4df") if filled else Color("#a59e98"))
	var keys := PAD if pad else (SECOND if player==1 else KEYS)
	var bindings := PackedStringArray()
	for i in 4: bindings.append("%s  %s" % [keys[i],NAMES[i]])
	draw_string(font,Vector2(x,y+70),"P%d     %s" % [player+1,"       ".join(bindings)],HORIZONTAL_ALIGNMENT_CENTER,width,17,Color("#e4d8c6"))
