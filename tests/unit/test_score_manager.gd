extends TestCase
## ScoreManager: normal +1, perfect +2, three-in-a-row bonus +3, streak reset.

var sm: ScoreManager


func setup() -> void:
	sm = ScoreManager.new()


func test_constants() -> void:
	check_eq(ScoreManager.POINTS_NORMAL, 1)
	check_eq(ScoreManager.POINTS_PERFECT, 2)
	check_eq(ScoreManager.POINTS_STREAK_BONUS, 3)
	check_eq(ScoreManager.STREAK_LENGTH, 3)


func test_normal_landing_scores_one() -> void:
	var r := sm.register_landing(false)
	check_eq(r["gained"], 1)
	check_eq(r["bonus"], 0)
	check_eq(sm.score, 1)
	check_eq(sm.current_streak(), 0)


func test_perfect_landing_scores_two() -> void:
	var r := sm.register_landing(true)
	check_eq(r["gained"], 2)
	check_eq(r["base"], 2)
	check_eq(r["bonus"], 0)
	check_eq(sm.score, 2)
	check_eq(sm.current_streak(), 1)


func test_three_consecutive_perfects_give_bonus_and_reset_streak() -> void:
	var r1 := sm.register_landing(true)
	var r2 := sm.register_landing(true)
	var r3 := sm.register_landing(true)
	check_eq(r1["gained"], 2)
	check_eq(r2["gained"], 2)
	check_eq(r3["gained"], 5, "third perfect: +2 and +3 bonus")
	check_eq(r3["streak_bonus"], true)
	check_eq(r3["bonus"], 3)
	check_eq(sm.score, 9)
	check_eq(sm.current_streak(), 0, "streak counter resets after the bonus")
	# A fourth perfect starts a new streak with no bonus.
	var r4 := sm.register_landing(true)
	check_eq(r4["gained"], 2)
	check_eq(r4["streak_bonus"], false)
	check_eq(sm.current_streak(), 1)


func test_normal_landing_resets_the_perfect_streak() -> void:
	sm.register_landing(true)
	sm.register_landing(true)
	check_eq(sm.current_streak(), 2)
	var r := sm.register_landing(false)
	check_eq(r["streak_after"], 0)
	check_eq(sm.current_streak(), 0)
	sm.register_landing(true)
	sm.register_landing(true)
	var third := sm.register_landing(true)
	check(third["streak_bonus"], "P,P,N,P,P,P should still trigger a bonus on the sixth landing")
	check_eq(sm.score, 2 + 2 + 1 + 2 + 2 + 5)


func test_six_perfects_trigger_two_bonuses() -> void:
	for i in 6:
		sm.register_landing(true)
	check_eq(sm.score, 6 * 2 + 2 * 3)
	check_eq(sm.perfects, 6)


func test_six_perfects_with_bonus_is_18() -> void:
	for i in 6:
		sm.register_landing(true)
	check_eq(sm.score, 18)


func test_reset_clears_everything() -> void:
	sm.register_landing(true)
	sm.register_landing(false)
	sm.reset()
	check_eq(sm.score, 0)
	check_eq(sm.current_streak(), 0)
	check_eq(sm.perfects, 0)
	check_eq(sm.normals, 0)


func test_perfect_run_of_twelve_jumps_scores_36() -> void:
	# 12 perfect landings: 12 * 2 points + 4 streak bonuses * 3 points = 36.
	for i in 12:
		sm.register_landing(true)
	check_eq(sm.score, 36, "maximum possible score of the 12-jump route")


func test_worst_case_run_scores_twelve() -> void:
	for i in 12:
		sm.register_landing(false)
	check_eq(sm.score, 12, "all normal landings")
