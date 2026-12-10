extends NativePeer

const Simulation := preload("res://scripts/hearth_mirror_simulation.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const HEARTH_ID := 6

var bout: Mirror
var simulation: Simulation
var keys := 0
var pad_buttons := 0
var pad_axes := 0
var pad := -1
var rules := "hearth-mirror-1"

func connect_bout(scene: Mirror,host: bool,address: String,port: int) -> Error:
	bout = scene
	bout.online = self
	Input.joy_connection_changed.connect(func(device: int,connected: bool):
		if not connected and device==pad:
			pad=-1
			pad_buttons=0
			pad_axes=0)
	bout.set_physics_process(false)
	for file: String in ["hearth_ground","hearth_throw","hearth_pair","hearth_izuna","hearth_acting","hearth_acting_rack","hearth_reactions","hearth_instruction_art"]:
		var path := "res://data/"+file+".json"
		rules += FileAccess.get_sha256(path)
	rules = rules.sha256_text()
	match_started.connect(func(_instant): bout.start_fighting())
	rematch_changed.connect(func(): bout.hint.text = "Rematch requested · waiting for both players")
	match_ended.connect(func(): bout.hint.text = error+"   ·   Esc to leave")
	var result := begin(null,host,address,port,HEARTH_ID,false,bout.area)
	bout.hint.text = ("Waiting on UDP %d" % port if host else "Connecting to %s" % address) if result == OK else error_string(result)
	return result

func _exit_tree() -> void: close()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		keys = 0
		pad_buttons = 0
		pad_axes = 0

func accepts_character(id: int) -> bool: return id == HEARTH_ID
func accepts_pitch(id: int) -> bool: return id in range(9)
func rules_fingerprint() -> String: return rules
func round_model() -> RollbackSession.Simulation: return simulation

func reset_simulation(_characters: Array,kind: RoundStart) -> void:
	if kind == RoundStart.FIRST: bout.score.reset()
	if kind == RoundStart.REMATCH: bout.score.reset_match()
	bout.area = match_pitch
	bout.release_directions()
	bout.reset_round(false)
	simulation = Simulation.new(bout)
	keys = 0
	pad_buttons = 0
	pad_axes = 0

func confirmed_winner() -> int:
	if session == null or bout.phase != "result" or bout.age < bout.WINNER_HOLD: return -1
	var confirmed := mini(session.confirmed[0],session.confirmed[1])
	if confirmed >= simulation.frame()-1: return bout.score.last_winner
	if not session.records.has(confirmed+1): return -1
	var saved: Dictionary = session.records[confirmed+1].before.bout
	return int(saved.score.last_winner) if saved.match.phase=="result" and int(saved.match.age)>=bout.WINNER_HOLD else -1

func _physics_process(_delta: float) -> void:
	if phase == "live":
		tick(keys | pad_buttons | pad_axes)
		if confirm_result() and phase == "result": bout.hint.text = "Enter / A  Rematch    ·    Esc  Main menu"

func bit(command: String) -> int:
	var index := Simulation.COMMANDS.find(command)
	return 0 if index < 0 else 1 << index

func read_input(event: InputEvent) -> void:
	if phase != "live" or event.is_echo(): return
	if event is InputEventKey:
		var mask := bit(Mirror.KEYS[0].get(event.keycode,""))
		keys = keys | mask if event.pressed else keys & ~mask
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if pad < 0 or pad not in Input.get_connected_joypads(): pad = event.device
		if event.device != pad: return
		if event is InputEventJoypadButton:
			var mask := bit(Mirror.PAD.get(event.button_index,""))
			pad_buttons = pad_buttons | mask if event.pressed else pad_buttons & ~mask
		else:
			var positive := ""
			var negative := ""
			match event.axis:
				JOY_AXIS_LEFT_X: positive="right"; negative="left"
				JOY_AXIS_LEFT_Y: positive="guard"; negative="jump"
				JOY_AXIS_TRIGGER_LEFT: positive="Slash"
				JOY_AXIS_TRIGGER_RIGHT: positive="Heavy"
				_: return
			pad_axes &= ~(bit(positive) | bit(negative))
			if event.axis_value > .5: pad_axes |= bit(positive)
			if event.axis_value < -.5: pad_axes |= bit(negative)
