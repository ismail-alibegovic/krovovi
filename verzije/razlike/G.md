# F → G

[Katalog](../) · [Prije](../F/proba/) · [Poslije](../G/proba/)

## proba.gd

```diff
--- F/proba.gd
+++ G/proba.gd
@@ -1,5 +1,5 @@
 extends Control
-## F uses the scene as the aiming surface. No fixed charge strip.
+## Both views use targets in the world. No fixed charge meter.
 const Trial := preload("res://trag.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
@@ -12,6 +12,9 @@
 var panel := Control.new()
 var pause_button: SoftButton
 var lesson_button: SoftButton
+var f_button: SoftButton
+var g_button: SoftButton
+var mode_time := 0.0
 var menu_buttons: Array[SoftButton] = []
 var level_buttons: Array[SoftButton] = []
 var retry_button: SoftButton
@@ -59,7 +62,9 @@
     pause_button = _button("",_menu)
     pause_button.kind = SoftButton.Kind.ICON
     pause_button.icon_name = "pause"
-    lesson_button = _button("Vježba",_lesson)
+    f_button = _button("F",_mode.bind(true))
+    g_button = _button("G",_mode.bind(false))
+    lesson_button = _button("Igra",_lesson)
     lesson_button.font_size = 22
     retry_button = _button("Ponovi",_retry)
     retry_button.kind = SoftButton.Kind.PRIMARY
@@ -95,6 +100,10 @@
     anchor = size*0.5
     pause_button.position = Vector2(w-112,24)
     pause_button.size = Vector2(82,82)
+    f_button.position=Vector2(w-184,108)
+    g_button.position=Vector2(w-100,108)
+    f_button.size=Vector2(84,80)
+    g_button.size=f_button.size
     lesson_button.position = Vector2(w-168,108)
     lesson_button.size = Vector2(148,69)
     for i in 6:
@@ -120,6 +129,7 @@
     game.set_paused(false)
     hud.reset()
     game.begin(level,n)
+    mode_time=0.0
     pickup_t = 9.0
     hud.set_journey(game.journey_level)
     hud.journey.visible = n < Trial.HUNT
@@ -156,9 +166,23 @@
     play_button.visible = retry_button.visible
     play_button.text = "Pokreni igru" if practice else ("Idući nivo" if game.index==game._total_jumps() else "Vježba")
     pause_button.icon_name = "close" if menu else "pause"
-    lesson_button.visible = not menu and not ended and not game.can_save()
+    lesson_button.visible = practice and not menu and not ended and not game.can_save()
+    f_button.visible = not practice and not menu and not game.can_save()
+    g_button.visible = f_button.visible
+    f_button.kind = SoftButton.Kind.PRIMARY if game.full_guide() else SoftButton.Kind.SECONDARY
+    g_button.kind = SoftButton.Kind.SECONDARY if game.full_guide() else SoftButton.Kind.PRIMARY
+    f_button.queue_redraw()
+    g_button.queue_redraw()
     pause_button.visible = not game.can_save() or menu
     panel.queue_redraw()
+
+func _mode(full: bool) -> void:
+    if game.variant==Trial.LESSON or game.can_save() or menu:
+        return
+    game.use_guide(full)
+    hints = true
+    mode_time = 1.55 if game.finished_at==0 else 0.0
+    _labels()

 func _retry() -> void:
     _choose(game.variant)
@@ -235,7 +259,9 @@
         KEY_UP: game.keyboard_dash()
         KEY_V: _lesson()
         KEY_R: _retry()
-        KEY_G: _toggle_guide()
+        KEY_G: _mode(false)
+        KEY_F: _mode(true)
+        KEY_T: _toggle_guide()
         KEY_M: _toggle_sound()
         KEY_N: _set_level(level%6+1)
         KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _set_level(ev.keycode-KEY_0)
@@ -249,6 +275,7 @@
     if not menu and not lost_focus:
         clock += _delta
         pickup_t += _delta
+        mode_time = maxf(0.0,mode_time-_delta)
     if game.is_running():
         sky.set_pan(game.camera_pan())
     if last_state != game.state:
@@ -264,34 +291,48 @@
     _hunt_interface(size.y)
     if menu:
         panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(Pal.DEEP_NAVY,0.66))
-        UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,275),Vector2(588,550)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
-        _line("Krovovi",anchor.y-216,43,Pal.AMBER,true)
-        _line("Izaberi nivo za novi pokušaj",anchor.y-162,22)
+        UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,355),Vector2(588,630)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
+        UiDraw.paw(panel,anchor-Vector2(108,245),17,GOLD)
+        _line("Zlatna šapa",anchor.y-245,26,GOLD,true)
+        _line("Nahrani mače i spoji tri savršena doskoka.",anchor.y-204,22)
+        _line("Krovovi",anchor.y-305,43,Pal.CREAM,true)
+        _line("Izaberi nivo za novi pokušaj",anchor.y-157,22,Pal.LAVENDER)
+        for n in 6:
+            if game.golden_paws.has(n+1):
+                UiDraw.paw(panel,level_buttons[n].position+Vector2(43,84),11,GOLD)
     elif game.can_save():
         _rescue()
     elif game.finished_at>0 or (game.variant==Trial.LESSON and game.tutorial==4):
         _result()
     else:
         _scene()
+        if mode_time>0 and game.started and game.state in [Game.State.LANDING,Game.State.IDLE,Game.State.PERFECT] and hud._banner_t<=0:
+            _label_at(Vector2(size.x*0.5,226),"F   ·   Puna putanja" if game.full_guide() else "G   ·   Kratki trag",WHITE)

 func _result() -> void:
     var y := size.y-295
     UiDraw.round_rect(panel,Rect2(size.x*0.5-300,y,600,265),38,Pal.with_alpha(Pal.DEEP_NAVY,0.94),Pal.with_alpha(Pal.CREAM,0.28),2)
     var title := "Pokušaj ponovo"
-    var note := "Drži dok se trag ne spusti na krov."
+    var note := "Drži malo duže da pređeš razmak."
     if game.variant==Trial.LESSON and game.tutorial==4:
         title="Sva četiri poteza!"
         note="Sada probaj donijeti mačetu tri ribice."
     elif game._solved:
         title=game.kitten_name()+" je s tobom!"
-        note="Nahranjeno mačića   %d / 6" % game.trophies.size()
+        if game.gold_run():
+            title="Zlatna šapa!"
+            note="Ribice  %d / 4    ·    Najbolji niz  %d    ·    Šape  %d / 6" % [game.pack,game.score.best_streak,game.golden_paws.size()]
+            UiDraw.paw(panel,Vector2(size.x*0.5-170,y+49),21,GOLD)
+            UiDraw.paw(panel,Vector2(size.x*0.5+170,y+49),21,GOLD)
+        else:
+            note="Za zlatnu šapu spoji i 3 savršena doskoka."
     elif game.index==game._total_jumps():
         title="Stigli ste!"
         note="Skupi sve tri ribice u jednom pokušaju." if game.pack==0 else "Nedostaju još dvije ribice."
         if game.pack==2: note="Za mače ti treba još jedna ribica."
     elif game._failure_reason=="too_far":
         title="Predug skok"
-        note="Pusti ranije, kad šapa pozlati."
+        note="Pusti malo ranije na ovom skoku."
     elif game._failure_reason=="missed_edge":
         title="Izmakla se ivica"
         note="Već si iskoristio šapu." if game.paw_used else "Dodirni čim mačka uhvati ivicu."
@@ -456,6 +497,27 @@
         panel.draw_circle(pt,dot+2,Pal.with_alpha(INK,0.55),true,-1,true)
         panel.draw_circle(pt,dot,col,true,-1,true)

+func _fixed_goal(point: Vector2) -> void:
+    # The landing target must stay identical at every strength.
+    _ring(point,30,14,Pal.with_alpha(INK,0.85),8)
+    _ring(point,30,14,GOLD,4)
+    UiDraw.sparkle(panel,point,14,INK)
+    UiDraw.sparkle(panel,point,11,GOLD)
+
+func _partial(dots: PackedVector2Array, trailing: bool=false) -> void:
+    var previous := Vector2(-999,-999)
+    var body := game.camera.world_to_view(game.cat.position)-Vector2(0,37)*game.camera.zoom
+    for i in dots.size():
+        var p := game.camera.world_to_view(dots[i])
+        if p.y<190 or p.distance_to(body)<34.0*game.camera.zoom or p.distance_to(previous)<7:
+            continue
+        var k := (i+1)/float(dots.size())
+        var alpha := k*0.87 if trailing else 1.0-0.86*smoothstep(0.48,1.0,k)
+        var r := lerpf(1.8,4.0,k) if trailing else lerpf(6.4,2.3,k*k)
+        panel.draw_circle(p,r+2.3,Pal.with_alpha(INK,alpha*0.64),true,-1,true)
+        panel.draw_circle(p,r,Pal.with_alpha(WHITE,alpha),true,-1,true)
+        previous = p
+
 func _rescue() -> void:
     var pt := game.camera.world_to_view(game.cat.position)
     var hand := game.camera.world_to_view(game._grip)
@@ -477,6 +539,9 @@
     var active := game.state==Game.State.CHARGING or game.preparing or game.buffered
     var lesson := game.variant==Trial.LESSON
     var p := game._charge_plan
+    var exact := game.full_guide()
+    if flying and not active and hints and not exact:
+        _partial(game.wake(),true)
     if flying and not active:
         if game._flying_outcome=="grip" and not game.paw_used:
             _label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
@@ -508,29 +573,39 @@
         _ring(cat,60,19,Pal.with_alpha(GOLD,0.75),4.0)
     if game.primed and ready:
         var leap := game.preview()
-        _dots(p,leap,GOLD)
-        var peak := _view(leap.end,leap.arc.w)
-        _paw_marker(peak,GOLD,true)
+        if exact:
+            _dots(p,leap,GOLD)
+            var peak := _view(leap.end,leap.arc.w)
+            _paw_marker(peak,GOLD,true)
+        else:
+            var roof := game._roof(p.i+2).geometry
+            _fixed_goal(_view(roof.landing_center,roof.elevation))
         _label_at(Vector2(up.x,minf(up.y,_crest(p,leap)-74)),"Pusti za dva krova!",GOLD,"up",true)
         return
     if lesson and game.tutorial==2:
         _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
         return
-    var shot := game.preview()
-    if shot.is_empty(): return
-    var k: String=shot.kind
+    # G draws the same roof and fish regardless of the landing that would result.
+    # Short-circuit before F reads a prospective outcome or endpoint.
+    var shot := game.preview() if exact else {}
+    var k: String = shot.get("kind","")
     var ideal := k=="perfect"
     var fish := k=="fish"
-    var progress := clampf(float(shot.d)/maxf(0.1,p.d-game.tuning.perfect_radius),0,1) if active else 0.0
-    _target(goal,progress,ideal)
+    if exact:
+        if shot.is_empty(): return
+        var progress := clampf(float(shot.d)/maxf(0.1,p.d-game.tuning.perfect_radius),0,1) if active else 0.0
+        _target(goal,progress,ideal)
+    else:
+        _fixed_goal(goal)
     if not p.fish.is_empty() and not fish and not ideal and not (active and k=="grip"):
         var pt := _view(p.fish.point,p.b.elevation)
         Treat.mark(panel,pt,clock)
     if not active:
         if not game.started and not lesson:
-            UiDraw.round_rect(panel,Rect2(size.x*0.5-244,176,488,94),27,Pal.with_alpha(INK,0.77))
-            _line("Donesi mačetu tri ribice.",205,25,Treat.LIGHT,true)
-            _line("Tri savršena doskoka donose zalet.",244,23,GOLD,true)
+            UiDraw.round_rect(panel,Rect2(size.x*0.5-251,193,502,94),27,Pal.with_alpha(INK,0.78))
+            var mode_text := ("F   ·   Puna putanja" if hints else "F   ·   Samo šapa") if exact else ("G   ·   Kratki trag" if hints else "G   ·   Bez traga")
+            _line(mode_text,222,26,GOLD,true)
+            _line("Donesi mačetu tri ribice.",259,23,Treat.LIGHT,true)
         if ready:
             _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
         elif lesson and game.tutorial==3:
@@ -539,13 +614,18 @@
             _label_at(up,"Drži za skok",WHITE,"tap")
             var msg := goal-Vector2(0,145)
             if absf(msg.y-up.y)<82: msg.y=up.y-94
-            _label_at(msg,"Pusti kad šapa pozlati",GOLD,"paw")
+            _label_at(msg,"Pusti kad šapa pozlati" if exact else "Ciljaj ribicu ili centar" if not p.fish.is_empty() else "Ciljaj sredinu krova",GOLD,"paw")
         elif game.last_landing=="STEP":
             var where := Vector2(up.x,minf(up.y,goal.y-144))
-            if p.bonus: _label_at(where,"Zlatna šapa nosi i ribicu",GOLD,"fish")
+            if p.bonus: _label_at(where,"Pogodi centar za ribicu",GOLD,"fish")
             else: _label_at(where,"Drži za veći skok",WHITE,"paw")
         elif game.score.streak==2 and game.index+3<=game._total_jumps() and not game.ready_to_dash:
             _label_at(up,"Još jedan za zalet",GOLD,"star")
+        return
+    if not exact:
+        if hints: _partial(game.sightline())
+        if game.buffered:
+            _label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
         return
     var col := WHITE
     if ideal: col=GOLD
```

## trag.gd

```diff
--- F/trag.gd
+++ G/trag.gd
@@ -1,5 +1,6 @@
 extends "res://zalet.gd"
-## Trial F. One model drives the live paw, the arc, and the actual contact.
+## F and G share 100% of shot planning, input, collision and scoring.
+## Only presentation and the charging sound/haptic hints use the guide flag.
 const TRAIL := 7
 const LESSON := 8
 const LIFT := 82.0
@@ -17,6 +18,58 @@
 var _sound_cue := ""
 var _dash_pending := false
 var _flying_outcome := ""
+var assisted_aim := false
+var golden_paws := {}
+const SIGHT := 0.56
+
+func full_guide() -> bool:
+    return assisted_aim or variant == LESSON
+
+func use_guide(enabled: bool) -> void:
+    assisted_aim = enabled
+    _sound_cue = ""
+
+func gold_run() -> bool:
+    return variant==TRAIL and _solved and score.best_streak >= 3
+
+func _unlock_kitten() -> void:
+    if variant != LESSON:
+        super._unlock_kitten()
+        if gold_run():
+            golden_paws[journey_level.number]=true
+
+## This is the only pre-release information the G renderer receives.
+## Samples stop partway along the true parabola. No landing classifier,
+## contact point, timing bounds or target-dependent colour goes to the HUD.
+func sightline() -> PackedVector2Array:
+    var dots := PackedVector2Array()
+    if _charge_plan.is_empty() or primed or not (preparing or buffered or state==State.CHARGING):
+        return dots
+    var shot := preview()
+    if shot.is_empty(): return dots
+    var src: Vector2 = _charge_plan.origin
+    var z: float = _charge_plan.a.elevation
+    var curve: Vector4 = shot.arc
+    var points := 13
+    for i in range(1,points+1):
+        var f := SIGHT*i/float(points)
+        var pos := src.lerp(shot.end,f)
+        dots.append(Iso.project(pos,Hills.height(z,curve.x,curve.y*f)))
+    return dots
+
+## A short trace follows the real flight after release to teach the arc.
+func wake() -> PackedVector2Array:
+    var dots := PackedVector2Array()
+    if full_guide() or state!=State.AIRBORNE or _span!=1 or _flight_time<=0.0:
+        return dots
+    var end := _flight_t/_flight_time
+    var start := maxf(0.0,end-0.42)
+    var origin := _flight_from
+    for i in 14:
+        var f := lerpf(start,end,i/14.0)
+        var pos := origin.lerp(_landing_ground,f)
+        dots.append(Iso.project(pos,Hills.height(_flight_from_elevation,peak_time,_flight_time*f)))
+    return dots


 func _ready() -> void:
@@ -40,10 +93,6 @@
     if view.x < 10 or view.y < 10:
         view = Vector2(720,1280)
     camera.configure(view,maxf(210.0,view.y*0.16),maxf(175.0,view.y*0.15))
-
-func _unlock_kitten() -> void:
-    if variant != LESSON:
-        super._unlock_kitten()

 func save_time() -> float:
     return _grip_time
@@ -310,7 +359,7 @@

 func _process(delta: float) -> void:
     super._process(delta)
-    if _active and (preparing or state==State.CHARGING) and not primed:
+    if _active and full_guide() and (preparing or state==State.CHARGING) and not primed:
         var cue: String = preview().get("kind","")
         if cue != _sound_cue and cue in ["perfect","fish"]:
             Audio.play_sfx("ui_click",0.017,-3.5,1.48 if cue=="perfect" else 0.98)
```
