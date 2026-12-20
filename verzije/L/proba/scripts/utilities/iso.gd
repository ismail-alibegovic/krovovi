class_name Iso
extends RefCounted
## Isometric (2:1 dimetric) projection helpers.
##
## All gameplay happens in "ground" coordinates (u, v) measured in gameplay
## units, with heights in z units. Pixels are only produced here, so gameplay
## logic never depends on resolution, zoom or frame rate.

const UNIT := 46.0
const SLOPE := 0.55
const Z_SCALE := 50.0
const KY := UNIT * SLOPE * 0.5

## Project a ground position at height [param z] into world pixels.
static func project(ground: Vector2, z: float = 0.0) -> Vector2:
	return Vector2((ground.x - ground.y) * UNIT, (ground.x + ground.y) * KY - z * Z_SCALE)

## Inverse of [method project] for a known height.
static func unproject(screen: Vector2, z: float = 0.0) -> Vector2:
	var h := (screen.y + z * Z_SCALE) / KY
	var w := screen.x / UNIT
	return Vector2((h + w) * 0.5, (h - w) * 0.5)

## Screen-space direction of travel for a ground direction, normalised.
static func screen_dir(ground_dir: Vector2) -> Vector2:
	var p := project(ground_dir, 0.0)
	return p.normalized() if p.length_squared() > 0.000001 else Vector2.RIGHT
