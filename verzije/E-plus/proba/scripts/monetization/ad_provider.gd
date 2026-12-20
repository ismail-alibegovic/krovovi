class_name KrovoviAdProvider
extends Node
## A provider never grants game rewards. Events must carry the request token.
signal ad_event(token: int, event: String)
var permits_requests := false


func is_ready(_placement: String) -> bool:
	return false


func show_test(_placement: String, _token: int, _custom_data: String = "") -> void:
	pass


func cancel(_token: int) -> void:
	pass
