extends Node2D
## Subdued decorative layer; parent is the original Sarajevo Backdrop.
var original: Control
const RIDGE_FAR := Color(.27,.29,.38,.24)
const RIDGE_NEAR := Color(.22,.24,.33,.30)
const STONE := Color(.22,.225,.305,.86)


func _ready() -> void:
	var p := get_parent()
	if p is Control:
		original = p
		original.resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(original):
		return
	var w: float = original.size.x
	var h: float = original.size.y
	if w<8 or h<8:
		return
	# Authored with its ground line at 0.538 of the height; lifted as a whole
	# to the backdrop's decor horizon, above the play field.
	draw_set_transform(Vector2(0, (Backdrop.DECOR_HORIZON - .538) * h))
	_ridge(w,h,[[0.,.455],[.10,.43],[.22,.421],[.36,.435],[.49,.411],[.61,.423],[.69,.398],[.77,.383],[.91,.405],[1.,.42]],RIDGE_FAR)
	_ridge(w,h,[[0.,.477],[.13,.45],[.22,.453],[.37,.469],[.54,.478],[.66,.461],[.81,.431],[.91,.438],[1.,.446]],RIDGE_NEAR)
	# Alifakovac-like hillside: dense small groups, with longer unlit breaks.
	for i in range(17):
		var t := .790+float(i)*.0127
		var j := float(posmod(i*19,29))/29.0
		var b := h*(.487-j*.020-(t-.79)*.113)
		var width := w*(.008+float(i%4)*.0022)
		var height := h*(.005+float(i%3)*.0028)
		_house(t*w,b,width,height,Color(STONE.lightened(j*.09),.49))
		if i%6==0:
			draw_rect(Rect2(t*w+width*.35,b-height*.47,1.0,1.15),Color(.72,.55,.40,.27))
	# Quiet twin shape of the upper čaršija: dome/minaret and a slightly wider clock tower.
	var y := h*.521
	var dome := Vector2(w*.385,y-h*.017)
	var d := w*.036
	var points := PackedVector2Array([dome+Vector2(-d,0)])
	for i in range(1,12):
		var angle := PI-PI*float(i)/12.0
		points.append(dome+Vector2(cos(angle)*d,-sin(angle)*d*.66))
	points.append(dome+Vector2(d,0))
	draw_colored_polygon(points,STONE)
	draw_rect(Rect2(dome-Vector2(d,0),Vector2(d*2,y-dome.y)),STONE)
	var minaret := w*.427
	draw_rect(Rect2(minaret-d*.055,y-h*.060,d*.11,h*.059),STONE)
	draw_rect(Rect2(minaret-d*.12,y-h*.053,d*.24,h*.0020),STONE)
	draw_colored_polygon(PackedVector2Array([Vector2(minaret-d*.073,y-h*.060),Vector2(minaret+d*.073,y-h*.060),Vector2(minaret,y-h*.069)]),STONE)
	var clock := w*.466
	draw_rect(Rect2(clock-d*.119,y-h*.046,d*.238,h*.045),STONE)
	draw_colored_polygon(PackedVector2Array([Vector2(clock-d*.16,y-h*.046),Vector2(clock+d*.16,y-h*.046),Vector2(clock,y-h*.0515)]),STONE)
	draw_circle(Vector2(clock,y-h*.039),d*.052,Color(.78,.59,.43,.51))


func _ridge(w: float,h: float, profile: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(profile.size()-1):
		for j in 5:
			var m := float(j)/5.0
			var x := lerpf(profile[i][0],profile[i+1][0],m)
			var y := lerpf(profile[i][1],profile[i+1][1],smoothstep(0.0,1.0,m))
			pts.append(Vector2(w*x,h*y))
			colors.append(col)
	pts.append(Vector2(w,h*profile.back()[1]))
	colors.append(col)
	pts.append(Vector2(w,h*.559))
	pts.append(Vector2(0,h*.559))
	colors.append(Color(col,0))
	colors.append(Color(col,0))
	draw_polygon(pts,colors)


func _house(x: float,y: float,w: float,h: float,c: Color) -> void:
	draw_rect(Rect2(x,y-h,w,h),c)
	draw_colored_polygon(PackedVector2Array([Vector2(x-.4,y-h),Vector2(x+w*.58,y-h*1.45),Vector2(x+w+.3,y-h)]),c.darkened(.12))
