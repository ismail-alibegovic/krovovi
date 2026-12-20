extends RefCounted
## Vertical motion and player effort for the two high-roof modes.
## All quantities are expressed in world units and seconds.
const G := 60.0
const MAX_HOLD := 1.86
const PLAN := [
	[0.0, 0.0, 2.7, 2.7, 0.65, 0.10, 2.55],
	[0.0, 1.95, 3.8, 3.8, 1.15, 0.25, 2.50, 0.5, 3.15],
	[1.95, 2.0, 0.0, 0.0, 2.80, 3.60, 1.0, 0.0, 0.0, 2.15, 3.60],
	[0.0, 2.65, 2.65, 0.15, 0.15, 2.95, 2.95, 0.1, 3.25, 0.3, 3.45, 0.15, 0.15],
	[0.0, 0.0, 2.85, 3.70, 3.70, 1.45, 0.0, 0.0, 2.60, 3.75, 3.75],
	[0.0, 3.85, 4.20, 0.45, 0.10, 4.60, 1.40, 0.25, 4.15],
]

static func tuning_for(t: JumpTuning) -> JumpTuning:
	# Extend the bar while keeping the original hold/distance curve on flat ground.
	var out := t.duplicate() as JumpTuning
	out.max_distance = t.min_distance + (t.max_distance - t.min_distance)*pow(MAX_HOLD / t.max_charge_time, t.charge_exponent)
	out.max_charge_time = MAX_HOLD
	return out

static func effort(dh: float) -> float:
	return 1.0 + dh * (0.088 if dh > 0.0 else 0.042)

static func flight(z0: float, z1: float, distance: float) -> Vector3:
	# The apex clears the higher roof. Solve ascent and descent separately.
	var clearance := 1.46 + 0.099*minf(distance,10.0) + 0.12*absf(z1-z0)
	var peak := maxf(z0,z1) + clearance
	var up := sqrt(2.0*(peak-z0)/G)
	var down := sqrt(2.0*(peak-z1)/G)
	return Vector3(up,up+down,peak)

static func height(z0: float, up: float, t: float) -> float:
	return z0 + G*t*(up-0.5*t)

## Exit distance from an axis-aligned roof top, along a unit vector.
static func boundary(g: RooftopGeometry, from: Vector2, dir: Vector2) -> float:
	var half := g.def.top_rect_local().size * 0.5
	var local := from-g.center
	var x := (half.x - signf(dir.x)*local.x)/absf(dir.x) if absf(dir.x)>0.00001 else INF
	var y := (half.y - signf(dir.y)*local.y)/absf(dir.y) if absf(dir.y)>0.00001 else INF
	return minf(x,y)

static func solve(a: RooftopGeometry, b: RooftopGeometry, origin: Vector2, d: float) -> Vector4:
	var path := b.landing_center - origin
	var dir := path.normalized()
	var entry := path.length() - boundary(b,b.landing_center,-dir)
	var exit_dist := boundary(a,origin,dir)
	var z0 := a.elevation
	var z1 := b.elevation
	# A very short tap cannot lift the cat to the top of a tall tower.
	# Reach full landing height before the original rim-catch band starts.
	if z1 > z0 and d < entry - 0.35:
		z1 = lerpf(z0,z1,smoothstep(0.6,entry-0.35,d))
	var arc := flight(z0,z1,d)
	var duration := arc.y
	var rise := z1-z0
	# At fraction k the ballistic curve gains G*T*T*k*(1-k)/2 above
	# the straight chord. Ensure clearance at the leading or trailing lip.
	if d >= entry-0.35 and d <= path.length()+boundary(b,b.landing_center,dir)+0.35:
		var f := entry/d if rise>0.0 else 1.0-exit_dist/d
		if f > 0.0 and f < 1.0:
			duration = maxf(duration,sqrt(2.0*(absf(rise)+0.06)/(G*f)))
	var up := 0.5*duration+rise/(G*duration)
	return Vector4(up,duration,height(z0,up,up),z1)
