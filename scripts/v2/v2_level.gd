class_name V2Level
extends RefCounted
## Hand-authored KROVOVI 2.0 level with deterministic geometry builder,
## diamond branch convergence, collectibles, interactive lanterns, and full
## geometric validation against live JumpTuning.

const ROOF_PATHS := {
	"terracotta_wide": "res://resources/rooftops/terracotta_wide.tres",
	"terracotta_small": "res://resources/rooftops/terracotta_small.tres",
	"townhouse": "res://resources/rooftops/townhouse.tres",
	"flat_chimney": "res://resources/rooftops/flat_chimney.tres",
	"garden": "res://resources/rooftops/garden.tres",
	"skylight_hall": "res://resources/rooftops/skylight_hall.tres",
	"old_tower": "res://resources/rooftops/old_tower.tres",
}

const COLLECT_RADIUS := 0.95
const BRANCH_SAFETY := 0.16

static var _roof_cache: Dictionary = {}

var id: String = ""
var number: int = 1
var city: String = "sarajevo"
var title_key: String = ""
var story_key: String = ""
var mechanic_key: String = ""
var memory_key: String = ""
var keepsake_id: String = ""
var milestone: bool = false
var intro_onboarding: bool = false
var is_night_bazaar: bool = false
var sebilj_finale: bool = false
var atmosphere: JourneyAtmosphere
var steps: Array[V2Step] = []
var objectives: Array[V2Objective] = []


static func load_roof_def(roof_id: String) -> RooftopDef:
	if not _roof_cache.has(roof_id):
		var path: String = ROOF_PATHS.get(roof_id, ROOF_PATHS["terracotta_wide"])
		_roof_cache[roof_id] = load(path) as RooftopDef
	return _roof_cache[roof_id]


func title() -> String:
	return Loc.t(title_key)


func story() -> String:
	return Loc.t(story_key)


func mechanic_label() -> String:
	return Loc.t(mechanic_key)


func jump_count() -> int:
	return maxi(steps.size() - 1, 0)


func total_collectibles() -> int:
	var n := 0
	for s in steps:
		if s.has_collectible:
			n += 1
	return n


func total_lanterns() -> int:
	var n := 0
	for s in steps:
		if s.has_lantern:
			n += 1
	return n


func total_branches() -> int:
	var n := 0
	for s in steps:
		if s.has_branch:
			n += 1
	return n


## Builds the complete deterministic layout of all primary and alternate roofs.
## Returns:
## { "primary": Array[RooftopGeometry],
##   "alt": Dictionary (step_index -> RooftopGeometry),
##   "collectibles": Array[Dictionary],
##   "lanterns": Array[Dictionary] }
func build_layout() -> Dictionary:
	var primary: Array[RooftopGeometry] = []
	var alt: Dictionary = {}
	var collectibles: Array[Dictionary] = []
	var lanterns: Array[Dictionary] = []

	var prev_anchor := Vector2.ZERO
	var prev_was_branch := false
	var prev_branch_origin := Vector2.ZERO
	var prev_dx := Vector2.ZERO
	var prev_dy := Vector2.ZERO

	for i in steps.size():
		var step := steps[i]
		var def := load_roof_def(step.rooftop_id)
		var pos := Vector2.ZERO
		if i == 0:
			pos = Vector2.ZERO
			prev_was_branch = false
		elif prev_was_branch:
			# Diamond convergence roof: sits at origin + dx_primary + dy_alt so BOTH
			# the Safe roof and the Risk/Shortcut roof jump into it along pure cardinal axes!
			pos = prev_branch_origin + prev_dx + prev_dy
			prev_was_branch = false
		else:
			var prev_geo := primary[i - 1]
			var dir := Vector2(step.direction)
			var dist := prev_geo.def.half_extent(step.direction) + step.gap + def.half_extent(step.direction)
			pos = prev_geo.center + dir * dist
			if step.has_branch:
				var alt_def := load_roof_def(step.alt_rooftop_id)
				var adir := step.alt_direction()
				var adist := prev_geo.def.half_extent(adir) + step.alt_gap + alt_def.half_extent(adir)
				var alt_pos := prev_geo.center + Vector2(adir) * adist
				var alt_geo := RooftopGeometry.new(alt_def, alt_pos, i, step.alt_elevation)
				alt[i] = alt_geo
				prev_was_branch = true
				prev_branch_origin = prev_geo.center
				prev_dx = dir * dist
				prev_dy = Vector2(adir) * adist

		var geo := RooftopGeometry.new(def, pos, i, step.elevation)
		primary.append(geo)
		prev_anchor = pos

		if step.has_collectible:
			var on_alt := step.collectible_on_alt and alt.has(i)
			var host: RooftopGeometry = alt[i] if on_alt else geo
			var cpos := host.landing_center + step.collectible_offset
			collectibles.append({
				"id": "%s_c%d" % [id, i],
				"step_index": i,
				"on_alt": on_alt,
				"ground": cpos,
				"elevation": host.elevation,
				"flow_bonus": step.collectible_flow_bonus,
				"collected": false,
			})

		if step.has_lantern:
			var l_on_alt := step.lantern_on_alt and alt.has(i)
			var lhost: RooftopGeometry = alt[i] if l_on_alt else geo
			# Place lantern along the back edge of the roof so it frames the space
			# without ever occluding the cat or landing surface.
			var back_ground := lhost.center + Vector2(-lhost.def.width * 0.34, -lhost.def.depth * 0.34)
			lanterns.append({
				"id": "%s_l%d" % [id, i],
				"step_index": i,
				"on_alt": l_on_alt,
				"ground": back_ground,
				"elevation": lhost.elevation,
				"color": step.lantern_color,
				"lit": false,
			})

	return {
		"primary": primary,
		"alt": alt,
		"collectibles": collectibles,
		"lanterns": lanterns,
	}


func evaluate(run: Dictionary) -> Array[bool]:
	var out: Array[bool] = []
	for obj in objectives:
		out.append(obj.is_met(run))
	return out


## Validates every primary jump, every branch jump, every convergence jump from
## every legal landing point on the preceding roof, checks zero rooftop overlaps,
## checks collectible bounds, and checks that all objectives are attainable.
func validate(tuning: JumpTuning) -> PackedStringArray:
	var warnings := PackedStringArray()
	var layout := build_layout()
	var primary: Array[RooftopGeometry] = layout.primary
	var alt: Dictionary = layout.alt
	if primary.size() < 2:
		warnings.append("%s: level has fewer than 2 roofs." % id)
		return warnings

	# 1. Validate every transition (primary and branched) from every legal point
	#    inside the preceding roof's landing rectangle.
	for i in range(1, primary.size()):
		var prev_candidates: Array[RooftopGeometry] = [primary[i - 1]]
		if alt.has(i - 1):
			prev_candidates.append(alt[i - 1] as RooftopGeometry)
		var next_candidates: Array[RooftopGeometry] = [primary[i]]
		if alt.has(i):
			next_candidates.append(alt[i] as RooftopGeometry)

		for a in prev_candidates:
			for b in next_candidates:
				var err := _validate_jump_pair(a, b, tuning, i)
				if err != "":
					warnings.append("%s step %d: %s" % [id, i, err])

	# 2. Check no two roofs overlap (primary + alt combined).
	var all_roofs: Array[RooftopGeometry] = []
	all_roofs.append_array(primary)
	for k in alt.keys():
		all_roofs.append(alt[k] as RooftopGeometry)
	for i in all_roofs.size():
		var ra := _footprint_rect(all_roofs[i])
		for j in range(i + 1, all_roofs.size()):
			var rb := _footprint_rect(all_roofs[j])
			if ra.grow(-0.02).intersects(rb.grow(-0.02)):
				warnings.append("%s: roof overlap between step %d and step %d." % [id, all_roofs[i].step_index, all_roofs[j].step_index])

	# 3. Validate collectibles sit safely inside their host roof's landing_rect.
	for c: Dictionary in layout.collectibles:
		var si: int = int(c.step_index)
		var host: RooftopGeometry = alt[si] if bool(c.on_alt) else primary[si]
		var safe := host.landing_rect.grow(-tuning.edge_safe)
		if not safe.has_point(c.ground as Vector2):
			warnings.append("%s step %d: collectible at %s lies outside safe landing rect %s." % [id, si, c.ground, safe])

	# 4. Validate objectives are theoretically attainable.
	if objectives.size() != 3:
		warnings.append("%s: expected 3 objectives, got %d." % [id, objectives.size()])
	var jumps := jump_count()
	# Max score: 2 per perfect + 3 per triple + Flow Surge bonus (+2/+3 from streak >= 3)
	var max_score := 0
	var flow := RoofFlow.new()
	var sm := ScoreManager.new()
	for _j in jumps:
		var r := sm.register_landing(true)
		var fr := flow.register_landing(true)
		max_score += int(r.gained) + int(fr.surge_bonus)
	for oi in objectives.size():
		var obj := objectives[oi]
		match obj.kind:
			V2Objective.Kind.SCORE_AT_LEAST:
				if obj.target > max_score:
					warnings.append("%s obj %d: score target %d exceeds max %d." % [id, oi, obj.target, max_score])
			V2Objective.Kind.PERFECTS_AT_LEAST:
				if obj.target > jumps:
					warnings.append("%s obj %d: perfects target %d exceeds jumps %d." % [id, oi, obj.target, jumps])
			V2Objective.Kind.COLLECT_AT_LEAST:
				if obj.target > total_collectibles():
					warnings.append("%s obj %d: collectible target %d exceeds %d." % [id, oi, obj.target, total_collectibles()])
			V2Objective.Kind.FLOW_STREAK_AT_LEAST:
				if obj.target > jumps:
					warnings.append("%s obj %d: flow target %d exceeds jumps %d." % [id, oi, obj.target, jumps])
			V2Objective.Kind.BRANCH_TAKEN:
				if obj.target > total_branches():
					warnings.append("%s obj %d: branch target %d exceeds %d." % [id, oi, obj.target, total_branches()])
			V2Objective.Kind.LANTERNS_LIT:
				if obj.target > total_lanterns():
					warnings.append("%s obj %d: lantern target %d exceeds %d." % [id, oi, obj.target, total_lanterns()])

	return warnings


static func _footprint_rect(geo: RooftopGeometry) -> Rect2:
	var sz := Vector2(geo.def.width, geo.def.depth)
	return Rect2(geo.center - sz * 0.5, sz)


static func _validate_jump_pair(a: RooftopGeometry, b: RooftopGeometry, tuning: JumpTuning, step_i: int) -> String:
	var r := a.landing_rect
	var c := b.landing_center
	var nearest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	var farthest := Vector2(maxf(absf(c.x - r.position.x), absf(c.x - r.end.x)), maxf(absf(c.y - r.position.y), absf(c.y - r.end.y)))
	var d_min := nearest.distance_to(c)
	var d_max := farthest.length()
	var margin := tuning.perfect_radius + BRANCH_SAFETY
	if d_min < tuning.min_distance + margin:
		return "too close from front edge (min=%.2f, need>=%.2f)" % [d_min, tuning.min_distance + margin]
	if d_max > tuning.max_distance - margin:
		return "too far from back corner (max=%.2f, limit=%.2f)" % [d_max, tuning.max_distance - margin]
	var half := minf(b.landing_rect.size.x, b.landing_rect.size.y) * 0.5
	if half < tuning.perfect_radius + tuning.edge_safe:
		return "target landing rect too narrow (half=%.2f)" % half
	# Check positive gap between footprints.
	var ra := _footprint_rect(a)
	var rb := _footprint_rect(b)
	if ra.grow(0.15).intersects(rb):
		return "insufficient visual gap between roofs at step %d" % step_i
	return ""
