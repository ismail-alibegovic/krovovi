# I → J

[Katalog](../) · [Prije](../I/proba/) · [Poslije](../J/proba/)

## odraz.gd

```diff
--- I/odraz.gd
+++ J/odraz.gd
@@ -0,0 +1,357 @@
+extends "res://trag.gd"
+## The three controls share collision, rewards, route geometry and the
+## uncontrollable second leap. Flight is chosen on press in the first mode.
+enum Style { FLIGHT, RHYTHM, ARC }
+const STYLE_NAMES := ["U letu", "Ritam", "Luk"]
+var style := Style.FLIGHT
+var gliding := false
+var dropping := false
+var waiting := false
+var next_press := false
+var beat := 0.0
+var _heard := ""
+var _air_path := {}
+var _drop_from := 0.0
+var _drop_z := 0.0
+var _drop_v := 0.0
+var _drop_time := 0.0
+var stream := PackedVector2Array()
+var _departure_focus := Vector2.ZERO
+var _departure_zoom := 1.0
+var _push := Vector2.ZERO
+var _push_t := 1.0
+const BRAKE := 0.076
+const GRAVITY := 98.0
+
+func begin(n: int, mode: int) -> void:
+    stream.clear()
+    gliding = false
+    dropping = false
+    waiting = false
+    next_press = false
+    _heard = ""
+    beat = 0.0
+    _push_t = 1.0
+    _air_path = {}
+    super.begin(n,mode)
+
+func live() -> bool:
+    return variant==PROGRESSIVE and style==Style.FLIGHT
+
+func musical() -> bool:
+    return variant==PROGRESSIVE and style==Style.RHYTHM
+
+func full_guide() -> bool:
+    return not live() and not musical() and super.full_guide()
+
+func _can_prepare_next() -> bool:
+    return not can_dash() and super._can_prepare_next()
+
+func _on_pressed() -> void:
+    if not _active or process_mode==PROCESS_MODE_DISABLED or finished_at>0:
+        return
+    if can_save():
+        super._on_pressed()
+        return
+    if state==State.AIRBORNE and can_dash():
+        # This landing already promises a free leap. A second tap here is
+        # never carried to the other side of that leap.
+        return
+    if live():
+        if waiting:
+            waiting = false
+            Audio.start_air()
+        elif state==State.AIRBORNE:
+            next_press = not gliding and not _charge_plan.is_empty() and _can_prepare_next()
+        elif state in [State.IDLE,State.LANDING,State.PERFECT] and not _charge_plan.is_empty():
+            _take_off()
+        return
+    _heard = ""
+    beat = 0.0
+    super._on_pressed()
+
+func _on_released() -> void:
+    if not _active or process_mode==PROCESS_MODE_DISABLED: return
+    if live():
+        next_press = false
+        if gliding and not waiting: _commit_drop()
+        return
+    super._on_released()
+
+func _on_cancelled() -> void:
+    next_press = false
+    if gliding:
+        waiting = true
+        Audio.stop_air()
+    super._on_cancelled()
+
+func set_paused(paused: bool) -> void:
+    if paused:
+        next_press = false
+        if gliding: waiting = true
+    super.set_paused(paused)
+    if waiting: Audio.stop_air()
+
+func _continue_after_landing() -> void:
+    # The scorer processes the third landing before this hook. Launch in
+    # that same simulation step, without a timer, UI event or extra hold.
+    if variant==PROGRESSIVE and ready_to_dash and index+2<=_total_jumps():
+        next_press = false
+        _clear_buffer()
+        _hold = 0.0
+        _launch_jump()
+        return
+    if live() and next_press and input.is_held() and not _charge_plan.is_empty() and not _at_route_end():
+        next_press = false
+        _take_off()
+        return
+    next_press = false
+    super._continue_after_landing()
+
+func _save() -> void:
+    super._save()
+    if variant==LESSON and tutorial==2 and ready_to_dash:
+        _hold = 0.0
+        _launch_jump()
+
+func _launch_jump() -> void:
+    if ready_to_dash and index+2<=_total_jumps():
+        _push = cat.position
+        _push_t = 0.0
+        fx.dust(_push,0.9)
+        Audio.haptic("charge_full")
+    super._launch_jump()
+    if _span==2:
+        # Aim the body along the tangent even if this pair turns a corner.
+        var dir := Iso.project(_roof(index+1).geometry.landing_center-_flight_from,0)
+        if absf(dir.x)>2.0: cat.facing = signf(dir.x)
+        _update_visibility(0.0)
+
+func _update_charge(delta: float) -> void:
+    super._update_charge(delta)
+    if musical() and not _charge_plan.is_empty():
+        var t := charge_timer.held/hold_at(_charge_plan,_charge_plan.d)
+        cat.set_charge(clampf(t,0.0,1.0))
+
+func _process(delta: float) -> void:
+    if waiting: return
+    super._process(delta)
+    if not _active: return
+    _push_t += delta
+    if musical() and (state==State.CHARGING or preparing) and not _charge_plan.is_empty():
+        var p := _charge_plan
+        var t := charge_timer.held
+        var target := hold_at(p,p.d)
+        beat = t/target
+        var phase := pulse()
+        if phase!=_heard and phase!="":
+            if phase=="warm":
+                Audio.play_sfx("ui_click",0.0,-9.0,0.84)
+            else:
+                Audio.play_sfx("ui_confirm",0.0,-4.0,1.48 if phase=="gold" else 1.0)
+                Audio.haptic("charge_full")
+        _heard = phase
+    if state==State.AIRBORNE and _span==2:
+        # The short gold launch has a single continuous takeoff/flight pose.
+        var t := _flight_t/_flight_time
+        var tangent := _travel(minf(1.0,t+0.01))-_travel(maxf(0.0,t-0.01))
+        if absf(Iso.project(tangent).x)>2: cat.facing = signf(Iso.project(tangent).x)
+        cat.wind = sin(PI*t)
+        cat.scale = Vector2(1.0+0.085*cat.wind,1.0-0.035*cat.wind)
+    elif not gliding and not dropping:
+        cat.wind = 0.0
+
+func pulse() -> String:
+    if not musical() or _charge_plan.is_empty(): return ""
+    var current := preview()
+    if current.get("kind","")=="perfect": return "gold"
+    if current.get("kind","")=="fish": return "fish"
+    return "warm" if beat>=0.48 and beat<0.62 else ""
+
+# Held flight rises quickly, brakes over the rooftop, then gradually
+# descends. On release the current position and velocity start a short,
+# gravity-driven dive. Input never teleports the cat to a marked target.
+func air_profile(p: Dictionary) -> Dictionary:
+    var rise: float = p.b.elevation-p.a.elevation
+    var lip := clampf(0.22+0.044*float(p.entry)+0.018*rise,0.315,0.70)
+    var speed := 5.10+0.22*(journey_level.number-1)
+    var crest := minf(lip+0.125,0.50)
+    var high := maxf(p.a.elevation,p.b.elevation)+1.72+minf(p.d*0.065,0.65)
+    var limit: float = lip+(float(p.far)-p.entry+0.70)/speed
+    return {"lip":lip,"speed":speed,"crest":crest,"height":high,"limit":limit}
+
+func air_time_at(p: Dictionary,d: float) -> float:
+    var a := air_profile(p)
+    return a.lip+(d-float(p.entry))/float(a.speed)-BRAKE*0.5
+
+func _take_off() -> void:
+    var p := _charge_plan
+    stream.clear()
+    _clear_buffer()
+    _air_path = air_profile(p)
+    gliding = true
+    dropping = false
+    waiting = false
+    next_press = false
+    started = true
+    launches += 1
+    _span = 1
+    _pull = 0
+    _impact_left = 0.0
+    _foot_reset()
+    _face_next_jump()
+    _flight_from = p.origin
+    _flight_from_elevation = p.a.elevation
+    _flight_to_elevation = p.b.elevation
+    _flight_dir = p.dir
+    _flight_time = _air_path.limit
+    _flight_t = 0.0
+    _flight_fish = p.fish.duplicate()
+    _flying_outcome = "moving"
+    _shot = {"kind":"moving","bonus":false,"magnet":false}
+    _cam_from = camera.focus
+    _cam_zoom = camera.zoom
+    _departure_focus = camera._target_focus
+    _departure_zoom = camera._target_zoom
+    peak_time = _air_path.crest
+    peak_height = _air_path.height
+    state = State.AIRBORNE
+    state_time = 0.0
+    cat.set_state(Cat.State.TAKEOFF)
+    cat.flight_progress = 0.0
+    fx.dust(cat.position,0.38)
+    Audio.play_sfx("takeoff",0.02,-4.0,1.08)
+    Audio.start_air()
+
+func _foot_reset() -> void:
+    cat.rotation = 0.0
+    cat.scale = Vector2.ONE
+    cat.wind = 0.0
+    cat.set_charge(0.0)
+
+func _along(t: float) -> float:
+    var p := _charge_plan
+    var lip: float = _air_path.lip
+    var speed: float = _air_path.speed
+    if t>=lip: return p.entry+(t-lip)*speed
+    # Before commitment a tap can still settle on the same roof, even at
+    # its very lip. The Hermite segment matches both approach velocities.
+    var walk := 6.0
+    if t<=SHORT: return minf(p.exit,walk*t)
+    var x0 := minf(p.exit,walk*SHORT)
+    var duration := lip-SHORT
+    var u := (t-SHORT)/duration
+    var speed0 := walk if x0<float(p.exit) else 0.0
+    return lerpf(x0,p.entry,u*u*(3.0-2.0*u))+duration*u*(1.0-u)*(speed0*(1.0-u)-speed*u)
+
+func _height_at(t: float) -> float:
+    if t<=peak_time:
+        var u := t/peak_time
+        var rise := maxf(0.0,_flight_to_elevation-_flight_from_elevation)
+        var arc := lerpf(u*(2.0-u),u*u*(3.0-2.0*u),0.24+0.41*smoothstep(0.0,4.0,rise))
+        return lerpf(_flight_from_elevation,peak_height,arc)
+    var u := (t-peak_time)/(_flight_time-peak_time)
+    return lerpf(peak_height,_flight_to_elevation+0.38,u*u)
+
+func _commit_drop() -> void:
+    var p := _charge_plan
+    _drop_from = _along(_flight_t)
+    # Integrate the deceleration on the real approach, including the
+    # change in speed at the lip. Extrapolating a single velocity can
+    # overshoot the catch band at lower frame rates.
+    var d := _along(_flight_t+BRAKE*0.5)
+    if _flight_t<=SHORT:
+        d = minf(p.exit,0.49+4.5*_flight_t)
+    _shot = _at_distance(p,d)
+    _flying_outcome = _shot.kind
+    _shot.bonus = p.bonus and _shot.kind=="perfect"
+    _shot.magnet = false
+    if _shot.bonus: _flight_fish.point = _shot.end
+    _span = 0 if _shot.kind=="step" else 1
+    if _span==0: _flight_fish = {}
+    _drop_z = _height_at(_flight_t)
+    var vz := (_height_at(_flight_t+0.001)-_drop_z)*1000.0
+    _drop_v = minf(vz,0.18*maxf(0.0,vz))
+    _landing_ground = _shot.end
+    _flight_dist = _shot.d
+    _flight_to_elevation = _shot.arc.w
+    if _shot.kind=="miss": _flight_to_elevation = minf(_drop_z-0.25,_flight_to_elevation)
+    var fall := maxf(0.0,_drop_z-_flight_to_elevation)
+    _drop_time = maxf(0.08,(_drop_v+sqrt(_drop_v*_drop_v+2*GRAVITY*fall))/GRAVITY)
+    last_launch_hold = _flight_t
+    last_launch_ratio = _flight_t/_flight_time
+    _flight_time = _flight_t+_drop_time
+    gliding = false
+    dropping = true
+    var after := index+_span
+    _charge_plan = plan(after,_landing_ground) if after<_total_jumps() and _shot.kind not in ["miss","grip"] else {}
+    _cam_from = camera.focus
+    _cam_zoom = camera.zoom
+    var pair := [_roof(after).geometry]
+    if after<_total_jumps(): pair.append(_roof(after+1).geometry)
+    _frame_arrival(pair)
+    _cam_goal = camera._target_focus
+    _cam_goal_zoom = camera._target_zoom
+
+func _update_airborne(delta: float) -> void:
+    if not gliding and not dropping:
+        super._update_airborne(delta)
+        return
+    _flight_t = minf(_flight_time,_flight_t+delta)
+    if gliding and _flight_t>=_flight_time: _commit_drop()
+    var d: float
+    var z: float
+    var base := _flight_from_elevation
+    var shade := true
+    var alpha := 0.0
+    if gliding:
+        d = _along(_flight_t)
+        z = _height_at(_flight_t)
+        var p := _charge_plan
+        shade = d<=float(p.exit) or (d>=float(p.entry) and d<=float(p.far))
+        if d>float(p.exit): base = p.b.elevation
+        var f := clampf(_flight_t/peak_time,0.0,1.0)
+        cat.flight_progress = 0.49*f
+        cat.rotation = -cat.facing*0.21*sin(f*PI)
+        if cat.state==Cat.State.TAKEOFF and _flight_t>0.07: cat.set_state(Cat.State.AIRBORNE)
+        cat.wind = f
+        var arrival := smoothstep(0.0,0.29,_flight_t)
+        var drift := smoothstep(0.0,p.d,d)
+        var delta_view := Iso.project(p.b.landing_center,p.b.elevation)-Iso.project(p.origin,p.a.elevation)
+        camera.focus = _cam_from.lerp(_departure_focus,arrival)+delta_view*drift*0.17
+        camera.zoom = lerpf(_cam_zoom,_departure_zoom,arrival)*(1.0+0.035*drift)
+        cat.scale = Vector2(1.0+0.045*sin(PI*f),1.0-0.03*sin(PI*f))
+    else:
+        var t := _flight_t-last_launch_hold
+        var s := clampf(t/_drop_time,0.0,1.0)
+        var brake := minf(1.0,t/BRAKE)
+        d = lerpf(_drop_from,_flight_dist,brake*(2.0-brake))
+        z = _drop_z+_drop_v*t-0.5*GRAVITY*t*t
+        base = _flight_to_elevation
+        shade = _flying_outcome not in ["grip","miss"]
+        cat.flight_progress = 0.51+0.49*s
+        cat.rotation = cat.facing*0.20*sin(s*PI)
+        cat.wind = 1.0-s
+        if cat.state==Cat.State.TAKEOFF: cat.set_state(Cat.State.AIRBORNE)
+        alpha = smoothstep(0.0,1.0,s)
+        var slide := alpha if can_dash() else alpha*clampf(_drop_time*2.25,0.38,0.72)
+        camera.focus = _cam_from.lerp(_cam_goal,slide)
+        camera.zoom = lerpf(_cam_zoom,_cam_goal_zoom,slide)
+    var ground := _flight_from+_flight_dir*d
+    cat.position = Iso.project(ground,z)
+    var behind := cat.position+Vector2(-39*cat.facing,-29)
+    if stream.is_empty() or stream[-1].distance_squared_to(behind)>16:
+        stream.append(behind)
+        if stream.size()>19: stream.remove_at(0)
+    shadow.position = Iso.project(ground,base)
+    shadow.amount = clampf(0.91-0.042*(z-base),0.49,0.92) if shade else 0.0
+    shadow.foot_scale = clampf(1.0-(z-base)*0.044,0.68,1.0)
+    var screen := camera.world_to_view(cat.position)
+    var safe := screen.clamp(Vector2(54,238),camera.view_size-Vector2(54,238))
+    camera.focus += (screen-safe)/camera.zoom
+    if dropping: _update_visibility(alpha)
+    if dropping and _flight_t>=_flight_time:
+        dropping = false
+        _impact_strength = clampf(_drop_time*3.0,0.44,1.0)
+        _foot_reset()
+        _resolve_landing()
```

## proba.gd

```diff
--- I/proba.gd
+++ J/proba.gd
@@ -1,6 +1,6 @@
 extends Control
-## Zlatni let. The route controls the amount of help on each roof.
-const Trial := preload("res://trag.gd")
+## Na krilima. Three input styles, one six-stage journey.
+const Trial := preload("res://odraz.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
@@ -14,6 +14,8 @@
 var panel := Control.new()
 var pause_button: SoftButton
 var lesson_button: SoftButton
+var style_buttons: Array[SoftButton] = []
+var style_callback: JavaScriptObject
 var level_callback: JavaScriptObject
 var browser_window: JavaScriptObject
 var menu_buttons: Array[SoftButton] = []
@@ -81,12 +83,18 @@
         level_buttons.append(_button(str(i+1),_set_level.bind(i+1)))
     menu_buttons = [continue_button,change_button,restart_button,sound]
     menu_buttons.append_array(level_buttons)
+    for i in 3:
+        var b := _button(Trial.STYLE_NAMES[i],_set_style.bind(i))
+        b.font_size = 25
+        style_buttons.append(b)
     resized.connect(_layout)
     if OS.has_feature("web"):
         browser_window = JavaScriptBridge.get_interface("window")
         if browser_window != null and browser_window.krovovi != null:
             level_callback = JavaScriptBridge.create_callback(_web_level)
             browser_window.krovovi.onChoose = level_callback
+            style_callback = JavaScriptBridge.create_callback(_web_style)
+            browser_window.krovovi.onStyle = style_callback
     _choose(Trial.PROGRESSIVE)
     _layout()

@@ -124,6 +132,7 @@
     retry_button.size = Vector2(251,96)
     play_button.position = Vector2(w*0.5-4,h-160)
     play_button.size = Vector2(266,96)
+    _position_styles()
     game.set_view_size(size)
     district.configure(size,level)
     street.configure(size,level)
@@ -139,7 +148,7 @@
     district.follow(game.camera.focus)
     street.follow(game.camera.focus)
     if browser_window != null and browser_window.krovovi != null:
-        browser_window.krovovi.current(level, n==Trial.LESSON)
+        browser_window.krovovi.current(level, n==Trial.LESSON, game.style)
     pickup_t = 9.0
     hud.set_journey(game.journey_level)
     hud.journey.visible = n < Trial.HUNT
@@ -161,10 +170,30 @@
     last_state = -1
     _labels()

+func _position_styles() -> void:
+    for i in 3:
+        var b := style_buttons[i]
+        b.position = Vector2(anchor.x-265+177*i,anchor.y-273 if menu else 183.0)
+        b.size = Vector2(176,80)
+
+func _set_style(i: int) -> void:
+    if i<0 or i>2: return
+    game.style = i as Trial.Style
+    _choose(Trial.PROGRESSIVE)
+
+func _web_style(args: Array) -> void:
+    if args.size()==1: _set_style(int(args[0]))
+
 func _labels() -> void:
     var practice := game.variant==Trial.LESSON
     var ended := game.finished_at > 0 or (practice and game.tutorial==4)
     for b in menu_buttons: b.visible = menu
+    _position_styles()
+    for i in 3:
+        var b := style_buttons[i]
+        b.visible = menu or (not practice and not game.started and not ended)
+        b.kind = SoftButton.Kind.PRIMARY if i==game.style and not practice else SoftButton.Kind.SECONDARY
+        b.queue_redraw()
     for i in 6:
         level_buttons[i].kind = SoftButton.Kind.PRIMARY if i+1==level else SoftButton.Kind.SECONDARY
         level_buttons[i].queue_redraw()
@@ -259,6 +288,9 @@
         return
     match ev.keycode:
         KEY_ESCAPE,KEY_P: _menu()
+        KEY_A: _set_style(0)
+        KEY_S: _set_style(1)
+        KEY_D: _set_style(2)
         KEY_V: _lesson()
         KEY_R: _retry()
         KEY_M: _toggle_sound()
@@ -292,13 +324,12 @@
     _hunt_interface(size.y)
     if menu:
         panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(Pal.DEEP_NAVY,0.66))
-        UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,355),Vector2(588,630)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
-        UiDraw.paw(panel,anchor-Vector2(108,245),17,GOLD)
-        _line("Zlatna šapa",anchor.y-245,26,GOLD,true)
-        _line("Nahrani mače i spoji tri savršena doskoka.",anchor.y-204,22)
-        var status := "Vježba   ·   Puna putanja" if game.variant==Trial.LESSON else "Nivo %d   ·   Putanja %d%%" % [level,roundi(game.guide_fraction()*100)]
-        _line(status,anchor.y-305,34,Pal.CREAM,true)
-        _line("Izaberi nivo za novi pokušaj",anchor.y-157,22,Pal.LAVENDER)
+        UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,435),Vector2(588,710)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
+        var status := "Vježba" if game.variant==Trial.LESSON else "Nivo %d   ·   %s" % [level,Trial.STYLE_NAMES[game.style]]
+        _line(status,anchor.y-385,35,Pal.CREAM,true)
+        _line("Tri savršena skoka pokreću zalet.",anchor.y-335,23,GOLD,true)
+        _line("Izbor načina ili nivoa pokreće novi pokušaj.",anchor.y-298,21,Pal.LAVENDER)
+        _line("Izaberi nivo",anchor.y-157,22,Pal.LAVENDER)
         for n in 6:
             if game.golden_paws.has(n+1):
                 UiDraw.paw(panel,level_buttons[n].position+Vector2(43,84),11,GOLD)
@@ -315,8 +346,8 @@
     var title := "Pokušaj ponovo"
     var note := "Drži malo duže da pređeš razmak."
     if game.variant==Trial.LESSON and game.tutorial==4:
-        title="Sva četiri poteza!"
-        note="Sada probaj donijeti mačetu tri ribice."
+        title="Vježba završena!"
+        note="Tri savršena doskoka pokreću zalet."
     elif game._solved:
         title=game.kitten_name()+" je s tobom!"
         if game.gold_run():
@@ -373,7 +404,7 @@
         Treat.draw(panel,p,1.12,Treat.MINT,true)
     if game.state==Game.State.AIRBORNE and game._shot.get("bonus",false):
         var source := game.target_for(game.index,game._flight_from)
-        var f := smoothstep(0.12,0.9,game._flight_t/game._flight_time)
+        var f := smoothstep(0.12,0.9,(game._flight_t-game.last_launch_hold)/game._drop_time if game.dropping else game._flight_t/game._flight_time)
         var pos := _view(source.point,game._flight_to_elevation)-Vector2(0,48)
         var to := _view(game._landing_ground,game._flight_to_elevation)-Vector2(0,23)
         var icon := pos.lerp(to,f)-Vector2(0,65*sin(PI*f))
@@ -385,8 +416,10 @@
         var start := _view(source.point,game._flight_to_elevation)-Vector2(0,47)
         var end := game.camera.world_to_view(game.cat.position)-Vector2(0,30)
         var loc := start.lerp(end,t)-Vector2(0,40*sin(PI*t))
-        panel.draw_circle(loc,22.0-7*t,Treat.DEEP,true,-1,true)
-        Treat.draw(panel,loc,0.9-t*0.3,Treat.MINT,true)
+        var fade := 1.0-smoothstep(0.66,0.91,t)
+        if fade>0.02:
+            panel.draw_circle(loc,(22.0-7*t)*fade,Treat.DEEP,true,-1,true)
+            Treat.draw(panel,loc,(0.9-t*0.3)*fade,Treat.MINT,true)
     if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
         # Draw the skipped treat travelling up to meet the cat. Credit it only
         # on a safe landing, through the same counter as a regular pickup.
@@ -396,8 +429,8 @@
             var start := game.camera.world_to_view(Iso.project(origin.point,game._roof(game.index+1).geometry.elevation))
             var stop := game.camera.world_to_view(game.cat.position)-Vector2(0,23)
             var icon := (start-Vector2(0,49)).lerp(stop,u)+Vector2(32.0,-46.0)*sin(u*PI)
-            var scale_f := 1.0-0.5*u
-            if icon.y > 220 and icon.y < bottom-25:
+            var scale_f := (1.0-0.5*u)*(1.0-smoothstep(0.66,0.93,u))
+            if icon.y > 220 and icon.y < bottom-25 and scale_f>0.02:
                 panel.draw_circle(icon,25.0*scale_f,Treat.DEEP,true,-1,true)
                 Treat.draw(panel,icon,scale_f,Treat.MINT,true)
     if game.kitten != null and game.kitten.visible:
@@ -528,32 +561,89 @@
         panel.draw_circle(p,r,Pal.with_alpha(WHITE,alpha),true,-1,true)
         previous = p

-func _gold_arc(plan: Dictionary,cat: Vector2,active: bool,flying: bool) -> void:
-    var shot := game.preview()
-    if shot.is_empty(): return
-    var arc: Vector4 = shot.arc
-    var end := _view(shot.end,arc.w)
-    var start := _view(plan.origin,plan.a.elevation)
-    var count := 26
-    var peak := minf(start.y,end.y)
-    var last := Vector2(-500,-500)
-    for j in range(1,count):
-        var t := (j+fmod(clock*3.4,1.0))/count
-        var pt := game.golden_point(plan.i,plan.origin,shot.end,t)
-        var dot := _view(pt,HILLS.height(plan.a.elevation,arc.x,t*arc.y))
-        peak = minf(peak,dot.y)
-        if dot.y<190 or dot.distance_to(last)<9 or dot.distance_to(cat-Vector2(0,27))<46 or dot.distance_to(end)<30: continue
-        var wave := pow(0.5+0.5*cos(TAU*(t-clock*0.84)),6)
-        panel.draw_circle(dot,6.5+4*wave,Pal.with_alpha(GOLD,0.18),true,-1,true)
-        panel.draw_circle(dot,4.0+2*wave,INK,true,-1,true)
-        panel.draw_circle(dot,3.0+2*wave,GOLD.lerp(WHITE,wave),true,-1,true)
-        last = dot
-    _ring(end,40+4*sin(clock*5),18,Pal.with_alpha(GOLD,0.8),3.2)
-    _paw_marker(end,GOLD,true)
-    if not plan.fish.is_empty():
-        Treat.mark(panel,_view(plan.fish.point,plan.b.elevation),clock)
-    if not flying and (game.dashes==0 or game.variant==Trial.LESSON):
-        _label_at(Vector2(size.x*0.5,maxf(303,peak-83)),"Pusti za zalet" if active else "Dodirni za zalet",GOLD,"tap",true)
+func _pulse(cat: Vector2) -> void:
+    var phase := game.pulse()
+    var hot := phase=="gold" or phase=="fish"
+    var col := Treat.MINT if phase=="fish" else GOLD
+    var t := game.beat
+    var strength := clampf(t,0.0,1.0)
+    var radius := 61.0+62.0*(1.0-strength)
+    var strength_alpha := clampf(0.34+t*0.55,0.34,1.0)
+    if t>1.16 and not hot: strength_alpha*=0.33
+    var centre := cat-Vector2(0,22*game.camera.zoom)
+    for i in 10:
+        var a := TAU*i/10.0+clock*1.7
+        var offset := Vector2(cos(a)*radius,sin(a)*radius*0.50)
+        var pt := centre+offset
+        var r := (2.7+sin(clock*9+2*i))*(1.8 if hot else 1.0)
+        panel.draw_circle(pt,3*r,Pal.with_alpha(col,0.10*strength_alpha),true,-1,true)
+        UiDraw.sparkle(panel,pt,r*1.8,Pal.with_alpha(col,strength_alpha))
+    if hot:
+        _ring(cat,55,17,Pal.with_alpha(INK,0.88),8)
+        _ring(cat,55,17,col,4)
+        var badge := centre-Vector2(0,86)
+        panel.draw_circle(badge,26,INK,true,-1,true)
+        panel.draw_circle(badge,22,col,true,-1,true)
+        if phase=="fish": Treat.draw(panel,badge,1.0,INK,true)
+        else: UiDraw.sparkle(panel,badge,17,INK)
+
+func _launch_sparks() -> void:
+    if game._push_t>=0.35: return
+    var t := game._push_t/0.35
+    var origin := game.camera.world_to_view(game._push)
+    for j in 8:
+        var a := TAU*j/8.0
+        var p := origin+Vector2(cos(a)*t*96,sin(a)*t*30-37*sin(PI*t))
+        UiDraw.sparkle(panel,p,8*(1.0-t)+2,Pal.with_alpha(GOLD,1.0-t))
+    _ring(origin,26+78*t,10+24*t,Pal.with_alpha(GOLD,0.9*(1.0-t)),5.0-3*t)
+
+func _intro() -> void:
+    var hint: Array
+    if game.live():
+        hint = ["Drži za let", "Pusti iznad zlatnog kruga."]
+    elif game.musical():
+        hint = ["Prati iskre oko mačke", "Pusti kad bljesne zlatna zvijezda."]
+    elif game.full_guide():
+        hint = ["Prati luk", "Pusti kad šapa postane zlatna."]
+    else:
+        hint = ["Trag se skraćuje", "Procijeni gdje će mačka sletjeti."]
+    UiDraw.round_rect(panel,Rect2(size.x*0.5-255,275,510,100),30,Pal.with_alpha(INK,0.86))
+    _line(hint[0],306,28,GOLD,true)
+    _line(hint[1],345,24,Treat.LIGHT)
+
+func _wind() -> void:
+    var points := game.stream
+    if points.size()<4: return
+    var z := game.camera.zoom
+    var tint := GOLD if game.score.streak>0 else WHITE
+    var fade := 1.0
+    if game.dropping: fade = 1.0-smoothstep(0.0,0.15,game._flight_t-game.last_launch_hold)
+    for i in range(1,points.size()-1):
+        var t := float(i)/(points.size()-1)
+        var a := game.camera.world_to_view(points[i-1])
+        var b := game.camera.world_to_view(points[i])
+        var opacity := fade*t*(0.53 if game.score.streak else 0.34)
+        panel.draw_line(a,b,Pal.with_alpha(tint,opacity),z*(0.7+2.8*t),true)
+        if i<points.size()-3 and i>3:
+            panel.draw_line(a-Vector2(0,9*z),b-Vector2(0,9*z),Pal.with_alpha(WHITE,opacity*0.8),1.6*z,true)
+        if game.score.streak and i%7==2:
+            UiDraw.sparkle(panel,b+Vector2(0,12*z),5+2*t,Pal.with_alpha(GOLD,opacity+0.16))
+
+func _flying_cat(p: Dictionary) -> void:
+    # The shadow marks the cat's current position over a solid surface.
+    # This view never draws the future path or the release classifier.
+    var goal := _view(p.b.landing_center,p.b.elevation)
+    _fixed_goal(goal)
+    if not p.fish.is_empty():
+        var fish := _view(p.fish.point,p.b.elevation)
+        _ring(fish,19,9,INK,6)
+        _ring(fish,19,9,Treat.MINT,3)
+        Treat.draw(panel,fish,0.81,Treat.MINT,true)
+    if game.shadow.amount>0.0:
+        var pt := game.camera.world_to_view(game.shadow.position)
+        _ring(pt,23*game.camera.zoom,10*game.camera.zoom,Pal.with_alpha(WHITE,0.48),2.2)
+    if game.waiting:
+        _label_at(Vector2(size.x*0.5,289),"Drži za nastavak",GOLD,"tap",true)

 func _rescue() -> void:
     var pt := game.camera.world_to_view(game.cat.position)
@@ -577,7 +667,12 @@
     var lesson := game.variant==Trial.LESSON
     var p := game._charge_plan
     var exact := game.full_guide()
-    if flying and not active and not exact:
+    _launch_sparks()
+    if game.gliding or game.dropping: _wind()
+    if game.gliding and not p.is_empty():
+        _flying_cat(p)
+        return
+    if flying and not active and not exact and not game.live() and not game.musical():
         _partial(game.wake(),true)
     if flying and not active:
         if game._flying_outcome=="grip" and not game.paw_used:
@@ -606,14 +701,6 @@
         for j in game.score.streak:
             var spark := cat+Vector2((-50-j*17)*game.cat.facing,-40+6*sin(clock*4+j*2))*game.camera.zoom
             UiDraw.sparkle(panel,spark,7+1.6*sin(clock*6+j),GOLD)
-    if game.can_dash():
-        for i in 11:
-            var a := clock*2.9+TAU*i/11
-            var spot := cat+Vector2(55*cos(a),18*sin(a)-17.0+7*cos(2*a))
-            UiDraw.sparkle(panel,spot,5.0+2*sin(3*a),GOLD)
-        _ring(cat,60,19,Pal.with_alpha(GOLD,0.75),4.0)
-        _gold_arc(p,cat,active,flying)
-        return
     # Partial tracks keep targets static and do not consult the predicted
     # outcome for any visual cue, even when the next jump is buffered.
     var shot := game.preview() if exact else {}
@@ -631,26 +718,18 @@
         Treat.mark(panel,pt,clock)
     if not active:
         if not game.started and not lesson:
-            var tips := [
-                ["Tri savršena skoka za zalet", "Ciljaj zlatni krug. Skupi tri ribice."],
-                ["Prati šapu", "Kad pozlati, pusti za savršen skok."],
-                ["Putanja se skraćuje", "Procijeni gdje će mačka sletjeti."],
-                ["Priđi ivici", "Kratkim dodirom pomjeri se po krovu."],
-                ["Skok s ivice", "S ivice pogodi centar i pokupi ribicu."],
-                ["Još jedan uspon", "Spoji tri savršena doskoka za zalet."],
-            ]
-            var tip: Array = tips[level-1]
-            UiDraw.round_rect(panel,Rect2(size.x*0.5-261,193,522,99),27,Pal.with_alpha(INK,0.84))
-            _line(tip[0],224,27,GOLD,true)
-            _line(tip[1],261,23,Treat.LIGHT)
+            _intro()
         if lesson and game.tutorial==3:
             _label_at(up,"Drži do zlatne šape",GOLD,"paw")
         elif not game.started and level==1:
-            _label_at(up,"Drži za skok",WHITE,"tap")
+            _label_at(up,"Drži pa pusti",WHITE,"tap")
         elif game.last_landing=="STEP":
             var where := Vector2(up.x,minf(up.y,goal.y-144))
             if p.bonus: _label_at(where,"Pogodi centar za ribicu",GOLD,"fish")
             elif level==1: _label_at(where,"Drži za veći skok",WHITE,"paw")
+        return
+    if game.musical():
+        _pulse(cat)
         return
     if not exact:
         _partial(game.sightline())
```

## trag.gd

```diff
--- I/trag.gd
+++ J/trag.gd
@@ -299,7 +299,9 @@
     return "grip" if outside <= CATCH else "miss"

 func _normal(p: Dictionary,sec: float) -> Dictionary:
-    var d := _distance(p,sec)
+    return _at_distance(p,_distance(p,sec))
+
+func _at_distance(p: Dictionary,d: float) -> Dictionary:
     var a: RooftopGeometry = p.a
     var b: RooftopGeometry = p.b
     var end: Vector2 = p.origin+p.dir*d
```
