# E-plus → E-plus-Tempo

[Katalog](../) · [Prije](../E-plus/proba/) · [Poslije](../E-plus-Tempo/proba/)

## mahala.gd

```diff
--- E-plus/mahala.gd
+++ E-plus-Tempo/mahala.gd
@@ -15,6 +15,11 @@
     {1:-1, 3:1, 5:-1, 7:1},
 ]
 var _span := 1
+# The ballistic solver and guide stay in their original time coordinates.
+# Only map elapsed flight time onto the solved trajectory. The input timer,
+# rescue window and charge handoff continue to use real seconds.
+var flight_ratio := 1.0
+var air_seconds := 0.0
 var pack := 0
 var fish_targets := {}
 var trophies := {}
@@ -94,6 +99,7 @@
     if variant < 3:
         super._launch_jump()
         return
+    air_seconds = 0.0
     var real_hold := _hold
     _flight_fish = target_for(index+_span-1,current_ground)
     _hold = real_hold / Hills.effort(jump_dh(index))
@@ -125,7 +131,14 @@
         return
     if preparing:
         charge_timer.tick(delta)
-    _flight_t = minf(_flight_t + delta, _flight_time)
+    air_seconds += delta
+    if flight_ratio==1.0:
+        _flight_t = minf(_flight_t+delta,_flight_time)
+    else:
+        # Ease into a slightly quicker descent, preserving roof clearance
+        # even on a double jump. Position and pitch share the same clock.
+        var u := minf(1.0,air_seconds/(_flight_time*flight_ratio))
+        _flight_t = _flight_time*(u-0.06*u*(1.0-u))
     var k := _flight_t / _flight_time
     var p := _flight_from + _flight_dir * (_flight_dist*k)
     var z := Hills.height(_flight_from_elevation,peak_time,_flight_t)
@@ -134,7 +147,11 @@
     # Poses change at the real crest, which is later when jumping uphill.
     cat.flight_progress = 0.5*_flight_t / peak_time if _flight_t <= peak_time else 0.5 + 0.5*(_flight_t-peak_time)/(_flight_time-peak_time)
     var angle := atan2(vz, _flight_dist / _flight_time)
-    cat.rotation = -0.285 * angle * cat.facing * smoothstep(0.0,0.13,k) * (1.0-smoothstep(0.84,1.0,k))
+    if flight_ratio<1.0:
+        var pitch := clampf(-0.24*angle,-0.25,0.20)
+        cat.rotation = pitch*cat.facing*smoothstep(0.0,0.13,k)*(1.0-smoothstep(0.75,1.0,k))
+    else:
+        cat.rotation = -0.285 * angle * cat.facing * smoothstep(0.0,0.13,k) * (1.0-smoothstep(0.84,1.0,k))
     if cat.state == Cat.State.TAKEOFF and _flight_t > 0.075:
         cat.set_state(Cat.State.AIRBORNE)
     # A shadow is only visible where there is a roof below the paws.
@@ -255,7 +272,15 @@
     if _impact_left > 0:
         _impact_left = maxf(_impact_left-delta,0.0)
         var wave := sin(PI*_impact_left/0.145)*_impact_strength
-        cat.scale = Vector2(1.0+0.045*wave,1.0-0.09*wave)
+        if flight_ratio<1.0:
+            # Contact is already drawn in the painted landing pose. Avoid
+            # compressing it twice and release smoothly into the next hold.
+            var t := 1.0-_impact_left/0.145
+            wave = _impact_strength*smoothstep(0.0,0.29,t)*(1.0-smoothstep(0.29,1.0,t))
+            cat.impact = 0.0
+            cat.scale = Vector2(1.0+0.035*wave,1.0-0.066*wave)
+        else:
+            cat.scale = Vector2(1.0+0.045*wave,1.0-0.09*wave)
     if _greeting >= 0.0 and is_instance_valid(kitten):
         _greeting += delta
         var k := minf(_greeting/0.52,1.0)
```

## zalet.gd

```diff
--- E-plus/zalet.gd
+++ E-plus-Tempo/zalet.gd
@@ -3,6 +3,8 @@
 ## appears beyond the first roof when a three-perfect combo earns a leap.
 signal rescued
 const SPRINT := 5
+const QUICK := 0.90
+const LINKED := 0.86
 const PRACTICE := 6
 const SAVE_TIME := 0.45
 const PRACTICE_TIME := 0.75
@@ -27,6 +29,7 @@
     _trail_layer.draw.connect(_draw_trail)

 func begin(n: int, mode: int) -> void:
+    flight_ratio = 1.0
     ready_to_dash = false
     paw_used = false
     dashes = 0
@@ -164,6 +167,8 @@
     return g

 func _launch_jump() -> void:
+    # Capture the handoff before Ritam clears it. No stacking.
+    flight_ratio = (LINKED if transferred else QUICK) if variant>=SPRINT else 1.0
     _pull = 0
     if ready_to_dash:
         var data := guide()
```
