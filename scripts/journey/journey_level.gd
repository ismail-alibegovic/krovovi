class_name JourneyLevel
extends Resource
## One handcrafted Journey level: a [RouteDef] built from the shared rooftop
## designs, three star objectives, optional cosmetic façades per step and an
## optional postcard reward. Gameplay reads only [member route]; everything
## else is presentation or progression. [member facades] paints the Sarajevo
## façades; Istanbul and Paris dress their roofs with the city's own façades
## from [CollectionCatalog.dress_roof].

@export var id: StringName = &"sarajevo_01"
@export var city: String = "sarajevo"
## 1-based position inside the city chapter (1..20).
@export_range(1, 20) var number: int = 1
## Localization keys for the level name and its one-line story.
@export var title_key: String = ""
@export var story_key: String = ""
@export var route: RouteDef
## Exactly three objectives; objective 0 is always COMPLETE.
@export var objectives: Array[JourneyObjective] = []
## Rooftop.SarajevoFacade value per route step (cosmetic only; missing = NONE).
@export var facades: PackedInt32Array = PackedInt32Array()
## Uses the same gentler rim on the first two jumps as the Classic route's
## opening (Game.EARLY_EDGE_RELIEF). Reuses existing tuning; adds none.
@export var intro_relief: bool = false
## Chapter milestone: celebrated on the chapter path and in the journal.
@export var milestone: bool = false
## The light, sky and living details of the level (null = Classic dusk).
@export var atmosphere: JourneyAtmosphere
## Postcard id unlocked the first time the level is completed ("" = none).
@export var reward_postcard: String = ""


func jump_count() -> int:
	return route.jump_count() if route != null else 0


func facade_for(step_index: int) -> int:
	return facades[step_index] if step_index >= 0 and step_index < facades.size() else 0


## Best possible score: every landing perfect, plus the streak bonus on every
## third consecutive perfect (see ScoreManager).
func max_score() -> int:
	var jumps := jump_count()
	return jumps * ScoreManager.POINTS_PERFECT + int(jumps / ScoreManager.STREAK_LENGTH) * ScoreManager.POINTS_STREAK_BONUS


## Which of the three objectives a run met, as booleans.
func evaluate(run: Dictionary) -> Array[bool]:
	var met: Array[bool] = []
	for objective in objectives:
		met.append(objective != null and objective.is_met(run))
	return met


func title() -> String:
	return Loc.t(title_key)


func story() -> String:
	return Loc.t(story_key)
