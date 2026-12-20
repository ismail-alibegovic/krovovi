# G → H

[Katalog](../) · [Prije](../G/proba/) · [Poslije](../H/proba/)

## proba.gd

```diff
--- G/proba.gd
+++ H/proba.gd
@@ -1,5 +1,5 @@
 extends Control
-## Both views use targets in the world. No fixed charge meter.
+## Krov po krov. The route controls the amount of help on each roof.
 const Trial := preload("res://trag.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
@@ -12,15 +12,14 @@
 var panel := Control.new()
 var pause_button: SoftButton
 var lesson_button: SoftButton
-var f_button: SoftButton
-var g_button: SoftButton
-var mode_time := 0.0
+var level_callback: JavaScriptObject
+var browser_window: JavaScriptObject
 var menu_buttons: Array[SoftButton] = []
 var level_buttons: Array[SoftButton] = []
 var retry_button: SoftButton
 var continue_button: SoftButton
 var change_button: SoftButton
-var guide_button: SoftButton
+var restart_button: SoftButton
 var sound: SoftButton
 var play_button: SoftButton
 var menu := false
@@ -29,8 +28,7 @@
 var clock := 0.0
 var pickup_t := 9.0
 var pickup_from := Vector2.ZERO
-var level := 6
-var hints := true
+var level := 1
 var muted := false
 var user_gesture := false
 var last_state := -1
@@ -62,8 +60,6 @@
     pause_button = _button("",_menu)
     pause_button.kind = SoftButton.Kind.ICON
     pause_button.icon_name = "pause"
-    f_button = _button("F",_mode.bind(true))
-    g_button = _button("G",_mode.bind(false))
     lesson_button = _button("Igra",_lesson)
     lesson_button.font_size = 22
     retry_button = _button("Ponovi",_retry)
@@ -72,15 +68,20 @@
     continue_button = _button("Nastavi",_menu)
     continue_button.kind = SoftButton.Kind.PRIMARY
     change_button = _button("",_lesson)
-    guide_button = _button("",_toggle_guide)
+    restart_button = _button("Ponovi nivo",_retry)
     sound = _button("",_toggle_sound)
     sound.sound = ""
     for i in 6:
         level_buttons.append(_button(str(i+1),_set_level.bind(i+1)))
-    menu_buttons = [continue_button,change_button,guide_button,sound]
+    menu_buttons = [continue_button,change_button,restart_button,sound]
     menu_buttons.append_array(level_buttons)
     resized.connect(_layout)
-    _choose(Trial.TRAIL)
+    if OS.has_feature("web"):
+        browser_window = JavaScriptBridge.get_interface("window")
+        if browser_window != null and browser_window.krovovi != null:
+            level_callback = JavaScriptBridge.create_callback(_web_level)
+            browser_window.krovovi.onChoose = level_callback
+    _choose(Trial.PROGRESSIVE)
     _layout()

 func _button(title: String, fn: Callable) -> SoftButton:
@@ -100,19 +101,15 @@
     anchor = size*0.5
     pause_button.position = Vector2(w-112,24)
     pause_button.size = Vector2(82,82)
-    f_button.position=Vector2(w-184,108)
-    g_button.position=Vector2(w-100,108)
-    f_button.size=Vector2(84,80)
-    g_button.size=f_button.size
     lesson_button.position = Vector2(w-168,108)
     lesson_button.size = Vector2(148,69)
     for i in 6:
         level_buttons[i].position = anchor+Vector2(-258+86*i,-132)
         level_buttons[i].size = Vector2(86,81)
-    guide_button.position = anchor+Vector2(-258,-32)
+    restart_button.position = anchor+Vector2(-258,-32)
     sound.position = anchor+Vector2(0,-32)
-    guide_button.size = Vector2(258,85)
-    sound.size = guide_button.size
+    restart_button.size = Vector2(258,85)
+    sound.size = restart_button.size
     change_button.position = anchor+Vector2(-258,60)
     change_button.size = Vector2(516,88)
     continue_button.position = anchor+Vector2(-258,154)
@@ -129,7 +126,8 @@
     game.set_paused(false)
     hud.reset()
     game.begin(level,n)
-    mode_time=0.0
+    if browser_window != null and browser_window.krovovi != null:
+        browser_window.krovovi.current(level, n==Trial.LESSON)
     pickup_t = 9.0
     hud.set_journey(game.journey_level)
     hud.journey.visible = n < Trial.HUNT
@@ -160,35 +158,30 @@
         level_buttons[i].queue_redraw()
     lesson_button.text = "Igra" if practice else "Vježba"
     change_button.text = "Povratak u igru" if practice else "Vježba skokova"
-    guide_button.text = "Sakrij putanju" if hints else "Vrati putanju"
+    restart_button.text = "Ponovi vježbu" if practice else "Ponovi nivo"
     sound.text = "Vrati zvuk" if muted else "Utišaj"
     retry_button.visible = ended and not menu
     play_button.visible = retry_button.visible
-    play_button.text = "Pokreni igru" if practice else ("Idući nivo" if game.index==game._total_jumps() else "Vježba")
+    var reached := game.index == game._total_jumps() and not practice
+    play_button.text = "U igru" if practice else (("Prvi nivo" if level==6 else "Idući nivo") if reached else "Vježba")
+    retry_button.kind = SoftButton.Kind.SECONDARY if reached or practice else SoftButton.Kind.PRIMARY
+    play_button.kind = SoftButton.Kind.PRIMARY if reached or practice else SoftButton.Kind.SECONDARY
+    retry_button.queue_redraw()
+    play_button.queue_redraw()
     pause_button.icon_name = "close" if menu else "pause"
     lesson_button.visible = practice and not menu and not ended and not game.can_save()
-    f_button.visible = not practice and not menu and not game.can_save()
-    g_button.visible = f_button.visible
-    f_button.kind = SoftButton.Kind.PRIMARY if game.full_guide() else SoftButton.Kind.SECONDARY
-    g_button.kind = SoftButton.Kind.SECONDARY if game.full_guide() else SoftButton.Kind.PRIMARY
-    f_button.queue_redraw()
-    g_button.queue_redraw()
     pause_button.visible = not game.can_save() or menu
     panel.queue_redraw()

-func _mode(full: bool) -> void:
-    if game.variant==Trial.LESSON or game.can_save() or menu:
-        return
-    game.use_guide(full)
-    hints = true
-    mode_time = 1.55 if game.finished_at==0 else 0.0
-    _labels()
+func _web_level(args: Array) -> void:
+    if args.size()==1 and int(args[0]) in range(1,7):
+        _set_level(int(args[0]))

 func _retry() -> void:
     _choose(game.variant)

 func _lesson() -> void:
-    _choose(Trial.TRAIL if game.variant==Trial.LESSON else Trial.LESSON)
+    _choose(Trial.PROGRESSIVE if game.variant==Trial.LESSON else Trial.LESSON)

 func _advance() -> void:
     if game.variant == Trial.LESSON or game.index < game._total_jumps():
@@ -198,7 +191,7 @@

 func _set_level(i: int) -> void:
     level=i
-    _retry()
+    _choose(Trial.PROGRESSIVE)

 func _menu() -> void:
     menu=not menu
@@ -208,10 +201,6 @@
 func _toggle_sound() -> void:
     muted=not muted
     AudioServer.set_bus_mute(0,muted)
-    _labels()
-
-func _toggle_guide() -> void:
-    hints = not hints
     _labels()

 func _caught(_count: int, point: Vector2) -> void:
@@ -259,14 +248,12 @@
         KEY_UP: game.keyboard_dash()
         KEY_V: _lesson()
         KEY_R: _retry()
-        KEY_G: _mode(false)
-        KEY_F: _mode(true)
-        KEY_T: _toggle_guide()
         KEY_M: _toggle_sound()
         KEY_N: _set_level(level%6+1)
         KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _set_level(ev.keycode-KEY_0)
         KEY_ENTER:
             if menu: _menu()
+            elif play_button.visible and play_button.kind==SoftButton.Kind.PRIMARY: _advance()
             elif retry_button.visible: _retry()
         _: return
     get_viewport().set_input_as_handled()
@@ -275,7 +262,6 @@
     if not menu and not lost_focus:
         clock += _delta
         pickup_t += _delta
-        mode_time = maxf(0.0,mode_time-_delta)
     if game.is_running():
         sky.set_pan(game.camera_pan())
     if last_state != game.state:
@@ -295,7 +281,8 @@
         UiDraw.paw(panel,anchor-Vector2(108,245),17,GOLD)
         _line("Zlatna šapa",anchor.y-245,26,GOLD,true)
         _line("Nahrani mače i spoji tri savršena doskoka.",anchor.y-204,22)
-        _line("Krovovi",anchor.y-305,43,Pal.CREAM,true)
+        var status := "Vježba   ·   Puna putanja" if game.variant==Trial.LESSON else "Nivo %d   ·   Putanja %d%%" % [level,roundi(game.guide_fraction()*100)]
+        _line(status,anchor.y-305,34,Pal.CREAM,true)
         _line("Izaberi nivo za novi pokušaj",anchor.y-157,22,Pal.LAVENDER)
         for n in 6:
             if game.golden_paws.has(n+1):
@@ -306,8 +293,6 @@
         _result()
     else:
         _scene()
-        if mode_time>0 and game.started and game.state in [Game.State.LANDING,Game.State.IDLE,Game.State.PERFECT] and hud._banner_t<=0:
-            _label_at(Vector2(size.x*0.5,226),"F   ·   Puna putanja" if game.full_guide() else "G   ·   Kratki trag",WHITE)

 func _result() -> void:
     var y := size.y-295
@@ -327,8 +312,8 @@
         else:
             note="Za zlatnu šapu spoji i 3 savršena doskoka."
     elif game.index==game._total_jumps():
-        title="Stigli ste!"
-        note="Skupi sve tri ribice u jednom pokušaju." if game.pack==0 else "Nedostaju još dvije ribice."
+        title="Na vrhu kule!" if level==6 else "Stigli ste!"
+        note="Za mače skupi 3 od 4 ribice." if game.pack==0 else "Nedostaju još dvije ribice."
         if game.pack==2: note="Za mače ti treba još jedna ribica."
     elif game._failure_reason=="too_far":
         title="Predug skok"
@@ -405,6 +390,8 @@
     panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
     var font_size := 40+roundi(5*hud._score_pop)
     panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
+    if game.variant!=Trial.LESSON:
+        panel.draw_string(Typo.ui_semibold(),Vector2(size.x-144,147),"%d / 6" % level,HORIZONTAL_ALIGNMENT_CENTER,144,24,Pal.CREAM)
     var gold := Pal.AMBER if game.ready_to_dash else Pal.LAVENDER
     for j in 3:
         UiDraw.diamond(panel,Vector2(65+j*30,113),9,Pal.AMBER if game.ready_to_dash or game.score.streak>j else Pal.with_alpha(gold,0.44))
@@ -512,7 +499,7 @@
         if p.y<190 or p.distance_to(body)<34.0*game.camera.zoom or p.distance_to(previous)<7:
             continue
         var k := (i+1)/float(dots.size())
-        var alpha := k*0.87 if trailing else 1.0-0.86*smoothstep(0.48,1.0,k)
+        var alpha := k*0.87 if trailing else 1.0-0.70*smoothstep(0.65,1.0,k)
         var r := lerpf(1.8,4.0,k) if trailing else lerpf(6.4,2.3,k*k)
         panel.draw_circle(p,r+2.3,Pal.with_alpha(INK,alpha*0.64),true,-1,true)
         panel.draw_circle(p,r,Pal.with_alpha(WHITE,alpha),true,-1,true)
@@ -540,7 +527,7 @@
     var lesson := game.variant==Trial.LESSON
     var p := game._charge_plan
     var exact := game.full_guide()
-    if flying and not active and hints and not exact:
+    if flying and not active and not exact:
         _partial(game.wake(),true)
     if flying and not active:
         if game._flying_outcome=="grip" and not game.paw_used:
@@ -585,8 +572,8 @@
     if lesson and game.tutorial==2:
         _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
         return
-    # G draws the same roof and fish regardless of the landing that would result.
-    # Short-circuit before F reads a prospective outcome or endpoint.
+    # Partial tracks keep targets static and do not consult the predicted
+    # outcome for any visual cue, even when the next jump is buffered.
     var shot := game.preview() if exact else {}
     var k: String = shot.get("kind","")
     var ideal := k=="perfect"
@@ -602,28 +589,33 @@
         Treat.mark(panel,pt,clock)
     if not active:
         if not game.started and not lesson:
-            UiDraw.round_rect(panel,Rect2(size.x*0.5-251,193,502,94),27,Pal.with_alpha(INK,0.78))
-            var mode_text := ("F   ·   Puna putanja" if hints else "F   ·   Samo šapa") if exact else ("G   ·   Kratki trag" if hints else "G   ·   Bez traga")
-            _line(mode_text,222,26,GOLD,true)
-            _line("Donesi mačetu tri ribice.",259,23,Treat.LIGHT,true)
+            var tips := [
+                ["Tri ribice za mače", "Ciljaj ribicu ili zlatni krug."],
+                ["Prati šapu", "Kad pozlati, pusti za savršen skok."],
+                ["Putanja se skraćuje", "Procijeni gdje će mačka sletjeti."],
+                ["Priđi ivici", "Kratkim dodirom pomjeri se po krovu."],
+                ["Skok s ivice", "S ivice pogodi centar i pokupi ribicu."],
+                ["Još jedan uspon", "Spoji tri savršena doskoka za zalet."],
+            ]
+            var tip: Array = tips[level-1]
+            UiDraw.round_rect(panel,Rect2(size.x*0.5-261,193,522,99),27,Pal.with_alpha(INK,0.84))
+            _line(tip[0],224,27,GOLD,true)
+            _line(tip[1],261,23,Treat.LIGHT)
         if ready:
             _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
         elif lesson and game.tutorial==3:
             _label_at(up,"Drži do zlatne šape",GOLD,"paw")
-        elif not game.started:
+        elif not game.started and level==1:
             _label_at(up,"Drži za skok",WHITE,"tap")
-            var msg := goal-Vector2(0,145)
-            if absf(msg.y-up.y)<82: msg.y=up.y-94
-            _label_at(msg,"Pusti kad šapa pozlati" if exact else "Ciljaj ribicu ili centar" if not p.fish.is_empty() else "Ciljaj sredinu krova",GOLD,"paw")
         elif game.last_landing=="STEP":
             var where := Vector2(up.x,minf(up.y,goal.y-144))
             if p.bonus: _label_at(where,"Pogodi centar za ribicu",GOLD,"fish")
-            else: _label_at(where,"Drži za veći skok",WHITE,"paw")
+            elif level==1: _label_at(where,"Drži za veći skok",WHITE,"paw")
         elif game.score.streak==2 and game.index+3<=game._total_jumps() and not game.ready_to_dash:
             _label_at(up,"Još jedan za zalet",GOLD,"star")
         return
     if not exact:
-        if hints: _partial(game.sightline())
+        _partial(game.sightline())
         if game.buffered:
             _label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
         return
@@ -632,12 +624,13 @@
     elif fish or k=="grip" and not game.paw_used: col=Treat.MINT
     elif k=="miss" or k=="grip": col=RED
     var end := _view(shot.end,shot.arc.w)
-    if hints: _dots(p,shot,col)
+    _dots(p,shot,col)
     if game.buffered:
         _label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
         return
     if ideal or fish:
         _paw_marker(end,col,true)
+        if not game.release_words(): return
         var cue := "Pusti!" if ideal else "Pusti za ribicu!"
         if ideal and p.bonus: cue="Pusti za oboje!"
         var msg := Vector2(goal.x,minf(goal.y-130,_crest(p,shot)-63))
@@ -646,10 +639,10 @@
         _ring(end,17,7,WHITE,3)
     elif k=="grip":
         _paw_marker(end,col,false)
-        if not game.paw_used:
+        if not game.paw_used and game.release_words():
             _label_at(goal-Vector2(0,142),"Ivica",col,"paw")
     elif k=="miss":
-        if shot.d>p.d:
+        if shot.d>p.d and game.release_words():
             _label_at(goal-Vector2(0,133),"Predaleko",RED)
         elif shot.d>float(p.exit)+0.12:
             panel.draw_arc(end,12,0,TAU,24,RED,3,true)
```

## trag.gd

```diff
--- G/trag.gd
+++ H/trag.gd
@@ -1,8 +1,11 @@
 extends "res://zalet.gd"
-## F and G share 100% of shot planning, input, collision and scoring.
+## The F/G comparison and the six-stage game share all jump and reward logic.
 ## Only presentation and the charging sound/haptic hints use the guide flag.
 const TRAIL := 7
 const LESSON := 8
+const PROGRESSIVE := 9
+# Percentage of flight time shown. This table is also read by the web packer.
+const GUIDE_PERCENT := [100, 100, 89, 78, 67, 56]
 const LIFT := 82.0
 const SHORT := 0.17
 const MAX_TIME := 2.44
@@ -22,15 +25,23 @@
 var golden_paws := {}
 const SIGHT := 0.56

+func guide_fraction() -> float:
+    if variant == PROGRESSIVE and journey_level != null:
+        return GUIDE_PERCENT[journey_level.number-1] / 100.0
+    return 1.0 if assisted_aim or variant == LESSON else SIGHT
+
 func full_guide() -> bool:
-    return assisted_aim or variant == LESSON
+    return guide_fraction() >= 1.0
+
+func release_words() -> bool:
+    return variant == LESSON or (variant == PROGRESSIVE and journey_level.number == 1)

 func use_guide(enabled: bool) -> void:
     assisted_aim = enabled
     _sound_cue = ""

 func gold_run() -> bool:
-    return variant==TRAIL and _solved and score.best_streak >= 3
+    return variant in [TRAIL, PROGRESSIVE] and _solved and score.best_streak >= 3

 func _unlock_kitten() -> void:
     if variant != LESSON:
@@ -38,7 +49,7 @@
         if gold_run():
             golden_paws[journey_level.number]=true

-## This is the only pre-release information the G renderer receives.
+## The partial guide only receives a sequence of points.
 ## Samples stop partway along the true parabola. No landing classifier,
 ## contact point, timing bounds or target-dependent colour goes to the HUD.
 func sightline() -> PackedVector2Array:
@@ -50,9 +61,10 @@
     var src: Vector2 = _charge_plan.origin
     var z: float = _charge_plan.a.elevation
     var curve: Vector4 = shot.arc
-    var points := 13
+    var fraction := guide_fraction()
+    var points := roundi(13.0 * fraction / SIGHT)
     for i in range(1,points+1):
-        var f := SIGHT*i/float(points)
+        var f := fraction*i/float(points)
         var pos := src.lerp(shot.end,f)
         dots.append(Iso.project(pos,Hills.height(z,curve.x,curve.y*f)))
     return dots
```
