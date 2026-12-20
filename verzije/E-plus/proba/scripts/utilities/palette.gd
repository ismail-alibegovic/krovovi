class_name Pal
extends RefCounted
## The controlled KROVOVI colour palette plus small mixing helpers.
## Every colour used by the game is derived from these seven anchors.

const MIDNIGHT := Color("18243B")
const TWILIGHT := Color("344563")
const LAVENDER := Color("777994")
const TERRACOTTA := Color("B86C52")
const AMBER := Color("F4C77D")
const CREAM := Color("F4E9D7")
const CHARCOAL := Color("202127")

## Additional derived tones used by the environment art.
const DEEP_NAVY := Color("111A2E")
const DUSK_ROSE := Color("D98E6E")
const TILE_DARK := Color("8E4F3C")
const TILE_LIGHT := Color("D2906F")
const STONE := Color("C9B79E")
const STONE_DARK := Color("8F7F70")
const SAGE := Color("6F8468")
const SAGE_DARK := Color("4E6352")
const PLUM := Color("8E86B0")


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


static func shade(c: Color, amount: float) -> Color:
	## Positive amount lightens toward cream, negative darkens toward midnight.
	if amount >= 0.0:
		return c.lerp(CREAM, amount)
	return c.lerp(MIDNIGHT, -amount)


static func alpha_mul(c: Color, m: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * m)
