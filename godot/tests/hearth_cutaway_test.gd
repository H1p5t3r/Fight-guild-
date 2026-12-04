extends SceneTree

const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Ground := Mirror.Ground
# Eye line and chin (or gorget) marked on each original painting, left to right.
const FEATURES := {
	Ground.INSTRUCTION: [[Vector2(.318, .182), Vector2(.314, .370)], [Vector2(.828, .226), Vector2(.840, .355)]],
	Ground.SUPER: [[Vector2(.298, .317), Vector2(.295, .480)], [Vector2(.757, .212), Vector2(.766, .458)]],
}

var failures := 0
var portraits := {}

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr(why)

# Compare a patch of the actual framebuffer to the original print. Sampling both
# eyes and jaws catches clipping by the tear, the divider, or an incorrect flip.
func patch_error(frame: Image, source: Image, box: Rect2, uv: Vector2, facing: int) -> float:
	var screen_size := Vector2(frame.get_size())
	var landmark := box.position + uv * box.size
	if facing < 0: landmark.x = 1.0 - landmark.x
	var center := Vector2i(landmark * screen_size)
	var error := 0.0
	for dy in range(-6, 7, 3):
		for dx in range(-6, 7, 3):
			var pixel := center + Vector2i(dx, dy)
			var screen_uv := (Vector2(pixel) + Vector2(.5, .5)) / screen_size
			if facing < 0: screen_uv.x = 1.0 - screen_uv.x
			var sample_pos := (screen_uv - box.position) / box.size * Vector2(source.get_size()) - Vector2(.5, .5)
			var p := Vector2i(sample_pos.floor())
			var weight := sample_pos - Vector2(p)
			var above := source.get_pixelv(p).lerp(source.get_pixelv(p + Vector2i.RIGHT), weight.x)
			var below := source.get_pixelv(p + Vector2i.DOWN).lerp(source.get_pixelv(p + Vector2i.ONE), weight.x)
			var difference := frame.get_pixelv(pixel) - above.lerp(below, weight.y)
			error += (absf(difference.r) + absf(difference.g) + absf(difference.b)) / 3.0
	return error / 25.0

func inspect(bout: Mirror, viewport: SubViewport, move: String, owner: int, facing: int, reduced: bool) -> void:
	bout.reset_round(false, facing if owner == 0 else -facing)
	bout.reduced_motion = reduced
	var team := bout.teams[owner]
	team.moves.body.meter = Ground.Personal.SUPER_COST
	check(bout.begin_move(team.moves, team.assist, team.view, move, owner), "Super activation")
	for i in 29: bout._physics_process(1.0 / 60)
	var flash := bout.flash
	var name := ("instruction" if move == Ground.INSTRUCTION else "skyhook") + ("-alt" if owner == 1 else "")
	var label := "%s, %s, facing %d, reduced %s" % [name, viewport.size, facing, reduced]
	check(flash.visible and flash.facing == facing and flash.reduced_motion == reduced, label + ": hold")
	check(flash.portrait.resource_path.ends_with("/" + name + ".webp"), label + ": costume")
	check(flash.tear_material.get_shader_parameter("paired") == true, label + ": paired portrait")
	var frame: Image
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		frame = viewport.get_texture().get_image()
		if not portraits.has(name): portraits[name] = flash.portrait.get_image()
	for side in 2:
		var raw: Vector4 = flash.tear_material.get_shader_parameter("right_face_box" if side == 1 else "face_box")
		var box := Rect2(raw.x, raw.y, raw.z, raw.w)
		var marks: Array = FEATURES[move][side]
		check((marks[1].y - marks[0].y) * box.size.y > .09, label + ": readable face height")
		for uv: Vector2 in marks:
			var pos := box.position + uv * box.size
			check(absf(pos.y - (.565 - .13 * pos.x)) < .134, label + ": feature clear of tear")
			check(pos.x > .59 if side == 1 else pos.x < .41, label + ": separate faces")
			if frame:
				check(patch_error(frame, portraits[name], box, uv, facing) < .045, label + ": printed feature %s" % uv)

func run() -> void:
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var bout := Mirror.new()
	viewport.add_child(bout)
	bout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bout.set_physics_process(false)
	bout.effects_gain = 0
	for dimensions: Vector2i in [Vector2i(960, 720), Vector2i(1280, 720), Vector2i(1680, 720)]:
		viewport.size = dimensions
		await process_frame
		for owner in 2:
			for facing: int in [-1, 1]:
				for reduced: bool in [false, true]:
					for move: String in FEATURES:
						await inspect(bout, viewport, move, owner, facing, reduced)
	bout.flash.present(0, 1, 20)
	check(bout.flash.tear_material.get_shader_parameter("paired") == false, "Solo super after a paired cut-in")
	print("Hearth and Alloy cutaways: 48 holds, ", failures, " failures")
	quit(1 if failures else 0)
