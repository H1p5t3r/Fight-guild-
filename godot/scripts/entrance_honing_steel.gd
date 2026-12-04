class_name EntranceHoningSteel
extends RefCounted

# The origin is inside the glove. The tip points along +X, so the same rod
# can be held, tumble around its center of mass, and finally pivot on its tip.
const TIP := 62.0
const BALANCE := 17.0
const PLANTED := 1.73

static func shape(canvas: CanvasItem, points: Array, color: String, opacity: float) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points),Color(Color(color),opacity))

static func draw_rod(canvas: CanvasItem, grip: Transform2D, held: bool, opacity := 1.0) -> void:
	canvas.draw_set_transform_matrix(grip)
	# Tapered metal has a dark back edge, warm reflected light and a narrow silver face.
	shape(canvas,[Vector2(8,-3.4),Vector2(59,-1.7),Vector2(TIP,0),Vector2(58,1.8),Vector2(8,3.2)],"241e24",opacity)
	shape(canvas,[Vector2(9,-1.9),Vector2(57,-.9),Vector2(61,0),Vector2(10,1.2)],"e1dad0",opacity)
	shape(canvas,[Vector2(10,.8),Vector2(58,0),Vector2(55,1.2),Vector2(10,2.1)],"877e7b",opacity)
	# An oval guard and the dark ridged grip distinguish the steel from Fillet's curved knives.
	shape(canvas,[Vector2(4,-7.3),Vector2(8,-6),Vector2(11,5),Vector2(8,7.4),Vector2(5,5)],"30282b",opacity)
	canvas.draw_line(Vector2(6,-5),Vector2(8.8,4),Color(Color("d9ba86"),opacity),1.8,true)
	if not held:
		shape(canvas,[Vector2(-16,-2.5),Vector2(-14,-4.2),Vector2(5,-3),Vector2(6,3),Vector2(-14,4)],"2b2327",opacity)
		canvas.draw_line(Vector2(-13,-1.7),Vector2(4,-1.4),Color(Color("926b51"),opacity),2.4,true)
		for x in [-10,-5,0]: canvas.draw_line(Vector2(x,-2),Vector2(x+1,2),Color(Color("564038"),opacity),1.1,true)
	canvas.draw_line(Vector2(-15,-2.7),Vector2(-15,2.5),Color(Color("bc9d71"),opacity),2.6,true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

static func planted_grip(tip: Vector2, angle := PLANTED) -> Transform2D:
	return Transform2D(angle,tip-Vector2.RIGHT.rotated(angle)*TIP)
