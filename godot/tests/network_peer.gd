extends SceneTree

var model := CombatModel.new()
var connection := NativePeer.new()
var elapsed := 0.0
var succeeded := false
var grace := 0.0
var started := false
var mirror := false

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	root.add_child(connection)
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(1)
		return
	mirror = "--mirror" in args
	var result := connection.begin(model, args[0] == "host", "127.0.0.1", int(args[1]), 4 if args[0] == "host" or mirror else 5, false, 2 if args[0] == "host" else 0, 1)
	if result != OK:
		printerr("Cannot start network test: ", error_string(result))
		quit(1)
		return
	started = true

func _physics_process(delta: float) -> bool:
	if not started: return false
	elapsed += delta
	if connection.active:
		connection.tick(RollbackSession.scripted_input(model.frame(), connection.player))
	if connection.verified_through >= 180 and not succeeded:
		if ArenaStage.pitch_index(model.state().stage) != 2:
			printerr("Peers did not start on the host’s Tideforge Quay selection")
			quit(1)
			return false
		if model.state().players[0].character != 4 or model.state().players[1].character != (4 if mirror else 5):
			printerr("Network fighter selections were not retained")
			quit(1)
			return false
		if connection.match_colors != ([1, 0] if mirror else [1, 1]):
			printerr("Network colors disagree: ", connection.match_colors)
			quit(1)
			return false
		succeeded = true
		print("PASS native ENet peer ", connection.player, " verified frame ", connection.verified_through, " / rollbacks ", connection.session.rollbacks)
	if succeeded:
		grace += delta
		if grace > 1.0:
			connection.close()
			quit(0)
	elif elapsed > 20.0 or not connection.error.is_empty():
		printerr("Native ENet peer failed: ", connection.error, " at frame ", model.frame())
		connection.close()
		quit(1)
	return false
