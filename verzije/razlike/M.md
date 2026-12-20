# L → M

[Katalog](../) · [Prije](../L/proba/) · [Poslije](../M/proba/)

## odraz.gd

```diff
--- L/odraz.gd
+++ M/odraz.gd
@@ -2,7 +2,7 @@
 ## The three controls share collision, rewards, route geometry and the
 ## uncontrollable second leap. Flight is chosen on press in the first mode.
 enum Style { FLIGHT, RHYTHM, ARC }
-const STYLE_NAMES := ["U letu", "Ritam", "Luk"]
+const STYLE_NAMES := ["Trk", "Ritam", "Luk"]
 var style := Style.FLIGHT
 var gliding := false
 var dropping := false
```

## proba.gd

```diff
--- L/proba.gd
+++ M/proba.gd
@@ -1,6 +1,6 @@
 extends Control
-## Na šapama. Three input styles, one six-stage journey.
-const Trial := preload("res://odraz.gd")
+## U trku. Three input styles, one six-stage journey.
+const Trial := preload("res://trka.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
@@ -178,6 +178,7 @@

 func _set_style(i: int) -> void:
     if i<0 or i>2: return
+    game.training = false
     game.style = i as Trial.Style
     _choose(Trial.PROGRESSIVE)

@@ -197,7 +198,7 @@
     for i in 6:
         level_buttons[i].kind = SoftButton.Kind.PRIMARY if i+1==level else SoftButton.Kind.SECONDARY
         level_buttons[i].queue_redraw()
-    lesson_button.text = "Igra" if practice else "Vježba"
+    lesson_button.text = "Igra" if practice or game.training else "Vježba"
     change_button.text = "Povratak u igru" if practice else "Vježba skokova"
     restart_button.text = "Ponovi vježbu" if practice else "Ponovi nivo"
     sound.text = "Vrati zvuk" if muted else "Utišaj"
@@ -207,10 +208,13 @@
     play_button.text = "U igru" if practice else (("Prvi nivo" if level==6 else "Idući nivo") if reached else "Vježba")
     retry_button.kind = SoftButton.Kind.SECONDARY if reached or practice else SoftButton.Kind.PRIMARY
     play_button.kind = SoftButton.Kind.PRIMARY if reached or practice else SoftButton.Kind.SECONDARY
+    if game.training:
+        change_button.text = "Povratak u igru"
+        play_button.text = "U igru"
     retry_button.queue_redraw()
     play_button.queue_redraw()
     pause_button.icon_name = "close" if menu else "pause"
-    lesson_button.visible = practice and not menu and not ended and not game.can_save()
+    lesson_button.visible = (practice or game.training) and not menu and not ended and not game.can_save()
     pause_button.visible = not game.can_save() or menu
     panel.queue_redraw()

@@ -222,15 +226,23 @@
     _choose(game.variant)

 func _lesson() -> void:
+    if game.runner():
+        game.training = not game.training
+        _retry()
+        return
     _choose(Trial.PROGRESSIVE if game.variant==Trial.LESSON else Trial.LESSON)

 func _advance() -> void:
+    if game.training:
+        _lesson()
+        return
     if game.variant == Trial.LESSON or game.index < game._total_jumps():
         _lesson()
     else:
         _set_level(level%6+1)

 func _set_level(i: int) -> void:
+    game.training = false
     level=i
     _choose(Trial.PROGRESSIVE)

@@ -311,7 +323,7 @@
         sky.set_pan(game.camera_pan())
         district.follow(game.camera.focus)
         street.follow(game.camera.focus)
-    if last_state != game.state:
+    if last_state != game.state or (game.started and not menu and style_buttons[0].visible):
         _labels()
         last_state = game.state
     panel.queue_redraw()
@@ -344,10 +356,13 @@
     var y := size.y-295
     UiDraw.round_rect(panel,Rect2(size.x*0.5-300,y,600,265),38,Pal.with_alpha(Pal.DEEP_NAVY,0.94),Pal.with_alpha(Pal.CREAM,0.28),2)
     var title := "Pokušaj ponovo"
-    var note := "Drži malo duže da pređeš razmak."
+    var note := "Skoči bliže zlatnoj oznaci." if game.runner() else "Drži malo duže da pređeš razmak."
     if game.variant==Trial.LESSON and game.tutorial==4:
         title="Vježba završena!"
         note="Tri savršena doskoka pokreću zalet."
+    elif game.training and game.index==game._total_jumps():
+        title="Vježba završena!"
+        note="Sada pokušaj u punoj brzini."
     elif game._solved:
         title=game.kitten_name()+" je s tobom!"
         if game.gold_run():
@@ -361,9 +376,12 @@
         title="Na vrhu kule!" if level==6 else "Stigli ste!"
         note="Za mače skupi 3 od 4 ribice." if game.pack==0 else "Nedostaju još dvije ribice."
         if game.pack==2: note="Za mače ti treba još jedna ribica."
+    elif game.runner() and game.slipped:
+        title="Izmakao ti je krov"
+        note="Dodirni ekran dok su šape na zlatu."
     elif game._failure_reason=="too_far":
         title="Predug skok"
-        note="Pusti malo ranije na ovom skoku."
+        note="Skoči malo ranije." if game.runner() else "Pusti malo ranije na ovom skoku."
     elif game._failure_reason=="missed_edge":
         title="Izmakla se ivica"
         note="Već si iskoristio šapu." if game.paw_used else "Dodirni čim mačka uhvati ivicu."
@@ -446,7 +464,7 @@
     panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
     var font_size := 40+roundi(5*hud._score_pop)
     panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
-    if game.variant!=Trial.LESSON:
+    if game.variant!=Trial.LESSON and not game.training:
         panel.draw_string(Typo.ui_semibold(),Vector2(size.x-144,147),"%d / 6" % level,HORIZONTAL_ALIGNMENT_CENTER,144,24,Pal.CREAM)
     var gold := Pal.AMBER if game.ready_to_dash else Pal.LAVENDER
     for j in 3:
@@ -599,7 +617,10 @@

 func _intro() -> void:
     var hint: Array
-    if game.live():
+    if game.runner():
+        hint = ["Dodirni za trk", "Na zlatu dodirni još jednom za skok."]
+        if game.training: hint = ["Vježba · Dodirni za trk", "Mačka te čeka na zlatu."]
+    elif game.live():
         hint = ["Drži za skok", "Pusti kad sjenka uđe u krug."]
     elif game.musical():
         hint = ["Prati iskre oko mačke", "Pusti kad bljesne zlatna zvijezda."]
@@ -668,6 +689,12 @@
     var p := game._charge_plan
     var exact := game.full_guide()
     _launch_sparks()
+    if game.runner():
+        if not flying and game.state in [Game.State.IDLE,Game.State.LANDING,Game.State.PERFECT] and game.index<game._total_jumps():
+            _track()
+        elif flying and game._flying_outcome=="grip" and not game.paw_used:
+            _label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
+        return
     if game.gliding or game.dropping: _wind()
     if game.gliding and not p.is_empty():
         _flying_cat(p)
@@ -765,3 +792,25 @@
             panel.draw_arc(end,12,0,TAU,24,RED,3,true)
     else:
         _paw_marker(end,WHITE,false)
+
+func _track() -> void:
+    var r := game.runway
+    if r.is_empty(): return
+    var start := _view(r.origin,r.a.elevation)
+    var edge := _view(r.origin+r.dir*r.exit,r.a.elevation)
+    var mark := start.lerp(edge,Trial.GOLD_AT)
+    var hot := game.phase>=0.71 and game.phase<=0.91
+    var dir := (edge-start).normalized()
+    var across := Vector2(-signf(dir.x)*16.0,signf(dir.y)*11.0)
+    if absf(dir.y)<0.08: across = Vector2(0,14)
+    for i in 3:
+        var a := start.lerp(edge,0.73+0.08*i)
+        panel.draw_line(a-across,a+across,INK,9,true)
+        panel.draw_line(a-across,a+across,WHITE if hot else GOLD,5,true)
+    if hot:
+        _ring(mark,31,14,WHITE,3)
+        UiDraw.sparkle(panel,mark-Vector2(0,98),11,GOLD)
+    if not r.fish.is_empty(): Treat.mark(panel,_view(r.b.landing_center,r.b.elevation),clock)
+    if not game.started: _intro()
+    elif game.training or (level==1 and game.index==0):
+        _label_at(mark-Vector2(0,144),"Skoči!" if hot else "Na zlatu",GOLD,"tap",true)
```

## scripts/gameplay/cat.gd

```diff
--- L/scripts/gameplay/cat.gd
+++ M/scripts/gameplay/cat.gd
@@ -45,6 +45,9 @@
 const SPRITE_HEIGHT := 84.0
 var _art: Dictionary = {}
 var flight_progress := 0.0
+var runner := false
+var striding := false
+var stride := 0.0
 # The player can direct a short sequence without changing state timers
 # for kittens, costumes, rewards, or input.
 var jump_pose := ""
@@ -364,20 +367,29 @@
 # Drawing
 # ---------------------------------------------------------------------------
 func _draw() -> void:
-    if has_painted_art():
+    if has_painted_art() and not runner:
         _draw_sprite()
         return
     var lift := _hop_offset()
+    if runner:
+        lift = 3.5*absf(sin(stride)) if striding else 0.0
     var shake := Vector2.ZERO
     if state == State.CHARGING or state == State.FULL:
         var fr := clampf((_charge - 0.7) / 0.3, 0.0, 1.0)
         shake = Vector2(sin(_t * 64.0), cos(_t * 57.0) * 0.55) * fr * 1.5
     # Everything below is drawn facing right in local units; the transform flips
     # for left-facing jumps. Rotation / world position live on the node.
-    draw_set_transform(Vector2(shake.x * facing, -lift + shake.y), 0.0, Vector2(facing * ART_SCALE, ART_SCALE))
+    draw_set_transform(Vector2(shake.x * facing, -lift + shake.y), 0.0, Vector2(facing * ART_SCALE, ART_SCALE)*(1.24 if runner else 1.0))

     var c := clampf(crouch + impact * 0.72, 0.0, 1.0)
     var st := clampf(stretch, 0.0, 1.0)
+    if runner:
+        st = 0.0
+        if striding: c = 0.2 + 0.08*cos(stride*2.0)
+        elif state in [State.AIRBORNE,State.TAKEOFF]:
+            st = 0.86+0.14*sin(PI*flight_progress)
+            c = 0.05
+
     var air := clampf(st, 0.0, 1.0)
     var loaf_amt := clampf(loaf, 0.0, 1.0)

@@ -401,7 +413,7 @@
     _draw_ribbon(head)

     # --- Tail ----------------------------------------------------------------
-    _draw_tail(hip, sho, c, air)
+    _draw_tail(hip, sho, c, 0.68 if striding else air)

     # --- Legs ----------------------------------------------------------------
     var wave := sin(_t * 17.0)
@@ -412,6 +424,13 @@
     var back_air := hip + Vector2(-19.0 - 2.0 * sin(_t * 8.0), 15.5 - 2.0 * cos(_t * 8.0))
     var front_paw := front_ground.lerp(front_air, air)
     var back_paw := back_ground.lerp(back_air, air)
+    if runner and state in [State.AIRBORNE,State.TAKEOFF]:
+        var reach := smoothstep(0.45,0.94,flight_progress)
+        front_paw = sho+Vector2(28.0-15.0*reach,6.0+26.0*reach)
+        back_paw = hip+Vector2(-27.0+20.0*reach,12.0+9.0*reach)
+    if striding:
+        front_paw += Vector2(14.0*cos(stride),-13.0*maxf(0.0,sin(stride))+lift)
+        back_paw += Vector2(-13.0*cos(stride),-14.0*maxf(0.0,-sin(stride))+lift)
     # Raised, waving front paws for balance / panic / celebration.
     if paw_up > 0.001:
         var raised := sho + Vector2(17.0 + 5.0 * wave, -1.0 + 9.0 * wave2)
@@ -526,6 +545,11 @@


 func _draw_leg(top: Vector2, paw: Vector2, control: Vector2, width: float, col: Color) -> void:
+    if runner:
+        if striding and width<6.9:
+            var phi := stride+2.45 if top.x>0.0 else stride+2.45+PI
+            paw = Vector2(top.x+13.0*cos(phi),-12.0*maxf(0.0,sin(phi))+3.5*absf(sin(stride))-2.0)
+        control = top.lerp(paw,0.5)+Vector2(-5.0 if top.x>0 else 7.0,-3.0)
     var pts := PackedVector2Array()
     var steps := 8
     for i in steps + 1:
```

## trka.gd

```diff
--- L/trka.gd
+++ M/trka.gd
@@ -0,0 +1,121 @@
+extends "res://odraz.gd"
+## A run begins on a tap and continues across landings. Each stride uses the
+## actual remaining roof length. Only a fresh press commits the jump.
+var use_runner := true
+var training := false
+var phase := 0.0
+var duration := 1.0
+var runway := {}
+var slipped := false
+var _cue := false
+const GOLD_AT := 0.81
+const DEADLINE := 1.055
+
+func runner() -> bool:
+    return use_runner and style==Style.FLIGHT and variant==PROGRESSIVE
+
+func live() -> bool:
+    return not use_runner and super.live()
+
+func full_guide() -> bool:
+    return not runner() and super.full_guide()
+
+func begin(n:int,mode:int) -> void:
+    super.begin(n,mode)
+    slipped = false
+    cat.runner = runner()
+    cat.striding = false
+    if runner(): _approach()
+    else: training = false
+
+func _approach() -> void:
+    runway = plan(index,current_ground)
+    _charge_plan = runway
+    phase = 0.0
+    _cue = false
+    duration = clampf(0.66+0.128*float(runway.exit)-0.055*(journey_level.number-1),0.54,1.24)
+    if index==0: duration += 0.24
+    if training: duration *= 1.32
+    _face_next_jump()
+
+func _continue_after_landing() -> void:
+    super._continue_after_landing()
+    if runner() and state!=State.AIRBORNE and not _at_route_end():
+        _approach()
+
+func _on_pressed() -> void:
+    if not runner() or can_save():
+        super._on_pressed()
+        return
+    if not _active or process_mode==PROCESS_MODE_DISABLED or finished_at>0 or _at_route_end(): return
+    if not started:
+        started = true
+        return
+    if state not in [State.IDLE,State.LANDING,State.PERFECT] or phase<0.065: return
+    _charge_plan = plan(index,current_ground)
+    _charge_plan.bonus = not _charge_plan.fish.is_empty()
+    cat.striding = false
+    _hold = 0.0
+    _launch_jump()
+
+func _on_released() -> void:
+    if not runner(): super._on_released()
+
+func _normal(p:Dictionary,sec:float) -> Dictionary:
+    if not runner(): return super._normal(p,sec)
+    var d := float(p.d)
+    var lip := float(p.entry)
+    # At the amber tiles the centre is in reach. An earlier launch can
+    # still touch the near side or snag the ledge with the front paws.
+    var radius := tuning.perfect_radius
+    if phase<0.37:
+        d = maxf(float(p.exit)+0.12,lip-0.22-(0.37-phase)*6.0)
+    elif phase<0.49:
+        d = lerpf(lip-0.22,lip+0.31,(phase-0.37)/0.12)
+    elif phase<0.71:
+        d = lerpf(lip+0.31,d-radius,(phase-0.49)/0.22)
+    else:
+        d += (phase-GOLD_AT)*radius/0.1
+    return _at_distance(p,d)
+
+func _process(delta:float) -> void:
+    super._process(delta)
+    if not runner() or not _active or not started or finished_at>0 or _at_route_end(): return
+    if state not in [State.LANDING,State.PERFECT,State.IDLE] or _pull>0: return
+    if state!=State.IDLE and state_time<0.095: return
+    phase += delta/duration
+    if training: phase = minf(phase,GOLD_AT)
+    if phase>=0.71 and not _cue:
+        _cue = true
+        Audio.play_sfx("ui_click",0.0,-7.0,1.3)
+        Audio.haptic("charge_full")
+    if phase>DEADLINE:
+        slipped = true
+        cat.striding = false
+        _flight_to_elevation = runway.a.elevation
+        _start_fall(current_ground+runway.dir*0.3,runway.dir,runway.dir)
+        return
+    current_ground = runway.origin+runway.dir*float(runway.exit)*minf(phase,1.0)
+    cat.position = Iso.project(current_ground,runway.a.elevation)
+    shadow.position = cat.position
+    shadow.amount = 0.88
+    shadow.foot_scale = 1.0
+    cat.striding = phase<1.0 and not (training and phase>=GOLD_AT)
+    cat.stride = phase*TAU*maxf(2.0,roundf(duration*3.45))
+    cat.set_state(Cat.State.IDLE)
+    cat.rotation = 0.0
+    cat.scale = Vector2.ONE
+    if not cat.striding: cat.set_state(Cat.State.CHARGING)
+
+func _unlock_kitten() -> void:
+    if not training: super._unlock_kitten()
+
+func target_for(i:int,origin:Vector2) -> Dictionary:
+    var fish := super.target_for(i,origin)
+    if runner() and not fish.is_empty():
+        var center := _roof(i+1).geometry.landing_center
+        fish.point = center
+        fish.offset = 0.0
+        fish.dist = origin.distance_to(center)
+        fish.radius = tuning.perfect_radius
+    return fish
```
