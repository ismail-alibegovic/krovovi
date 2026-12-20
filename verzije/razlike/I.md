# H → I

[Katalog](../) · [Prije](../H/proba/) · [Poslije](../I/proba/)

## mahala.gd

```diff
--- H/mahala.gd
+++ I/mahala.gd
@@ -115,9 +115,15 @@
     var pair := [_next_roof()]
     if not _last_jump:
         pair.append(_roof(index+_span+1).geometry)
-    camera.set_target(pair)
+    _frame_arrival(pair)
     _cam_goal = camera._target_focus
     _cam_goal_zoom = camera._target_zoom
+
+func _frame_arrival(pair: Array) -> void:
+    camera.set_target(pair)
+
+func _travel(k: float) -> Vector2:
+    return _flight_from + _flight_dir * (_flight_dist*k)

 func _update_airborne(delta: float) -> void:
     if variant < 3:
@@ -127,7 +133,7 @@
         charge_timer.tick(delta)
     _flight_t = minf(_flight_t + delta, _flight_time)
     var k := _flight_t / _flight_time
-    var p := _flight_from + _flight_dir * (_flight_dist*k)
+    var p := _travel(k)
     var z := Hills.height(_flight_from_elevation,peak_time,_flight_t)
     cat.position = Iso.project(p, z)
     var vz := Hills.G*(peak_time - _flight_t)
```

## mahala_vidik.gd

```diff
--- H/mahala_vidik.gd
+++ I/mahala_vidik.gd
@@ -0,0 +1,70 @@
+extends Node2D
+## A painted mid-distance below the old Sarajevo skyline. Geometry is drawn
+## once per level/resize. Only the transform follows the camera in play.
+var night := 0.0
+var span := Vector2.ZERO
+
+func configure(view: Vector2, stage: int) -> void:
+    var tint := smoothstep(1.5,5.7,stage)
+    if span == view and tint == night: return
+    span = view
+    night = tint
+    queue_redraw()
+
+func follow(focus: Vector2) -> void:
+    position = Vector2(-focus.x*0.085,span.y*0.335-clampf(focus.y*0.019,-12,16))
+
+func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,top: Color,base: Color) -> void:
+    draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([top,top,base,base]))
+
+func _draw() -> void:
+    if span.x < 1: return
+    var dusk := Color("a97269").lerp(Color("534764"),night)
+    var base := Color("474052").lerp(Color("252942"),night)
+    var rng := RandomNumberGenerator.new()
+    rng.seed = 328
+    var h := clampf(span.y/1500.0,0.80,1.19)
+    for band in 3:
+        var f := band*0.5
+        var size_factor := (0.50+f*0.69)*h
+        var x := -252.0
+        while x<span.x+252.0:
+            var w := rng.randf_range(27,59)*size_factor
+            var y := (22+band*43+12*sin(x*0.014+band)+8*sin(x*0.023)+rng.randf_range(-10,11))*h
+            var eave := Vector2(x,y)
+            var r := Vector2(x+w,y)
+            var height := rng.randf_range(32,57)*size_factor
+            var ridge := rng.randf_range(7,16)*size_factor
+            var shade := base.lerp(dusk,rng.randf_range(0.06,0.48)+(1-f)*0.28)
+            var face := Color(shade,0.84)
+            var end := Color(shade,0.0)
+            var drop := Vector2(0,height*0.42)
+            var far := Vector2(0,height*1.5)
+            _quad(eave,r,r+drop,eave+drop,face,face)
+            _quad(eave+drop,r+drop,r+far,eave+far,face,end)
+            var top := eave+Vector2(w*0.32,-ridge)
+            var other := r+Vector2(-w*0.23,-ridge)
+            var clay := base.lerp(Color("bd7563").lerp(Color("60425c"),night),rng.randf_range(0.15,0.64))
+            var lip := 3*size_factor*Vector2.RIGHT
+            if rng.randf()<0.31:
+                draw_rect(Rect2(other-Vector2(w*0.12,ridge*0.68),Vector2(4*size_factor,ridge)),Color(base,0.86))
+            _quad(eave-lip,r+lip,other,top,clay,clay.lightened(0.10))
+            draw_colored_polygon(PackedVector2Array([eave-lip,top,eave+Vector2(w*0.39,0)]),Color(base,0.43))
+            draw_line(eave-lip,r+lip,base,1.45*size_factor)
+            draw_line(top,other,Color("ffbd86",0.27-0.12*night),0.9*size_factor)
+            for j in range(1,5):
+                var win := eave+Vector2(w*j/5.0,5.7*size_factor)
+                var lit := rng.randf()<0.27+night*0.23
+                if lit:
+                    draw_circle(win,5.8*size_factor,Color("ffb367",0.11),true,-1,true)
+                draw_rect(Rect2(win,Vector2(2.5,4.1)*size_factor),Color("ffcf8d",0.62+night*0.26) if lit else Color(base,0.67))
+            if rng.randf()<0.26:
+                var stem := r+Vector2(0,15*size_factor)
+                var high := rng.randf_range(26,56)*size_factor
+                var radius := rng.randf_range(4,8)*size_factor
+                var shape := PackedVector2Array()
+                for j in 14:
+                    var t := TAU*j/14
+                    shape.append(stem+Vector2((1+0.26*sin(t))*radius*cos(t),high*(sin(t)-1.0)*0.5))
+                draw_colored_polygon(shape,Color(base.darkened(0.2),0.83))
+            x+=w+rng.randf_range(-2,4)*size_factor
```

## proba.gd

```diff
--- H/proba.gd
+++ I/proba.gd
@@ -1,11 +1,13 @@
 extends Control
-## Krov po krov. The route controls the amount of help on each roof.
+## Zlatni let. The route controls the amount of help on each roof.
 const Trial := preload("res://trag.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
 var sky := Backdrop.new()
 var skyline := Horizon.new()
+var street := preload("res://sokak.gd").new()
+var district := preload("res://mahala_vidik.gd").new()
 var scenery := JourneyScenery.new()
 var ambience := JourneyAmbience.new()
 var hud := Hud.new()
@@ -39,6 +41,10 @@
     sky.add_child(skyline)
     sky.add_child(scenery)
     add_child(game)
+    add_child(district)
+    district.z_index = 4
+    add_child(street)
+    street.z_index = 5
     add_child(ambience)
     ambience.z_index = 1500
     add_child(hud)
@@ -119,6 +125,8 @@
     play_button.position = Vector2(w*0.5-4,h-160)
     play_button.size = Vector2(266,96)
     game.set_view_size(size)
+    district.configure(size,level)
+    street.configure(size,level)
     hud.refresh_layout()

 func _choose(n: int) -> void:
@@ -126,6 +134,10 @@
     game.set_paused(false)
     hud.reset()
     game.begin(level,n)
+    district.configure(size,level)
+    street.configure(size,level)
+    district.follow(game.camera.focus)
+    street.follow(game.camera.focus)
     if browser_window != null and browser_window.krovovi != null:
         browser_window.krovovi.current(level, n==Trial.LESSON)
     pickup_t = 9.0
@@ -216,13 +228,15 @@
     if game.variant==Trial.LESSON:
         hud.show_banner("Odličan skok!" if game.tutorial==4 else "Dva krova!",1)
     elif bonus > 0 and game.ready_to_dash:
-        hud.show_banner("Zalet spreman!",2)
+        hud.show_banner("Zlatni zalet!",2)
+    elif game._shot.get("kind","")=="dash":
+        hud.show_banner("Dva krova!",1)
     elif game._shot.get("bonus",false):
         hud.show_banner("Ulov s ruba!",1)
     elif bonus > 0:
         hud.show_banner("%s ×3   +%d" % [word, bonus],2)
     elif streak >= 2:
-        hud.show_banner("Savršeno ×2",1)
+        hud.show_banner("Još jedan za zalet!" if game.index+3<=game._total_jumps() else "Savršeno ×2",1)
     else:
         hud.show_banner(word,0)

@@ -245,7 +259,6 @@
         return
     match ev.keycode:
         KEY_ESCAPE,KEY_P: _menu()
-        KEY_UP: game.keyboard_dash()
         KEY_V: _lesson()
         KEY_R: _retry()
         KEY_M: _toggle_sound()
@@ -264,6 +277,8 @@
         pickup_t += _delta
     if game.is_running():
         sky.set_pan(game.camera_pan())
+        district.follow(game.camera.focus)
+        street.follow(game.camera.focus)
     if last_state != game.state:
         _labels()
         last_state = game.state
@@ -364,6 +379,14 @@
         var icon := pos.lerp(to,f)-Vector2(0,65*sin(PI*f))
         panel.draw_circle(icon,24,INK,true,-1,true)
         Treat.draw(panel,icon,0.96,Treat.MINT,true)
+    if game._span == 2 and game.state == Game.State.AIRBORNE and game._shot.get("magnet",false):
+        var t := smoothstep(0.48,0.97,game._flight_t/game._flight_time)
+        var source := game.target_for(game.index+1,game._flight_from)
+        var start := _view(source.point,game._flight_to_elevation)-Vector2(0,47)
+        var end := game.camera.world_to_view(game.cat.position)-Vector2(0,30)
+        var loc := start.lerp(end,t)-Vector2(0,40*sin(PI*t))
+        panel.draw_circle(loc,22.0-7*t,Treat.DEEP,true,-1,true)
+        Treat.draw(panel,loc,0.9-t*0.3,Treat.MINT,true)
     if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
         # Draw the skipped treat travelling up to meet the cat. Credit it only
         # on a safe landing, through the same counter as a regular pickup.
@@ -505,6 +528,33 @@
         panel.draw_circle(p,r,Pal.with_alpha(WHITE,alpha),true,-1,true)
         previous = p

+func _gold_arc(plan: Dictionary,cat: Vector2,active: bool,flying: bool) -> void:
+    var shot := game.preview()
+    if shot.is_empty(): return
+    var arc: Vector4 = shot.arc
+    var end := _view(shot.end,arc.w)
+    var start := _view(plan.origin,plan.a.elevation)
+    var count := 26
+    var peak := minf(start.y,end.y)
+    var last := Vector2(-500,-500)
+    for j in range(1,count):
+        var t := (j+fmod(clock*3.4,1.0))/count
+        var pt := game.golden_point(plan.i,plan.origin,shot.end,t)
+        var dot := _view(pt,HILLS.height(plan.a.elevation,arc.x,t*arc.y))
+        peak = minf(peak,dot.y)
+        if dot.y<190 or dot.distance_to(last)<9 or dot.distance_to(cat-Vector2(0,27))<46 or dot.distance_to(end)<30: continue
+        var wave := pow(0.5+0.5*cos(TAU*(t-clock*0.84)),6)
+        panel.draw_circle(dot,6.5+4*wave,Pal.with_alpha(GOLD,0.18),true,-1,true)
+        panel.draw_circle(dot,4.0+2*wave,INK,true,-1,true)
+        panel.draw_circle(dot,3.0+2*wave,GOLD.lerp(WHITE,wave),true,-1,true)
+        last = dot
+    _ring(end,40+4*sin(clock*5),18,Pal.with_alpha(GOLD,0.8),3.2)
+    _paw_marker(end,GOLD,true)
+    if not plan.fish.is_empty():
+        Treat.mark(panel,_view(plan.fish.point,plan.b.elevation),clock)
+    if not flying and (game.dashes==0 or game.variant==Trial.LESSON):
+        _label_at(Vector2(size.x*0.5,maxf(303,peak-83)),"Pusti za zalet" if active else "Dodirni za zalet",GOLD,"tap",true)
+
 func _rescue() -> void:
     var pt := game.camera.world_to_view(game.cat.position)
     var hand := game.camera.world_to_view(game._grip)
@@ -532,7 +582,7 @@
     if flying and not active:
         if game._flying_outcome=="grip" and not game.paw_used:
             _label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
-        elif not game._shot.get("bonus",false) and not game._flight_fish.is_empty() and game._flight_t < 0.69*game._flight_time:
+        elif game._span!=2 and not game._shot.get("bonus",false) and not game._flight_fish.is_empty() and game._flight_t < 0.69*game._flight_time:
             Treat.mark(panel,_view(game._flight_fish.point,game._flight_to_elevation),clock)
         return
     if p.is_empty():
@@ -551,26 +601,18 @@
         return
     if game.started and absf(up.y-goal.y)<105.0 and absf(up.x-goal.x)<356.0:
         up.y=goal.y-149.0
-    var ready := game.can_dash()
-    if ready:
+    if not flying and not active and game.score.streak>0 and not game.ready_to_dash and game.index+2<=game._total_jumps():
+        # A tiny constellation follows the tail as the chain grows.
+        for j in game.score.streak:
+            var spark := cat+Vector2((-50-j*17)*game.cat.facing,-40+6*sin(clock*4+j*2))*game.camera.zoom
+            UiDraw.sparkle(panel,spark,7+1.6*sin(clock*6+j),GOLD)
+    if game.can_dash():
         for i in 11:
             var a := clock*2.9+TAU*i/11
             var spot := cat+Vector2(55*cos(a),18*sin(a)-17.0+7*cos(2*a))
             UiDraw.sparkle(panel,spot,5.0+2*sin(3*a),GOLD)
         _ring(cat,60,19,Pal.with_alpha(GOLD,0.75),4.0)
-    if game.primed and ready:
-        var leap := game.preview()
-        if exact:
-            _dots(p,leap,GOLD)
-            var peak := _view(leap.end,leap.arc.w)
-            _paw_marker(peak,GOLD,true)
-        else:
-            var roof := game._roof(p.i+2).geometry
-            _fixed_goal(_view(roof.landing_center,roof.elevation))
-        _label_at(Vector2(up.x,minf(up.y,_crest(p,leap)-74)),"Pusti za dva krova!",GOLD,"up",true)
-        return
-    if lesson and game.tutorial==2:
-        _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
+        _gold_arc(p,cat,active,flying)
         return
     # Partial tracks keep targets static and do not consult the predicted
     # outcome for any visual cue, even when the next jump is buffered.
@@ -590,7 +632,7 @@
     if not active:
         if not game.started and not lesson:
             var tips := [
-                ["Tri ribice za mače", "Ciljaj ribicu ili zlatni krug."],
+                ["Tri savršena skoka za zalet", "Ciljaj zlatni krug. Skupi tri ribice."],
                 ["Prati šapu", "Kad pozlati, pusti za savršen skok."],
                 ["Putanja se skraćuje", "Procijeni gdje će mačka sletjeti."],
                 ["Priđi ivici", "Kratkim dodirom pomjeri se po krovu."],
@@ -601,9 +643,7 @@
             UiDraw.round_rect(panel,Rect2(size.x*0.5-261,193,522,99),27,Pal.with_alpha(INK,0.84))
             _line(tip[0],224,27,GOLD,true)
             _line(tip[1],261,23,Treat.LIGHT)
-        if ready:
-            _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
-        elif lesson and game.tutorial==3:
+        if lesson and game.tutorial==3:
             _label_at(up,"Drži do zlatne šape",GOLD,"paw")
         elif not game.started and level==1:
             _label_at(up,"Drži za skok",WHITE,"tap")
@@ -611,8 +651,6 @@
             var where := Vector2(up.x,minf(up.y,goal.y-144))
             if p.bonus: _label_at(where,"Pogodi centar za ribicu",GOLD,"fish")
             elif level==1: _label_at(where,"Drži za veći skok",WHITE,"paw")
-        elif game.score.streak==2 and game.index+3<=game._total_jumps() and not game.ready_to_dash:
-            _label_at(up,"Još jedan za zalet",GOLD,"star")
         return
     if not exact:
         _partial(game.sightline())
```

## ritam.gd

```diff
--- H/ritam.gd
+++ I/ritam.gd
@@ -33,11 +33,14 @@
         copy.route.steps[i].elevation = HEIGHTS[n - 1][i] if mode == 2 else Hills.PLAN[n-1][i]
     return copy

+func _route_for(n: int, mode: int) -> JourneyLevel:
+    return test_level(n, mode)
+
 func begin(n: int, mode: int) -> void:
     _clear_buffer()
     stop_run()
     variant = mode
-    journey_level = test_level(n, mode)
+    journey_level = _route_for(n, mode)
     launches = 0
     landings = 0
     last_launch_hold = 0.0
```

## scripts/gameplay/camera_rig.gd

```diff
--- H/scripts/gameplay/camera_rig.gd
+++ I/scripts/gameplay/camera_rig.gd
@@ -6,10 +6,10 @@
 ## bottom safe area. Landing triggers a set_target() call which glides to the
 ## new pair; perfect landings add a tiny zoom pulse.

-const SIDE_MARGIN := 40.0
-const MIN_ZOOM := 0.52
+const SIDE_MARGIN := 53.0
+const MIN_ZOOM := 0.40
 const FIT_MARGIN := 28.0
-const MAX_ZOOM := 1.14
+const MAX_ZOOM := 1.03
 const FOCUS_RATE := 3.6
 const ZOOM_RATE := 3.0
 const ARC_HEADROOM := 96.0
```

## scripts/gameplay/sarajevo_ground.gd

```diff
--- H/scripts/gameplay/sarajevo_ground.gd
+++ I/scripts/gameplay/sarajevo_ground.gd
@@ -82,7 +82,7 @@
 ## cells far outside the view are forgotten). Positions are world-anchored
 ## (un-rebased), so rebase and streaming never move or swap them.
 const AMBIENT_CELL := 5
-const AMBIENT_CHANCE := 46
+const AMBIENT_CHANCE := 23
 const AMBIENT_CLEARANCE := 1.2
 ## Decision per world cell: {} or {"kind": String, "world": Vector2, "seed": int}.
 var ambient: Dictionary = {}
@@ -264,6 +264,7 @@
         _ambient_layer.name = "Ambient"
         _ambient_layer.ground = self
         _ambient_layer.ambient_only = true
+        _ambient_layer.modulate = Color(0.82,0.78,0.90,0.79)
         add_child(_ambient_layer)
         _apply_horizon()
     _redraw_layers()
```

## sokak.gd

```diff
--- H/sokak.gd
+++ I/sokak.gd
@@ -0,0 +1,88 @@
+extends Node2D
+## Decorative roofs are pitched to distinguish them from jump targets.
+## Cached in view space, below the playable world, gently tracking its pan.
+var span := Vector2.ZERO
+var night := 0.0
+var rng := RandomNumberGenerator.new()
+
+func configure(view: Vector2, stage: int) -> void:
+    var tint := smoothstep(1.5,5.7,stage)
+    if span==view and night==tint: return
+    span = view
+    night = tint
+    queue_redraw()
+
+func follow(focus: Vector2) -> void:
+    var factor := clampf(span.y/1500.0,0.82,1.15)
+    scale = Vector2(factor,factor)
+    position = Vector2(span.x*0.5-0.14*focus.x,span.y+28-clampf(0.034*focus.y,-12,26))
+
+func _face(a: Vector2,b: Vector2,c: Vector2,d: Vector2,tint: Color,foot: Color) -> void:
+    draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([tint,tint,foot,foot]))
+
+func _lantern(p: Vector2, sz: float) -> void:
+    for i in range(3,0,-1):
+        draw_circle(p,sz*(2+i),Color(1.0,0.6,0.22,0.032+night*0.016),true,-1,true)
+    draw_circle(p,sz,Color("ffcf80"),true,-1,true)
+    draw_circle(p,sz*0.54,Color("fff4cc"),true,-1,true)
+
+func _house(c: Vector2, w: float, depth: float, ridge: float, tint: Color) -> void:
+    var left := c+Vector2(-w,-w*0.278)
+    var right := c+Vector2(depth,-depth*0.278)
+    var dark := Color("242437").lerp(Color("11182c"),night)
+    for end in [left,right]:
+        var wall := tint.lerp(dark,0.29 if end==left else 0.58)
+        _face(c,end,end+Vector2(0,255),c+Vector2(0,255),wall,dark)
+        draw_line(c+Vector2(0,5),end+Vector2(0,5),Color(dark,0.8),8)
+        var count := roundi(absf(c.x-end.x)/30.0)
+        for k in range(1,count):
+            var v := c.lerp(end,float(k)/count)
+            for level in 3:
+                var p := v+Vector2(0,28+level*45)
+                var dx := Vector2(6,1.7 if end==left else -1.7)
+                var dy := Vector2(0,9)
+                var light := rng.randf()<0.38+night*0.28
+                if light: draw_circle(p,16,Color("ffad60",0.09))
+                var glass := Color("ffb96d") if light else dark
+                _face(p-dx-dy,p+dx-dy,p+dx+dy,p-dx+dy,glass,glass.darkened(0.38))
+                draw_line(p-dx,p+dx,dark,1.9)
+                draw_line(p-dy,p+dy,dark,1.6)
+                draw_line(p-dx+dy,p+dx+dy,dark,2.8)
+    var top := c.lerp(right,0.5)-Vector2(0,ridge)
+    var back := top+(left-c)*0.76
+    var clay := tint.lerp(Color("b46955"),0.32-night*0.16)
+    _face(left-Vector2(7,0),c+Vector2(0,3),top,back,clay,clay.lightened(0.10))
+    draw_colored_polygon(PackedVector2Array([c+Vector2(0,3),right+Vector2(7,0),top]),clay.darkened(0.34))
+    for i in range(1,10):
+        var f := i/10.0
+        draw_line(left.lerp(back,f),c.lerp(top,f),Color(dark,0.24),1.2)
+        draw_line(c.lerp(top,f),right.lerp(top,f),Color(dark,0.24),1.2)
+    draw_polyline(PackedVector2Array([left-Vector2(7,0),c+Vector2(0,3),right+Vector2(7,0)]),dark,4.0,true)
+    draw_line(top,back,clay.lightened(0.2),3.0,true)
+    var chimney := back.lerp(top,0.31)+Vector2(0,12)
+    draw_rect(Rect2(chimney-Vector2(10,39),Vector2(18,39)),dark)
+    draw_rect(Rect2(chimney-Vector2(10,39),Vector2(11,39)),clay.darkened(0.32))
+    draw_rect(Rect2(chimney-Vector2(14,44),Vector2(26,6)),dark)
+
+func _draw() -> void:
+    rng.seed = 44
+    _face(Vector2(-1300,-530),Vector2(1300,-530),Vector2(1300,0),Vector2(-1300,0),Color("1d2135",0),Color("161e36",0.79))
+    var color := Color("745356").lerp(Color("3f394e"),night)
+    for i in range(-4,5):
+        var c := Vector2(i*219-74,-118-absf(sin(i*0.89))*87)
+        _house(c,132,90,36,color.lerp(Color("2f2d44"),rng.randf_range(0.2,0.55)))
+    for i in range(-3,4):
+        var c := Vector2(i*310+30,-42-absf(sin(i*1.42))*70)
+        _house(c,191,124,47,color.darkened(0.26))
+    for j in range(-2,3):
+        var start := Vector2(j*516-302,-281)
+        var last := start
+        for i in range(1,49):
+            var t := i/48.0
+            var p := start+Vector2(516*t,258*t*(1-t))
+            draw_line(last,p,Color("171a2c"),2.2,true)
+            if i%4==2:
+                draw_line(p,p+Vector2(0,7),Color("171a2c"),2.0)
+                _lantern(p+Vector2(0,8),3.0)
+            last = p
+        draw_line(start-Vector2(0,12),start+Vector2(0,174),Color("202237"),4.0)
```

## trag.gd

```diff
--- H/trag.gd
+++ I/trag.gd
@@ -4,6 +4,8 @@
 const TRAIL := 7
 const LESSON := 8
 const PROGRESSIVE := 9
+const EXTRA_GAP := 1.50
+var original_spans := PackedFloat32Array()
 # Percentage of flight time shown. This table is also read by the web packer.
 const GUIDE_PERCENT := [100, 100, 89, 78, 67, 56]
 const LIFT := 82.0
@@ -25,6 +27,28 @@
 var golden_paws := {}
 const SIGHT := 0.56

+func automatic() -> bool:
+    return variant in [PROGRESSIVE, LESSON]
+
+func _route_for(n: int, mode: int) -> JourneyLevel:
+    var route_level := super._route_for(n,mode)
+    original_spans.clear()
+    if mode in [PROGRESSIVE, LESSON]:
+        var reference := RouteManager.new(route_level.route)
+        var path := route_level.route.steps
+        for j in range(1,path.size()):
+            var old := reference.center_distance(j-1)
+            original_spans.append(old)
+            var prev: RouteStep = path[j-1]
+            var dest: RouteStep = path[j]
+            # When a turn climbs sharply, its second roof can hide the first.
+            # Straighten that part of the run, keeping both original heights.
+            if j>=2 and dest.elevation-path[j-2].elevation>0.8:
+                dest.direction = prev.direction
+            var extent := prev.rooftop.half_extent(dest.direction)+dest.rooftop.half_extent(dest.direction)
+            dest.gap = maxf(dest.gap+0.60, old+EXTRA_GAP-extent)
+    return route_level
+
 func guide_fraction() -> float:
     if variant == PROGRESSIVE and journey_level != null:
         return GUIDE_PERCENT[journey_level.number-1] / 100.0
@@ -142,6 +166,8 @@
     super._on_pressed()
     if state == State.CHARGING or preparing:
         charge_timer.max_time = MAX_TIME
+        if automatic() and can_dash():
+            _arm_dash()
         if variant == LESSON and tutorial==3 and not _charge_plan.is_empty():
             charge_timer.max_time = hold_at(_charge_plan,_charge_plan.d)

@@ -150,7 +176,7 @@
     if ready_to_dash and state==State.IDLE: _update_visibility(0.0)

 func _dragged(offset: Vector2) -> void:
-    if not _active or process_mode == PROCESS_MODE_DISABLED or primed:
+    if automatic() or not _active or process_mode == PROCESS_MODE_DISABLED or primed:
         return
     if -offset.y >= LIFT and -offset.y > absf(offset.x)*0.82:
         _arm_dash()
@@ -169,7 +195,7 @@
     return ready_to_dash or (flying and _flying_outcome == "perfect" and score.streak==2)

 func keyboard_dash() -> void:
-    if not _active or not can_dash() or process_mode == PROCESS_MODE_DISABLED or buffered:
+    if automatic() or not _active or not can_dash() or process_mode == PROCESS_MODE_DISABLED or buffered:
         return
     if not input.is_held():
         _on_pressed()
@@ -220,6 +246,14 @@
     var p := {"i":i,"origin":origin,"a":a,"b":b,"dir":dir,"d":d,"effort":effort,"fish":fish,
         "exit":maxf(0.0,Hills.boundary(a,origin,dir)),"entry":d-Hills.boundary(b,b.landing_center,-dir),
         "far":d+Hills.boundary(b,b.landing_center,dir),"zones":[]}
+    # Scale the charge curve and its inverse together. From the centre of
+    # each roof the old timing still reaches the centre across a wider gap.
+    # Limit the gain near the lip so a small movement stays controllable.
+    p.reach_scale = 1.0
+    if automatic():
+        var span := a.landing_center.distance_to(b.landing_center)
+        var original := float(original_spans[i])
+        p.reach_scale = minf(maxf(1.34,span/original),d/maxf(0.01,d-span+original))
     p.bonus = p.exit <= 0.08 and not fish.is_empty()
     var r := tuning.perfect_radius
     var targets := [Vector3(d-r,d+r,SOFTEN)]
@@ -236,7 +270,7 @@
     return p

 func _seconds(p: Dictionary,d: float) -> float:
-    var raw := tuning.charge_time_for_distance(d)*float(p.effort)
+    var raw := tuning.charge_time_for_distance(d/float(p.reach_scale))*float(p.effort)
     return 0.90*raw

 func hold_at(p: Dictionary, d: float) -> float:
@@ -249,7 +283,7 @@
     var raw := sec
     for zone: Vector3 in p.zones:
         raw -= zone.z*clampf((sec-zone.x)/(zone.y-zone.x),0.0,1.0)
-    var d := tuning.distance_for_charge(raw/(0.90*float(p.effort)))
+    var d := tuning.distance_for_charge(raw/(0.90*float(p.effort)))*float(p.reach_scale)
     # Even a tap from half a paw away is allowed to stop at the lip.
     if sec<=SHORT:
         return minf(p.exit,0.55+3.75*sec)
@@ -292,13 +326,32 @@
     var distance: float = p.origin.distance_to(end)
     return {"end":end,"kind":"dash","arc":boost_arc(p.i,p.origin,dir,distance),"d":distance}

+func golden_point(at: int, start: Vector2, end: Vector2, t: float) -> Vector2:
+    # Bend around a corner to keep the intermediate roof on the flight path.
+    # A straight line through a turn can look like a vertical jump in iso.
+    var via := _roof(at+1).geometry.landing_center
+    var bend := via - start.lerp(end,0.5)
+    return start.lerp(end,t) + bend*(2.0*t*(1.0-t))
+
+func _travel(k: float) -> Vector2:
+    if automatic() and _span==2:
+        return golden_point(index,_flight_from,_landing_ground,k)
+    return super._travel(k)
+
+func _frame_arrival(pair: Array) -> void:
+    if automatic() and can_dash() and index+_span+2<=_total_jumps():
+        pair.append(_roof(index+_span+2).geometry)
+    super._frame_arrival(pair)
+
 func preview() -> Dictionary:
     if _charge_plan.is_empty() or finished_at > 0 or state in [State.TEETER,State.FALLING]:
         return {}
-    if primed and can_dash(): return _boost(_charge_plan)
+    if (primed or automatic()) and can_dash(): return _boost(_charge_plan)
     return _normal(_charge_plan,charge_timer.held if preparing or state==State.CHARGING or buffered else 0.0)

 func _launch_jump() -> void:
+    if automatic() and ready_to_dash and index+2<=_total_jumps():
+        _dash_pending = true
     _shot = _normal(_charge_plan,_hold)
     if variant == LESSON and tutorial < 2:
         if tutorial==0:
@@ -309,6 +362,8 @@
     if _dash_pending and ready_to_dash:
         _shot = _boost(_charge_plan)
     _shot.bonus = _charge_plan.bonus and _shot.kind=="perfect"
+    # A forced skip must not cut off the fish beside the second centre.
+    _shot.magnet = automatic() and _shot.kind=="dash" and fish_targets.has(index+2)
     _flying_outcome = "perfect" if _shot.kind == "dash" else _shot.kind
     _sound_cue = ""
     super._launch_jump()
@@ -316,7 +371,7 @@
     _charge_plan = plan(next,_landing_ground) if next < _total_jumps() and _flying_outcome not in ["grip","miss"] else {}

 func _flight_solution() -> Vector4:
-    if _shot.bonus:
+    if _shot.bonus or _shot.magnet:
         # A perfect leap from the lip sweeps the fish into the centre.
         _flight_fish.point = _shot.end
     _landing_ground = _shot.end
@@ -378,6 +433,21 @@
             Audio.haptic("charge_full")
         _sound_cue = cue

+func _update_visibility(k: float) -> void:
+    super._update_visibility(k)
+    if not automatic(): return
+    # Recede inactive roofs into blue dusk. A full-strength roof always
+    # belongs to the current jump, or to the double leap that follows it.
+    var to := index+_span
+    var fade := smoothstep(0.15,0.90,k)
+    var initial_end := index+(2 if ready_to_dash or _span==2 else 1)
+    var final_end := to+(2 if can_dash() else 1)
+    for i in rooftops.size():
+        var strength := lerpf(1.0 if i>=index and i<=initial_end else 0.0,1.0 if i>=to and i<=final_end else 0.0,fade)
+        var col := Color("a7a5bf").lerp(Color.WHITE,strength)
+        col.a = rooftops[i].modulate.a
+        rooftops[i].modulate = col
+
 func _source_view() -> PackedByteArray:
     var mask := super._source_view()
     if not (ready_to_dash or _span==2) or index+2>=_views.size():
@@ -386,7 +456,7 @@
     for i in range(index+3,mask.size()):
         if _views[index+1][i]==0:
             visible_pair[i]=0
-    if primed or _span==2:
+    if automatic() or primed or _span==2:
         visible_pair[index+2]=1
     return visible_pair

```

## zalet.gd

```diff
--- H/zalet.gd
+++ I/zalet.gd
@@ -255,7 +255,10 @@
         var t := float(i)/_trail.size()
         var a := _trail[i-1]
         var b := _trail[i]
-        _trail_layer.draw_line(a,b,Color(1.0,0.58,0.14,0.56*t),28*t,true)
-        _trail_layer.draw_line(a,b,Color(1.0,0.88,0.5,t),11*t,true)
+        _trail_layer.draw_line(a,b,Color(1.0,0.49,0.08,0.28*t),50*t,true)
+        _trail_layer.draw_line(a,b,Color(1.0,0.65,0.09,0.85*t),23*t,true)
+        _trail_layer.draw_line(a,b,Color(1.0,0.95,0.68,t),8*t,true)
         if i%3 == 1:
-            UiDraw.sparkle(_trail_layer,a+Vector2(0,12 if i%2 else -11),4+4*t,Pal.AMBER)
+            var v := (b-a).normalized().orthogonal()
+            var spark := a+v*(18.0 if i%2 else -21.0)
+            UiDraw.sparkle(_trail_layer,spark,5+6*t,Pal.AMBER)
```
