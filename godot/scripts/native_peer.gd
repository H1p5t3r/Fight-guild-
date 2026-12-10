class_name NativePeer
extends Node

signal status_changed(message: String)
signal match_preparing
signal countdown_started
signal match_started(instant_rematch: bool)
signal rematch_changed
signal match_ended
var peer: ENetMultiplayerPeer
var model: CombatModel
var session: RollbackSession
var player := 0
var local_character := 0
var local_color := 0
var remote_character := -1
var remote_color := 0
var match_colors := [0, 0]
var opponent := 0
var is_host := false
var active := false
var error := ""
var hashes := {}
var last_sent_hash := -1
var verified_through := -1
var waiting_ticks := 0
var elapsed_connection := 0.0
var received_count := 0
var received_window := 0.0
var hello_received := false
var manual_presentation := false
var phase := "idle"
var phase_elapsed := 0.0
var local_ready := false
var remote_ready := false
var generation := 1
var intro_variant := 0
var score := MatchScore.new()
var match_characters := [5, 4]
var match_pitch := 0
var remote_winner := -1
var result_probe := CombatModel.new()
var rematch_requested := false
var offered_score: Array = []
enum RoundStart { FIRST, NEXT_SCRUM, REMATCH }
const PROTOCOL := 9
const ROUND_MESSAGES := ["intro_ready", "countdown_ready", "countdown", "go", "intermission_ready", "next_round", "rematch_offer", "rematch_start", "input", "hash"]

func begin(simulation: CombatModel, host: bool, address: String, port: int, character: int, _retired_simple: bool = false, pitch: int = 0, color_choice: int = 0) -> Error:
	close()
	model = simulation
	is_host = host
	match_pitch = pitch
	player = 0 if host else 1
	local_character = character
	if color_choice not in [0, 1]: return ERR_INVALID_PARAMETER
	local_color = color_choice
	peer = ENetMultiplayerPeer.new()
	var result := peer.create_server(port, 1) if host else peer.create_client(address, port)
	if result != OK:
		peer = null
		return result
	active = true
	phase = "connecting"
	error = ""
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	peer.peer_connected.connect(_connected)
	peer.peer_disconnected.connect(on_disconnected.bind(peer.get_instance_id()), CONNECT_DEFERRED)
	status_changed.emit("Hosting on UDP %d · waiting for an opponent" % port if host else "Connecting to %s:%d" % [address, port])
	return OK

func on_disconnected(_id: int,source_id: int) -> void:
	# ENet must finish polling before its connection can be destroyed.
	if peer != null and peer.get_instance_id() == source_id:
		fail("Opponent disconnected. Host or join a new match.")

func close() -> void:
	if peer != null:
		peer.close()
	peer = null
	session = null
	active = false
	opponent = 0
	hashes.clear()
	last_sent_hash = -1
	verified_through = -1
	waiting_ticks = 0
	elapsed_connection = 0.0
	received_count = 0
	received_window = 0.0
	hello_received = false
	remote_character = -1
	remote_color = 0
	match_colors = [0, 0]
	phase = "idle"
	phase_elapsed = 0.0
	local_ready = false
	remote_ready = false
	generation = 1
	score = MatchScore.new()
	rematch_requested = false
	offered_score = []
	remote_winner = -1

func fail(message: String) -> void:
	error = message
	close()
	status_changed.emit(message)
	match_ended.emit()

func _connected(id: int) -> void:
	if opponent != 0:
		return
	opponent = id
	send({"type": "hello", "protocol": PROTOCOL, "fingerprint": rules_fingerprint(), "character": local_character, "color": local_color})

func send(message: Dictionary) -> void:
	if peer != null and opponent != 0:
		if message.get("type") in ROUND_MESSAGES: message["generation"] = generation
		peer.set_target_peer(opponent)
		peer.put_packet(JSON.stringify(message).to_utf8_buffer())

func _process(delta: float) -> void:
	if peer == null:
		return
	elapsed_connection += delta
	phase_elapsed += delta
	received_window += delta
	if received_window >= 1.0:
		received_window = 0
		received_count = 0
	peer.poll()
	if peer == null:
		return
	if not is_host and peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		fail("Connection failed or closed. Check the host address and UDP port.")
		return
	if phase == "connecting" and elapsed_connection > 30.0 and not is_host:
		fail("Connection timed out. Check the host address and UDP port.")
		return
	if phase in ["intro", "countdown", "intermission"] and phase_elapsed > 45.0:
		fail("Match preparation timed out. Host or join a new match.")
		return
	while peer != null and peer.get_available_packet_count() > 0:
		var sender := peer.get_packet_peer()
		var packet := peer.get_packet()
		received_count += 1
		if sender != opponent or packet.size() > 4096 or received_count > 300:
			fail("Invalid peer packet or message rate.")
			return
		var message: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not message is Dictionary:
			fail("Invalid peer message.")
			return
		handle_message(message)

func handle_message(message: Dictionary) -> void:
	if message.get("type") in ROUND_MESSAGES:
		if not CombatModel.valid_integer(message.get("generation")):
			fail("Missing round generation.")
			return
		if int(message.generation) < generation: return # Delayed packets from the completed Scrum.
		if int(message.generation) != generation:
			fail("Round generation differs between peers.")
			return
	match message.get("type", ""):
		"hello":
			if hello_received or phase != "connecting" or message.get("protocol") != PROTOCOL or message.get("fingerprint") != rules_fingerprint():
				fail("Build or move data differs. Import the same move set or restore defaults on both clients.")
				return
			if not CombatModel.valid_integer(message.get("character")) or not accepts_character(int(message.character)):
				fail("Invalid fighter selection.")
				return
			if not valid_color(message.get("color")):
				fail("Invalid fighter color.")
				return
			remote_character = int(message.character)
			remote_color = int(message.color)
			hello_received = true
			if is_host:
				var characters := [local_character, remote_character]
				match_colors = FighterColors.versus(characters, [local_color, remote_color])
				intro_variant = randi_range(0, 1)
				send({"type": "start", "characters": characters, "colors": match_colors, "intro_variant": intro_variant, "pitch": match_pitch})
				prepare_match(characters)
		"start":
			if is_host or not hello_received or phase != "connecting" or not message.get("characters") is Array:
				fail("Unexpected match-start message.")
				return
			var characters: Array = message.characters
			if characters.size() != 2 or not CombatModel.valid_integer(characters[0]) or int(characters[0]) != remote_character or not CombatModel.valid_integer(characters[1]) or int(characters[1]) != local_character:
				fail("Match selection does not match the handshake.")
				return
			var colors: Variant = message.get("colors")
			if not colors is Array or colors.size() != 2 or not valid_color(colors[0]) or not valid_color(colors[1]):
				fail("Invalid match colors.")
				return
			match_colors = FighterColors.versus(characters, [remote_color, local_color])
			if int(colors[0]) != match_colors[0] or int(colors[1]) != match_colors[1]:
				fail("Match colors do not match the handshake.")
				return
			var take: Variant = message.get("intro_variant", 0)
			if not CombatModel.valid_integer(take) or int(take) not in [0, 1]:
				fail("Invalid introduction variant.")
				return
			if not CombatModel.valid_integer(message.get("pitch")) or not accepts_pitch(int(message.pitch)):
				fail("Invalid match pitch.")
				return
			match_pitch = int(message.pitch)
			intro_variant = int(take)
			prepare_match(characters)
		"intro_ready", "countdown_ready":
			var expected := "intro" if message.type == "intro_ready" else "countdown"
			if not is_host or phase != expected or remote_ready:
				fail("Unexpected preparation-ready message.")
				return
			remote_ready = true
			advance_preparation()
		"countdown":
			if is_host or phase != "intro" or not local_ready:
				fail("Unexpected countdown message.")
				return
			begin_countdown()
		"go":
			if is_host or phase != "countdown" or not local_ready:
				fail("Unexpected release message.")
				return
			start_match()
		"intermission_ready":
			if not is_host or phase not in ["live", "intermission"] or remote_ready or not CombatModel.valid_integer(message.get("winner")) or int(message.winner) not in [0, 1, 2]:
				fail("Unexpected intermission-ready message.")
				return
			remote_winner = int(message.winner)
			remote_ready = true
			advance_preparation()
		"next_round":
			if is_host or phase != "intermission" or not local_ready or score.finished() or message.get("winner") != score.last_winner or read_score(message) != score.wins:
				fail("Next Scrum does not match the confirmed result.")
				return
			prepare_match(match_characters, RoundStart.NEXT_SCRUM)
		"rematch_offer":
			# The far peer may confirm the final Scrum one packet before our UI does.
			var offered := read_score(message)
			var final_score := offered.count(MatchScore.WINS_REQUIRED) == 1
			var agreed := phase == "live" or (phase == "result" and offered == score.wins)
			if not final_score or not agreed or not offered_score.is_empty():
				fail("Rematch offer differs from the match result.")
				return
			offered_score = offered
			rematch_changed.emit()
			try_rematch()
		"rematch_start":
			if is_host or phase != "result" or not rematch_requested or offered_score != score.wins:
				fail("Rematch requires both players to accept the same result.")
				return
			prepare_match(match_characters, RoundStart.REMATCH)
		"input":
			if session == null or not CombatModel.valid_integer(message.get("frame")) or not CombatModel.valid_integer(message.get("input")):
				fail("Invalid input message.")
				return
			if not session.submit(1 - player, int(message.frame), int(message.input)):
				fail(session.error)
		"hash":
			if session == null or not CombatModel.valid_integer(message.get("frame")) or not (message.get("hash") is int or message.get("hash") is float):
				fail("Invalid state-check message.")
				return
			var frame := int(message.frame)
			var hash_value := int(message.hash)
			if frame < maxi(0, session.model.frame() - 240) or frame > session.model.frame() + 120 or hash_value < 0 or hash_value > 0xffffffff or message.hash != hash_value:
				fail("State-check message outside the allowed range.")
				return
			hashes[frame] = hash_value
		_:
			fail("Unknown peer message.")

static func valid_color(value: Variant) -> bool:
	return CombatModel.valid_integer(value) and int(value) in [0, 1]

func read_score(message: Dictionary) -> Array:
	var values: Variant = message.get("score")
	if not values is Array or values.size() != 2: return []
	for value in values:
		if not CombatModel.valid_integer(value) or int(value) not in range(MatchScore.WINS_REQUIRED + 1): return []
	return [int(values[0]), int(values[1])]

func request_rematch() -> void:
	if not active or phase != "result" or rematch_requested: return
	rematch_requested = true
	send({"type": "rematch_offer", "score": score.wins})
	rematch_changed.emit()
	try_rematch()

func try_rematch() -> void:
	if not is_host or phase != "result" or not rematch_requested or offered_score != score.wins: return
	# Reliable ordered delivery places this before any inputs for the new generation.
	send({"type": "rematch_start"})
	prepare_match(match_characters, RoundStart.REMATCH)

func rules_fingerprint() -> String: return model.fingerprint()
func accepts_character(id: int) -> bool: return id in range(CombatModel.CHARACTERS.size())
func accepts_pitch(id: int) -> bool: return id in range(ArenaStage.PITCHES.size())
func round_model() -> RollbackSession.Simulation: return model
func reset_simulation(characters: Array,kind: RoundStart) -> void:
	result_probe.load_data(model.data())
	model.reset(characters, [false, false], kind == RoundStart.NEXT_SCRUM, match_pitch)

func prepare_match(characters: Array, kind: RoundStart = RoundStart.FIRST) -> void:
	if kind == RoundStart.FIRST:
		score.reset()
		generation = 1
	else:
		generation += 1
		if kind == RoundStart.REMATCH: score.reset_match()
	offered_score = []
	rematch_requested = false
	match_characters = characters.duplicate()
	session = null
	hashes.clear()
	last_sent_hash = -1
	verified_through = -1
	waiting_ticks = 0
	remote_winner = -1
	reset_simulation(characters,kind)
	if kind == RoundStart.REMATCH:
		start_match(true)
		return
	phase = "intro"
	phase_elapsed = 0.0
	local_ready = false
	remote_ready = false
	match_preparing.emit()
	# Headless transports may auto-ready; the game supplies its actual presentation gates.
	if not manual_presentation: finish_intros.call_deferred()

func finish_intros() -> void:
	mark_ready("intro")

func finish_countdown() -> void:
	mark_ready("countdown")

func confirmed_winner() -> int:
	if session == null or not model.core.read_value(-1, 41): return -1
	var confirmed := mini(session.confirmed[0], session.confirmed[1])
	if confirmed >= model.frame() - 1: return int(model.state().winner)
	if not session.records.has(confirmed + 1): return -1
	if not result_probe.core.restore(session.records[confirmed + 1].before): return -1
	return result_probe.core.read_value(-1, 3) if result_probe.core.read_value(-1, 41) else -1

func confirm_result() -> bool:
	if phase != "live": return false
	var winner := confirmed_winner()
	if winner < 0 or not score.record(winner): return false
	var intermission_differs := remote_ready and (remote_winner != winner or score.finished())
	var rematch_differs := not offered_score.is_empty() and offered_score != score.wins
	if intermission_differs or rematch_differs:
		fail("Peers disagreed on the completed Scrum.")
		return false
	phase = "result" if score.finished() else "intermission"
	phase_elapsed = 0.0
	local_ready = false
	if not manual_presentation and not score.finished(): finish_intermission.call_deferred()
	return true

func finish_intermission() -> void:
	if not active or phase != "intermission" or local_ready: return
	local_ready = true
	if is_host: advance_preparation()
	else: send({"type": "intermission_ready", "winner": score.last_winner})

func mark_ready(expected: String) -> void:
	if not active or phase != expected or local_ready: return
	local_ready = true
	if is_host: advance_preparation()
	else: send({"type": "intro_ready" if expected == "intro" else "countdown_ready"})

func advance_preparation() -> void:
	if not local_ready or not remote_ready: return
	if phase == "intro":
		send({"type": "countdown"})
		begin_countdown()
	elif phase == "countdown":
		send({"type": "go"})
		start_match()
	elif phase == "intermission":
		if score.finished() or remote_winner != score.last_winner:
			fail("Peers disagreed on the completed Scrum.")
			return
		send({"type": "next_round", "winner": score.last_winner, "score": score.wins})
		prepare_match(match_characters, RoundStart.NEXT_SCRUM)

func begin_countdown() -> void:
	phase = "countdown"
	phase_elapsed = 0.0
	local_ready = false
	remote_ready = false
	countdown_started.emit()
	if not manual_presentation: finish_countdown.call_deferred()

func start_match(instant_rematch := false) -> void:
	local_ready = false
	remote_ready = false
	remote_winner = -1
	phase = "live"
	phase_elapsed = 0.0
	session = RollbackSession.new(round_model())
	for frame in 2:
		for p in 2:
			session.submit(p, frame, 0)
	match_started.emit(instant_rematch)

func tick(input: int) -> bool:
	if phase != "live" or session == null:
		return false
	var frame := session.model.frame() + 2
	if session.actual.get(frame, [-1, -1])[player] == -1:
		if not session.submit(player, frame, input):
			fail(session.error)
			return false
		send({"type": "input", "frame": frame, "input": input})
	var advanced := session.advance()
	waiting_ticks = 0 if advanced else waiting_ticks + 1
	if waiting_ticks > 600:
		fail("Peer stopped sending input. Start a new match.")
		return false
	var confirmed_frame := mini(mini(session.confirmed[0], session.confirmed[1]), session.model.frame() - 1)
	var checkpoint := int(floor(confirmed_frame / 60.0)) * 60
	if checkpoint >= 0 and checkpoint > last_sent_hash:
		var hash_value := session.confirmed_hash(checkpoint)
		if hash_value >= 0:
			send({"type": "hash", "frame": checkpoint, "hash": hash_value})
			last_sent_hash = checkpoint
	for frame_key in hashes.keys():
		var own := session.confirmed_hash(frame_key)
		if own >= 0:
			if own != hashes[frame_key]:
				fail("Desync at frame %d. Match stopped." % frame_key)
				return false
			verified_through = maxi(verified_through, frame_key)
			hashes.erase(frame_key)
	status_changed.emit("Player %d · %s · %d rollbacks / max %df · verified %df" % [player + 1, "connected" if advanced else "waiting", session.rollbacks, session.largest, verified_through])
	return advanced
