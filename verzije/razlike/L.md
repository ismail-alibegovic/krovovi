# K → L

[Katalog](../) · [Prije](../K/proba/) · [Poslije](../L/proba/)

## odraz.gd

```diff
--- K/odraz.gd
+++ L/odraz.gd
@@ -23,7 +23,11 @@
 const BRAKE := 0.20
 const GRAVITY := 26.0
 var _drop_g := GRAVITY
-var _release_angle := 0.0
+var _incoming := 1.0
+var _rebound := false
+var _dust_pending := false
+const COIL := 0.075
+const CONTACT := 0.065
 var _release_pose := 0.0

 func begin(n: int, mode: int) -> void:
@@ -37,6 +41,9 @@
     _push_t = 1.0
     _air_path = {}
     super.begin(n,mode)
+    cat.pose_jump()
+    _rebound = false
+    _dust_pending = false

 func live() -> bool:
     return variant==PROGRESSIVE and style==Style.FLIGHT
@@ -96,6 +103,7 @@
     if waiting: Audio.stop_air()

 func _continue_after_landing() -> void:
+    _incoming = cat.facing
     # The scorer processes the third landing before this hook. Launch in
     # that same simulation step, without a timer, UI event or extra hold.
     if variant==PROGRESSIVE and ready_to_dash and index+2<=_total_jumps():
@@ -103,10 +111,12 @@
         _clear_buffer()
         _hold = 0.0
         _launch_jump()
+        _rebound = true
         return
     if live() and next_press and input.is_held() and not _charge_plan.is_empty() and not _at_route_end():
         next_press = false
         _take_off()
+        _rebound = true
         return
     next_press = false
     super._continue_after_landing()
@@ -118,6 +128,7 @@
         _launch_jump()

 func _launch_jump() -> void:
+    _rebound = false
     if ready_to_dash and index+2<=_total_jumps():
         _push = cat.position
         _push_t = 0.0
@@ -160,9 +171,10 @@
         var tangent := _travel(minf(1.0,t+0.01))-_travel(maxf(0.0,t-0.01))
         if absf(Iso.project(tangent).x)>2: cat.facing = signf(Iso.project(tangent).x)
         cat.wind = sin(PI*t)
-        cat.scale = Vector2(1.0+0.085*cat.wind,1.0-0.035*cat.wind)
+
     elif not gliding and not dropping:
         cat.wind = 0.0
+    _animate_jump()

 func pulse() -> String:
     if not musical() or _charge_plan.is_empty(): return ""
@@ -231,8 +243,9 @@
     state_time = 0.0
     cat.set_state(Cat.State.TAKEOFF)
     cat.flight_progress = 0.0
-    fx.dust(cat.position,0.38)
-    Audio.play_sfx("takeoff",0.02,-4.0,1.08)
+    _rebound = false
+    _dust_pending = true
+    cat.pose_jump("charge")
     Audio.start_air()

 func _foot_reset() -> void:
@@ -287,7 +300,6 @@
     if _span==0: _flight_fish = {}
     _drop_z = _height_at(_flight_t)
     _drop_v = _vertical_accel(_flight_t)*(peak_time-_flight_t)
-    _release_angle = cat.rotation
     _release_pose = cat.flight_progress
     _landing_ground = _shot.end
     _flight_dist = _shot.d
@@ -334,7 +346,6 @@
         var f := clampf(_flight_t/peak_time,0.0,1.0)
         var down := clampf((_flight_t-peak_time)/(_flight_time-peak_time),0.0,1.0)
         cat.flight_progress = 0.48*f+0.46*down
-        cat.rotation = cat.facing*(0.19*down-0.24*sin(f*PI))
         if cat.state==Cat.State.TAKEOFF and _flight_t>0.07: cat.set_state(Cat.State.AIRBORNE)
         cat.wind = f*(1.0-0.45*down)
         var arrival := smoothstep(0.0,0.29,_flight_t)
@@ -342,7 +353,6 @@
         var delta_view := Iso.project(p.b.landing_center,p.b.elevation)-Iso.project(p.origin,p.a.elevation)
         camera.focus = _cam_from.lerp(_departure_focus,arrival)+delta_view*drift*0.17
         camera.zoom = lerpf(_cam_zoom,_departure_zoom,arrival)*(1.0+0.035*drift)
-        cat.scale = Vector2(1.0+0.045*sin(PI*f),1.0-0.03*sin(PI*f))
     else:
         var t := _flight_t-last_launch_hold
         var s := clampf(t/_drop_time,0.0,1.0)
@@ -356,7 +366,6 @@
         base = _flight_to_elevation
         shade = _flying_outcome not in ["grip","miss"]
         cat.flight_progress = lerpf(_release_pose,1.0,s)
-        cat.rotation = lerpf(_release_angle,0.0,s)+cat.facing*0.14*sin(s*PI)
         cat.wind = (1.0-s)*minf(1.0,_release_pose/0.48)
         if cat.state==Cat.State.TAKEOFF: cat.set_state(Cat.State.AIRBORNE)
         alpha = smoothstep(0.0,1.0,s)
@@ -365,11 +374,23 @@
         camera.zoom = lerpf(_cam_zoom,_cam_goal_zoom,slide)
     var ground := _flight_from+_flight_dir*d
     cat.position = Iso.project(ground,z)
+    # Keep the launch planted while the input clock continues. The
+    # rendering catches the flight before the first attainable target.
+    var origin := Iso.project(_flight_from,_flight_from_elevation)
+    var leave := COIL if not _rebound else 0.052
+    var catch_up := minf(0.265,_flight_time*0.79)
+    var u := clampf((_flight_t-leave)/(catch_up-leave),0.0,1.0)
+    var blend := u*(2.0-u)
+    cat.position = origin.lerp(cat.position,blend)
+    if _dust_pending and _flight_t>=leave:
+        _dust_pending = false
+        fx.dust(origin,0.38)
+        Audio.play_sfx("takeoff",0.02,-4.0,1.08)
     var behind := cat.position+Vector2(-39*cat.facing,-29)
     if stream.is_empty() or stream[-1].distance_squared_to(behind)>16:
         stream.append(behind)
         if stream.size()>19: stream.remove_at(0)
-    shadow.position = Iso.project(ground,base)
+    shadow.position = origin.lerp(Iso.project(ground,base),blend)
     shadow.amount = clampf(0.91-0.042*(z-base),0.49,0.92) if shade else 0.0
     shadow.foot_scale = clampf(1.0-(z-base)*0.044,0.68,1.0)
     var screen := camera.world_to_view(cat.position)
@@ -381,3 +402,54 @@
         _impact_strength = clampf(_drop_time*3.0,0.44,1.0)
         _foot_reset()
         _resolve_landing()
+
+func _front_contact(seconds: float) -> void:
+    var t := smoothstep(0.0,CONTACT,seconds)
+    cat.pose_jump("descend",Vector2(1.0,1.0-0.15*t),0.235*(1.0-t),1.0)
+    cat.jump_facing = _incoming
+
+func _animate_jump() -> void:
+    if not live():
+        if cat.jump_pose!="": cat.pose_jump()
+        return
+    if state in [State.LANDING,State.PERFECT]:
+        cat.scale = Vector2.ONE
+        cat.rotation = 0.0
+        if state_time<CONTACT:
+            _front_contact(state_time)
+        elif state_time<0.175:
+            var t := smoothstep(CONTACT,0.175,state_time)
+            cat.pose_jump("land",Vector2(1.045-0.045*t,0.89+0.11*t))
+            cat.jump_facing = _incoming
+        else:
+            cat.pose_jump()
+        return
+    if state!=State.AIRBORNE:
+        if cat.jump_pose!="": cat.pose_jump()
+        return
+    cat.scale = Vector2.ONE
+    cat.rotation = 0.0
+    var t := _flight_t
+    var left := _flight_time-t
+    var leave := 0.052 if _rebound else COIL
+    if _span==2 and _rebound and t<0.21:
+        var u := clampf((t-leave)/(0.21-leave),0.0,1.0)
+        cat.position = _push.lerp(cat.position,u*(2.0-u))
+        shadow.position = _push.lerp(shadow.position,u*(2.0-u))
+    if t<leave:
+        if _rebound:
+            _front_contact(t)
+        else:
+            var coil := smoothstep(0.0,leave,t)
+            cat.pose_jump("charge",Vector2(1.0+0.035*coil,1.0-0.105*coil))
+    elif t<minf(leave+0.103,_flight_time*0.47):
+        var push := smoothstep(leave,leave+0.103,t)
+        cat.pose_jump("takeoff",Vector2(0.96+0.08*push,0.92+0.1*push),-0.055*sin(PI*push))
+    elif left<minf(0.195,0.37*_flight_time) and (dropping or _span==2 or cat.flight_progress>0.8):
+        var reach := 1.0-smoothstep(0.0,minf(0.195,0.37*_flight_time),left)
+        cat.pose_jump("descend",Vector2(1.07-0.07*reach,1.0),0.065+0.17*reach,reach)
+    else:
+        var lengthen := smoothstep(leave+0.07,peak_time,t)
+        var gather := smoothstep(0.48,0.91,cat.flight_progress)
+        var extension := lengthen*(1.0-gather)
+        cat.pose_jump("airborne",Vector2(1.0+0.12*extension,1.0-0.04*extension),lerpf(-0.08,0.27,smoothstep(0.17,0.83,cat.flight_progress)))
```

## proba.gd

```diff
--- K/proba.gd
+++ L/proba.gd
@@ -1,5 +1,5 @@
 extends Control
-## Mačji skok. Three input styles, one six-stage journey.
+## Na šapama. Three input styles, one six-stage journey.
 const Trial := preload("res://odraz.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
```

## scripts/gameplay/cat.gd

```diff
--- K/scripts/gameplay/cat.gd
+++ L/scripts/gameplay/cat.gd
@@ -45,6 +45,22 @@
 const SPRITE_HEIGHT := 84.0
 var _art: Dictionary = {}
 var flight_progress := 0.0
+# The player can direct a short sequence without changing state timers
+# for kittens, costumes, rewards, or input.
+var jump_pose := ""
+var jump_scale := Vector2.ONE
+var jump_pitch := 0.0
+var paw_lock := 0.0
+var jump_facing := 1.0
+
+func pose_jump(frame: String = "", size: Vector2 = Vector2.ONE, pitch: float = 0.0, contact: float = 0.0) -> void:
+    jump_pose = frame
+    jump_scale = size
+    jump_pitch = pitch
+    paw_lock = contact
+    jump_facing = facing
+    queue_redraw()
+
 static var _sprites: Dictionary = {}


@@ -60,6 +76,7 @@

 ## The painted key pose for the current state.
 func sprite_pose() -> String:
+    if jump_pose != "" and _art.get("posed",false): return jump_pose
     match state:
         State.CHARGING, State.FULL:
             return "charge" if _charge > 0.12 else "idle"
@@ -121,7 +138,18 @@
         State.FALLING:
             rot = (0.0 if posed else 0.3) + sin(_t * 9.0) * 0.06
     var lift := _hop_offset() if state == State.CELEBRATE else 0.0
-    draw_set_transform(Vector2(shake.x * facing, -lift + shake.y), rot * facing, Vector2(facing * s * sq.x, s * sq.y))
+    var direction := facing
+    if posed and jump_pose!="":
+        direction = jump_facing
+        sq = jump_scale
+        rot = jump_pitch
+        # Rotate around the leading paw as the haunches come down. The
+        # calibrated foot differs between coats, even for the same pose.
+        if paw_lock>0.0:
+            var toe := ((foot-anchor)*sq*s).rotated(rot)
+            shake.y -= paw_lock*toe.y
+            shake.x += paw_lock*(13.0-toe.x)
+    draw_set_transform(Vector2(shake.x * direction, -lift + shake.y), rot * direction, Vector2(direction * s * sq.x, s * sq.y))
     var tex := _sprite_texture(f.path)
     if tex != null:
         # Portraits keep a studio shadow under the paws: stop at the paw line.
```
