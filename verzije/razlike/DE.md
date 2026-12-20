# ABC → DE

[Katalog](../) · [Prije](../ABC/proba/) · [Poslije](../DE/proba/)

## mahala.gd

```diff
--- ABC/mahala.gd
+++ DE/mahala.gd
@@ -0,0 +1,309 @@
+extends "res://ritam.gd"
+## C recreates the first playtest. D and E share the same ballistic solver.
+## E adds physical targets on the approach line and a kitten at the destination.
+signal caught(total: int, at: Vector2)
+signal delivered(coat: String)
+const HUNT := 4
+const LITTER := ["white", "tabby", "calico", "siamese", "black", "orange"]
+const NAMES := ["Pahulja", "Milo", "Luna", "Sultan", "Ponoć", "Mrvica"]
+const SPOTS := [
+    {1:-1, 2:1, 4:-1, 5:1},
+    {2:-1, 4:1, 5:-1, 7:1},
+    {2:1, 5:-1, 6:1, 9:-1},
+    {2:-1, 4:1, 7:-1, 10:1},
+    {1:-1, 3:1, 5:-1, 8:1},
+    {1:-1, 3:1, 5:-1, 7:1},
+]
+var pack := 0
+var fish_targets := {}
+var trophies := {}
+var next_coat := "black"
+var kitten: Cat
+var kitten_pos := Vector2.ZERO
+var peak_time := 0.0
+var peak_height := 0.0
+var _cam_from := Vector2.ZERO
+var _cam_zoom := 1.0
+var _cam_goal := Vector2.ZERO
+var _cam_goal_zoom := 1.0
+var _flight_fish := {}
+var _impact_left := 0.0
+var _impact_strength := 0.0
+var _home := Vector2.ZERO
+var _greeting := -1.0
+var _solved := false
+var _last_jump := false
+var _views: Array[PackedByteArray] = []
+var _street_frame := -1
+
+func begin(n: int, mode: int) -> void:
+    if is_instance_valid(kitten):
+        kitten.visible = false
+        kitten.queue_free()
+    kitten = null
+    _greeting = -1.0
+    _solved = false
+    pack = 0
+    _impact_left = 0.0
+    cat.scale = Vector2.ONE
+    _flight_fish = {}
+    fish_targets = SPOTS[n-1] if mode == HUNT else {}
+    var base := load(TUNING_PATH) as JumpTuning
+    tuning = Hills.tuning_for(base) if mode >= 3 else base
+    super.begin(n, mode)
+    if mode < 3:
+        return
+    shadow.z_index = 990
+    _build_views()
+    _update_visibility(0.0)
+    if mode == HUNT:
+        cat.set_costume(next_coat, _run_scarf)
+        journey_destination.visible = false
+        kitten = CAT_SCENE.instantiate() as Cat
+        world.add_child(kitten)
+        kitten.set_costume(kitten_coat(), _run_scarf)
+        kitten.scale = Vector2.ONE * 0.74
+        kitten.z_index = 991
+        kitten.facing = -1
+        kitten.set_state(Cat.State.IDLE)
+        var end := rooftops.back() as Rooftop
+        var r := end.geometry.landing_rect
+        kitten_pos = Iso.project(r.position + r.size*Vector2(0.81,0.18),end.geometry.elevation)
+        kitten.position = kitten_pos
+        kitten.visible = false
+
+func kitten_coat() -> String:
+    return LITTER[journey_level.number-1]
+
+func kitten_name() -> String:
+    return NAMES[journey_level.number-1]
+
+func jump_dh(i: int) -> float:
+    return _roof(i + 1).geometry.elevation - _roof(i).geometry.elevation
+
+func _launch_jump() -> void:
+    if variant < 3:
+        super._launch_jump()
+        return
+    var real_hold := _hold
+    _flight_fish = target_for(index,current_ground)
+    _hold = real_hold / Hills.effort(jump_dh(index))
+    _impact_left = 0.0
+    cat.scale = Vector2.ONE
+    super._launch_jump()
+    _hold = real_hold
+    last_launch_hold = real_hold
+    last_launch_ratio = tuning.charge_ratio(real_hold)
+    var solution := Hills.solve(_roof(index).geometry,_roof(index+1).geometry,_flight_from,_flight_dist)
+    _flight_to_elevation = solution.w
+    peak_time = solution.x
+    _flight_time = solution.y
+    peak_height = solution.z
+    _flight_apex = peak_height - _flight_from_elevation
+    _cam_from = camera.focus
+    _cam_zoom = camera.zoom
+    _last_jump = index + 1 >= _total_jumps()
+    var pair := [_roof(index+1).geometry]
+    if not _last_jump:
+        pair.append(_roof(index+2).geometry)
+    camera.set_target(pair)
+    _cam_goal = camera._target_focus
+    _cam_goal_zoom = camera._target_zoom
+
+func _update_airborne(delta: float) -> void:
+    if variant < 3:
+        super._update_airborne(delta)
+        return
+    if preparing:
+        charge_timer.tick(delta)
+    _flight_t = minf(_flight_t + delta, _flight_time)
+    var k := _flight_t / _flight_time
+    var p := _flight_from + _flight_dir * (_flight_dist*k)
+    var z := Hills.height(_flight_from_elevation,peak_time,_flight_t)
+    cat.position = Iso.project(p, z)
+    var vz := Hills.G*(peak_time - _flight_t)
+    # Poses change at the real crest, which is later when jumping uphill.
+    cat.flight_progress = 0.5*_flight_t / peak_time if _flight_t <= peak_time else 0.5 + 0.5*(_flight_t-peak_time)/(_flight_time-peak_time)
+    var angle := atan2(vz, _flight_dist / _flight_time)
+    cat.rotation = -0.285 * angle * cat.facing * smoothstep(0.0,0.13,k) * (1.0-smoothstep(0.84,1.0,k))
+    if cat.state == Cat.State.TAKEOFF and _flight_t > 0.075:
+        cat.set_state(Cat.State.AIRBORNE)
+    # A shadow is only visible where there is a roof below the paws.
+    var floor_z := _flight_from_elevation
+    var visible_floor := _roof(index).geometry.def.top_rect_local().has_point(p-_roof(index).geometry.center)
+    if _roof(index+1).geometry.def.top_rect_local().has_point(p-_roof(index+1).geometry.center):
+        floor_z = _flight_to_elevation
+        visible_floor = true
+    var clearance := maxf(0.0, z-floor_z)
+    shadow.position = Iso.project(p,floor_z)
+    shadow.amount = clampf(1.0-clearance*0.32,0.0,1.0) if visible_floor and z >= floor_z - 0.01 else 0.0
+    shadow.foot_scale = clampf(1.0 - clearance*0.13,0.48,1.0)
+    var blend := smoothstep(0.12,1.0,k)
+    camera.focus = _cam_from.lerp(_cam_goal,blend)
+    camera.zoom = lerpf(_cam_zoom,_cam_goal_zoom,blend)
+    var cp := camera.world_to_view(cat.position)
+    var safe := Vector2(clampf(cp.x,65.0,camera.view_size.x-65.0),clampf(cp.y,245.0,camera.view_size.y-304.0))
+    camera.focus += (cp-safe)/camera.zoom
+    _update_visibility(k)
+    if k >= 1.0:
+        _impact_strength = clampf(absf(vz)/25.0,0.48,1.0)
+        _resolve_landing()
+
+func _build_views() -> void:
+    _views.clear()
+    _street_frame = -1
+    # Work in the projected roof planes. A wall can cover the next target
+    # even when the two buildings occupy disjoint plots.
+    var walls: Array[PackedVector2Array] = []
+    var targets: Array[PackedVector2Array] = []
+    for roof in rooftops:
+        var g := roof.geometry
+        var top := g.def.top_rect_local()
+        var footprint := PackedVector2Array()
+        for pt in [top.position,top.end,Vector2(top.position.x,top.end.y),Vector2(top.end.x,top.position.y)]:
+            footprint.append(Iso.project(g.center+pt,g.elevation))
+            footprint.append(Iso.project(g.center+pt,SARAJEVO_GRADE))
+        footprint.append(Iso.project(g.center,g.elevation+1.0))
+        walls.append(Geometry2D.convex_hull(footprint))
+        var landing := PackedVector2Array()
+        var area := g.landing_rect.grow(-0.18)
+        for pt in [area.position,area.end,Vector2(area.position.x,area.end.y),Vector2(area.end.x,area.position.y)]:
+            landing.append(Iso.project(pt,g.elevation))
+            landing.append(Iso.project(pt,g.elevation+0.54))
+        targets.append(Geometry2D.convex_hull(landing))
+    for at in rooftops.size():
+        var view := PackedByteArray()
+        for i in rooftops.size():
+            var keep := true
+            if i > at + 1:
+                for j in [at,at+1]:
+                    if not Geometry2D.intersect_polygons(walls[i],targets[j]).is_empty():
+                        keep = false
+                        break
+            view.append(1 if keep else 0)
+        _views.append(view)
+
+func _update_visibility(k: float) -> void:
+    var a := _views[index]
+    var b := _views[mini(index+1,_views.size()-1)]
+    var blend := smoothstep(0.40,0.94,k)
+    for i in rooftops.size():
+        var roof := rooftops[i]
+        var alpha := lerpf(a[i],b[i],blend)
+        roof.visible = alpha > 0.0
+        roof.modulate.a = alpha
+    var phase := mini(index + (1 if blend >= 0.5 else 0), _views.size()-1)
+    if is_instance_valid(_city_ground) and phase != _street_frame:
+        var changed := _street_frame < 0 or _views[phase] != _views[_street_frame]
+        _street_frame = phase
+        if changed:
+            var plots: Array[RooftopGeometry] = []
+            for i in rooftops.size():
+                if _views[phase][i] == 1:
+                    plots.append(rooftops[i].geometry)
+            _city_ground.configure(plots)
+    if is_instance_valid(kitten):
+        kitten.visible = rooftops.back().visible and index>=_total_jumps()-2
+        kitten.modulate.a = rooftops.back().modulate.a
+    elif is_instance_valid(journey_destination):
+        journey_destination.visible = rooftops.back().visible
+        journey_destination.modulate.a = rooftops.back().modulate.a
+
+func _land_success(result: LandingEvaluator.LandingResult) -> void:
+    var hit := not _flight_fish.is_empty() and result.resolved_ground.distance_to(_flight_fish.point) <= float(_flight_fish.radius)+0.0001
+    var point := Iso.project(result.resolved_ground,_flight_to_elevation)
+    var landed_index := index + 1
+    if hit:
+        pack += 1
+        Audio.play_sfx("ui_confirm",0.0,-3.0,0.85+0.14*pack)
+        fx.perfect(point)
+        caught.emit(pack,point)
+    _flight_fish = {}
+    super._land_success(result)
+    if variant < 3:
+        return
+    if state != State.AIRBORNE:
+        _impact_left = 0.145
+    if landed_index == _total_jumps() and variant == HUNT:
+        _home = point
+        if pack >= 3:
+            _solved = true
+            next_coat = kitten_coat()
+            trophies[journey_level.number] = maxi(pack, int(trophies.get(journey_level.number,0)))
+            _greeting = 0.0
+            kitten.facing = signf(_home.x - kitten_pos.x) if absf(_home.x-kitten_pos.x)>0.01 else -1.0
+            kitten.set_state(Cat.State.TAKEOFF)
+            Audio.play_sfx("perfect_combo",0.0,-2.0,1.23)
+            delivered.emit(next_coat)
+
+func _process(delta: float) -> void:
+    super._process(delta)
+    if variant < 3:
+        return
+    if _impact_left > 0:
+        _impact_left = maxf(_impact_left-delta,0.0)
+        var wave := sin(PI*_impact_left/0.145)*_impact_strength
+        cat.scale = Vector2(1.0+0.045*wave,1.0-0.09*wave)
+    if _greeting >= 0.0 and is_instance_valid(kitten):
+        _greeting += delta
+        var k := minf(_greeting/0.52,1.0)
+        var dir := 1.0 if _home.x < kitten_pos.x else -1.0
+        var to := _home + Vector2(dir*70.0,-3.0)
+        kitten.position = kitten_pos.lerp(to,k) + Vector2(0,-210.0*k*(1.0-k))
+        kitten.flight_progress = k
+        if k > 0.15 and k < 1:
+            kitten.set_state(Cat.State.AIRBORNE)
+        elif k == 1:
+            kitten.set_state(Cat.State.CELEBRATE)
+            cat.facing = dir
+
+## Safe interval along the actual incoming line, including early edge relief.
+func line_radius(i: int, origin: Vector2) -> float:
+    var roof := _roof(i+1).geometry
+    var unit := origin.direction_to(roof.landing_center).abs()
+    var margin := tuning.edge_safe - (EARLY_EDGE_RELIEF if journey_level.intro_relief and i<2 else 0.0)
+    var half := roof.landing_rect.size*0.5 - Vector2.ONE*margin
+    return minf(half.x/maxf(unit.x,0.0001),half.y/maxf(unit.y,0.0001))
+
+func target_for(i: int, origin: Vector2) -> Dictionary:
+    if not fish_targets.has(i+1) or i >= _total_jumps():
+        return {}
+    var roof := _roof(i+1).geometry
+    var d := origin.distance_to(roof.landing_center)
+    var dir := origin.direction_to(roof.landing_center)
+    var reach := line_radius(i,origin)
+    var radius := minf(0.55,(reach-0.72)*0.5)
+    var offset := minf(reach-radius-0.035, 1.27)
+    var side: int = fish_targets[i+1]
+    var factor := Hills.effort(jump_dh(i))
+    var max_d := tuning.distance_for_charge(tuning.max_charge_time/factor)
+    # Keep the entire treat reachable even after a very off-centre landing.
+    if side > 0 and d+offset+radius > max_d:
+        side = -1
+    if side < 0 and d-offset-radius < 1.36:
+        side = 1
+    offset *= side
+    return {"point":roof.landing_center+dir*offset, "radius":radius, "offset":offset, "dist":d+offset}
+
+func guide() -> Dictionary:
+    if variant < 3:
+        return super.guide()
+    var flying := state == State.AIRBORNE
+    var i := index + (1 if flying else 0)
+    if i >= _total_jumps() or state in [State.TEETER, State.FALLING, State.CELEBRATING]:
+        return {}
+    var origin := _landing_ground if flying else current_ground
+    var d := origin.distance_to(_roof(i+1).geometry.landing_center)
+    var radius := line_radius(i,origin)
+    var dh := jump_dh(i)
+    var factor := Hills.effort(dh)
+    var bounds := PackedFloat32Array()
+    for edge: float in [-radius,-tuning.perfect_radius,0.0,tuning.perfect_radius,radius]:
+        bounds.append(tuning.charge_ratio(tuning.charge_time_for_distance(d+edge) * factor))
+    var extra := target_for(i,origin)
+    if not extra.is_empty():
+        extra.range = PackedFloat32Array()
+        for edge: float in [-extra.radius,0.0,extra.radius]:
+            extra.range.append(tuning.charge_ratio(tuning.charge_time_for_distance(extra.dist+edge)*factor))
+    var amount := tuning.charge_ratio(charge_timer.held) if preparing or buffered or state == State.CHARGING else 0.0
+    return {"bounds":bounds,"amount":amount,"cost":dh,"jump":i+1,"fish":extra}
```

## proba.gd

```diff
--- ABC/proba.gd
+++ DE/proba.gd
@@ -1,6 +1,7 @@
 extends Control
 ## Only the isolated demo uses this screen. All three trials share the same HUD.
-const Trial := preload("res://ritam.gd")
+const Trial := preload("res://mahala.gd")
+const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
 var sky := Backdrop.new()
@@ -14,7 +15,10 @@
 var guide_button: SoftButton
 var retry_button: SoftButton
 var sound: SoftButton
-var level := 1
+var clock := 0.0
+var pickup_t := 9.0
+var pickup_from := Vector2.ZERO
+var level := 6
 var hints := true
 var muted := false
 var user_gesture := false
@@ -37,13 +41,15 @@
     game.score_changed.connect(func(value: int, _best: int): hud.set_score(value,game.index > 0))
     game.progress_changed.connect(func(jumps: int, _total: int, count: int): hud.journey.update_run(jumps,game.score.score,count,game.score.best_streak))
     game.perfect_feedback.connect(_perfect)
+    game.caught.connect(_caught)
+    game.delivered.connect(_delivery)
     add_child(panel)
     panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
     panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
     panel.z_index = 2100
     panel.draw.connect(_draw_controls)
-    for title in ["A   Sada", "B   Ritam", "C   Visine"]:
-        modes.append(_button(title, _choose.bind(modes.size())))
+    for title in ["C   Visine", "D   Kule", "E   Ribice"]:
+        modes.append(_button(title, _choose.bind(modes.size()+2)))
     level_button = _button("", _next)
     guide_button = _button("", _toggle_guide)
     retry_button = _button("Ponovi", _retry)
@@ -51,7 +57,7 @@
     sound.font_size = 22
     sound.sound = ""
     resized.connect(_layout)
-    _choose(1)
+    _choose(4)
     _layout()

 func _button(title: String, fn: Callable) -> SoftButton:
@@ -83,7 +89,9 @@
         _set_pause(false)
     hud.reset()
     game.begin(level,n)
+    pickup_t = 9.0
     hud.set_journey(game.journey_level)
+    hud.journey.visible = n != Trial.HUNT
     sky.set_city("sarajevo")
     sky.set_sky_fade(true)
     sky.set_pan(Vector2.ZERO)
@@ -98,9 +106,9 @@
     if game.city_ground() != null:
         game.city_ground().set_horizon(game.decor_horizon_top, game.decor_horizon_solid)
     for i in 3:
-        modes[i].kind = SoftButton.Kind.PRIMARY if i == n else SoftButton.Kind.SECONDARY
+        modes[i].kind = SoftButton.Kind.PRIMARY if i+2 == n else SoftButton.Kind.SECONDARY
         modes[i].queue_redraw()
-    level_button.text = "Nivo %d / 5" % level
+    level_button.text = "Nivo %d / 6" % level
     last_state = -1
     _labels()

@@ -117,7 +125,7 @@
     _labels()

 func _next() -> void:
-    level = level % 5 + 1
+    level = level % 6 + 1
     _retry()

 func _toggle_guide() -> void:
@@ -126,6 +134,14 @@

 func _retry() -> void:
     _choose(game.variant)
+
+func _caught(_count: int, point: Vector2) -> void:
+    pickup_t = 0.0
+    pickup_from = game.camera.world_to_view(point) - Vector2(0,45)
+    hud.show_banner("Ribica!  %d / 3" % game.pack if game.pack < 3 else ("Sve četiri!" if game.pack == 4 else "Večera je tu!"),1)
+
+func _delivery(_coat: String) -> void:
+    hud.show_banner("Hvala!",0)

 func _perfect(streak: int, bonus: int) -> void:
     var word := Loc.t("feedback.perfect")
@@ -156,20 +172,23 @@
     if not ev is InputEventKey or ev.echo:
         return
     match ev.keycode:
-        KEY_A: _choose(0)
-        KEY_B: _choose(1)
         KEY_C: _choose(2)
+        KEY_D: _choose(3)
+        KEY_E: _choose(4)
         KEY_R: _retry()
         KEY_G: _toggle_guide()
         KEY_M: _toggle_sound()
         KEY_N: _next()
-        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
+        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
             level = ev.keycode - KEY_0
             _retry()
         _: return
     get_viewport().set_input_as_handled()

 func _process(_delta: float) -> void:
+    if not paused:
+        clock += _delta
+        pickup_t += _delta
     if game.is_running():
         sky.set_pan(game.camera_pan())
     if last_state != game.state:
@@ -184,6 +203,8 @@
 func _draw_controls() -> void:
     var w := size.x
     var y := size.y-283.0
+    if game.variant == Trial.HUNT:
+        _hunt_interface(y)
     UiDraw.round_rect(panel, Rect2(-2,y,w+4,320),34,Pal.with_alpha(Pal.DEEP_NAVY,0.955),Pal.with_alpha(Pal.AMBER,0.36),2)
     if paused:
         _line("Pauza",y+52,29,Pal.CREAM,true)
@@ -194,8 +215,18 @@
             "too_short": title = "Prekratko. Drži malo duže."
             "too_far": title = "Predaleko. Pusti malo ranije."
             "missed_edge": title = "Na ivici! Ciljaj bliže sredini."
+        if game.variant == Trial.HUNT and game.index==game._total_jumps():
+            if game._solved:
+                _line("%s je s tobom!" % game.kitten_name(),y+30,29,Treat.MINT,true)
+                _line("Idući put igraš s mačetom.   ·   Nahranjeno %d / 6" % game.trophies.size(),y+72,22)
+            else:
+                _line("Stigli ste!   ·   Ribice %d / 3" % game.pack,y+30,28,Pal.AMBER,true)
+                _line("Za mače skupi tri ribice u jednom prolazu.",y+72,23)
+            return
         _line(title,y+31,28,Pal.AMBER,true)
-        var note := "Povezani skokovi %d" % game.chained if game.variant > 0 else "Propušteni pritisci %d" % game.ignored
+        var note := "Povezani skokovi %d" % game.chained
+        if game.variant == Trial.HUNT:
+            note = "Ribice %d / 4" % game.pack
         var time := ("%.2f" % game.finished_at).replace(".",",")
         _line("%d / %d   ·   %s s   ·   %s" % [game.index,game._total_jumps(),time,note],y+72,23)
         return
@@ -205,38 +236,91 @@
         return
     var hint := "Pritisni i drži. Pusti u zlatnom polju." if hints else "Drži pa pusti za skok."
     var flying := game.state == Game.State.AIRBORNE
-    var blocked := game.variant == 0 and game.state in [Game.State.LANDING, Game.State.PERFECT, Game.State.AIRBORNE]
-    if blocked:
-        hint = "Sačekaj doskok i kraj animacije."
-    elif game.variant == 0 and game.input.is_held() and game.state == Game.State.IDLE:
-        hint = "Prerano. Pusti pa pritisni ponovo."
-    elif game.buffered:
-        hint = "Skok spreman za doskok."
+    var prey: Dictionary = data.get("fish",{})
+    var active_fish := not prey.is_empty()
+    var climb := "Uspon" if data.cost > 0.001 else ("Silazak" if data.cost < -0.001 else "Ravno")
+    if game.buffered:
+        hint = "Skok je spreman za doskok."
+    elif active_fish and hints:
+        hint = climb + "   ·   Pusti na ribici ili na rombu."
+    elif active_fish:
+        hint = climb + ("   ·   Ribica prije sredine" if prey.offset < 0 else "   ·   Ribica iza sredine")
     elif flying and not game.preparing:
         hint = "Već možeš držati za sljedeći skok."
     elif data.cost > 0.001:
-        hint = "Viši krov   ·   drži malo duže"
+        hint = "Uspon   ·   drži malo duže"
     elif data.cost < -0.001:
-        hint = "Niži krov   ·   pusti malo ranije"
+        hint = "Silazak   ·   pusti malo ranije"
     elif game.preparing or game.transferred:
         hint = "Puniš sljedeći skok."
     elif game.state == Game.State.CHARGING:
         hint = "Pusti u zlatnom polju." if hints else "Pusti za skok."
-    elif game.index > 0 and game.variant > 0:
+    elif game.index > 0:
         hint = "Možeš pritisnuti i u letu."
+    if flying and not game.buffered and game.variant >= 3:
+        hint = "Sljedeći skok   ·   " + climb.to_lower() + ("   ·   ribica" if active_fish else "")
     _line(hint,y+35,26,Pal.CREAM,true)
     var bx := 49.0
     var bw := w-2*bx
     var by := y+76.0
     var bounds: PackedFloat32Array = data.bounds
     UiDraw.round_rect(panel,Rect2(bx,by-8,bw,16),8,Pal.TWILIGHT)
-    if hints and not blocked:
+    if hints:
         UiDraw.round_rect(panel,Rect2(bx + bw*bounds[0],by-8,bw*(bounds[4]-bounds[0]),16),8,Pal.LAVENDER)
         UiDraw.round_rect(panel,Rect2(bx + bw*bounds[1],by-12,bw*(bounds[3]-bounds[1]),24),7,Pal.AMBER)
         UiDraw.diamond(panel,Vector2(bx + bw*bounds[2],by),6,Pal.MIDNIGHT)
+        if active_fish:
+            var zone: PackedFloat32Array = prey.range
+            UiDraw.round_rect(panel,Rect2(bx+bw*zone[0],by-13,bw*(zone[2]-zone[0]),26),7,Treat.MINT)
+            Treat.draw(panel,Vector2(bx+bw*zone[1],by),minf(0.72,(zone[2]-zone[0])*bw/40.0),Pal.DEEP_NAVY)
     var px: float = bx + bw*data.amount
     if data.amount > 0:
         panel.draw_line(Vector2(bx,by),Vector2(px,by),Pal.CREAM,4,true)
-    if not blocked:
-        panel.draw_circle(Vector2(px,by),13,Pal.DEEP_NAVY)
-        panel.draw_circle(Vector2(px,by),9,Pal.CREAM)
+    panel.draw_circle(Vector2(px,by),13,Pal.DEEP_NAVY)
+    panel.draw_circle(Vector2(px,by),9,Pal.CREAM)
+
+func _hunt_interface(bottom: float) -> void:
+    var cx := size.x*0.5
+    var total := game._total_jumps()
+    _line(game.journey_level.title(),40.0,27,Pal.CREAM,true)
+    for i in total:
+        var x := cx+(i-(total-1)*0.5)*19.0
+        if i==game.index:
+            panel.draw_arc(Vector2(x,71),5,0,TAU,20,Pal.CREAM,2.0,true)
+        else:
+            panel.draw_circle(Vector2(x,71),4.2 if i < game.index else 3,Pal.AMBER if i < game.index else Pal.with_alpha(Pal.CREAM,0.55),true,-1,true)
+    var tray := Rect2(cx-171,87,342,68)
+    UiDraw.round_rect(panel,tray,34,Pal.with_alpha(Pal.DEEP_NAVY,0.85),Pal.with_alpha(Pal.CREAM,0.27),2)
+    var portrait := JourneyArt.cat_pose(game.kitten_coat(),"portrait")
+    panel.draw_circle(Vector2(cx-136,121),27,Pal.AMBER,true,-1,true)
+    panel.draw_texture_rect(portrait,Rect2(cx-163,94,54,54),false)
+    panel.draw_string(Typo.ui_semibold(),Vector2(cx-100,129),game.kitten_name(),HORIZONTAL_ALIGNMENT_CENTER,108,23,Pal.CREAM)
+    for j in 3:
+        var pt := Vector2(cx+35+47*j,121)
+        var full := game.pack > j
+        Treat.draw(panel,pt,1.05,Treat.MINT if full else Pal.LAVENDER,full)
+    if not game.started:
+        UiDraw.round_rect(panel,Rect2(cx-205,172,410,49),25,Pal.with_alpha(Pal.DEEP_NAVY,0.69))
+        _line("Donesi mačetu 3 od 4 ribice.",196,24,Treat.LIGHT,true)
+    if game.pack == 4:
+        UiDraw.sparkle(panel,Vector2(cx+150,104),9.0,Pal.AMBER)
+    if pickup_t < 0.52:
+        var t := smoothstep(0.0,0.52,pickup_t)
+        var to := Vector2(cx+35+47*mini(2,game.pack-1),121)
+        var p := pickup_from.lerp(to,t)+Vector2(-82*sin(PI*t),0.0)
+        panel.draw_circle(p,26,Pal.with_alpha(Pal.DEEP_NAVY,0.78))
+        Treat.draw(panel,p,1.12,Treat.MINT,true)
+    if game.state not in [Game.State.TEETER,Game.State.FALLING] and game.index<total:
+        var fish := game._flight_fish if game.state == Game.State.AIRBORNE else game.target_for(game.index,game.current_ground)
+        if not fish.is_empty():
+            var center := game.camera.world_to_view(Iso.project(fish.point,game._roof(game.index+1).geometry.elevation))
+            if center.y > 215 and center.y<bottom-4 and (game.state != Game.State.AIRBORNE or game._flight_t < 0.77*game._flight_time):
+                Treat.mark(panel,center,clock)
+    if game.kitten != null and game.kitten.visible:
+        var pos := game.camera.world_to_view(game.kitten.position)
+        var icon := pos - Vector2(0,90*game.camera.zoom+7+3*sin(clock*5.0))
+        if game._solved:
+            Treat.heart(panel,icon,1.1+0.15*sin(clock*5.0), Color("f18978"))
+        elif game.index+1>=total:
+            panel.draw_circle(icon,23.0,Pal.DEEP_NAVY)
+            Treat.draw(panel,icon,0.88,Treat.MINT,true)
```

## ribica.gd

```diff
--- ABC/ribica.gd
+++ DE/ribica.gd
@@ -0,0 +1,47 @@
+extends RefCounted
+## All tokens use the same silhouette, including on the timing track.
+const MINT := Color("6BF1DB")
+const TEAL := Color("19595f")
+const DEEP := Color("112034")
+const LIGHT := Color("DAFFF6")
+
+static func draw(c: CanvasItem, p: Vector2, s: float, col: Color, glass: bool = false, dir: float = 1.0) -> void:
+    c.draw_set_transform(p,0.0,Vector2(s*dir,s))
+    var ink := DEEP
+    var tail := PackedVector2Array([Vector2(-6,0),Vector2(-20,-9),Vector2(-17,0),Vector2(-20,9)])
+    var body := PackedVector2Array()
+    for i in 30:
+        var a := TAU*i/30.0
+        body.append(Vector2(3.0 + 14.0*cos(a), 9.5*sin(a)))
+    c.draw_colored_polygon(tail,col)
+    c.draw_colored_polygon(body,col)
+    if glass:
+        c.draw_colored_polygon(PackedVector2Array([Vector2(-6,1),Vector2(3,0),Vector2(-4,7)]), TEAL)
+        c.draw_line(Vector2(-3,-5.5),Vector2(5,-6.4),LIGHT,1.8,true)
+        c.draw_arc(Vector2(15,0),9,-3.94,-2.34,14,Pal.with_alpha(TEAL,0.48),1.4,true)
+    c.draw_circle(Vector2(11,-1.5),2.25,ink,true,-1,true)
+    c.draw_set_transform(Vector2.ZERO)
+
+static func mark(c: CanvasItem, p: Vector2, time: float) -> void:
+    var bob := sin(time*4.5)
+    var center := p - Vector2(0.0,49.0+4.5*bob)
+    c.draw_set_transform(p,0.0,Vector2(1.0,0.45))
+    c.draw_circle(Vector2.ZERO,20.0,Pal.with_alpha(DEEP,0.74))
+    c.draw_arc(Vector2.ZERO,18,0,TAU,36,MINT,4.0,true)
+    c.draw_circle(Vector2.ZERO,7.0,LIGHT)
+    c.draw_set_transform(Vector2.ZERO)
+    for i in 4:
+        c.draw_circle(center,30.0+i*6.0,Pal.with_alpha(MINT,0.055))
+    c.draw_line(center,p,Pal.with_alpha(MINT,0.82),2.2,true)
+    c.draw_circle(center,28.0,DEEP,true,-1,true)
+    c.draw_arc(center,27.0,0,TAU,48,MINT,2.8,true)
+    draw(c,center,1.07,MINT,true)
+    UiDraw.sparkle(c,center+Vector2(23,-21),6.0+2.0*bob,LIGHT)
+    UiDraw.sparkle(c,center+Vector2(-22,17),4.6-1.5*bob,MINT)
+
+static func heart(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
+    var points := PackedVector2Array()
+    for i in range(48):
+        var t := TAU*i/48.0
+        points.append(p+Vector2(16.0*pow(sin(t),3),-13*cos(t)+5*cos(2*t)+2*cos(3*t)+cos(4*t))*s)
+    c.draw_colored_polygon(points,col)
```

## ritam.gd

```diff
--- ABC/ritam.gd
+++ DE/ritam.gd
@@ -2,12 +2,14 @@
 ## Standalone Journey playtest. The shipped Game, tuner and route data stay untouched.
 ## A is the original control, B changes hand-off, C also budgets effort for height.

+const Hills := preload("res://visine.gd")
 const HEIGHTS := [
     [0.0, 0.0, 0.55, 0.55, 0.0, -0.45, 0.0],
     [0.0, 0.0, 0.50, 1.0, 1.0, 0.45, -0.15, -0.15, 0.40],
     [0.0, 0.0, -0.55, -0.55, 0.05, 0.70, 0.70, 0.1, -0.45, 0.1, 0.70],
     [0.0, 0.55, 0.55, -0.10, -0.10, 0.45, 0.45, -0.2, 0.45, -0.15, 0.50, 0.0, 0.0],
     [0.0, 0.0, 0.55, 0.95, 0.95, 0.35, -0.25, -0.25, 0.25, 0.85, 0.85],
+    [0.0, 0.55, 0.65, 0.1, 0.0, 0.65, 0.3, 0.05, 0.65],
 ]
 const SECONDS_PER_RISE := 0.14
 const ACCIDENTAL_TAP := 0.16
@@ -24,11 +26,11 @@

 static func test_level(n: int, mode: int) -> JourneyLevel:
     var original := JourneyCatalog.level("sarajevo_%02d" % n)
-    if mode != 2:
+    if mode < 2:
         return original
     var copy := original.duplicate(true) as JourneyLevel
     for i in copy.route.steps.size():
-        copy.route.steps[i].elevation = HEIGHTS[n - 1][i]
+        copy.route.steps[i].elevation = HEIGHTS[n - 1][i] if mode == 2 else Hills.PLAN[n-1][i]
     return copy

 func begin(n: int, mode: int) -> void:
```

## scripts/gameplay/rooftop.gd

```diff
--- ABC/scripts/gameplay/rooftop.gd
+++ DE/scripts/gameplay/rooftop.gd
@@ -220,6 +220,8 @@
         SarajevoFacade.AVLIJA: _draw_avlija_facade()
         SarajevoFacade.DOKSAT: _draw_doksat_facade()
         _: _draw_facade()
+    if is_grounded() and geometry.elevation > 1.0:
+        _draw_added_storeys()
     if def.city_detail == "paris":
         # Zinc seams and the stone terrace share the original landing plane.
         _draw_paris_zinc()
@@ -1657,3 +1659,25 @@
     if def.style == RooftopDef.Style.FLAT_CHIMNEY:
         return _w(-hw + 0.44, -hd + 0.42, 1.12 + 0.42 + 0.62)
     return Vector2.ZERO
+
+
+## Rows of lit windows on the extra storeys in the high-roof trial.
+func _draw_added_storeys() -> void:
+    var low := wall_depth()-0.16
+    var first := 2.65
+    if def.style == RooftopDef.Style.TOWER:
+        first = 4.08
+    elif def.style == RooftopDef.Style.TOWNHOUSE:
+        first = 3.15
+    elif sarajevo_facade != SarajevoFacade.NONE:
+        first = maxf(2.72,art_depth()+0.17)
+    var rows: Array = []
+    while first + 0.56 < low:
+        rows.append(first)
+        first += 1.04
+    for side in 2:
+        var units := def.width if side == 0 else def.depth
+        for row in rows:
+            _poly(_wall_quad(side, 0, row-0.19, 1, row-0.13), _a(Pal.CHARCOAL,0.27))
+            _poly(_wall_quad(side, 0, row-0.13, 1, row-0.10), _a(Pal.CREAM,0.20))
+        _draw_window_rows(side,units,rows,maxi(2,roundi(units/1.08)),0.59, true,0.48,0.52)
```

## visine.gd

```diff
--- ABC/visine.gd
+++ DE/visine.gd
@@ -0,0 +1,65 @@
+extends RefCounted
+## Vertical motion and player effort for the two high-roof modes.
+## All quantities are expressed in world units and seconds.
+const G := 60.0
+const MAX_HOLD := 1.86
+const PLAN := [
+    [0.0, 0.0, 2.7, 2.7, 0.65, 0.10, 2.55],
+    [0.0, 1.95, 3.8, 3.8, 1.15, 0.25, 2.50, 0.5, 3.15],
+    [1.95, 2.0, 0.0, 0.0, 2.80, 3.60, 1.0, 0.0, 0.0, 2.15, 3.60],
+    [0.0, 2.65, 2.65, 0.15, 0.15, 2.95, 2.95, 0.1, 3.25, 0.3, 3.45, 0.15, 0.15],
+    [0.0, 0.0, 2.85, 3.70, 3.70, 1.45, 0.0, 0.0, 2.60, 3.75, 3.75],
+    [0.0, 3.85, 4.20, 0.45, 0.10, 4.60, 1.40, 0.25, 4.15],
+]
+
+static func tuning_for(t: JumpTuning) -> JumpTuning:
+    # Extend the bar while keeping the original hold/distance curve on flat ground.
+    var out := t.duplicate() as JumpTuning
+    out.max_distance = t.min_distance + (t.max_distance - t.min_distance)*pow(MAX_HOLD / t.max_charge_time, t.charge_exponent)
+    out.max_charge_time = MAX_HOLD
+    return out
+
+static func effort(dh: float) -> float:
+    return 1.0 + dh * (0.088 if dh > 0.0 else 0.042)
+
+static func flight(z0: float, z1: float, distance: float) -> Vector3:
+    # The apex clears the higher roof. Solve ascent and descent separately.
+    var clearance := 1.46 + 0.099*minf(distance,10.0) + 0.12*absf(z1-z0)
+    var peak := maxf(z0,z1) + clearance
+    var up := sqrt(2.0*(peak-z0)/G)
+    var down := sqrt(2.0*(peak-z1)/G)
+    return Vector3(up,up+down,peak)
+
+static func height(z0: float, up: float, t: float) -> float:
+    return z0 + G*t*(up-0.5*t)
+
+## Exit distance from an axis-aligned roof top, along a unit vector.
+static func boundary(g: RooftopGeometry, from: Vector2, dir: Vector2) -> float:
+    var half := g.def.top_rect_local().size * 0.5
+    var local := from-g.center
+    var x := (half.x - signf(dir.x)*local.x)/absf(dir.x) if absf(dir.x)>0.00001 else INF
+    var y := (half.y - signf(dir.y)*local.y)/absf(dir.y) if absf(dir.y)>0.00001 else INF
+    return minf(x,y)
+
+static func solve(a: RooftopGeometry, b: RooftopGeometry, origin: Vector2, d: float) -> Vector4:
+    var path := b.landing_center - origin
+    var dir := path.normalized()
+    var entry := path.length() - boundary(b,b.landing_center,-dir)
+    var exit_dist := boundary(a,origin,dir)
+    var z0 := a.elevation
+    var z1 := b.elevation
+    # A very short tap cannot lift the cat to the top of a tall tower.
+    # Reach full landing height before the original rim-catch band starts.
+    if z1 > z0 and d < entry - 0.35:
+        z1 = lerpf(z0,z1,smoothstep(0.6,entry-0.35,d))
+    var arc := flight(z0,z1,d)
+    var duration := arc.y
+    var rise := z1-z0
+    # At fraction k the ballistic curve gains G*T*T*k*(1-k)/2 above
+    # the straight chord. Ensure clearance at the leading or trailing lip.
+    if d >= entry-0.35 and d <= path.length()+boundary(b,b.landing_center,dir)+0.35:
+        var f := entry/d if rise>0.0 else 1.0-exit_dist/d
+        if f > 0.0 and f < 1.0:
+            duration = maxf(duration,sqrt(2.0*(absf(rise)+0.06)/(G*f)))
+    var up := 0.5*duration+rise/(G*duration)
+    return Vector4(up,duration,height(z0,up,up),z1)
```
