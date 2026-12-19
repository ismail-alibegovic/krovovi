extends "res://scripts/gameplay/city_skyline.gd"
## Sarajevo's far horizon; parent is the Backdrop.
##
## The valley skyline rendered in Blender (tools/art/skylines.py: mountains
## on both sides, mahala houses climbing the slopes, minarets, a domed mosque,
## a clock tower and a twin-towered church), drawn by the shared skyline code.
## Kept as its own script so Main can create it up front under a stable name;
## its textures still load only when Sarajevo is played.


func _init() -> void:
	city = "sarajevo"
