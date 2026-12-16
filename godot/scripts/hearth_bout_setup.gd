extends Control

signal chosen(area: int, mirror: bool, rival_character: int)
signal network_chosen(area: int, host: bool, address: String, port: int)
signal finished
var venue := OptionButton.new()
var opponent := OptionButton.new()
var play := Button.new()

func _ready() -> void:
	theme = GuildTheme.settings()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",GuildTheme.warm_panel())
	panel.position = Vector2(64,136)
	panel.custom_minimum_size = Vector2(410,0)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,24)
	panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	margin.add_child(stack)
	label(stack,"Hearth & Alloy",39)
	label(stack,"Opponent",20)
	opponent.add_item("Anvil  ·  CPU")
	opponent.add_item("Hearth & Alloy  ·  Player 2")
	opponent.add_item("Fillet  ·  CPU",5)
	opponent.add_item("Smoke  ·  CPU",2)
	opponent.add_item("Hearth mirror  ·  Host online",10)
	opponent.add_item("Hearth mirror  ·  Join online",11)
	stack.add_child(opponent)
	var address := LineEdit.new()
	address.placeholder_text = "Host IP or hostname"
	address.text = "127.0.0.1"
	stack.add_child(address)
	var port := SpinBox.new()
	port.prefix = "UDP port"
	port.min_value = 1
	port.max_value = 65535
	port.value = 7042
	stack.add_child(port)
	address.hide()
	port.hide()
	opponent.item_selected.connect(func(_item):
		address.visible = opponent.get_selected_id() == 11
		port.visible = opponent.get_selected_id() >= 10)

	label(stack,"Pitch",20)
	for i in ArenaStage.PITCHES.size()*CombatModel.AREAS_PER_PITCH:
		venue.add_item(ArenaStage.area_name(i),i)
	venue.select(6)
	venue.item_selected.connect(func(_which: int): queue_redraw())
	stack.add_child(venue)
	var actions := HBoxContainer.new()
	stack.add_child(actions)
	play.text = "Fight"
	play.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(play)
	GuildTheme.apply(play)
	play.pressed.connect(func():
		var id := opponent.get_selected_id()
		if id >= 10:
			network_chosen.emit(venue.get_selected_id(),id==10,address.text.strip_edges(),int(port.value))
		else: chosen.emit(venue.get_selected_id(),opponent.selected==1,id))
	var back := Button.new()
	back.text = "Back"
	actions.add_child(back)
	GuildTheme.apply(back,"secondary")
	back.pressed.connect(func(): finished.emit())
	var help := Button.new()
	help.text = "Controls"
	help.toggle_mode = true
	actions.add_child(help)
	GuildTheme.apply(help,"secondary")
	var guide := Label.new()
	guide.add_theme_stylebox_override("normal",GuildTheme.warm_panel())
	guide.position = Vector2(506,136)
	guide.add_theme_font_size_override("font_size",17)
	const Bout := preload("res://scripts/hearth_bout.gd")
	guide.text = Bout.CONTROL_GUIDE + "\n\n" + Bout.SECOND_GUIDE + "\n\n" + Bout.PAD_GUIDE + "\n\nLocal match     F1 / Start   Pause and controls"
	add_child(guide)
	guide.hide()
	help.toggled.connect(guide.set_visible)
	play.grab_focus()

func label(parent: Control, value: String, font_size: int) -> void:
	var node := Label.new()
	node.text = value
	node.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	node.add_theme_font_size_override("font_size",font_size)
	parent.add_child(node)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit()

func _draw() -> void:
	if venue.item_count:
		ArenaStage.draw(self,false,venue.get_selected_id(),.5,1.4)
		draw_rect(Rect2(Vector2.ZERO,size),Color("17191b44"))
