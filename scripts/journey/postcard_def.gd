class_name PostcardDef
extends Resource
## One collectible postcard, as data: the city lettering, the letter on the
## back, the stamp and postmark, and its picture. A dedicated painted
## [member illustration] is used when present; until then PostcardView
## composes a vista from the city's painted skyline art and the player's cat.

enum Motif { SEBILJ, MINARET, DOME, TOWER }

@export var id: String = ""
@export var city: String = "sarajevo"
## "Greetings from" line, the big city lettering and the letter text.
@export var greeting_key: String = ""
@export var city_key: String = ""
@export var title_key: String = ""
@export var letter_key: String = ""
@export var from_key: String = ""
## Postmark line, e.g. "SARAJEVO · BAŠČARŠIJA".
@export var postmark_key: String = ""
@export var stamp_value: String = "25"
@export var stamp_motif: Motif = Motif.SEBILJ
@export var stamp_color: Color = Color("b86c52")
## Dedicated painted front picture (3:2). Optional.
@export var illustration: Texture2D
## Colours of the composed vista when there is no illustration.
@export var sky_top: Color = Color("1a2347")
@export var sky_horizon: Color = Color("d98e6e")
@export var moon: bool = true
