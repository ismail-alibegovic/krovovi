class_name KrovoviRewardFlow
extends Node
## Tokenized local display transaction. Close alone never earns a reward.
signal settled(context: String, placement: String, earned: bool, reason: String)
signal state_changed
const REQUEST_TIMEOUT_MS := 30000
const SHOW_TIMEOUT_MS := 120000
const CLOSE_GRACE_MS := 350
const NEVER := -3600000
const PLACEMENTS := ["revive","double","daily_double","free_coins","trial","cosmetic","challenge","interstitial"]
var provider: KrovoviAdProvider
var allowed := false
var interstitials := false # Shipping configuration always disabled.
var busy := false
var _token := 0
var _placement := ""
var _context := ""
var _shown := false
var _earned := false
var _closed := false
var _deadline := 0
var policy := KrovoviOfferPolicy.new()
var _last_interstitial := NEVER
var _last_reward := NEVER
var impressions := 0
var metrics: Dictionary = {}
var _interstitial_count := 0
var now_ms: Callable = func(): return Time.get_ticks_msec()
var _master := -1
var _previous_mute := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_provider(next: KrovoviAdProvider) -> void:
	if busy:
		cancel()
	if is_instance_valid(provider):
		if provider.ad_event.is_connected(_on_event):
			provider.ad_event.disconnect(_on_event)
		provider.queue_free()
	provider = next
	if is_instance_valid(provider):
		add_child(provider)
		provider.ad_event.connect(_on_event)


func can_offer(placement: String) -> bool:
	return allowed and not busy and impressions < policy.max_ads and (placement == "interstitial" or policy.rewarded) and placement in PLACEMENTS and is_instance_valid(provider) and provider.permits_requests and provider.is_ready(placement)


func can_interstitial(session_ms: int, rounds: int, natural_break: bool) -> bool:
	return interstitials and policy.allows_break(session_ms,rounds,natural_break,int(now_ms.call()),_last_interstitial,_last_reward,_interstitial_count,impressions) and can_offer("interstitial")


func request(context: String, placement: String, custom_data: String = "", session_ms: int = 0, rounds: int = 0, natural_break: bool = false) -> bool:
	if context.is_empty() or (placement == "interstitial" and not can_interstitial(session_ms,rounds,natural_break)) or not can_offer(placement):
		return false
	_count(placement,"requests")
	_token += 1
	_context = context
	_placement = placement
	_shown = false
	_earned = false
	_closed = false
	_deadline = int(now_ms.call()) + REQUEST_TIMEOUT_MS
	busy = true
	_master = AudioServer.get_bus_index("Master")
	if _master >= 0:
		_previous_mute = AudioServer.is_bus_mute(_master)
		AudioServer.set_bus_mute(_master,true)
	state_changed.emit()
	provider.show_test(placement,_token,custom_data)
	return true


func cancel() -> void:
	if not busy:
		return
	var cancel_token := _token
	_finish(false,"cancelled")
	if is_instance_valid(provider):
		provider.cancel(cancel_token)


func _process(_delta: float) -> void:
	tick()


func tick() -> void:
	if not busy:
		return
	if not allowed:
		cancel()
	elif int(now_ms.call()) >= _deadline:
		if _closed:
			_finish(false,"closed")
		else:
			cancel()
			# Signal carries cancelled; timeout never grants a reward.


func _on_event(token: int, event: String) -> void:
	if not busy or token != _token:
		return
	if int(now_ms.call()) >= _deadline or not allowed:
		tick()
		return
	match event:
		"shown":
			if not _shown and not _closed:
				_shown = true
				impressions += 1
				_count(_placement,"impressions")
				if _placement != "interstitial":
					_last_reward = int(now_ms.call())
				_deadline = int(now_ms.call())+SHOW_TIMEOUT_MS
				if _placement == "interstitial":
					_last_interstitial = int(now_ms.call())
					_interstitial_count += 1
		"earned":
			if _shown and _placement != "interstitial":
				_earned = true
				if _closed:
					_finish(true,"earned")
		"closed":
			if not _shown:
				_finish(false,"closed")
			elif _earned:
				_finish(true,"earned")
			elif _placement == "interstitial":
				_finish(false,"closed")
			elif not _closed:
				_closed = true
				_deadline = int(now_ms.call())+CLOSE_GRACE_MS
		"no_fill","error":
			_count(_placement,event)
			_finish(false,event)


func _finish(granted: bool, reason: String) -> void:
	var ctx := _context
	var placement := _placement
	if granted:
		_count(placement,"completed")
	busy = false
	_context = ""
	if _master >= 0:
		AudioServer.set_bus_mute(_master,_previous_mute)
		_master = -1
	state_changed.emit()
	settled.emit(ctx,placement,granted,reason)


func _exit_tree() -> void:
	if _master >= 0:
		AudioServer.set_bus_mute(_master,_previous_mute)


func _count(placement: String, event: String) -> void:
	var key := placement + ":" + event
	metrics[key] = int(metrics.get(key, 0)) + 1
