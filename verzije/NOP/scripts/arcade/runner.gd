extends Cat

var pace := 0.0
var running := false
var sliding := false
var hanging := false

func _draw_leg(top:Vector2,paw:Vector2,bend:Vector2,width:float,col:Color) -> void:
	var front := top.x>0
	if hanging and front:
		paw = Vector2(29,-44)
	elif state==State.AIRBORNE:
		var t := smoothstep(0.43,0.92,flight_progress)
		paw = top+Vector2(27-18*t,4+25*t) if front else top+Vector2(-21+14*t,7+10*t)
	elif running:
		var a := pace+(0.0 if front else PI)+(2.3 if width<6.9 else 0.0)
		paw = top+Vector2(cos(a)*17,-top.y-maxf(0,sin(a))*15)
	elif sliding:
		paw.x += 11
	super._draw_leg(top,paw,top.lerp(paw,0.52)+bend+Vector2(0,-4),width,col)

func _draw_tail(hip:Vector2,sho:Vector2,c:float,air:float) -> void:
	super._draw_tail(hip,sho,c,0.77 if running or sliding else air)
