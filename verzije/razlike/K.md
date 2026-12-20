# J → K

[Katalog](../) · [Prije](../J/proba/) · [Poslije](../K/proba/)

## odraz.gd

```diff
--- J/odraz.gd
+++ K/odraz.gd
@@ -20,8 +20,11 @@
 var _departure_zoom := 1.0
 var _push := Vector2.ZERO
 var _push_t := 1.0
-const BRAKE := 0.076
-const GRAVITY := 98.0
+const BRAKE := 0.20
+const GRAVITY := 26.0
+var _drop_g := GRAVITY
+var _release_angle := 0.0
+var _release_pose := 0.0

 func begin(n: int, mode: int) -> void:
     stream.clear()
@@ -168,20 +171,29 @@
     if current.get("kind","")=="fish": return "fish"
     return "warm" if beat>=0.48 and beat<0.62 else ""

-# Held flight rises quickly, brakes over the rooftop, then gradually
-# descends. On release the current position and velocity start a short,
-# gravity-driven dive. Input never teleports the cat to a marked target.
+# The hold sets range. Reach the apex before crossing the target centre,
+# leaving room for the player to choose a landing on either side of it.
 func air_profile(p: Dictionary) -> Dictionary:
     var rise: float = p.b.elevation-p.a.elevation
-    var lip := clampf(0.22+0.044*float(p.entry)+0.018*rise,0.315,0.70)
-    var speed := 5.10+0.22*(journey_level.number-1)
-    var crest := minf(lip+0.125,0.50)
-    var high := maxf(p.a.elevation,p.b.elevation)+1.72+minf(p.d*0.065,0.65)
-    var limit: float = lip+(float(p.far)-p.entry+0.70)/speed
-    return {"lip":lip,"speed":speed,"crest":crest,"height":high,"limit":limit}
+    var lip := clampf(0.245+0.046*float(p.entry)+0.018*rise,0.37,0.74)
+    var speed := 6.5+0.22*(journey_level.number-1)
+    var limit: float = lip+(float(p.far)-p.entry+0.55)/speed
+    var crest := clampf(0.36*limit+0.021*rise,0.32,0.56)
+    var high := maxf(p.a.elevation,p.b.elevation)+1.57+minf(p.d*0.065,0.65)
+    return {"lip":lip,"speed":speed,"crest":crest,"height":high,"limit":limit,"plan":p}

 func air_time_at(p: Dictionary,d: float) -> float:
     var a := air_profile(p)
+    if d<float(p.entry):
+        # The approach is curved before the lip. Invert that same curve
+        # for near-edge timing instead of extending the rooftop speed.
+        var lo := SHORT
+        var hi := float(a.lip)
+        for i in 16:
+            var mid := (lo+hi)*0.5
+            if _distance_at(a,mid)<d: lo = mid
+            else: hi = mid
+        return hi-BRAKE*0.5
     return a.lip+(d-float(p.entry))/float(a.speed)-BRAKE*0.5

 func _take_off() -> void:
@@ -230,9 +242,12 @@
     cat.set_charge(0.0)

 func _along(t: float) -> float:
-    var p := _charge_plan
-    var lip: float = _air_path.lip
-    var speed: float = _air_path.speed
+    return _distance_at(_air_path,t)
+
+func _distance_at(profile: Dictionary,t: float) -> float:
+    var p: Dictionary = profile.plan
+    var lip: float = profile.lip
+    var speed: float = profile.speed
     if t>=lip: return p.entry+(t-lip)*speed
     # Before commitment a tap can still settle on the same roof, even at
     # its very lip. The Hermite segment matches both approach velocities.
@@ -244,14 +259,15 @@
     var speed0 := walk if x0<float(p.exit) else 0.0
     return lerpf(x0,p.entry,u*u*(3.0-2.0*u))+duration*u*(1.0-u)*(speed0*(1.0-u)-speed*u)

+func _vertical_accel(t: float) -> float:
+    if t<peak_time:
+        return 2.0*(peak_height-_flight_from_elevation)/(peak_time*peak_time)
+    var descent := _flight_time-peak_time
+    return 2.0*(peak_height-_flight_to_elevation)/(descent*descent)
+
 func _height_at(t: float) -> float:
-    if t<=peak_time:
-        var u := t/peak_time
-        var rise := maxf(0.0,_flight_to_elevation-_flight_from_elevation)
-        var arc := lerpf(u*(2.0-u),u*u*(3.0-2.0*u),0.24+0.41*smoothstep(0.0,4.0,rise))
-        return lerpf(_flight_from_elevation,peak_height,arc)
-    var u := (t-peak_time)/(_flight_time-peak_time)
-    return lerpf(peak_height,_flight_to_elevation+0.38,u*u)
+    var dt := t-peak_time
+    return peak_height-0.5*_vertical_accel(t)*dt*dt

 func _commit_drop() -> void:
     var p := _charge_plan
@@ -270,14 +286,19 @@
     _span = 0 if _shot.kind=="step" else 1
     if _span==0: _flight_fish = {}
     _drop_z = _height_at(_flight_t)
-    var vz := (_height_at(_flight_t+0.001)-_drop_z)*1000.0
-    _drop_v = minf(vz,0.18*maxf(0.0,vz))
+    _drop_v = _vertical_accel(_flight_t)*(peak_time-_flight_t)
+    _release_angle = cat.rotation
+    _release_pose = cat.flight_progress
     _landing_ground = _shot.end
     _flight_dist = _shot.d
     _flight_to_elevation = _shot.arc.w
     if _shot.kind=="miss": _flight_to_elevation = minf(_drop_z-0.25,_flight_to_elevation)
     var fall := maxf(0.0,_drop_z-_flight_to_elevation)
-    _drop_time = maxf(0.08,(_drop_v+sqrt(_drop_v*_drop_v+2*GRAVITY*fall))/GRAVITY)
+    # Preserve vertical velocity at release. Limit hang time on steep
+    # climbs and short hops by adjusting acceleration, never velocity.
+    var cap := 0.24 if _span==0 else 0.38
+    _drop_g = maxf(GRAVITY,2.0*(fall+_drop_v*cap)/(cap*cap))
+    _drop_time = maxf(0.001,(_drop_v+sqrt(_drop_v*_drop_v+2*_drop_g*fall))/_drop_g)
     last_launch_hold = _flight_t
     last_launch_ratio = _flight_t/_flight_time
     _flight_time = _flight_t+_drop_time
@@ -311,10 +332,11 @@
         shade = d<=float(p.exit) or (d>=float(p.entry) and d<=float(p.far))
         if d>float(p.exit): base = p.b.elevation
         var f := clampf(_flight_t/peak_time,0.0,1.0)
-        cat.flight_progress = 0.49*f
-        cat.rotation = -cat.facing*0.21*sin(f*PI)
+        var down := clampf((_flight_t-peak_time)/(_flight_time-peak_time),0.0,1.0)
+        cat.flight_progress = 0.48*f+0.46*down
+        cat.rotation = cat.facing*(0.19*down-0.24*sin(f*PI))
         if cat.state==Cat.State.TAKEOFF and _flight_t>0.07: cat.set_state(Cat.State.AIRBORNE)
-        cat.wind = f
+        cat.wind = f*(1.0-0.45*down)
         var arrival := smoothstep(0.0,0.29,_flight_t)
         var drift := smoothstep(0.0,p.d,d)
         var delta_view := Iso.project(p.b.landing_center,p.b.elevation)-Iso.project(p.origin,p.a.elevation)
@@ -324,14 +346,18 @@
     else:
         var t := _flight_t-last_launch_hold
         var s := clampf(t/_drop_time,0.0,1.0)
-        var brake := minf(1.0,t/BRAKE)
-        d = lerpf(_drop_from,_flight_dist,brake*(2.0-brake))
-        z = _drop_z+_drop_v*t-0.5*GRAVITY*t*t
+        # Move along the same curve with a slowing clock. Its initial
+        # derivative is one, so releasing does not stop forward motion.
+        var lead := 0.5*BRAKE
+        var clock := lead*(1.0-pow(1.0-s,maxf(1.0,_drop_time/lead)))
+        d = _along(last_launch_hold+clock)
+        if last_launch_hold<=SHORT: d = lerpf(_drop_from,_flight_dist,s*(2.0-s))
+        z = _drop_z+_drop_v*t-0.5*_drop_g*t*t
         base = _flight_to_elevation
         shade = _flying_outcome not in ["grip","miss"]
-        cat.flight_progress = 0.51+0.49*s
-        cat.rotation = cat.facing*0.20*sin(s*PI)
-        cat.wind = 1.0-s
+        cat.flight_progress = lerpf(_release_pose,1.0,s)
+        cat.rotation = lerpf(_release_angle,0.0,s)+cat.facing*0.14*sin(s*PI)
+        cat.wind = (1.0-s)*minf(1.0,_release_pose/0.48)
         if cat.state==Cat.State.TAKEOFF: cat.set_state(Cat.State.AIRBORNE)
         alpha = smoothstep(0.0,1.0,s)
         var slide := alpha if can_dash() else alpha*clampf(_drop_time*2.25,0.38,0.72)
```

## proba.gd

```diff
--- J/proba.gd
+++ K/proba.gd
@@ -1,5 +1,5 @@
 extends Control
-## Na krilima. Three input styles, one six-stage journey.
+## Mačji skok. Three input styles, one six-stage journey.
 const Trial := preload("res://odraz.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
@@ -600,7 +600,7 @@
 func _intro() -> void:
     var hint: Array
     if game.live():
-        hint = ["Drži za let", "Pusti iznad zlatnog kruga."]
+        hint = ["Drži za skok", "Pusti kad sjenka uđe u krug."]
     elif game.musical():
         hint = ["Prati iskre oko mačke", "Pusti kad bljesne zlatna zvijezda."]
     elif game.full_guide():
```
