# E-plus → F

[Katalog](../) · [Prije](../E-plus/proba/) · [Poslije](../F/proba/)

## mahala.gd

```diff
--- E-plus/mahala.gd
+++ F/mahala.gd
@@ -192,8 +192,11 @@
             view.append(1 if keep else 0)
         _views.append(view)

+func _source_view() -> PackedByteArray:
+    return _views[index]
+
 func _update_visibility(k: float) -> void:
-    var a := _views[index]
+    var a := _source_view()
     var b := _views[mini(index+_span,_views.size()-1)]
     var blend := smoothstep(0.40,0.94,k)
     for i in rooftops.size():
```

## proba.gd

```diff
--- E-plus/proba.gd
+++ F/proba.gd
@@ -1,6 +1,6 @@
 extends Control
-## Only the isolated demo uses this screen. All three trials share the same HUD.
-const Trial := preload("res://zalet.gd")
+## F uses the scene as the aiming surface. No fixed charge strip.
+const Trial := preload("res://trag.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
@@ -10,11 +10,19 @@
 var ambience := JourneyAmbience.new()
 var hud := Hud.new()
 var panel := Control.new()
-var modes: Array[SoftButton] = []
-var level_button: SoftButton
+var pause_button: SoftButton
+var lesson_button: SoftButton
+var menu_buttons: Array[SoftButton] = []
+var level_buttons: Array[SoftButton] = []
+var retry_button: SoftButton
+var continue_button: SoftButton
+var change_button: SoftButton
 var guide_button: SoftButton
-var retry_button: SoftButton
 var sound: SoftButton
+var play_button: SoftButton
+var menu := false
+var lost_focus := false
+var anchor := Vector2.ZERO
 var clock := 0.0
 var pickup_t := 9.0
 var pickup_from := Vector2.ZERO
@@ -22,7 +30,6 @@
 var hints := true
 var muted := false
 var user_gesture := false
-var paused := false
 var last_state := -1

 func _ready() -> void:
@@ -49,16 +56,26 @@
     panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
     panel.z_index = 2100
     panel.draw.connect(_draw_controls)
-    for title in ["E   Ribice", "E+   Zalet", "Vježba"]:
-        modes.append(_button(title, _choose.bind(modes.size()+4)))
-    level_button = _button("", _next)
-    guide_button = _button("", _toggle_guide)
-    retry_button = _button("Ponovi", _retry)
-    sound = _button("", _toggle_sound)
-    sound.font_size = 22
+    pause_button = _button("",_menu)
+    pause_button.kind = SoftButton.Kind.ICON
+    pause_button.icon_name = "pause"
+    lesson_button = _button("Vježba",_lesson)
+    lesson_button.font_size = 22
+    retry_button = _button("Ponovi",_retry)
+    retry_button.kind = SoftButton.Kind.PRIMARY
+    play_button = _button("",_advance)
+    continue_button = _button("Nastavi",_menu)
+    continue_button.kind = SoftButton.Kind.PRIMARY
+    change_button = _button("",_lesson)
+    guide_button = _button("",_toggle_guide)
+    sound = _button("",_toggle_sound)
     sound.sound = ""
+    for i in 6:
+        level_buttons.append(_button(str(i+1),_set_level.bind(i+1)))
+    menu_buttons = [continue_button,change_button,guide_button,sound]
+    menu_buttons.append_array(level_buttons)
     resized.connect(_layout)
-    _choose(5)
+    _choose(Trial.TRAIL)
     _layout()

 func _button(title: String, fn: Callable) -> SoftButton:
@@ -75,19 +92,32 @@
 func _layout() -> void:
     var w := size.x
     var h := size.y
-    for row in 2:
-        for j in 3:
-            var b: SoftButton = modes[j] if row == 0 else [level_button,guide_button,retry_button][j]
-            b.position = Vector2(22 + (w - 44) / 3.0 * j,h - 175 + row * 80.0)
-            b.size = Vector2((w - 44) / 3.0, 80)
-    sound.position = Vector2(w-153,26)
-    sound.size = Vector2(132,76)
+    anchor = size*0.5
+    pause_button.position = Vector2(w-112,24)
+    pause_button.size = Vector2(82,82)
+    lesson_button.position = Vector2(w-168,108)
+    lesson_button.size = Vector2(148,69)
+    for i in 6:
+        level_buttons[i].position = anchor+Vector2(-258+86*i,-132)
+        level_buttons[i].size = Vector2(86,81)
+    guide_button.position = anchor+Vector2(-258,-32)
+    sound.position = anchor+Vector2(0,-32)
+    guide_button.size = Vector2(258,85)
+    sound.size = guide_button.size
+    change_button.position = anchor+Vector2(-258,60)
+    change_button.size = Vector2(516,88)
+    continue_button.position = anchor+Vector2(-258,154)
+    continue_button.size = change_button.size
+    retry_button.position = Vector2(w*0.5-262,h-160)
+    retry_button.size = Vector2(251,96)
+    play_button.position = Vector2(w*0.5-4,h-160)
+    play_button.size = Vector2(266,96)
     game.set_view_size(size)
     hud.refresh_layout()

 func _choose(n: int) -> void:
-    if paused:
-        _set_pause(false)
+    menu = false
+    game.set_paused(false)
     hud.reset()
     game.begin(level,n)
     pickup_t = 9.0
@@ -108,35 +138,57 @@
     game.decor_horizon_solid = Backdrop.DECOR_HORIZON + Backdrop.DECOR_BAND
     if game.city_ground() != null:
         game.city_ground().set_horizon(game.decor_horizon_top, game.decor_horizon_solid)
-    for i in 3:
-        modes[i].kind = SoftButton.Kind.PRIMARY if i+4 == n else SoftButton.Kind.SECONDARY
-        modes[i].queue_redraw()
-    level_button.text = "Nivo %d / 6" % level
     last_state = -1
     _labels()

 func _labels() -> void:
-    guide_button.text = "Sakrij cilj" if hints else "Pokaži cilj"
-    sound.text = "Bez zvuka" if muted else "Zvuk"
-    retry_button.kind = SoftButton.Kind.PRIMARY if game.finished_at > 0.0 else SoftButton.Kind.SECONDARY
-    retry_button.queue_redraw()
+    var practice := game.variant==Trial.LESSON
+    var ended := game.finished_at > 0 or (practice and game.tutorial==4)
+    for b in menu_buttons: b.visible = menu
+    for i in 6:
+        level_buttons[i].kind = SoftButton.Kind.PRIMARY if i+1==level else SoftButton.Kind.SECONDARY
+        level_buttons[i].queue_redraw()
+    lesson_button.text = "Igra" if practice else "Vježba"
+    change_button.text = "Povratak u igru" if practice else "Vježba skokova"
+    guide_button.text = "Sakrij putanju" if hints else "Vrati putanju"
+    sound.text = "Vrati zvuk" if muted else "Utišaj"
+    retry_button.visible = ended and not menu
+    play_button.visible = retry_button.visible
+    play_button.text = "Pokreni igru" if practice else ("Idući nivo" if game.index==game._total_jumps() else "Vježba")
+    pause_button.icon_name = "close" if menu else "pause"
+    lesson_button.visible = not menu and not ended and not game.can_save()
+    pause_button.visible = not game.can_save() or menu
     panel.queue_redraw()

+func _retry() -> void:
+    _choose(game.variant)
+
+func _lesson() -> void:
+    _choose(Trial.TRAIL if game.variant==Trial.LESSON else Trial.LESSON)
+
+func _advance() -> void:
+    if game.variant == Trial.LESSON or game.index < game._total_jumps():
+        _lesson()
+    else:
+        _set_level(level%6+1)
+
+func _set_level(i: int) -> void:
+    level=i
+    _retry()
+
+func _menu() -> void:
+    menu=not menu
+    game.set_paused(menu or lost_focus)
+    _labels()
+
 func _toggle_sound() -> void:
-    muted = not muted
+    muted=not muted
     AudioServer.set_bus_mute(0,muted)
     _labels()
-
-func _next() -> void:
-    level = level % 6 + 1
-    _retry()

 func _toggle_guide() -> void:
     hints = not hints
     _labels()
-
-func _retry() -> void:
-    _choose(game.variant)

 func _caught(_count: int, point: Vector2) -> void:
     pickup_t = 0.0
@@ -148,25 +200,27 @@

 func _perfect(streak: int, bonus: int) -> void:
     var word := Loc.t("feedback.perfect")
-    if bonus > 0 and game.ready_to_dash:
-        hud.show_banner("Mačji zalet!  +%d" % bonus,2)
+    if game.variant==Trial.LESSON:
+        hud.show_banner("Odličan skok!" if game.tutorial==4 else "Dva krova!",1)
+    elif bonus > 0 and game.ready_to_dash:
+        hud.show_banner("Zalet spreman!",2)
+    elif game._shot.get("bonus",false):
+        hud.show_banner("Ulov s ruba!",1)
     elif bonus > 0:
         hud.show_banner("%s ×3   +%d" % [word, bonus],2)
     elif streak >= 2:
-        hud.show_banner(Loc.t("feedback.combo",[streak]),1)
+        hud.show_banner("Savršeno ×2",1)
     else:
         hud.show_banner(word,0)

-func _set_pause(value: bool) -> void:
-    paused = value
-    game.set_paused(value)
-    panel.queue_redraw()
-
 func _notification(what: int) -> void:
-    if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready() and game.is_running():
-        _set_pause(true)
-    elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_IN] and is_node_ready() and paused:
-        _set_pause(false)
+    if not is_node_ready(): return
+    if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT]:
+        lost_focus=true
+        game.set_paused(true)
+    elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_IN] and lost_focus:
+        lost_focus=false
+        game.set_paused(menu)

 func _input(ev: InputEvent) -> void:
     if not ev.is_pressed():
@@ -177,21 +231,22 @@
     if not ev is InputEventKey or ev.echo:
         return
     match ev.keycode:
-        KEY_Z: _choose(5)
-        KEY_V: _choose(6)
-        KEY_E: _choose(4)
+        KEY_ESCAPE,KEY_P: _menu()
+        KEY_UP: game.keyboard_dash()
+        KEY_V: _lesson()
         KEY_R: _retry()
         KEY_G: _toggle_guide()
         KEY_M: _toggle_sound()
-        KEY_N: _next()
-        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
-            level = ev.keycode - KEY_0
-            _retry()
+        KEY_N: _set_level(level%6+1)
+        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _set_level(ev.keycode-KEY_0)
+        KEY_ENTER:
+            if menu: _menu()
+            elif retry_button.visible: _retry()
         _: return
     get_viewport().set_input_as_handled()

 func _process(_delta: float) -> void:
-    if not paused:
+    if not menu and not lost_focus:
         clock += _delta
         pickup_t += _delta
     if game.is_running():
@@ -206,130 +261,49 @@
     panel.draw_string(font,Vector2(0,y+Typo.baseline(font,fs,0)),txt,HORIZONTAL_ALIGNMENT_CENTER,size.x,fs,color)

 func _draw_controls() -> void:
-    var w := size.x
-    var y := size.y-283.0
-    if game.variant >= Trial.HUNT:
-        _hunt_interface(y)
-    UiDraw.round_rect(panel, Rect2(-2,y,w+4,320),34,Pal.with_alpha(Pal.DEEP_NAVY,0.955),Pal.with_alpha(Pal.AMBER,0.36),2)
-    if paused:
-        _line("Pauza",y+52,29,Pal.CREAM,true)
-        return
-    if game.can_save():
-        _save_prompt(y)
-        return
-    if game.finished_at > 0.0:
-        var title := "Nivo završen!"
-        match game._failure_reason:
-            "too_short": title = "Prekratko. Drži malo duže."
-            "too_far": title = "Predaleko. Pusti malo ranije."
-            "missed_edge": title = "Na ivici! Ciljaj bliže sredini."
-        if game.variant == Trial.PRACTICE:
-            if game.dashes > 0:
-                title = "Uspjelo je!   ·   Šapa i zalet"
-            elif not game.paw_used:
-                title = "Pokušaj opet. Dodirni čim vidiš šapu."
-            _line(title,y+31,28,Pal.AMBER,true)
-            _line("Ponovi vježbu ili odaberi E+ za igru.",y+72,23)
-            return
-        if game.variant >= Trial.HUNT and game.index==game._total_jumps():
-            if game._solved:
-                _line("%s je s tobom!" % game.kitten_name(),y+30,29,Treat.MINT,true)
-                _line("Idući put igraš s mačetom.   ·   Nahranjeno %d / 6" % game.trophies.size(),y+72,22)
-            else:
-                _line("Stigli ste!   ·   Ribice %d / 3" % game.pack,y+30,28,Pal.AMBER,true)
-                _line("Za mače skupi tri ribice u jednom prolazu.",y+72,23)
-            return
-        _line(title,y+31,28,Pal.AMBER,true)
-        var note := "Povezani skokovi %d" % game.chained
-        if game.variant >= Trial.HUNT:
-            note = "Ribice %d / 4" % game.pack
-        var time := ("%.2f" % game.finished_at).replace(".",",")
-        _line("%d / %d   ·   %s s   ·   %s" % [game.index,game._total_jumps(),time,note],y+72,23)
-        return
-    if game.variant == Trial.PRACTICE and game.index == 0:
-        if game.state == Game.State.AIRBORNE:
-            _line("Spremi se za još jedan dodir…",y+50,27,Pal.CREAM,true)
-        else:
-            _line("1   ·   Šapa",y+30,28,Pal.AMBER,true)
-            _line("Kratko dodirni prizor za skok do ivice.",y+72,23)
-        return
-    var data := game.guide()
-    if data.is_empty():
-        _line("Još samo doskok…",y+50,26,Pal.CREAM,true)
-        return
-    var hint := "Pritisni i drži. Pusti u zlatnom polju." if hints else "Drži pa pusti za skok."
-    var flying := game.state == Game.State.AIRBORNE
-    var prey: Dictionary = data.get("fish",{})
-    var active_fish := not prey.is_empty()
-    var climb := "Uspon" if data.cost > 0.001 else ("Silazak" if data.cost < -0.001 else "Ravno")
-    if game.buffered:
-        hint = "Skok je spreman za doskok."
-    elif active_fish and hints:
-        hint = climb + "   ·   Pusti na ribici ili na rombu."
-    elif active_fish:
-        hint = climb + ("   ·   Ribica prije sredine" if prey.offset < 0 else "   ·   Ribica iza sredine")
-    elif flying and not game.preparing:
-        hint = "Već možeš držati za sljedeći skok."
-    elif data.cost > 0.001:
-        hint = "Uspon   ·   drži malo duže"
-    elif data.cost < -0.001:
-        hint = "Silazak   ·   pusti malo ranije"
-    elif game.preparing or game.transferred:
-        hint = "Puniš sljedeći skok."
-    elif game.state == Game.State.CHARGING:
-        hint = "Pusti u zlatnom polju." if hints else "Pusti za skok."
-    elif game.index > 0:
-        hint = "Možeš pritisnuti i u letu."
-    if flying and not game.buffered and game.variant >= 3:
-        hint = "Sljedeći skok   ·   " + climb.to_lower() + ("   ·   ribica" if active_fish else "")
-    if data.has("dash") and not game.buffered:
-        if game.variant == Trial.PRACTICE:
-            hint = "2   ·   Drži duže i pusti na munji."
-        elif data.skip_fish:
-            hint = "Pusti na munji za zalet i ribicu."
-        else:
-            hint = "Pusti na munji da preskočiš krov."
-    elif game.variant == Trial.PRACTICE and game.dashes > 0 and not game.buffered and not flying and game.state != Game.State.CHARGING:
-        hint = "Uspjelo je! Nastavi ili probaj E+."
-    elif game._span == 2 and flying:
-        hint = "Mačji zalet!   ·   Već možeš držati."
-    elif game.variant >= Trial.SPRINT and game.score.streak == 2 and game.index+3 <= game._total_jumps() and hints and not flying:
-        hint = "Još jedan romb za zalet!"
-    _line(hint,y+35,26,Pal.CREAM,true)
-    var bx := 49.0
-    var bw := w-2*bx
-    var by := y+76.0
-    var bounds: PackedFloat32Array = data.bounds
-    UiDraw.round_rect(panel,Rect2(bx,by-8,bw,16),8,Pal.TWILIGHT)
-    if hints:
-        UiDraw.round_rect(panel,Rect2(bx + bw*bounds[0],by-8,bw*(bounds[4]-bounds[0]),16),8,Pal.LAVENDER)
-        UiDraw.round_rect(panel,Rect2(bx + bw*bounds[1],by-12,bw*(bounds[3]-bounds[1]),24),7,Pal.AMBER)
-        UiDraw.diamond(panel,Vector2(bx + bw*bounds[2],by),6,Pal.MIDNIGHT)
-        if active_fish:
-            var zone: PackedFloat32Array = prey.range
-            UiDraw.round_rect(panel,Rect2(bx+bw*zone[0],by-13,bw*(zone[2]-zone[0]),26),7,Treat.MINT)
-            Treat.draw(panel,Vector2(bx+bw*zone[1],by),minf(0.72,(zone[2]-zone[0])*bw/40.0),Pal.DEEP_NAVY)
-    if data.has("dash"):
-        var zone: PackedFloat32Array = data.dash
-        var hot: bool = data.amount >= zone[0] and data.amount <= zone[2]
-        var r := Rect2(bx+bw*zone[0],by-15,(zone[2]-zone[0])*bw,30)
-        UiDraw.round_rect(panel,r.grow(4),10,Pal.with_alpha(Pal.AMBER,0.36+0.13*sin(clock*7)))
-        UiDraw.round_rect(panel,r,8,Pal.CREAM if hot else Color("ffb041"))
-        _bolt(r.get_center(),12,Pal.DEEP_NAVY)
-        if hints and data.has("dash_fish") and game.variant != Trial.PRACTICE:
-            var fish: PackedFloat32Array = data.dash_fish
-            UiDraw.round_rect(panel,Rect2(bx+bw*fish[0],by-13,bw*(fish[2]-fish[0]),26),6,Treat.MINT)
-            Treat.draw(panel,Vector2(bx+bw*fish[1],by),minf(0.72,(fish[2]-fish[0])*bw/40.0),Pal.DEEP_NAVY)
-    var px: float = bx + bw*data.amount
-    if data.amount > 0:
-        panel.draw_line(Vector2(bx,by),Vector2(px,by),Pal.CREAM,4,true)
-    panel.draw_circle(Vector2(px,by),13,Pal.DEEP_NAVY)
-    panel.draw_circle(Vector2(px,by),9,Pal.CREAM)
-
+    _hunt_interface(size.y)
+    if menu:
+        panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(Pal.DEEP_NAVY,0.66))
+        UiDraw.round_rect(panel,Rect2(anchor-Vector2(294,275),Vector2(588,550)),38,Pal.DEEP_NAVY,Pal.with_alpha(Pal.AMBER,0.58),2)
+        _line("Krovovi",anchor.y-216,43,Pal.AMBER,true)
+        _line("Izaberi nivo za novi pokušaj",anchor.y-162,22)
+    elif game.can_save():
+        _rescue()
+    elif game.finished_at>0 or (game.variant==Trial.LESSON and game.tutorial==4):
+        _result()
+    else:
+        _scene()
+
+func _result() -> void:
+    var y := size.y-295
+    UiDraw.round_rect(panel,Rect2(size.x*0.5-300,y,600,265),38,Pal.with_alpha(Pal.DEEP_NAVY,0.94),Pal.with_alpha(Pal.CREAM,0.28),2)
+    var title := "Pokušaj ponovo"
+    var note := "Drži dok se trag ne spusti na krov."
+    if game.variant==Trial.LESSON and game.tutorial==4:
+        title="Sva četiri poteza!"
+        note="Sada probaj donijeti mačetu tri ribice."
+    elif game._solved:
+        title=game.kitten_name()+" je s tobom!"
+        note="Nahranjeno mačića   %d / 6" % game.trophies.size()
+    elif game.index==game._total_jumps():
+        title="Stigli ste!"
+        note="Skupi sve tri ribice u jednom pokušaju." if game.pack==0 else "Nedostaju još dvije ribice."
+        if game.pack==2: note="Za mače ti treba još jedna ribica."
+    elif game._failure_reason=="too_far":
+        title="Predug skok"
+        note="Pusti ranije, kad šapa pozlati."
+    elif game._failure_reason=="missed_edge":
+        title="Izmakla se ivica"
+        note="Već si iskoristio šapu." if game.paw_used else "Dodirni čim mačka uhvati ivicu."
+    else:
+        title="Između krovova"
+    _line(title,y+48,36,Pal.AMBER,true)
+    _line(note,y+103,23)
+
 func _hunt_interface(bottom: float) -> void:
     var cx := size.x*0.5
     var total := game._total_jumps()
-    _line(game.journey_level.title(),40.0,27,Pal.CREAM,true)
+    _line(("Vježba" if game.variant==Trial.LESSON else game.journey_level.title()),40.0,27,Pal.CREAM,true)
     for i in total:
         var x := cx+(i-(total-1)*0.5)*19.0
         if i==game.index:
@@ -348,16 +322,6 @@
         Treat.draw(panel,pt,1.05,Treat.MINT if full else Pal.LAVENDER,full)
     if game.variant >= Trial.SPRINT:
         _abilities()
-    if not game.started:
-        var training := game.variant == Trial.PRACTICE
-        var first := "Uhvati ivicu pa preskoči krov." if training else "Donesi mačetu 3 od 4 ribice."
-        var two := game.variant >= Trial.SPRINT
-        UiDraw.round_rect(panel,Rect2(cx-248,172,496,(88 if training else 122) if two else 49),25,Pal.with_alpha(Pal.DEEP_NAVY,0.77))
-        _line(first,196,24,Treat.LIGHT,true)
-        if two:
-            _line("Na znak šape dodirni još jednom." if training else "Tri romba zaredom daju zalet.",232,22,Pal.AMBER,true)
-            if not training:
-                _line("Na ivici brzo dodirni za spas.",265,22,Pal.CREAM,true)
     if game.pack == 4:
         UiDraw.sparkle(panel,Vector2(cx+150,104),9.0,Pal.AMBER)
     if pickup_t < 0.52:
@@ -366,12 +330,14 @@
         var p := pickup_from.lerp(to,t)+Vector2(-82*sin(PI*t),0.0)
         panel.draw_circle(p,26,Pal.with_alpha(Pal.DEEP_NAVY,0.78))
         Treat.draw(panel,p,1.12,Treat.MINT,true)
-    if game.state not in [Game.State.TEETER,Game.State.FALLING] and game.index<total:
-        var fish := game._flight_fish if game.state == Game.State.AIRBORNE else game.target_for(game.index,game.current_ground)
-        if not fish.is_empty() and not (game.variant == Trial.PRACTICE and game.index == 0):
-            var center := game.camera.world_to_view(Iso.project(fish.point,game._next_roof().elevation))
-            if center.y > 215 and center.y<bottom-4 and (game.state != Game.State.AIRBORNE or game._flight_t < 0.77*game._flight_time):
-                Treat.mark(panel,center,clock)
+    if game.state==Game.State.AIRBORNE and game._shot.get("bonus",false):
+        var source := game.target_for(game.index,game._flight_from)
+        var f := smoothstep(0.12,0.9,game._flight_t/game._flight_time)
+        var pos := _view(source.point,game._flight_to_elevation)-Vector2(0,48)
+        var to := _view(game._landing_ground,game._flight_to_elevation)-Vector2(0,23)
+        var icon := pos.lerp(to,f)-Vector2(0,65*sin(PI*f))
+        panel.draw_circle(icon,24,INK,true,-1,true)
+        Treat.draw(panel,icon,0.96,Treat.MINT,true)
     if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
         # Draw the skipped treat travelling up to meet the cat. Credit it only
         # on a safe landing, through the same counter as a regular pickup.
@@ -394,44 +360,218 @@
             panel.draw_circle(icon,23.0,Pal.DEEP_NAVY)
             Treat.draw(panel,icon,0.88,Treat.MINT,true)

-func _bolt(at: Vector2, r: float, col: Color) -> void:
-    var outline := PackedVector2Array()
-    for pt: Vector2 in [Vector2(0.48,-1),Vector2(-0.78,0.12),Vector2(-0.08,0.12),Vector2(-0.45,1),Vector2(0.8,-0.18),Vector2(0.11,-0.18)]:
-        outline.append(at+pt*r)
-    panel.draw_colored_polygon(outline,col)
-
 func _abilities() -> void:
     panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
     var font_size := 40+roundi(5*hud._score_pop)
     panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
-    var left := Vector2(95,121)
-    var right := Vector2(size.x-95,121)
-    var dark := Pal.with_alpha(Pal.DEEP_NAVY,0.83)
-    var dim := Pal.with_alpha(Pal.LAVENDER,0.63)
-    var power := game.ready_to_dash or game._span == 2
-    UiDraw.round_rect(panel,Rect2(left-Vector2(69,26),Vector2(138,52)),26,dark)
-    _bolt(left-Vector2(41,0),16,Pal.AMBER if power else Pal.CREAM)
-    for i in 3:
-        UiDraw.diamond(panel,left+Vector2(-9+25*i,0),8.5,Pal.AMBER if power or i<game.score.streak else dim)
-    UiDraw.round_rect(panel,Rect2(right-Vector2(52,26),Vector2(104,52)),26,dark)
-    var col := dim if game.paw_used else Treat.MINT
-    UiDraw.paw(panel,right-Vector2(21,0),17,col)
-    panel.draw_string(Typo.ui_semibold(),right+Vector2(4,9),"×0" if game.paw_used else "×1",HORIZONTAL_ALIGNMENT_LEFT,48,24,col)
-
-func _save_prompt(y: float) -> void:
-    var remaining := clampf(1.0-game.state_time/game.save_time(),0.0,1.0)
+    var gold := Pal.AMBER if game.ready_to_dash else Pal.LAVENDER
+    for j in 3:
+        UiDraw.diamond(panel,Vector2(65+j*30,113),9,Pal.AMBER if game.ready_to_dash or game.score.streak>j else Pal.with_alpha(gold,0.44))
+    UiDraw.paw(panel,Vector2(73,149),15,Pal.LAVENDER if game.paw_used else Treat.MINT)
+    panel.draw_string(Typo.ui_semibold(),Vector2(98,157),"×0" if game.paw_used else "×1",HORIZONTAL_ALIGNMENT_LEFT,46,21,Pal.CREAM)
+
+const GOLD := Color("FFD47A")
+const WHITE := Color("FFF6DC")
+const RED := Color("FF9B84")
+const INK := Color("111D34")
+const HILLS := preload("res://visine.gd")
+
+func _view(p: Vector2,z: float) -> Vector2:
+    return game.camera.world_to_view(Iso.project(p,z))
+
+func _ring(c: Vector2,rx: float,ry: float,col: Color,width: float=2.5) -> void:
+    panel.draw_set_transform(c,0.0,Vector2(1.0,ry/rx))
+    panel.draw_arc(Vector2.ZERO,rx,0,TAU,52,col,width,true)
+    panel.draw_set_transform(Vector2.ZERO)
+
+func _label_at(c: Vector2, txt: String, col: Color, symbol: String="", solid: bool=false) -> void:
+    var f := Typo.ui_semibold()
+    var fs := 26
+    var iw := 43 if symbol!="" else 0
+    var width := f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+46+iw
+    var loc := c.clamp(Vector2(width*0.5+15,222),Vector2(size.x-width*0.5-15,size.y-75))
+    var box := Rect2(loc-Vector2(width*0.5,33),Vector2(width,66))
+    var bg := col if solid else Pal.with_alpha(INK,0.95)
+    var fg := INK if solid else col
+    UiDraw.round_rect(panel,box.grow(4),36,Pal.with_alpha(INK,0.27))
+    UiDraw.round_rect(panel,box,32,bg,col,2)
+    if symbol!="":
+        var pin := Vector2(box.position.x+35,loc.y)
+        if symbol=="up":
+            for k in 2:
+                var pt := pin+Vector2(0,9-13*k-4*sin(clock*6))
+                panel.draw_polyline(PackedVector2Array([pt+Vector2(-11,5),pt+Vector2(0,-5),pt+Vector2(11,5)]),fg,5,true)
+        elif symbol=="paw":
+            UiDraw.paw(panel,pin,16,fg)
+        elif symbol=="fish":
+            Treat.draw(panel,pin,0.84,fg)
+        elif symbol=="tap":
+            panel.draw_circle(pin,7.0,fg,true,-1,true)
+            panel.draw_arc(pin,12+9*fmod(clock*1.65,1.0),0.0,TAU,32,Pal.with_alpha(fg,1.0-fmod(clock*1.65,1.0)),3,true)
+        else:
+            UiDraw.sparkle(panel,pin,15,fg)
+    panel.draw_string(f,Vector2(box.position.x+iw,loc.y+Typo.baseline(f,fs,0)),txt,HORIZONTAL_ALIGNMENT_CENTER,width-iw,fs,fg)
+
+func _target(c: Vector2,progress: float,lit: bool) -> void:
+    var rad := 29.0+2.5*sin(clock*4.6)
+    var outer := 33.0+35.0*(1.0-progress)
+    if lit:
+        for i in 3:
+            panel.draw_circle(c,39+13*i,Pal.with_alpha(GOLD,0.12),true,-1,true)
+        for i in 7:
+            var a := TAU*i/7.0+clock*1.7
+            UiDraw.sparkle(panel,c+Vector2(cos(a)*47,sin(a)*27),6.0+2.0*cos(a*3),WHITE)
+    _ring(c,rad+2,rad*0.47,Pal.with_alpha(INK,0.8),7)
+    _ring(c,rad,rad*0.47,GOLD,5)
+    if not lit:
+        _ring(c,outer,outer*0.47,Pal.with_alpha(WHITE,0.38+progress*0.53),3)
+        UiDraw.sparkle(panel,c,14,INK)
+        UiDraw.sparkle(panel,c,11,GOLD)
+
+func _paw_marker(pt: Vector2,col: Color,hit: bool) -> void:
+    var r := 22.0 if hit else 18.0
+    panel.draw_circle(pt,r+7,Pal.with_alpha(col,0.24),true,-1,true)
+    panel.draw_circle(pt,r+3,INK,true,-1,true)
+    panel.draw_circle(pt,r,col if hit else INK,true,-1,true)
+    panel.draw_arc(pt,r,0,TAU,36,col,2.7,true)
+    UiDraw.paw(panel,pt,r*0.8,INK if hit else col)
+
+func _crest(p: Dictionary,shot: Dictionary) -> float:
+    var arc: Vector4=shot.arc
+    var ground: Vector2 = p.origin.lerp(shot.end,arc.x/arc.y)
+    return _view(ground,arc.z).y
+
+func _dots(p: Dictionary,shot: Dictionary,col: Color) -> void:
+    var a: RooftopGeometry = p.a
+    var arc: Vector4 = shot.arc
+    var origin: Vector2 = p.origin
+    var dest: Vector2 = shot.end
+    var count := clampi(roundi(origin.distance_to(dest)*2.4+6),8,31)
+    for i in range(1,count):
+        var k := (i+fmod(clock*2.4,1.0))/float(count)
+        if k>0.965 or k<0.075: continue
+        var pt := _view(origin.lerp(dest,k),HILLS.height(a.elevation,arc.x,k*arc.y))
+        if pt.y<192 or pt.distance_to(game.camera.world_to_view(game.cat.position)-Vector2(0,37))<46: continue
+        var dot := lerpf(2.5,5.5,k)
+        panel.draw_circle(pt,dot+2,Pal.with_alpha(INK,0.55),true,-1,true)
+        panel.draw_circle(pt,dot,col,true,-1,true)
+
+func _rescue() -> void:
     var pt := game.camera.world_to_view(game.cat.position)
-    pt.y = clampf(pt.y-146,280,y-54)
-    pt.x = clampf(pt.x,166,size.x-166)
-    var col := Treat.MINT if remaining>0.37 else Pal.AMBER
-    var paws := game.camera.world_to_view(game._grip)
-    panel.draw_circle(paws,19+4*sin(clock*23),Pal.with_alpha(col,0.23),true,-1,true)
-    for offset in [-6,6]:
-        UiDraw.sparkle(panel,paws+Vector2(offset,0),6+1.8*sin(clock*20),col)
-    UiDraw.round_rect(panel,Rect2(pt-Vector2(151,36),Vector2(302,72)),35,Pal.DEEP_NAVY,col,3)
-    UiDraw.paw(panel,pt-Vector2(112,0),20,col)
-    panel.draw_arc(pt-Vector2(112,0),27,-PI*0.5,TAU*remaining-PI*0.5,48,col,4,true)
-    panel.draw_string(Typo.ui_semibold(),pt+Vector2(-77,10),"Dodirni odmah!",HORIZONTAL_ALIGNMENT_CENTER,208,26,col)
-    _line("Pusti pa odmah dodirni!" if game.input.is_held() else "Dodirni za spas!",y+34,30,col,true)
-    UiDraw.round_rect(panel,Rect2(49,y+67,size.x-98,15),7,Pal.TWILIGHT)
-    UiDraw.round_rect(panel,Rect2(49,y+67,maxf(15,(size.x-98)*remaining),15),7,col)
+    var hand := game.camera.world_to_view(game._grip)
+    var k := clampf(1.0-game.state_time/game.save_time(),0.0,1.0)
+    var col := Treat.MINT if k>0.35 else RED
+    var pulse := fmod(clock*1.6,1.0)
+    panel.draw_rect(Rect2(Vector2.ZERO,size),Pal.with_alpha(INK,0.14))
+    panel.draw_circle(hand,31+17*pulse,Pal.with_alpha(col,0.20*(1.0-pulse)),true,-1,true)
+    for i in [-7,7]: UiDraw.sparkle(panel,hand+Vector2(i,-2),8+2.5*sin(clock*24.0),WHITE)
+    var mid := pt-Vector2(0,43)
+    panel.draw_arc(mid,76,-PI*0.5,TAU-PI*0.5,72,Pal.with_alpha(INK,0.57),9,true)
+    panel.draw_arc(mid,76,-PI*0.5,TAU*k-PI*0.5,72,col,7,true)
+    var cue := "Pusti pa dodirni!" if game.input.is_held() else "Dodirni za spas!"
+    _label_at(mid-Vector2(0,132),cue,col,"tap",true)
+
+func _scene() -> void:
+    var cat := game.camera.world_to_view(game.cat.position)
+    var flying := game.state==Game.State.AIRBORNE
+    var active := game.state==Game.State.CHARGING or game.preparing or game.buffered
+    var lesson := game.variant==Trial.LESSON
+    var p := game._charge_plan
+    if flying and not active:
+        if game._flying_outcome=="grip" and not game.paw_used:
+            _label_at(cat-Vector2(0,145),"Spremi se za spas",Treat.MINT,"paw")
+        elif not game._shot.get("bonus",false) and not game._flight_fish.is_empty() and game._flight_t < 0.69*game._flight_time:
+            Treat.mark(panel,_view(game._flight_fish.point,game._flight_to_elevation),clock)
+        return
+    if p.is_empty():
+        if flying and game._flying_outcome=="grip" and not game.paw_used:
+            _label_at(cat-Vector2(0,145),"Pusti pa dodirni!" if game.input.is_held() else "Spremi se za spas",Treat.MINT,"paw")
+        return
+    var goal := _view(p.b.landing_center,p.b.elevation)
+    var up := cat-Vector2(0,156)
+    if lesson and game.tutorial < 2:
+        if game.tutorial==0:
+            _label_at(up,"Dodirni za mali skok",WHITE,"tap")
+        else:
+            var edge := _view(p.origin+p.dir*p.entry,p.b.elevation)
+            _paw_marker(edge,Treat.MINT,true)
+            _label_at(Vector2(up.x,minf(up.y,edge.y-105)),"Dodirni za skok do ivice",Treat.MINT,"tap")
+        return
+    if game.started and absf(up.y-goal.y)<105.0 and absf(up.x-goal.x)<356.0:
+        up.y=goal.y-149.0
+    var ready := game.can_dash()
+    if ready:
+        for i in 11:
+            var a := clock*2.9+TAU*i/11
+            var spot := cat+Vector2(55*cos(a),18*sin(a)-17.0+7*cos(2*a))
+            UiDraw.sparkle(panel,spot,5.0+2*sin(3*a),GOLD)
+        _ring(cat,60,19,Pal.with_alpha(GOLD,0.75),4.0)
+    if game.primed and ready:
+        var leap := game.preview()
+        _dots(p,leap,GOLD)
+        var peak := _view(leap.end,leap.arc.w)
+        _paw_marker(peak,GOLD,true)
+        _label_at(Vector2(up.x,minf(up.y,_crest(p,leap)-74)),"Pusti za dva krova!",GOLD,"up",true)
+        return
+    if lesson and game.tutorial==2:
+        _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
+        return
+    var shot := game.preview()
+    if shot.is_empty(): return
+    var k: String=shot.kind
+    var ideal := k=="perfect"
+    var fish := k=="fish"
+    var progress := clampf(float(shot.d)/maxf(0.1,p.d-game.tuning.perfect_radius),0,1) if active else 0.0
+    _target(goal,progress,ideal)
+    if not p.fish.is_empty() and not fish and not ideal and not (active and k=="grip"):
+        var pt := _view(p.fish.point,p.b.elevation)
+        Treat.mark(panel,pt,clock)
+    if not active:
+        if not game.started and not lesson:
+            UiDraw.round_rect(panel,Rect2(size.x*0.5-244,176,488,94),27,Pal.with_alpha(INK,0.77))
+            _line("Donesi mačetu tri ribice.",205,25,Treat.LIGHT,true)
+            _line("Tri savršena doskoka donose zalet.",244,23,GOLD,true)
+        if ready:
+            _label_at(up,"Povuci gore za zalet",GOLD,"up",true)
+        elif lesson and game.tutorial==3:
+            _label_at(up,"Drži do zlatne šape",GOLD,"paw")
+        elif not game.started:
+            _label_at(up,"Drži za skok",WHITE,"tap")
+            var msg := goal-Vector2(0,145)
+            if absf(msg.y-up.y)<82: msg.y=up.y-94
+            _label_at(msg,"Pusti kad šapa pozlati",GOLD,"paw")
+        elif game.last_landing=="STEP":
+            var where := Vector2(up.x,minf(up.y,goal.y-144))
+            if p.bonus: _label_at(where,"Zlatna šapa nosi i ribicu",GOLD,"fish")
+            else: _label_at(where,"Drži za veći skok",WHITE,"paw")
+        elif game.score.streak==2 and game.index+3<=game._total_jumps() and not game.ready_to_dash:
+            _label_at(up,"Još jedan za zalet",GOLD,"star")
+        return
+    var col := WHITE
+    if ideal: col=GOLD
+    elif fish or k=="grip" and not game.paw_used: col=Treat.MINT
+    elif k=="miss" or k=="grip": col=RED
+    var end := _view(shot.end,shot.arc.w)
+    if hints: _dots(p,shot,col)
+    if game.buffered:
+        _label_at(goal-Vector2(0,140),"Skok je spreman",WHITE,"paw")
+        return
+    if ideal or fish:
+        _paw_marker(end,col,true)
+        var cue := "Pusti!" if ideal else "Pusti za ribicu!"
+        if ideal and p.bonus: cue="Pusti za oboje!"
+        var msg := Vector2(goal.x,minf(goal.y-130,_crest(p,shot)-63))
+        _label_at(msg,cue,col,"star" if ideal else "fish",true)
+    elif k=="step":
+        _ring(end,17,7,WHITE,3)
+    elif k=="grip":
+        _paw_marker(end,col,false)
+        if not game.paw_used:
+            _label_at(goal-Vector2(0,142),"Ivica",col,"paw")
+    elif k=="miss":
+        if shot.d>p.d:
+            _label_at(goal-Vector2(0,133),"Predaleko",RED)
+        elif shot.d>float(p.exit)+0.12:
+            panel.draw_arc(end,12,0,TAU,24,RED,3,true)
+    else:
+        _paw_marker(end,WHITE,false)
```

## ritam.gd

```diff
--- E-plus/ritam.gd
+++ F/ritam.gd
@@ -73,13 +73,16 @@
             return
         _enter_idle()
         super._on_pressed()
-    elif state == State.AIRBORNE and index + 1 < _total_jumps():
+    elif state == State.AIRBORNE and _can_prepare_next():
         if variant == 0:
             ignored += 1
         elif not buffered and not preparing:
             preparing = true
             charge_timer.max_time = tuning.max_charge_time
             charge_timer.press()
+
+func _can_prepare_next() -> bool:
+    return index+1 < _total_jumps()

 func _on_released() -> void:
     if not _active:
@@ -136,6 +139,9 @@

 func _land_success(result: LandingEvaluator.LandingResult) -> void:
     super._land_success(result)
+    _continue_after_landing()
+
+func _continue_after_landing() -> void:
     if _at_route_end():
         finished_at = elapsed
         _clear_buffer()
```

## scripts/gameplay/game.gd

```diff
--- E-plus/scripts/gameplay/game.gd
+++ F/scripts/gameplay/game.gd
@@ -831,11 +831,19 @@
         _resolve_landing()


+func _landing_result(next: RooftopGeometry) -> LandingEvaluator.LandingResult:
+    return LandingEvaluator.evaluate(_landing_ground, next, tuning, _flight_dir, landing_relief())
+
+
+func _teeter_timeout() -> float:
+    return TEETER_TIME
+
+
 func _resolve_landing() -> void:
     var next := _next_roof()
     if next == null:
         return
-    var result := LandingEvaluator.evaluate(_landing_ground, next, tuning, _flight_dir, landing_relief())
+    var result := _landing_result(next)
     _failure_reason = result.failure_key()
     landings += 1
     last_landing = LandingEvaluator.Outcome.keys()[result.outcome]
@@ -1002,7 +1010,7 @@
             var wob := sin(state_time * 19.0) * 0.085 * clampf(1.0 - state_time / 1.6, 0.2, 1.0)
             cat.rotation = wob * cat.facing
             cat.position = Iso.project(_teeter_ground, _flight_to_elevation)
-            if state_time >= TEETER_TIME:
+            if state_time >= _teeter_timeout():
                 cat.rotation = 0.0
                 _start_fall(_teeter_ground, _teeter_out, _teeter_out)
         State.FALLING:
```

## scripts/gameplay/input_controller.gd

```diff
--- E-plus/scripts/gameplay/input_controller.gd
+++ F/scripts/gameplay/input_controller.gd
@@ -12,6 +12,8 @@
 signal pressed
 signal released
 signal cancelled
+signal dragged(offset: Vector2)
+var _anchor := Vector2.ZERO

 var _kind: String = ""      # "", "touch", "mouse" or "key"
 var _pointer_id: int = -1
@@ -47,16 +49,22 @@
 func _unhandled_input(event: InputEvent) -> void:
     if not _enabled:
         return
-    if event is InputEventScreenTouch:
+    if event is InputEventScreenDrag and _kind == "touch" and event.index == _pointer_id:
+        dragged.emit(event.position-_anchor)
+    elif event is InputEventMouseMotion and _kind == "mouse":
+        dragged.emit(event.position-_anchor)
+    elif event is InputEventScreenTouch:
         var touch := event as InputEventScreenTouch
         _last_touch_ms = Time.get_ticks_msec()
         if touch.pressed:
             if _kind == "":
                 _kind = "touch"
+                _anchor = touch.position
                 _pointer_id = touch.index
                 events_handled += 1
                 _emit_press()
         elif _kind == "touch" and touch.index == _pointer_id:
+            if not touch.canceled: dragged.emit(touch.position-_anchor)
             _kind = ""
             _pointer_id = -1
             if touch.canceled:
@@ -76,10 +84,12 @@
         if mb.pressed:
             if _kind == "":
                 _kind = "mouse"
+                _anchor = mb.position
                 _pointer_id = 0
                 events_handled += 1
                 _emit_press()
         elif _kind == "mouse":
+            dragged.emit(mb.position-_anchor)
             _kind = ""
             _pointer_id = -1
             events_handled += 1
```

## trag.gd

```diff
--- E-plus/trag.gd
+++ F/trag.gd
@@ -0,0 +1,336 @@
+extends "res://zalet.gd"
+## Trial F. One model drives the live paw, the arc, and the actual contact.
+const TRAIL := 7
+const LESSON := 8
+const LIFT := 82.0
+const SHORT := 0.17
+const MAX_TIME := 2.44
+const SOFTEN := 0.15
+const CATCH := 0.43
+var steps := 0
+var primed := false
+var tutorial := 0
+var learned_grip := false
+var _grip_time := 0.0
+var _charge_plan := {}
+var _shot := {}
+var _sound_cue := ""
+var _dash_pending := false
+var _flying_outcome := ""
+
+
+func _ready() -> void:
+    super._ready()
+    input.dragged.connect(_dragged)
+
+func begin(n: int, mode: int) -> void:
+    steps = 0
+    primed = false
+    tutorial = 0
+    _dash_pending = false
+    _sound_cue = ""
+    _charge_plan = {}
+    _shot = {}
+    _flying_outcome = ""
+    super.begin(n,mode)
+    if mode >= TRAIL:
+        _charge_plan = plan(index,current_ground)
+
+func _configure_camera(view: Vector2) -> void:
+    if view.x < 10 or view.y < 10:
+        view = Vector2(720,1280)
+    camera.configure(view,maxf(210.0,view.y*0.16),maxf(175.0,view.y*0.15))
+
+func _unlock_kitten() -> void:
+    if variant != LESSON:
+        super._unlock_kitten()
+
+func save_time() -> float:
+    return _grip_time
+
+func _teeter_timeout() -> float:
+    return INF
+
+func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
+    _grip_time = INF if variant == LESSON else (1.05 if learned_grip else 2.2)
+    super._land_teeter(result)
+    if can_save() and variant != LESSON:
+        learned_grip = true
+    primed = false
+    _dash_pending = false
+
+func _save() -> void:
+    if variant == LESSON and tutorial == 1:
+        tutorial = 2
+        ready_to_dash = true
+    super._save()
+    _charge_plan = plan(index,current_ground) if index < _total_jumps() else {}
+
+func _clear_buffer() -> void:
+    super._clear_buffer()
+    primed = false
+    _dash_pending = false
+
+func _can_prepare_next() -> bool:
+    return index+_span < _total_jumps()
+
+func _on_pressed() -> void:
+    _sound_cue = ""
+    if variant == LESSON and (tutorial==4 or state == State.AIRBORNE and tutorial < 4):
+        return
+    super._on_pressed()
+    if state == State.CHARGING or preparing:
+        charge_timer.max_time = MAX_TIME
+        if variant == LESSON and tutorial==3 and not _charge_plan.is_empty():
+            charge_timer.max_time = hold_at(_charge_plan,_charge_plan.d)
+
+func _on_cancelled() -> void:
+    super._on_cancelled()
+    if ready_to_dash and state==State.IDLE: _update_visibility(0.0)
+
+func _dragged(offset: Vector2) -> void:
+    if not _active or process_mode == PROCESS_MODE_DISABLED or primed:
+        return
+    if -offset.y >= LIFT and -offset.y > absf(offset.x)*0.82:
+        _arm_dash()
+
+func _arm_dash() -> void:
+    if (preparing or state == State.CHARGING) and can_dash():
+        primed = true
+        if not preparing: _update_visibility(0.0)
+        Audio.haptic("charge_full")
+        Audio.play_sfx("ui_confirm",0.02,-4.0,1.28)
+
+func can_dash() -> bool:
+    var flying := state == State.AIRBORNE
+    if index+(_span if flying else 0)+2 > _total_jumps() or finished_at > 0 or can_save():
+        return false
+    return ready_to_dash or (flying and _flying_outcome == "perfect" and score.streak==2)
+
+func keyboard_dash() -> void:
+    if not _active or not can_dash() or process_mode == PROCESS_MODE_DISABLED or buffered:
+        return
+    if not input.is_held():
+        _on_pressed()
+        _arm_dash()
+        if primed: _on_released()
+    else:
+        _arm_dash()
+
+func _on_released() -> void:
+    if not _active:
+        return
+    if primed and (preparing or state == State.CHARGING):
+        charge_timer.release()
+        _dash_pending = true
+        if preparing:
+            preparing = false
+            buffered = true
+        else:
+            _hold = charge_timer.held
+            _launch_jump()
+        return
+    if variant==LESSON and tutorial==3 and state==State.CHARGING and preview().get("kind","")!="perfect":
+        charge_timer.release()
+        _abort_charge()
+        _clear_buffer()
+        return
+    if variant == LESSON and tutorial==2 and state==State.CHARGING:
+        charge_timer.release()
+        _abort_charge()
+        _clear_buffer()
+        return
+    super._on_released()
+
+func _select_dash() -> bool:
+    _dash_offset = 0.0
+    return _dash_pending and index+2<=_total_jumps()
+
+# Extra response time while the paw crosses a fish or the perfect circle.
+# Each segment maps monotonically to the unmodified distance curve.
+func plan(i: int, origin: Vector2) -> Dictionary:
+    if i >= _total_jumps(): return {}
+    var a := _roof(i).geometry
+    var b := _roof(i+1).geometry
+    var dir := origin.direction_to(b.landing_center)
+    var d := origin.distance_to(b.landing_center)
+    var effort := Hills.effort(b.elevation-a.elevation)
+    var fish := target_for(i,origin)
+    var p := {"i":i,"origin":origin,"a":a,"b":b,"dir":dir,"d":d,"effort":effort,"fish":fish,
+        "exit":maxf(0.0,Hills.boundary(a,origin,dir)),"entry":d-Hills.boundary(b,b.landing_center,-dir),
+        "far":d+Hills.boundary(b,b.landing_center,dir),"zones":[]}
+    p.bonus = p.exit <= 0.08 and not fish.is_empty()
+    var r := tuning.perfect_radius
+    var targets := [Vector3(d-r,d+r,SOFTEN)]
+    if not fish.is_empty():
+        var interval := Vector3(fish.dist-fish.radius,fish.dist+fish.radius,0.095)
+        if fish.offset < 0: targets.push_front(interval)
+        else: targets.append(interval)
+    var extra := 0.0
+    for interval: Vector3 in targets:
+        var lo := _seconds(p,interval.x)+extra
+        var hi := _seconds(p,interval.y)+extra+interval.z
+        p.zones.append(Vector3(lo,hi,interval.z))
+        extra += interval.z
+    return p
+
+func _seconds(p: Dictionary,d: float) -> float:
+    var raw := tuning.charge_time_for_distance(d)*float(p.effort)
+    return 0.90*raw
+
+func hold_at(p: Dictionary, d: float) -> float:
+    var s := _seconds(p,d)
+    for zone: Vector3 in p.zones:
+        s += zone.z*clampf((s-zone.x)/maxf(0.001,zone.y-zone.x-zone.z),0.0,1.0)
+    return s
+
+func _distance(p: Dictionary,sec: float) -> float:
+    var raw := sec
+    for zone: Vector3 in p.zones:
+        raw -= zone.z*clampf((sec-zone.x)/(zone.y-zone.x),0.0,1.0)
+    var d := tuning.distance_for_charge(raw/(0.90*float(p.effort)))
+    # Even a tap from half a paw away is allowed to stop at the lip.
+    if sec<=SHORT:
+        return minf(p.exit,0.55+3.75*sec)
+    return d
+
+func _contact(b: RooftopGeometry,pt: Vector2) -> String:
+    if pt.distance_to(b.landing_center) <= tuning.perfect_radius+0.0001:
+        return "perfect"
+    var r := b.def.top_rect_local()
+    var local := pt-b.center
+    var outside := local.distance_to(local.clamp(r.position,r.end))
+    if outside <= 0.0001: return "safe"
+    return "grip" if outside <= CATCH else "miss"
+
+func _normal(p: Dictionary,sec: float) -> Dictionary:
+    var d := _distance(p,sec)
+    var a: RooftopGeometry = p.a
+    var b: RooftopGeometry = p.b
+    var end: Vector2 = p.origin+p.dir*d
+    var kind := "step" if d <= float(p.exit)+0.0001 else _contact(b,end)
+    var arc: Vector4
+    if kind == "step":
+        var up := 0.105+0.048*minf(d,2.4)
+        arc = Vector4(up,2*up,Hills.height(a.elevation,up,up),a.elevation)
+    elif kind == "miss" and d < p.entry:
+        var up := 0.18+0.02*minf(d,5)
+        arc = Vector4(up,2*up,Hills.height(a.elevation,up,up),a.elevation)
+    else:
+        arc = Hills.solve(a,b,p.origin,d)
+        if kind == "grip" and absf(arc.w-b.elevation)>0.001:
+            var fly := Hills.flight(a.elevation,b.elevation,d)
+            arc = Vector4(fly.x,fly.y,fly.z,b.elevation)
+    if kind=="safe" and not p.fish.is_empty() and end.distance_to(p.fish.point)<=float(p.fish.radius)+0.0001:
+        kind = "fish"
+    return {"end":end,"kind":kind,"arc":arc,"d":d}
+
+func _boost(p: Dictionary) -> Dictionary:
+    var end := _roof(p.i+2).geometry.landing_center
+    var dir: Vector2 = p.origin.direction_to(end)
+    var distance: float = p.origin.distance_to(end)
+    return {"end":end,"kind":"dash","arc":boost_arc(p.i,p.origin,dir,distance),"d":distance}
+
+func preview() -> Dictionary:
+    if _charge_plan.is_empty() or finished_at > 0 or state in [State.TEETER,State.FALLING]:
+        return {}
+    if primed and can_dash(): return _boost(_charge_plan)
+    return _normal(_charge_plan,charge_timer.held if preparing or state==State.CHARGING or buffered else 0.0)
+
+func _launch_jump() -> void:
+    _shot = _normal(_charge_plan,_hold)
+    if variant == LESSON and tutorial < 2:
+        if tutorial==0:
+            _shot = _normal(_charge_plan,0.07)
+        else:
+            var s := hold_at(_charge_plan,float(_charge_plan.entry)-0.18)
+            _shot = _normal(_charge_plan,s)
+    if _dash_pending and ready_to_dash:
+        _shot = _boost(_charge_plan)
+    _shot.bonus = _charge_plan.bonus and _shot.kind=="perfect"
+    _flying_outcome = "perfect" if _shot.kind == "dash" else _shot.kind
+    _sound_cue = ""
+    super._launch_jump()
+    var next := index+_span
+    _charge_plan = plan(next,_landing_ground) if next < _total_jumps() and _flying_outcome not in ["grip","miss"] else {}
+
+func _flight_solution() -> Vector4:
+    if _shot.bonus:
+        # A perfect leap from the lip sweeps the fish into the centre.
+        _flight_fish.point = _shot.end
+    _landing_ground = _shot.end
+    _flight_dist = _shot.d
+    if _flying_outcome == "step":
+        _span = 0
+        _flight_fish = {}
+    return _shot.arc
+
+func _landing_result(next: RooftopGeometry) -> LandingEvaluator.LandingResult:
+    var res := super._landing_result(next)
+    if _span == 0:
+        res.outcome = LandingEvaluator.Outcome.NORMAL
+        res.fall_kind = LandingEvaluator.FallKind.NONE
+        res.resolved_ground = _landing_ground
+        return res
+    if _flying_outcome in ["fish","safe","perfect"]:
+        res.outcome = LandingEvaluator.Outcome.PERFECT if _flying_outcome=="perfect" else LandingEvaluator.Outcome.NORMAL
+        res.resolved_ground = _landing_ground
+        res.fall_kind = LandingEvaluator.FallKind.NONE
+    elif _flying_outcome == "grip":
+        var r := next.def.top_rect_local()
+        res.resolved_ground = next.center+(_landing_ground-next.center).clamp(r.position,r.end)
+        res.outcome = LandingEvaluator.Outcome.TEETER
+        res.fall_kind = LandingEvaluator.FallKind.EDGE
+    return res
+
+func _land_success(result: LandingEvaluator.LandingResult) -> void:
+    if _span != 0:
+        if variant==LESSON and tutorial==2 and _span==2: tutorial=3
+        elif variant==LESSON and tutorial==3 and result.is_perfect(): tutorial=4
+        super._land_success(result)
+        if ready_to_dash and state!=State.AIRBORNE:
+            _update_visibility(0.0)
+        return
+    # Reposition only. No new roof, score, fish, perfect, or used rescue.
+    _span = 1
+    steps += 1
+    if variant==LESSON and tutorial==0: tutorial=1
+    last_landing = "STEP"
+    current_ground = _landing_ground
+    _set_cat_ground(current_ground,0.0)
+    cat.set_state(Cat.State.LANDING)
+    state = State.LANDING
+    state_time = 0
+    _impact_strength = 0.48
+    _impact_left = 0.115
+    Audio.play_sfx("landing",0.03,-6.0,1.2)
+    fx.dust(cat.position,0.42)
+    camera.set_target(_camera_roofs())
+    _continue_after_landing()
+
+func _process(delta: float) -> void:
+    super._process(delta)
+    if _active and (preparing or state==State.CHARGING) and not primed:
+        var cue: String = preview().get("kind","")
+        if cue != _sound_cue and cue in ["perfect","fish"]:
+            Audio.play_sfx("ui_click",0.017,-3.5,1.48 if cue=="perfect" else 0.98)
+            Audio.haptic("charge_full")
+        _sound_cue = cue
+
+func _source_view() -> PackedByteArray:
+    var mask := super._source_view()
+    if not (ready_to_dash or _span==2) or index+2>=_views.size():
+        return mask
+    var visible_pair := mask.duplicate()
+    for i in range(index+3,mask.size()):
+        if _views[index+1][i]==0:
+            visible_pair[i]=0
+    if primed or _span==2:
+        visible_pair[index+2]=1
+    return visible_pair
+
+func _camera_roofs() -> Array:
+    var pair := super._camera_roofs()
+    if ready_to_dash and index+2<=_total_jumps():
+        pair.append(_roof(index+2).geometry)
+    return pair
```

## zalet.gd

```diff
--- E-plus/zalet.gd
+++ F/zalet.gd
@@ -127,7 +127,7 @@

 func guide() -> Dictionary:
     var g := super.guide()
-    if variant < SPRINT or g.is_empty():
+    if variant not in [SPRINT,PRACTICE] or g.is_empty():
         return g
     var i := int(g.jump)-1
     if i+2 > _total_jumps():
@@ -165,27 +165,34 @@

 func _launch_jump() -> void:
     _pull = 0
-    if ready_to_dash:
-        var data := guide()
-        if data.has("dash") and _hold >= data.gate:
-            ready_to_dash = false
-            _span = 2
-            _dash_offset = (_hold-data.center)/HALF_ZONE*data.reach
-            _roof(index+1).set_jump_target(false)
-            _roof(index+2).set_jump_target(true)
-            _trail.clear()
-            _trail_clock = 0.0
-            Audio.play_sfx("perfect_combo",0.0,-3.0,1.35)
+    if ready_to_dash and _select_dash():
+        ready_to_dash = false
+        _span = 2
+        _roof(index+1).set_jump_target(false)
+        _roof(index+2).set_jump_target(true)
+        _trail.clear()
+        _trail_clock = 0.0
+        Audio.play_sfx("perfect_combo",0.0,-3.0,1.35)
     super._launch_jump()
+
+func _select_dash() -> bool:
+    var data := guide()
+    if data.has("dash") and _hold >= data.gate:
+        _dash_offset = (_hold-data.center)/HALF_ZONE*data.reach
+        return true
+    return false

 func _flight_solution() -> Vector4:
     if _span == 1:
         return super._flight_solution()
     _flight_dist = maxf(0.6,_next_center_distance()+_dash_offset)
     _landing_ground = _flight_from + _flight_dir*_flight_dist
-    var a := _roof(index).geometry
-    var b := _next_roof()
-    var mid := _roof(index+1).geometry
+    return boost_arc(index,_flight_from,_flight_dir,_flight_dist)
+
+func boost_arc(at_index: int, origin: Vector2, dir: Vector2, distance: float) -> Vector4:
+    var a := _roof(at_index).geometry
+    var b := _roof(at_index+2).geometry
+    var mid := _roof(at_index+1).geometry
     var peak := maxf(maxf(a.elevation,b.elevation),mid.elevation)+3.3
     var duration := sqrt(2.0*(peak-a.elevation)/Hills.G)+sqrt(2.0*(peak-b.elevation)/Hills.G)
     var rise := b.elevation-a.elevation
@@ -195,8 +202,8 @@
     var enter := 0.0
     var leave := 1.0
     for axis in 2:
-        var speed := _flight_dir[axis]*_flight_dist
-        var at := _flight_from[axis]-mid.center[axis]
+        var speed := dir[axis]*distance
+        var at := origin[axis]-mid.center[axis]
         if absf(speed) < 0.00001:
             if at < rect.position[axis] or at > rect.end[axis]:
                 leave = -1
```
