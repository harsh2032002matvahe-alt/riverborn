extends Node

## Optional rewarded-ad interface (Autoload: AdService).
## No forced ads, no interstitials, no pay-to-win.
## In prototype mode, this simulates a short optional reward grant offline.
## To wire real AdMob on Android later, replace _run_mock_ad() with your
## Poing/Godot AdMob rewarded-ad callback.

signal rewarded_ad_started
signal rewarded_ad_completed(reward_id: String)
signal rewarded_ad_failed(reason: String)

var _busy: bool = false


func is_busy() -> bool:
	return _busy


func request_rewarded_ad(reward_id: String = "rain_blessing") -> void:
	if _busy:
		return
	_busy = true
	rewarded_ad_started.emit()
	await _run_mock_ad(reward_id)


func _run_mock_ad(reward_id: String) -> void:
	# Short gentle pause simulating an optional opt-in reward screen.
	await get_tree().create_timer(1.2).timeout
	_busy = false
	if reward_id == "rain_blessing":
		GameState.grant_ad_boost()
	rewarded_ad_completed.emit(reward_id)
