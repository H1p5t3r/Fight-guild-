extends Control
## Match-day coin toss. All positions are in the illustrated 1280 × 720 frame.

const FRAME := Vector2(1280, 720)
const FLICK := .84
const CUT := 2.05
const CONTACT := 2.45
const PUSH := 2.93
const END := 4.37
const PITCH := preload("res://assets/ui/main-event/coin-toss/pitch.webp")
const TABLE := preload("res://assets/ui/main-event/coin-toss/desk.webp")
const READY_HAND := preload("res://assets/ui/main-event/coin-toss/hand-ready.webp")
const OPEN_HAND := preload("res://assets/ui/main-event/coin-toss/hand-release.webp")
const EMBLEM := preload("res://assets/ui/project-g-mark.svg")
const HEAD := preload("res://assets/ui/main-event/BarlowCondensed-ExtraBold.ttf")
const TYPE := preload("res://Content/Fonts/BarlowCondensedSemibold.woff2")
const PAPER := Color("efd8a2")
const INK := Color("24202a")
const STUB := Vector2(1402, 353)
const PALM := Vector2(553, 44)
const WRIST := Vector2(246, 337)
const LAUNCH := Vector2(324, -686)
const GRAVITY := Vector2(0, 887)

# Trace the clipped corners, perforated stub and the two finger notches.
var ticket_outline := PackedVector2Array([
	Vector2(-26, -24), Vector2(1298, -24), Vector2(1310, -11), Vector2(1322, -24),
	Vector2(1494, -24), Vector2(1508, -10), Vector2(1508, 332), Vector2(1499, 335),
	Vector2(1492, 344), Vector2(1490, 355), Vector2(1493, 366), Vector2(1500, 373),
	Vector2(1508, 376), Vector2(1508, 730), Vector2(1494, 744), Vector2(1322, 744),
	Vector2(1310, 731), Vector2(1298, 744), Vector2(-26, 744), Vector2(-40, 730),
	Vector2(-40, 378), Vector2(-30, 374), Vector2(-22, 364), Vector2(-21, 352),
	Vector2(-26, 341), Vector2(-33, 335), Vector2(-40, 333), Vector2(-40, -10)
])

var clock := 0.0
var stage := Node2D.new()
var scenery := Node2D.new()
var hand := Sprite2D.new()
var paper := Node2D.new()
var cover := Sprite2D.new()
var shadow := Node2D.new()
var token := ColorRect.new()
var portrait_coat := ShaderMaterial.new()
var struck_metal := ShaderMaterial.new()
var token_center := Vector2.ZERO
var token_radius := 0.0
var flight_height := 0.0
var names := PackedStringArray()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents = true
	add_child(stage)
	stage.add_child(scenery)
	scenery.draw.connect(draw_scenery)
	hand.centered = false
	stage.add_child(hand)
	stage.add_child(paper)
	paper.draw.connect(draw_ticket)
	cover.centered = false
	portrait_coat.shader = preload("res://assets/ui/main-event/poster.gdshader")
	cover.material = portrait_coat
	paper.add_child(cover)
	stage.add_child(shadow)
	shadow.draw.connect(draw_shadow)
	struck_metal.shader = preload("res://assets/ui/main-event/coin-toss/token.gdshader")
	struck_metal.set_shader_parameter("obverse", preload("res://assets/ui/main-event/coin-toss/obverse.webp"))
	struck_metal.set_shader_parameter("reverse_face", preload("res://assets/ui/main-event/coin-toss/reverse.webp"))
	struck_metal.set_shader_parameter("emblem", EMBLEM)
	token.material = struck_metal
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(token)
	resized.connect(fit)
	fit()

func fit() -> void:
	stage.scale = size / FRAME

func set_bout(illustration: Texture2D, featured: String, rival: String) -> void:
	cover.texture = illustration
	cover.scale = FRAME / illustration.get_size()
	names = PackedStringArray([featured, rival])
	paper.queue_redraw()

func hand_pose(t: float) -> Transform2D:
	var enter := 1.0 - smoothstep(0.0, .43, t)
	var load_up := smoothstep(.42, FLICK, t)
	var release := smoothstep(FLICK, FLICK+.115, t)
	var lower := smoothstep(1.17, 1.81, t)
	var wrist := Vector2(176, 681) + Vector2(-15, 40) * enter + Vector2(-9, 15) * load_up
	wrist += Vector2(20, -31) * release + Vector2(-102, 340) * lower
	var angle := .045 * load_up - .115 * release + .25 * lower
	var pose := Transform2D(angle, Vector2.ONE * 1.03, 0, wrist)
	pose.origin -= pose.basis_xform(WRIST)
	return pose

func air_position(t: float) -> Vector2:
	var elapsed := t - FLICK
	return hand_pose(FLICK) * PALM + LAUNCH*elapsed + .5*GRAVITY*elapsed*elapsed

func paper_pose(time: float) -> Transform2D:
	var p := smoothstep(PUSH, END-.10, time)
	var scale_factor := lerpf(.635, 1.0, p)
	var rotation_angle := lerpf(.083, 0, p)
	var center := Vector2(551,352).lerp(FRAME*.5, p)
	var impact_time := maxf(0, time-CONTACT)
	center.y += 3.8 * sin(41*impact_time) * exp(-16*impact_time)
	var pose := Transform2D(rotation_angle, Vector2.ONE*scale_factor, 0, center)
	pose.origin -= pose.basis_xform(FRAME*.5)
	return pose

func seek(time: float) -> void:
	clock = clampf(time, 0, END)
	hand.visible = clock < CUT
	hand.texture = READY_HAND if clock < FLICK else OPEN_HAND
	hand.transform = hand_pose(clock)
	paper.visible = clock >= CUT
	shadow.visible = paper.visible
	paper.transform = paper_pose(clock)
	portrait_coat.set_shader_parameter("ink_amount", smoothstep(PUSH, END-.10, clock))
	var phase := clampf((clock-FLICK)/(CONTACT-FLICK), 0, 1)
	var angle := lerpf(1.22, -3*TAU+.42, 1-pow(1-phase,1.15))
	var roll := lerpf(-.18, .38, smoothstep(FLICK, 1.65, clock))
	var landing_spot := paper.transform * STUB
	if clock < FLICK:
		token_center = hand.transform * PALM
		token_radius = 38.0
	elif clock < CUT:
		token_center = air_position(clock)
		token_radius = lerpf(38,83,smoothstep(FLICK,1.70,clock))
	elif clock < CONTACT:
		var u := (clock-CUT)/(CONTACT-CUT)
		var from := air_position(CUT)
		var velocity := (LAUNCH + GRAVITY*(CUT-FLICK))*(CONTACT-CUT)
		# Preserve both the position and the direction of travel across the camera cut.
		token_center = from.lerp(landing_spot,u) + (velocity-(landing_spot-from))*u*(1-u)
		token_radius = lerpf(83,54,u)
		roll = lerpf(roll,.083,smoothstep(0,1,u))
	else:
		var since := clock-CONTACT
		var bounce := 14.0*absf(sin(23*since))*exp(-10*since)
		token_center = landing_spot - Vector2(0,bounce)
		token_radius = 54.0*paper.transform.get_scale().x/.635
		angle = .42*cos(38*since)*exp(-10*since)
		roll = paper.transform.get_rotation() + .17*sin(23*since)*exp(-8*since)
	if clock < CONTACT:
		flight_height = (CONTACT - clock) / (CONTACT - CUT)
	else:
		flight_height = maxf(0, (landing_spot.y - token_center.y) / 90.0)
	token.size = Vector2.ONE*token_radius*2.28
	token.pivot_offset = token.size*.5
	token.position = token_center-token.pivot_offset
	token.rotation = roll
	struck_metal.set_shader_parameter("turn", angle)
	scenery.queue_redraw()
	shadow.queue_redraw()

func draw_scenery() -> void:
	if clock < CUT:
		var follow := smoothstep(FLICK-.1,1.56,clock)-.47*smoothstep(1.61,CUT,clock)
		var zoom := 1.13+.025*smoothstep(0,.74,clock)+.035*follow
		var extent := FRAME*zoom
		var center := FRAME*.5 + Vector2(18*follow, 50*follow-11)
		scenery.draw_texture_rect(PITCH,Rect2(center-extent*.5,extent),false)
		# Dust catches the last raking light above the rail.
		for i in 13:
			var mote := Vector2(fposmod(i*239.7+clock*(9+i*.4),1280), 476+75*sin(i*27.3)-clock*(7+i*.2))
			scenery.draw_circle(mote,1.0+(i%3)*.45,Color(.99,.70,.38,.14+.09*sin(clock*2+i)),true,-1,true)
		return
	var camera := paper.transform * paper_pose(0.0).affine_inverse()
	scenery.draw_set_transform_matrix(camera)
	scenery.draw_texture_rect(TABLE, Rect2(-32,-24,1344,768), false)
	for i in range(3,0,-1):
		var cast := paper.transform
		cast.origin += camera.basis_xform(Vector2(-2.4,3.8)*i)
		scenery.draw_set_transform_matrix(cast)
		scenery.draw_colored_polygon(ticket_outline,Color(.045,.026,.043,.18))

func draw_ticket() -> void:
	paper.draw_colored_polygon(ticket_outline,PAPER)
	paper.draw_rect(Rect2(-5,-5,1290,730),INK,false,2,true)
	paper.draw_dashed_line(Vector2(1310,3),Vector2(1310,718),Color("90734b"),2,9,true)
	paper.draw_string(HEAD,Vector2(1324,120),"ADMIT",HORIZONTAL_ALIGNMENT_CENTER,164,43,INK)
	paper.draw_string(HEAD,Vector2(1324,170),"ONE",HORIZONTAL_ALIGNMENT_CENTER,164,62,INK)
	paper.draw_line(Vector2(1345,201),Vector2(1463,201),INK,2,true)
	paper.draw_texture_rect(EMBLEM,Rect2(STUB-Vector2(55,55),Vector2(110,110)),false,Color(.56,.43,.27,.56))
	if names.size()==2:
		paper.draw_string(TYPE,Vector2(1318,568),names[0].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,175,27,INK)
		paper.draw_string(TYPE,Vector2(1318,597),"vs.",HORIZONTAL_ALIGNMENT_CENTER,175,22,INK)
		paper.draw_string(TYPE,Vector2(1318,635),names[1].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,175,27,INK)

func draw_shadow() -> void:
	var distance := clampf(flight_height,0,1)
	var spot := token_center + Vector2(-21,67)*distance + Vector2(-3,3)
	var spread := token_radius*(1.0+.34*distance)
	shadow.draw_set_transform(spot, paper.transform.get_rotation(),Vector2(1,.60+.36*(1.0-distance)))
	for i in range(5,0,-1):
		shadow.draw_circle(Vector2.ZERO,spread*(.68+.095*i),Color(.09,.045,.033,.12*(1-.72*distance)),true,-1,true)
