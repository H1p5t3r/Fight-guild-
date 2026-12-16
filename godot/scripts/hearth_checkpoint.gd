extends RefCounted
## Simulation state at a DLC fight tick. Art, input devices and audio players
## belong to the running scene. References into either loadout belong to its owner.
const Study := preload("res://scripts/alloy_controller.gd")
const MATCH := ["phase","age","stop_ticks","impact","slam_takeout","thrown_loser","flash_left","flash_owner",
	"programming","program_pad","program_pressed","result_take","fall_start","area"]
const SOLO := ["hp","rival_hp","axis_x","axis_down","left","right","normal_stun","blocked","low_block",
	"hearth_stun","hearth_guarded","pending_counter","counter","check_face","joined_acting","buffered",
	"triggers","recoil","stun_duration","guard","attack_age","sample"]
const FIGHTER := ["view","health","stun","guarded","held","buffer","joined"]
const MOVES := ["reaction_length","reaction_low","jump_buffer","clip","key","idle_ticks","break_tick","motion_clock","travel","direction",
	"move","tick","last_hit","last_hit_blocked","far_queued","starting_extended","trace_from","trace_step",
	"trace_y","air_throw_tick","air_throw_face"]
const BODY := ["meter","y","air_tick","drift","down_left","down_length","down_from_y","down_face","input_tick","directions"]
const AIR := ["dash_used","dash_age","dash_pause","dash_frames","dash_distance","dash_side","forward_dash",
	"dash_origin","falling","fall_speed","landing_lock","landing_pose","tap_side","tap_at","horizontal_held"]
const DEFENDER := ["charge","burst_left","burst_age","gold","air_blocked","push","throw_age","back",
	"throw_face","recovery","throw_recovery","protection","request","pressed"]
const THROW := ["back","joined","side","direction","origin","caught","grip","home","landing"]
const CAPTURE := ["owner","side","tick","pin","landing","outline","dropped_center","dropped_direction"]
const CPU := ["rival","shots","contacts","interrupted","punish_face","guarding","stride_distance","stride_direction","actions","next_decision"]

static func fields(source: Object, names: Array) -> Dictionary:
	return Study.checkpoint_fields(source,names)

static func apply_fields(target: Object, values: Dictionary) -> void:
	for key in values: target.set(key,values[key])

static func captain(moves, assist) -> Dictionary:
	return {"moves":fields(moves,MOVES),"body":fields(moves.body,BODY+AIR),"assist":assist.snapshot()}

static func restore_captain(moves, assist, saved: Dictionary) -> void:
	apply_fields(moves,saved.moves)
	apply_fields(moves.body,saved.body)
	assist.restore_checkpoint(saved.assist)

static func save(bout) -> Dictionary:
	var saved := {"match":fields(bout,MATCH),"score":fields(bout.score,["wins","last_winner","match_wins"]),
		"capture":fields(bout.sequence,CAPTURE),"defense":fields(bout.defense,["owner","tick","side","height"]),
		"throw":fields(bout.defense.motion,THROW),"partner":-1,"defenders":[],"captains":[]}
	for i in 2:
		saved.defenders.append(fields(bout.defense.fighters[i],DEFENDER))
		if bout.defense.throw_assist != null and bout.defense.throw_assist == bout.def_assist(i): saved.partner = i
	if "teams" in bout:
		saved.celebration = bout.celebration
		for p in bout.teams:
			var data := captain(p.moves,p.assist)
			data.player = fields(p,FIGHTER)
			saved.captains.append(data)
	else:
		saved.solo = fields(bout,SOLO)
		saved.rival_body = fields(bout.rival_body,BODY)
		saved.captains.append(captain(bout.ground,bout.calls))
		if "roster" in bout:
			saved.cpu = fields(bout,CPU)
			saved.native = bout.roster.core.snapshot()
	return saved

static func restore(bout, checkpoint: Dictionary) -> void:
	var saved := checkpoint.duplicate(true)
	apply_fields(bout,saved.match)
	apply_fields(bout.score,saved.score)
	apply_fields(bout.sequence,saved.capture)
	apply_fields(bout.defense,saved.defense)
	apply_fields(bout.defense.motion,saved.throw)
	for i in 2: apply_fields(bout.defense.fighters[i],saved.defenders[i])
	if saved.has("solo"):
		apply_fields(bout,saved.solo)
		apply_fields(bout.rival_body,saved.rival_body)
		restore_captain(bout.ground,bout.calls,saved.captains[0])
		if saved.has("cpu"):
			bout.stride_distance = 0.0
			bout.stride_direction = 0
			bout.roster.core.restore(saved.native)
			apply_fields(bout,saved.cpu)
	else:
		bout.celebration = saved.celebration
		for i in 2:
			var player = bout.teams[i]
			apply_fields(player,saved.captains[i].player)
			restore_captain(player.moves,player.assist,saved.captains[i])
		bout.sample = bout.teams[0].view
	bout.defense.throw_assist = null if saved.partner < 0 else bout.def_assist(saved.partner)
	bout.flash_assist = bout.def_assist(bout.flash_owner) if bout.programming else null
	bout.flash_view = {}
	if bout.programming:
		bout.flash_view = bout.teams[bout.flash_owner].view if saved.has("celebration") else bout.sample
	if bout.flash_left == 0: bout.flash.clear()
	if not bout.programming: bout.strip.hide()
	bout.update_hud()
	if saved.has("celebration"): bout.redraw_match()
	else: bout.queue_redraw()
