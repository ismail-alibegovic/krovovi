class_name JourneyAtmosphere
extends Resource
## The look of one Journey level: sky, sun or moon, the light on the houses
## and a few quiet living details. Pure presentation: nothing here reaches
## the jump, landing, camera or score code. A level without an atmosphere
## keeps the shared Classic dusk.

enum Celestial { SUN, MOON }
## Ambient particles drawn over the street, never over the HUD.
enum Motes { NONE, DUST, FIREFLIES, SNOW, LEAVES, RAIN }
## Landmark silhouettes on the horizon band, in front of the far skyline.
enum Landmark { NONE, MINARETS, SEBILJ, HAGIA, GALATA, EIFFEL, SACRE_COEUR, NOTRE_DAME }
## The marker on the level's last rooftop.
enum Destination { LANTERN, LETTER }

## Short id used by tests and screenshots ("welcome", "golden", ...).
@export var mood: String = ""
## Sky gradient from the top of the screen to the horizon.
@export var sky_top: Color = Color("141d33")
@export var sky_mid: Color = Color("3a3f62")
@export var sky_horizon: Color = Color("e3a477")
@export var celestial: Celestial = Celestial.SUN
## Height of the sun/moon above the horizon, as a fraction of the screen.
@export_range(-0.05, 0.3) var celestial_height: float = 0.045
@export_range(0.0, 1.0) var celestial_x: float = 0.67
@export_range(0.4, 2.0) var celestial_scale: float = 1.0
@export var celestial_color: Color = Color("f4c77d")
## Visible stars (0 = none, 1 = the full night sky).
@export_range(0.0, 1.5) var stars: float = 0.6
@export_range(0.0, 1.5) var clouds: float = 1.0
@export var cloud_tint: Color = Color(1, 1, 1, 0)
@export_range(0, 4) var birds: int = 4
## Multiplied over the rooftops, the cat and the street: the light of the hour.
@export var world_grade: Color = Color(1, 1, 1, 1)
## Colour the far houses fade into (Game's roof haze).
@export var haze: Color = Color(0.36, 0.33, 0.43, 1.0)
## Multiplied over the far city skyline.
@export var skyline_grade: Color = Color(1, 1, 1, 1)
@export var motes: Motes = Motes.NONE
@export_range(0, 64) var mote_count: int = 0
@export var landmark: Landmark = Landmark.NONE
@export var destination: Destination = Destination.LANTERN
