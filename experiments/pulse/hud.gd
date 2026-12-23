extends Node2D
const INK := Color("101827")
const IVORY := Color("fff0d6")
const GOLD := Color("ffca7c")
var game
var spaced := Typo.with_spacing(Typo.ui_semibold(), 4)
var title := Typo.with_spacing(Typo.wordmark(), 2)

func pause_pos() -> Vector2:
	return Vector2(game.view.x-70, 92)

func label(s: String, p: Vector2, font: Font, size: int, color := IVORY) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := (p + Vector2(-w/2.0, Typo.baseline(font,size,0))).round()
	draw_string(font, pos+Vector2(0,3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK,0.46 * color.a))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func glint(p: Vector2, r: float, color := GOLD) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(p+Vector2.UP.rotated(i*PI/4)*r*(1.0 if i%2==0 else 0.28))
	draw_colored_polygon(pts,color)

func ornament(p: Vector2, width: float) -> void:
	for d in [-1,1]:
		var edge := p+Vector2(d*width,0)
		draw_line(edge,edge+Vector2(55*d,0),Color(GOLD,0.60),1.4,true)
		glint(edge,7)

func _draw() -> void:
	if game == null:
		return
	var v: Vector2 = game.view
	var mid := v.x*0.5
	var h := v.y
	var live: bool = game.wave.active or game.charging
	var failed: bool = not game.failure.is_empty()
	var base := Vector2(mid,h*0.855)
	var dim := Color(INK,0.0)
	var deep := Color(INK,0.94)
	draw_polygon(PackedVector2Array([Vector2(0,h*0.66),Vector2(v.x,h*0.66),v,Vector2(0,h)]),
		PackedColorArray([dim,dim,deep,deep]))
	if not failed and not game.paused:
		draw_targets()
	if not live and not game.paused:
		label("KROVOVI",Vector2(mid,h*0.11),title,90)
		label("ENDLESS ESCAPE",Vector2(mid,h*0.18),spaced,23,GOLD)
		ornament(Vector2(mid,h*0.18),157)
		var a := (sin(Time.get_ticks_msec()*0.005)+1.0)*0.5
		draw_arc(base-Vector2(0,58),14+11*a,0,TAU,40,Color(GOLD,1.0-a*0.82),2.3,true)
		draw_circle(base-Vector2(0,58),9,GOLD,true,-1,true)
		label("Hold & release",base,Typo.heading(),47)
		label("Start with a short hop",base+Vector2(0,55),Typo.ui_medium(),26,GOLD)
		return
	label("ROOFS",Vector2(101,75),spaced,21,GOLD)
	label(str(game.here.step_index),Vector2(101,138),Typo.wordmark(),70)
	if not failed and not game.paused:
		var p := pause_pos()
		draw_circle(p,33,Color(INK,0.62))
		draw_arc(p,33,0,TAU,64,Color(IVORY,0.42),1.6,true)
		for d in [-1,1]:
			draw_line(p+Vector2(d*7,-11),p+Vector2(d*7,11),IVORY,6,true)
		var age: float = game.since_contact
		if not game.message.is_empty() and age < 0.69:
			var opacity := 1.0-smoothstep(0.43,0.69,age)
			label(game.message,Vector2(mid,123-13*smoothstep(0,0.4,age)),Typo.heading(),43,Color(GOLD,opacity))
			if game.wave.bonus > 0:
				label("MORE TIME",Vector2(mid,167),spaced,19,Color(IVORY,opacity))
		if game.on_fork():
			label("HOLD LEFT OR RIGHT",base-Vector2(0,49),spaced,21)
			for d in [-1,1]:
				var selected: bool = (d > 0) == game.take_cut
				var loc := base+Vector2(d*157,12)
				label("Safe" if d < 0 else "Shortcut",loc,Typo.heading(),40,GOLD if selected else IVORY)
				label("Two wide roofs" if d < 0 else "One narrow roof",loc+Vector2(0,46),Typo.ui_medium(),23)
		elif game.last_warning > 0 and not game.airborne:
			label("Jump!",base,Typo.heading(),46,Color("ffad81"))
		elif game.here.step_index == 3 and not game.airborne:
			label("Hold longer for the gap",base,Typo.ui_medium(),28,GOLD)
		return
	draw_rect(Rect2(Vector2.ZERO,v),Color(INK,0.24))
	label("Paused" if game.paused else game.failure, Vector2(mid,h*0.165),Typo.heading(),59)
	if failed:
		var advice := "Leave before the tiles give way"
		if game.failure == "Too short":
			advice = "Hold a little longer"
		elif game.failure == "Too far":
			advice = "Release a little sooner"
		label(advice,Vector2(mid,h*0.216),Typo.ui_medium(),27,IVORY)
	draw_line(base-Vector2(160,0),base+Vector2(160,0),GOLD,82,true)
	for d in [-1,1]:
		draw_circle(base+Vector2(d*160,0),41,GOLD,true,-1,true)
	draw_string(Typo.ui_semibold(),base+Vector2(-193,12),"Resume" if game.paused else "Play again",HORIZONTAL_ALIGNMENT_CENTER,386,34,INK)
	if failed:
		label("BEST THIS SESSION   %d" % game.record,base+Vector2(0,87),spaced,19)

func draw_targets() -> void:
	# A roof beacon, independent of charge. Never sample the landing point.
	if game.airborne and game.elapsed < game.flight_time*0.48:
		return
	for g in game.course.choices(game.departure().step_index):
		var selected: bool = g == game.destination()
		var p: Vector2 = game.world.to_global(Iso.project(g.center, g.elevation))
		var rx: float = g.def.width * Iso.UNIT * game.world.scale.x
		var ry := rx * Iso.SLOPE * 0.5
		var tint := Color("ffdb89") if selected else Color("e2ebe8")
		var rim := PackedVector2Array([p-Vector2(0,ry), p+Vector2(rx,0),p+Vector2(0,ry),p-Vector2(rx,0),p-Vector2(0,ry)])
		draw_polyline(rim,Color(INK,0.58),6.0,true)
		draw_polyline(rim,tint,3.4 if selected else 2.0,true)
		var tip := p-Vector2(0,ry+13)
		var arrow := PackedVector2Array([tip+Vector2(-16,-16),tip,tip+Vector2(16,-16)])
		draw_polyline(arrow,Color(INK,0.88),13.0,true)
		draw_polyline(arrow,tint,7.0,true)
