# DE → E-plus

[Katalog](../) · [Prije](../DE/proba/) · [Poslije](../E-plus/proba/)

## mahala.gd

```diff
--- DE/mahala.gd
+++ E-plus/mahala.gd
@@ -14,6 +14,7 @@
     {1:-1, 3:1, 5:-1, 8:1},
     {1:-1, 3:1, 5:-1, 7:1},
 ]
+var _span := 1
 var pack := 0
 var fish_targets := {}
 var trophies := {}
@@ -43,11 +44,12 @@
     kitten = null
     _greeting = -1.0
     _solved = false
+    _span = 1
     pack = 0
     _impact_left = 0.0
     cat.scale = Vector2.ONE
     _flight_fish = {}
-    fish_targets = SPOTS[n-1] if mode == HUNT else {}
+    fish_targets = SPOTS[n-1] if mode >= HUNT else {}
     var base := load(TUNING_PATH) as JumpTuning
     tuning = Hills.tuning_for(base) if mode >= 3 else base
     super.begin(n, mode)
@@ -56,7 +58,7 @@
     shadow.z_index = 990
     _build_views()
     _update_visibility(0.0)
-    if mode == HUNT:
+    if mode >= HUNT:
         cat.set_costume(next_coat, _run_scarf)
         journey_destination.visible = false
         kitten = CAT_SCENE.instantiate() as Cat
@@ -81,12 +83,19 @@
 func jump_dh(i: int) -> float:
     return _roof(i + 1).geometry.elevation - _roof(i).geometry.elevation

+func _next_roof() -> RooftopGeometry:
+    var roof := _roof(index + _span)
+    return roof.geometry if roof != null else null
+
+func _flight_solution() -> Vector4:
+    return Hills.solve(_roof(index).geometry,_next_roof(),_flight_from,_flight_dist)
+
 func _launch_jump() -> void:
     if variant < 3:
         super._launch_jump()
         return
     var real_hold := _hold
-    _flight_fish = target_for(index,current_ground)
+    _flight_fish = target_for(index+_span-1,current_ground)
     _hold = real_hold / Hills.effort(jump_dh(index))
     _impact_left = 0.0
     cat.scale = Vector2.ONE
@@ -94,7 +103,7 @@
     _hold = real_hold
     last_launch_hold = real_hold
     last_launch_ratio = tuning.charge_ratio(real_hold)
-    var solution := Hills.solve(_roof(index).geometry,_roof(index+1).geometry,_flight_from,_flight_dist)
+    var solution := _flight_solution()
     _flight_to_elevation = solution.w
     peak_time = solution.x
     _flight_time = solution.y
@@ -102,10 +111,10 @@
     _flight_apex = peak_height - _flight_from_elevation
     _cam_from = camera.focus
     _cam_zoom = camera.zoom
-    _last_jump = index + 1 >= _total_jumps()
-    var pair := [_roof(index+1).geometry]
+    _last_jump = index + _span >= _total_jumps()
+    var pair := [_next_roof()]
     if not _last_jump:
-        pair.append(_roof(index+2).geometry)
+        pair.append(_roof(index+_span+1).geometry)
     camera.set_target(pair)
     _cam_goal = camera._target_focus
     _cam_goal_zoom = camera._target_zoom
@@ -131,7 +140,7 @@
     # A shadow is only visible where there is a roof below the paws.
     var floor_z := _flight_from_elevation
     var visible_floor := _roof(index).geometry.def.top_rect_local().has_point(p-_roof(index).geometry.center)
-    if _roof(index+1).geometry.def.top_rect_local().has_point(p-_roof(index+1).geometry.center):
+    if _next_roof().def.top_rect_local().has_point(p-_next_roof().center):
         floor_z = _flight_to_elevation
         visible_floor = true
     var clearance := maxf(0.0, z-floor_z)
@@ -185,14 +194,14 @@

 func _update_visibility(k: float) -> void:
     var a := _views[index]
-    var b := _views[mini(index+1,_views.size()-1)]
+    var b := _views[mini(index+_span,_views.size()-1)]
     var blend := smoothstep(0.40,0.94,k)
     for i in rooftops.size():
         var roof := rooftops[i]
         var alpha := lerpf(a[i],b[i],blend)
         roof.visible = alpha > 0.0
         roof.modulate.a = alpha
-    var phase := mini(index + (1 if blend >= 0.5 else 0), _views.size()-1)
+    var phase := mini(index + (_span if blend >= 0.5 else 0), _views.size()-1)
     if is_instance_valid(_city_ground) and phase != _street_frame:
         var changed := _street_frame < 0 or _views[phase] != _views[_street_frame]
         _street_frame = phase
@@ -203,7 +212,7 @@
                     plots.append(rooftops[i].geometry)
             _city_ground.configure(plots)
     if is_instance_valid(kitten):
-        kitten.visible = rooftops.back().visible and index>=_total_jumps()-2
+        kitten.visible = rooftops.back().visible and index+_span>=_total_jumps()-1
         kitten.modulate.a = rooftops.back().modulate.a
     elif is_instance_valid(journey_destination):
         journey_destination.visible = rooftops.back().visible
@@ -224,17 +233,20 @@
         return
     if state != State.AIRBORNE:
         _impact_left = 0.145
-    if landed_index == _total_jumps() and variant == HUNT:
+    if landed_index == _total_jumps() and variant >= HUNT:
         _home = point
         if pack >= 3:
             _solved = true
-            next_coat = kitten_coat()
-            trophies[journey_level.number] = maxi(pack, int(trophies.get(journey_level.number,0)))
+            _unlock_kitten()
             _greeting = 0.0
             kitten.facing = signf(_home.x - kitten_pos.x) if absf(_home.x-kitten_pos.x)>0.01 else -1.0
             kitten.set_state(Cat.State.TAKEOFF)
             Audio.play_sfx("perfect_combo",0.0,-2.0,1.23)
             delivered.emit(next_coat)
+
+func _unlock_kitten() -> void:
+    next_coat = kitten_coat()
+    trophies[journey_level.number] = maxi(pack, int(trophies.get(journey_level.number,0)))

 func _process(delta: float) -> void:
     super._process(delta)
@@ -289,7 +301,7 @@
     if variant < 3:
         return super.guide()
     var flying := state == State.AIRBORNE
-    var i := index + (1 if flying else 0)
+    var i := index + (_span if flying else 0)
     if i >= _total_jumps() or state in [State.TEETER, State.FALLING, State.CELEBRATING]:
         return {}
     var origin := _landing_ground if flying else current_ground
```

## proba.gd

```diff
--- DE/proba.gd
+++ E-plus/proba.gd
@@ -1,6 +1,6 @@
 extends Control
 ## Only the isolated demo uses this screen. All three trials share the same HUD.
-const Trial := preload("res://mahala.gd")
+const Trial := preload("res://zalet.gd")
 const Treat := preload("res://ribica.gd")
 const Horizon := preload("res://scripts/gameplay/sarajevo_horizon.gd")
 var game := Trial.new()
@@ -43,13 +43,14 @@
     game.perfect_feedback.connect(_perfect)
     game.caught.connect(_caught)
     game.delivered.connect(_delivery)
+    game.rescued.connect(func(): hud.show_banner("Spašena!",1))
     add_child(panel)
     panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
     panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
     panel.z_index = 2100
     panel.draw.connect(_draw_controls)
-    for title in ["C   Visine", "D   Kule", "E   Ribice"]:
-        modes.append(_button(title, _choose.bind(modes.size()+2)))
+    for title in ["E   Ribice", "E+   Zalet", "Vježba"]:
+        modes.append(_button(title, _choose.bind(modes.size()+4)))
     level_button = _button("", _next)
     guide_button = _button("", _toggle_guide)
     retry_button = _button("Ponovi", _retry)
@@ -57,7 +58,7 @@
     sound.font_size = 22
     sound.sound = ""
     resized.connect(_layout)
-    _choose(4)
+    _choose(5)
     _layout()

 func _button(title: String, fn: Callable) -> SoftButton:
@@ -91,7 +92,9 @@
     game.begin(level,n)
     pickup_t = 9.0
     hud.set_journey(game.journey_level)
-    hud.journey.visible = n != Trial.HUNT
+    hud.journey.visible = n < Trial.HUNT
+    hud._score_caption.visible = n == Trial.HUNT
+    hud._score_value.visible = n == Trial.HUNT
     sky.set_city("sarajevo")
     sky.set_sky_fade(true)
     sky.set_pan(Vector2.ZERO)
@@ -106,7 +109,7 @@
     if game.city_ground() != null:
         game.city_ground().set_horizon(game.decor_horizon_top, game.decor_horizon_solid)
     for i in 3:
-        modes[i].kind = SoftButton.Kind.PRIMARY if i+2 == n else SoftButton.Kind.SECONDARY
+        modes[i].kind = SoftButton.Kind.PRIMARY if i+4 == n else SoftButton.Kind.SECONDARY
         modes[i].queue_redraw()
     level_button.text = "Nivo %d / 6" % level
     last_state = -1
@@ -145,7 +148,9 @@

 func _perfect(streak: int, bonus: int) -> void:
     var word := Loc.t("feedback.perfect")
-    if bonus > 0:
+    if bonus > 0 and game.ready_to_dash:
+        hud.show_banner("Mačji zalet!  +%d" % bonus,2)
+    elif bonus > 0:
         hud.show_banner("%s ×3   +%d" % [word, bonus],2)
     elif streak >= 2:
         hud.show_banner(Loc.t("feedback.combo",[streak]),1)
@@ -172,8 +177,8 @@
     if not ev is InputEventKey or ev.echo:
         return
     match ev.keycode:
-        KEY_C: _choose(2)
-        KEY_D: _choose(3)
+        KEY_Z: _choose(5)
+        KEY_V: _choose(6)
         KEY_E: _choose(4)
         KEY_R: _retry()
         KEY_G: _toggle_guide()
@@ -203,11 +208,14 @@
 func _draw_controls() -> void:
     var w := size.x
     var y := size.y-283.0
-    if game.variant == Trial.HUNT:
+    if game.variant >= Trial.HUNT:
         _hunt_interface(y)
     UiDraw.round_rect(panel, Rect2(-2,y,w+4,320),34,Pal.with_alpha(Pal.DEEP_NAVY,0.955),Pal.with_alpha(Pal.AMBER,0.36),2)
     if paused:
         _line("Pauza",y+52,29,Pal.CREAM,true)
+        return
+    if game.can_save():
+        _save_prompt(y)
         return
     if game.finished_at > 0.0:
         var title := "Nivo završen!"
@@ -215,7 +223,15 @@
             "too_short": title = "Prekratko. Drži malo duže."
             "too_far": title = "Predaleko. Pusti malo ranije."
             "missed_edge": title = "Na ivici! Ciljaj bliže sredini."
-        if game.variant == Trial.HUNT and game.index==game._total_jumps():
+        if game.variant == Trial.PRACTICE:
+            if game.dashes > 0:
+                title = "Uspjelo je!   ·   Šapa i zalet"
+            elif not game.paw_used:
+                title = "Pokušaj opet. Dodirni čim vidiš šapu."
+            _line(title,y+31,28,Pal.AMBER,true)
+            _line("Ponovi vježbu ili odaberi E+ za igru.",y+72,23)
+            return
+        if game.variant >= Trial.HUNT and game.index==game._total_jumps():
             if game._solved:
                 _line("%s je s tobom!" % game.kitten_name(),y+30,29,Treat.MINT,true)
                 _line("Idući put igraš s mačetom.   ·   Nahranjeno %d / 6" % game.trophies.size(),y+72,22)
@@ -225,10 +241,17 @@
             return
         _line(title,y+31,28,Pal.AMBER,true)
         var note := "Povezani skokovi %d" % game.chained
-        if game.variant == Trial.HUNT:
+        if game.variant >= Trial.HUNT:
             note = "Ribice %d / 4" % game.pack
         var time := ("%.2f" % game.finished_at).replace(".",",")
         _line("%d / %d   ·   %s s   ·   %s" % [game.index,game._total_jumps(),time,note],y+72,23)
+        return
+    if game.variant == Trial.PRACTICE and game.index == 0:
+        if game.state == Game.State.AIRBORNE:
+            _line("Spremi se za još jedan dodir…",y+50,27,Pal.CREAM,true)
+        else:
+            _line("1   ·   Šapa",y+30,28,Pal.AMBER,true)
+            _line("Kratko dodirni prizor za skok do ivice.",y+72,23)
         return
     var data := game.guide()
     if data.is_empty():
@@ -259,6 +282,19 @@
         hint = "Možeš pritisnuti i u letu."
     if flying and not game.buffered and game.variant >= 3:
         hint = "Sljedeći skok   ·   " + climb.to_lower() + ("   ·   ribica" if active_fish else "")
+    if data.has("dash") and not game.buffered:
+        if game.variant == Trial.PRACTICE:
+            hint = "2   ·   Drži duže i pusti na munji."
+        elif data.skip_fish:
+            hint = "Pusti na munji za zalet i ribicu."
+        else:
+            hint = "Pusti na munji da preskočiš krov."
+    elif game.variant == Trial.PRACTICE and game.dashes > 0 and not game.buffered and not flying and game.state != Game.State.CHARGING:
+        hint = "Uspjelo je! Nastavi ili probaj E+."
+    elif game._span == 2 and flying:
+        hint = "Mačji zalet!   ·   Već možeš držati."
+    elif game.variant >= Trial.SPRINT and game.score.streak == 2 and game.index+3 <= game._total_jumps() and hints and not flying:
+        hint = "Još jedan romb za zalet!"
     _line(hint,y+35,26,Pal.CREAM,true)
     var bx := 49.0
     var bw := w-2*bx
@@ -273,6 +309,17 @@
             var zone: PackedFloat32Array = prey.range
             UiDraw.round_rect(panel,Rect2(bx+bw*zone[0],by-13,bw*(zone[2]-zone[0]),26),7,Treat.MINT)
             Treat.draw(panel,Vector2(bx+bw*zone[1],by),minf(0.72,(zone[2]-zone[0])*bw/40.0),Pal.DEEP_NAVY)
+    if data.has("dash"):
+        var zone: PackedFloat32Array = data.dash
+        var hot: bool = data.amount >= zone[0] and data.amount <= zone[2]
+        var r := Rect2(bx+bw*zone[0],by-15,(zone[2]-zone[0])*bw,30)
+        UiDraw.round_rect(panel,r.grow(4),10,Pal.with_alpha(Pal.AMBER,0.36+0.13*sin(clock*7)))
+        UiDraw.round_rect(panel,r,8,Pal.CREAM if hot else Color("ffb041"))
+        _bolt(r.get_center(),12,Pal.DEEP_NAVY)
+        if hints and data.has("dash_fish") and game.variant != Trial.PRACTICE:
+            var fish: PackedFloat32Array = data.dash_fish
+            UiDraw.round_rect(panel,Rect2(bx+bw*fish[0],by-13,bw*(fish[2]-fish[0]),26),6,Treat.MINT)
+            Treat.draw(panel,Vector2(bx+bw*fish[1],by),minf(0.72,(fish[2]-fish[0])*bw/40.0),Pal.DEEP_NAVY)
     var px: float = bx + bw*data.amount
     if data.amount > 0:
         panel.draw_line(Vector2(bx,by),Vector2(px,by),Pal.CREAM,4,true)
@@ -299,9 +346,18 @@
         var pt := Vector2(cx+35+47*j,121)
         var full := game.pack > j
         Treat.draw(panel,pt,1.05,Treat.MINT if full else Pal.LAVENDER,full)
+    if game.variant >= Trial.SPRINT:
+        _abilities()
     if not game.started:
-        UiDraw.round_rect(panel,Rect2(cx-205,172,410,49),25,Pal.with_alpha(Pal.DEEP_NAVY,0.69))
-        _line("Donesi mačetu 3 od 4 ribice.",196,24,Treat.LIGHT,true)
+        var training := game.variant == Trial.PRACTICE
+        var first := "Uhvati ivicu pa preskoči krov." if training else "Donesi mačetu 3 od 4 ribice."
+        var two := game.variant >= Trial.SPRINT
+        UiDraw.round_rect(panel,Rect2(cx-248,172,496,(88 if training else 122) if two else 49),25,Pal.with_alpha(Pal.DEEP_NAVY,0.77))
+        _line(first,196,24,Treat.LIGHT,true)
+        if two:
+            _line("Na znak šape dodirni još jednom." if training else "Tri romba zaredom daju zalet.",232,22,Pal.AMBER,true)
+            if not training:
+                _line("Na ivici brzo dodirni za spas.",265,22,Pal.CREAM,true)
     if game.pack == 4:
         UiDraw.sparkle(panel,Vector2(cx+150,104),9.0,Pal.AMBER)
     if pickup_t < 0.52:
@@ -312,10 +368,23 @@
         Treat.draw(panel,p,1.12,Treat.MINT,true)
     if game.state not in [Game.State.TEETER,Game.State.FALLING] and game.index<total:
         var fish := game._flight_fish if game.state == Game.State.AIRBORNE else game.target_for(game.index,game.current_ground)
-        if not fish.is_empty():
-            var center := game.camera.world_to_view(Iso.project(fish.point,game._roof(game.index+1).geometry.elevation))
+        if not fish.is_empty() and not (game.variant == Trial.PRACTICE and game.index == 0):
+            var center := game.camera.world_to_view(Iso.project(fish.point,game._next_roof().elevation))
             if center.y > 215 and center.y<bottom-4 and (game.state != Game.State.AIRBORNE or game._flight_t < 0.77*game._flight_time):
                 Treat.mark(panel,center,clock)
+    if game._span == 2 and game.state == Game.State.AIRBORNE and game.fish_targets.has(game.index+1):
+        # Draw the skipped treat travelling up to meet the cat. Credit it only
+        # on a safe landing, through the same counter as a regular pickup.
+        var u := smoothstep(0.06,0.65,game._flight_t/game._flight_time)
+        if u < 1.0:
+            var origin := game.target_for(game.index,game._flight_from)
+            var start := game.camera.world_to_view(Iso.project(origin.point,game._roof(game.index+1).geometry.elevation))
+            var stop := game.camera.world_to_view(game.cat.position)-Vector2(0,23)
+            var icon := (start-Vector2(0,49)).lerp(stop,u)+Vector2(32.0,-46.0)*sin(u*PI)
+            var scale_f := 1.0-0.5*u
+            if icon.y > 220 and icon.y < bottom-25:
+                panel.draw_circle(icon,25.0*scale_f,Treat.DEEP,true,-1,true)
+                Treat.draw(panel,icon,scale_f,Treat.MINT,true)
     if game.kitten != null and game.kitten.visible:
         var pos := game.camera.world_to_view(game.kitten.position)
         var icon := pos - Vector2(0,90*game.camera.zoom+7+3*sin(clock*5.0))
@@ -324,3 +393,45 @@
         elif game.index+1>=total:
             panel.draw_circle(icon,23.0,Pal.DEEP_NAVY)
             Treat.draw(panel,icon,0.88,Treat.MINT,true)
+
+func _bolt(at: Vector2, r: float, col: Color) -> void:
+    var outline := PackedVector2Array()
+    for pt: Vector2 in [Vector2(0.48,-1),Vector2(-0.78,0.12),Vector2(-0.08,0.12),Vector2(-0.45,1),Vector2(0.8,-0.18),Vector2(0.11,-0.18)]:
+        outline.append(at+pt*r)
+    panel.draw_colored_polygon(outline,col)
+
+func _abilities() -> void:
+    panel.draw_string(Typo.ui_medium(),Vector2(21,41),"BODOVI",HORIZONTAL_ALIGNMENT_CENTER,148,19,Pal.AMBER)
+    var font_size := 40+roundi(5*hud._score_pop)
+    panel.draw_string(Typo.ui_semibold(),Vector2(21,83),str(game.score.score),HORIZONTAL_ALIGNMENT_CENTER,148,font_size,Pal.CREAM)
+    var left := Vector2(95,121)
+    var right := Vector2(size.x-95,121)
+    var dark := Pal.with_alpha(Pal.DEEP_NAVY,0.83)
+    var dim := Pal.with_alpha(Pal.LAVENDER,0.63)
+    var power := game.ready_to_dash or game._span == 2
+    UiDraw.round_rect(panel,Rect2(left-Vector2(69,26),Vector2(138,52)),26,dark)
+    _bolt(left-Vector2(41,0),16,Pal.AMBER if power else Pal.CREAM)
+    for i in 3:
+        UiDraw.diamond(panel,left+Vector2(-9+25*i,0),8.5,Pal.AMBER if power or i<game.score.streak else dim)
+    UiDraw.round_rect(panel,Rect2(right-Vector2(52,26),Vector2(104,52)),26,dark)
+    var col := dim if game.paw_used else Treat.MINT
+    UiDraw.paw(panel,right-Vector2(21,0),17,col)
+    panel.draw_string(Typo.ui_semibold(),right+Vector2(4,9),"×0" if game.paw_used else "×1",HORIZONTAL_ALIGNMENT_LEFT,48,24,col)
+
+func _save_prompt(y: float) -> void:
+    var remaining := clampf(1.0-game.state_time/game.save_time(),0.0,1.0)
+    var pt := game.camera.world_to_view(game.cat.position)
+    pt.y = clampf(pt.y-146,280,y-54)
+    pt.x = clampf(pt.x,166,size.x-166)
+    var col := Treat.MINT if remaining>0.37 else Pal.AMBER
+    var paws := game.camera.world_to_view(game._grip)
+    panel.draw_circle(paws,19+4*sin(clock*23),Pal.with_alpha(col,0.23),true,-1,true)
+    for offset in [-6,6]:
+        UiDraw.sparkle(panel,paws+Vector2(offset,0),6+1.8*sin(clock*20),col)
+    UiDraw.round_rect(panel,Rect2(pt-Vector2(151,36),Vector2(302,72)),35,Pal.DEEP_NAVY,col,3)
+    UiDraw.paw(panel,pt-Vector2(112,0),20,col)
+    panel.draw_arc(pt-Vector2(112,0),27,-PI*0.5,TAU*remaining-PI*0.5,48,col,4,true)
+    panel.draw_string(Typo.ui_semibold(),pt+Vector2(-77,10),"Dodirni odmah!",HORIZONTAL_ALIGNMENT_CENTER,208,26,col)
+    _line("Pusti pa odmah dodirni!" if game.input.is_held() else "Dodirni za spas!",y+34,30,col,true)
+    UiDraw.round_rect(panel,Rect2(49,y+67,size.x-98,15),7,Pal.TWILIGHT)
+    UiDraw.round_rect(panel,Rect2(49,y+67,maxf(15,(size.x-98)*remaining),15),7,col)
```

## zalet.gd

```diff
--- DE/zalet.gd
+++ E-plus/zalet.gd
@@ -0,0 +1,254 @@
+extends "res://mahala.gd"
+## E+ keeps the original physical hold times. A second landing interval
+## appears beyond the first roof when a three-perfect combo earns a leap.
+signal rescued
+const SPRINT := 5
+const PRACTICE := 6
+const SAVE_TIME := 0.45
+const PRACTICE_TIME := 0.75
+const HALF_ZONE := 0.16
+const LEAD := 0.30
+const TAIL := 0.30
+var ready_to_dash := false
+var paw_used := false
+var dashes := 0
+var _dash_offset := 0.0
+var _trail := PackedVector2Array()
+var _trail_layer := Node2D.new()
+var _trail_clock := 0.0
+var _grip := Vector2.ZERO
+var _pull := 0.0
+var _slip := Vector2.ZERO
+
+func _ready() -> void:
+    super._ready()
+    world.add_child(_trail_layer)
+    _trail_layer.z_index = 995
+    _trail_layer.draw.connect(_draw_trail)
+
+func begin(n: int, mode: int) -> void:
+    ready_to_dash = false
+    paw_used = false
+    dashes = 0
+    _pull = 0
+    _slip = Vector2.ZERO
+    _trail.clear()
+    _trail_layer.queue_redraw()
+    super.begin(n,mode)
+
+func _unlock_kitten() -> void:
+    if variant != PRACTICE:
+        super._unlock_kitten()
+
+func save_time() -> float:
+    return PRACTICE_TIME if variant == PRACTICE else SAVE_TIME
+
+func can_save() -> bool:
+    return variant >= SPRINT and not paw_used and state == State.TEETER and state_time < save_time()
+
+func _on_pressed() -> void:
+    if not _active or process_mode == PROCESS_MODE_DISABLED:
+        return
+    if can_save():
+        _save()
+        return
+    if state == State.AIRBORNE and (index+_span >= _total_jumps() or (variant == PRACTICE and index == 0)):
+        return
+    super._on_pressed()
+    if variant >= SPRINT and (preparing or state == State.CHARGING):
+        charge_timer.max_time = guide().get("limit",tuning.max_charge_time)
+
+func _on_released() -> void:
+    if _active and variant == PRACTICE and index == 0 and state == State.CHARGING:
+        # Aim just beyond the safe part of the first landing in training only.
+        charge_timer.release()
+        var d := _next_center_distance()-line_radius(0,current_ground)-0.20
+        _hold = tuning.charge_time_for_distance(d)*Hills.effort(jump_dh(0))
+        _launch_jump()
+        return
+    super._on_released()
+
+func _land_teeter(result: LandingEvaluator.LandingResult) -> void:
+    _flight_fish = {}
+    super._land_teeter(result)
+    if can_save():
+        finished_at = 0
+        # Hold the front paws on the lip while the hind legs swing below.
+        var center := Iso.project(_next_roof().landing_center,_flight_to_elevation)
+        var dir := _next_roof().landing_center.direction_to(_teeter_ground)
+        var boundary := Hills.boundary(_next_roof(),_next_roof().landing_center,dir)
+        _grip = Iso.project(_next_roof().landing_center+dir*boundary,_flight_to_elevation)
+        cat.facing = 1.0 if center.x >= _grip.x else -1.0
+        cat.set_state(Cat.State.FALLING)
+        shadow.amount = 0.0
+    elif variant >= SPRINT:
+        _start_fall(_teeter_ground,_teeter_out,_teeter_out)
+
+func _save() -> void:
+    paw_used = true
+    _grip = cat.position
+    _pull = 0.18
+    _impact_strength = 0.8
+    cat.rotation = 0.0
+    shadow.amount = 1
+    var safe := _next_roof().landing_rect.grow(-0.46)
+    var hit := LandingEvaluator.LandingResult.new()
+    hit.landing_ground = _landing_ground
+    hit.resolved_ground = _teeter_ground.clamp(safe.position,safe.end)
+    hit.outcome = LandingEvaluator.Outcome.NORMAL
+    last_landing = "RESCUED"
+    _failure_reason = ""
+    if variant == PRACTICE:
+        ready_to_dash = true
+    _land_success(hit)
+    fx.perfect(cat.position)
+    Audio.play_sfx("ui_confirm",0.0,-1.0,1.24)
+    rescued.emit()
+
+func _land_success(result: LandingEvaluator.LandingResult) -> void:
+    if _span == 2:
+        # Consume the intervening roof without inventing a second landing.
+        index += 1
+        _span = 1
+        dashes += 1
+        if last_landing != "RESCUED" and fish_targets.has(index):
+            pack += 1
+            var pt := Iso.project(result.resolved_ground,_flight_to_elevation)
+            fx.perfect(pt)
+            caught.emit(pack,pt)
+            Audio.play_sfx("ui_confirm",0.0,-2.0,1.12)
+    # Publish before the parent can consume an already buffered next jump.
+    if variant >= SPRINT:
+        if index + 3 > _total_jumps():
+            ready_to_dash = false
+        elif result.is_perfect() and score.streak == ScoreManager.STREAK_LENGTH-1:
+            ready_to_dash = true
+    super._land_success(result)
+
+func guide() -> Dictionary:
+    var g := super.guide()
+    if variant < SPRINT or g.is_empty():
+        return g
+    var i := int(g.jump)-1
+    if i+2 > _total_jumps():
+        return g
+    var flying := state == State.AIRBORNE
+    # The in-flight meter already refers to the following roof.
+    if not ready_to_dash:
+        if not flying or score.streak != ScoreManager.STREAK_LENGTH-1:
+            return g
+        if _landing_ground.distance_to(_next_roof().landing_center) > tuning.perfect_radius + 0.0001:
+            return g
+    var origin := _landing_ground if flying else current_ground
+    var normal := tuning.max_charge_time
+    var gate := float(g.bounds[4])*normal + 0.10
+    var center := gate+LEAD
+    var limit := maxf(normal,center+TAIL)
+    for j in g.bounds.size():
+        g.bounds[j] *= normal/limit
+    if not g.fish.is_empty():
+        for j in 3:
+            g.fish.range[j] *= normal/limit
+    g.limit = limit
+    g.gate = gate
+    g.center = center
+    g.reach = line_radius(i+1,origin)
+    g.dash = PackedFloat32Array([(center-HALF_ZONE)/limit,center/limit,(center+HALF_ZONE)/limit])
+    g.amount = charge_timer.held/limit if preparing or buffered or state == State.CHARGING else 0.0
+    var target := target_for(i+1,origin)
+    if not target.is_empty():
+        g.dash_fish = PackedFloat32Array()
+        for offset: float in [-target.radius,0.0,target.radius]:
+            g.dash_fish.append((center+HALF_ZONE*(target.offset+offset)/g.reach)/limit)
+    g.skip_fish = fish_targets.has(i+1)
+    return g
+
+func _launch_jump() -> void:
+    _pull = 0
+    if ready_to_dash:
+        var data := guide()
+        if data.has("dash") and _hold >= data.gate:
+            ready_to_dash = false
+            _span = 2
+            _dash_offset = (_hold-data.center)/HALF_ZONE*data.reach
+            _roof(index+1).set_jump_target(false)
+            _roof(index+2).set_jump_target(true)
+            _trail.clear()
+            _trail_clock = 0.0
+            Audio.play_sfx("perfect_combo",0.0,-3.0,1.35)
+    super._launch_jump()
+
+func _flight_solution() -> Vector4:
+    if _span == 1:
+        return super._flight_solution()
+    _flight_dist = maxf(0.6,_next_center_distance()+_dash_offset)
+    _landing_ground = _flight_from + _flight_dir*_flight_dist
+    var a := _roof(index).geometry
+    var b := _next_roof()
+    var mid := _roof(index+1).geometry
+    var peak := maxf(maxf(a.elevation,b.elevation),mid.elevation)+3.3
+    var duration := sqrt(2.0*(peak-a.elevation)/Hills.G)+sqrt(2.0*(peak-b.elevation)/Hills.G)
+    var rise := b.elevation-a.elevation
+    # A parabola is concave. Clearing both ends of the overlap clears
+    # the entire intervening rooftop, including on the steepest descents.
+    var rect := mid.def.top_rect_local()
+    var enter := 0.0
+    var leave := 1.0
+    for axis in 2:
+        var speed := _flight_dir[axis]*_flight_dist
+        var at := _flight_from[axis]-mid.center[axis]
+        if absf(speed) < 0.00001:
+            if at < rect.position[axis] or at > rect.end[axis]:
+                leave = -1
+        else:
+            var t0 := (rect.position[axis]-at)/speed
+            var t1 := (rect.end[axis]-at)/speed
+            enter = maxf(enter,minf(t0,t1))
+            leave = minf(leave,maxf(t0,t1))
+    if enter <= leave:
+        for f: float in [enter,leave]:
+            if f > 0.001 and f < 0.999:
+                var need := mid.elevation+0.32-a.elevation-rise*f
+                duration = maxf(duration,sqrt(maxf(0,2.0*need/(Hills.G*f*(1.0-f)))))
+    var up := duration*0.5+rise/(Hills.G*duration)
+    return Vector4(up,duration,Hills.height(a.elevation,up,up),b.elevation)
+
+func _process(delta: float) -> void:
+    var streaking := state == State.AIRBORNE and _span == 2
+    super._process(delta)
+    if variant < SPRINT or not _active:
+        return
+    if state == State.TEETER:
+        cat.rotation = (-0.26+0.1*sin(state_time*15.0))*cat.facing
+        cat.position = _grip-Vector2(21.0*cat.facing,-42).rotated(cat.rotation)
+        if not can_save():
+            var last := cat.position
+            cat.rotation = 0.0
+            _start_fall(_teeter_ground,_teeter_out,_teeter_out)
+            _slip = last-cat.position
+    if state == State.FALLING and not _slip.is_zero_approx():
+        cat.position += _slip
+        shadow.amount = 0
+    if _pull > 0:
+        _pull = maxf(0.0,_pull-delta)
+        var k := 1.0-_pull/0.18
+        cat.position = _grip.lerp(shadow.position,k)-Vector2(0,24.0*sin(PI*k))
+    if streaking or not _trail.is_empty():
+        _trail_clock += delta
+        if _trail_clock >= 1.0/60.0:
+            _trail_clock = fmod(_trail_clock,1.0/60.0)
+            if streaking:
+                _trail.append(cat.position - Vector2(0,30))
+            if _trail.size() > 18 or not streaking:
+                _trail.remove_at(0)
+            _trail_layer.queue_redraw()
+
+func _draw_trail() -> void:
+    for i in range(1,_trail.size()):
+        var t := float(i)/_trail.size()
+        var a := _trail[i-1]
+        var b := _trail[i]
+        _trail_layer.draw_line(a,b,Color(1.0,0.58,0.14,0.56*t),28*t,true)
+        _trail_layer.draw_line(a,b,Color(1.0,0.88,0.5,t),11*t,true)
+        if i%3 == 1:
+            UiDraw.sparkle(_trail_layer,a+Vector2(0,12 if i%2 else -11),4+4*t,Pal.AMBER)
```
