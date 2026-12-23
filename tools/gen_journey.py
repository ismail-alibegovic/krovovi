#!/usr/bin/env python3
"""Generate the Journey chapters (3 cities x 20 levels) and their locale strings.

Every route is built from the shipped rooftop designs and validated here with
the same geometry the game and tests use (RouteManager.validate, plus the
"perfect from any safe landing" check and the no-overlap check). Levels 1-4 of
Sarajevo and level 5's handcrafted route are kept as authored; the rest are
seeded, deterministic, and safe to regenerate.

Usage: python3 tools/gen_journey.py [--check]
  --check  validate and print a summary without writing any files
"""
import json
import math
import os
import random
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# ---------------------------------------------------------------------------
# Rooftop geometry (resources/rooftops/*.tres)
# ---------------------------------------------------------------------------
ROOFS = {
    "terracotta_wide": (5.2, 3.8, 0.0, 0.0),
    "garden": (4.6, 4.2, 0.95, 0.95),
    "flat_chimney": (3.6, 3.4, 0.8, 0.8),
    "old_tower": (3.0, 3.0, 0.3, 0.3),
    "skylight_hall": (5.0, 3.8, 1.0, 1.0),
    "terracotta_small": (3.0, 3.4, 0.0, 0.0),
    "townhouse": (2.5, 4.6, 0.0, 0.0),
}
# Synchronized directly with resources/tuning/jump_tuning.tres (fallback defaults match shipped resource)
def _load_live_tuning():
    vals = {
        "max_charge_time": 1.4,
        "min_distance": 1.0,
        "max_distance": 10.0,
        "charge_exponent": 1.06,
        "perfect_radius": 0.6,
        "edge_safe": 0.18,
    }
    tres_path = os.path.join(ROOT, "resources", "tuning", "jump_tuning.tres")
    if os.path.isfile(tres_path):
        with open(tres_path, "r", encoding="utf-8") as fh:
            for line in fh:
                if "=" in line:
                    k, v = [p.strip() for p in line.split("=", 1)]
                    if k in vals:
                        try:
                            vals[k] = float(v)
                        except ValueError:
                            pass
    return vals

_TUNING = _load_live_tuning()
MAX_CHARGE = _TUNING["max_charge_time"]
MIN_DIST = _TUNING["min_distance"]
MAX_DIST = _TUNING["max_distance"]
EXPONENT = _TUNING["charge_exponent"]
PERFECT_R = _TUNING["perfect_radius"]
EDGE_SAFE = _TUNING["edge_safe"]

CITY_ORDER = ["sarajevo", "istanbul", "paris"]
SLOTS = 20
MILESTONES = {5, 10, 15, 20}
JUMPS_BY_LEVEL = [6, 8, 10, 12, 10, 11, 12, 13, 14, 14, 13, 14, 15, 16, 15, 16, 17, 18, 16, 10]

BIG = ["terracotta_wide", "garden", "skylight_hall", "flat_chimney"]
SMALL = ["old_tower", "terracotta_small", "townhouse"]
ALL = list(ROOFS.keys())

FACADE_OF = {
    "terracotta_wide": 1, "garden": 1, "flat_chimney": 2, "townhouse": 3,
    "terracotta_small": 4, "skylight_hall": 5, "old_tower": 0,
}

# ---------------------------------------------------------------------------
# Content: title / story / memory per level, in English and Bosnian
# ---------------------------------------------------------------------------
# (title_en, title_bs, story_en, story_bs, memory_en, memory_bs)
SARAJEVO = [
    ("First Paws", "Prve šape",
     "Short hops across the old roofs. Hold, release, land.",
     "Kratki skokovi preko starih krovova. Drži, pusti, doskoči.",
     "First Paws: warm tiles, a short hop, and the whole valley below.",
     "Prve šape: topli crijepovi, kratak skok i cijela dolina ispod."),
    ("Above the Mahala", "Iznad mahale",
     "Narrow houses and wide ones, shoulder to shoulder.",
     "Uske i široke kuće, rame uz rame.",
     "Above the Mahala: wooden balconies close enough to touch.",
     "Iznad mahale: drveni doksati tako blizu da ih možeš dotaći."),
    ("Golden Hour", "Zlatni sat",
     "The sun leans low over the valley. Try for three Perfect landings.",
     "Sunce se spušta nad dolinom. Pokušaj tri savršena doskoka.",
     "Golden Hour: the roofs turned to honey for a few minutes.",
     "Zlatni sat: krovovi su na nekoliko minuta postali med."),
    ("Between the Minarets", "Između munara",
     "Short gaps, long gaps. Read every jump.",
     "Kratki razmaci, dugi razmaci. Pročitaj svaki skok.",
     "Between the Minarets: short, long, short. The gaps have a rhythm.",
     "Između munara: kratko, dugo, kratko. Razmaci imaju svoj ritam."),
    ("Lanterns over Baščaršija", "Fenjeri nad Baščaršijom",
     "Copper lanterns wake above the bazaar as the roofs turn to dusk.",
     "Bakreni fenjeri se pale nad čaršijom dok krovovi tonu u sumrak.",
     "Lanterns over Baščaršija: the bazaar glowed like a handful of embers.",
     "Fenjeri nad Baščaršijom: čaršija je svjetlucala kao pregršt žara."),
    ("Morning Kites", "Jutarnji zmajevi",
     "Wide tiles and an easy breeze. Find your rhythm before the city wakes.",
     "Široki crijepovi i blag povjetarac. Nađi ritam prije nego se grad probudi.",
     "Morning Kites: a paper kite danced from rooftop to rooftop.",
     "Jutarnji zmajevi: papirnati zmaj je plesao s krova na krov."),
    ("The Coppersmith's Lane", "Kazandžijska ulica",
     "Narrow chimneys shoulder to shoulder; mind the small roofs.",
     "Uske dimnjačke kuće rame uz rame; pazi na male krovove.",
     "The Coppersmith's Lane: hammers kept time somewhere below.",
     "Kazandžijska ulica: čekići su negdje ispod držali ritam."),
    ("Rose Dawn", "Ružičasta zora",
     "A pink sky over the hills. Keep the streak alive.",
     "Ružičasto nebo nad brdima. Sačuvaj niz savršenih doskoka.",
     "Rose Dawn: the whole valley blushed before the sun cleared the ridge.",
     "Ružičasta zora: cijela dolina se zarumenjela prije nego je sunce prešlo greben."),
    ("Breeze from Trebević", "Povjetarac s Trebevića",
     "A breeze slides down Trebević and lifts every jump a little.",
     "Povjetarac se spušta s Trebevića i svaki skok čini lakšim.",
     "Breeze from Trebević: cool air carried the smell of pine and rain.",
     "Povjetarac s Trebevića: svjež zrak nosio je miris borova i kiše."),
    ("Starlight Milestone", "Zvjezdana prekretnica",
     "The city is quiet under a deep sky. Ten roofs down, ten to go.",
     "Grad je tih pod dubokim nebom. Deset krovova prošlo, deset još pred tobom.",
     "Starlight Milestone: halfway across Sarajevo, the stars leaned closer.",
     "Zvjezdana prekretnica: na pola Sarajeva, zvijezde su se približile."),
    ("Noon over Bistrik", "Podne nad Bistrikom",
     "Bright tiles and long shadow lines. Big roofs, bold jumps.",
     "Svijetli crijepovi i duge sjene. Veliki krovovi, smjeli skokovi.",
     "Noon over Bistrik: white walls dazzled and the river glittered below.",
     "Podne nad Bistrikom: bijeli zidovi su blještali, a rijeka svjetlucala ispod."),
    ("Autumn Tiles", "Jesenji crijep",
     "Leaves drift across the roofs and settle in the gutters.",
     "Lišće lebdi preko krovova i skuplja se u olucima.",
     "Autumn Tiles: the wind tasted of woodsmoke and fallen leaves.",
     "Jesenji crijep: vjetar je mirisao na dim i opalo lišće."),
    ("Narrow Alleys", "Uske sokake",
     "Small rooftops, careful paws. A run of short, precise landings.",
     "Mali krovovi, pažljive šape. Niz kratkih, preciznih doskoka.",
     "Narrow Alleys: the old houses leaned in close as if sharing secrets.",
     "Uske sokake: stare kuće su se primakle kao da šapću tajne."),
    ("Amber Hour", "Ćilibarski sat",
     "The sun dips behind the minaret and turns every wall to amber.",
     "Sunce pada za munar i pretvara svaki zid u ćilibar.",
     "Amber Hour: even the chimneys glowed like lanterns.",
     "Ćilibarski sat: čak su i dimnjaci sjali kao fenjeri."),
    ("Halfway Lanterns", "Fenjeri na pola puta",
     "Fifteen roofs behind you. The old city is lighting its lamps.",
     "Petnaest krovova za tobom. Stari grad pali svoje lampe.",
     "Halfway Lanterns: each window lit a tiny island in the blue dusk.",
     "Fenjeri na pola puta: svaki prozor je bio malo ostrvo u plavom sumraku."),
    ("Over the River", "Iznad rijeke",
     "The stone bridge passes beneath; the roofs crowd close to the water.",
     "Kameni most prolazi ispod; krovovi se skupljaju uz vodu.",
     "Over the River: the cat's reflection flickered in the dark water.",
     "Iznad rijeke: mačkin odraz je treperio u tamnoj vodi."),
    ("Twilight Windows", "Prozori u sumrak",
     "Warm windows open one by one as night settles on the town.",
     "Topli prozori se otvaraju jedan po jedan dok se noć spušta na grad.",
     "Twilight Windows: someone was baking bread behind the third shutters.",
     "Prozori u sumrak: neko je pekao hljeb iza trećih kapaka."),
    ("Night Watch", "Noćna straža",
     "Only the moon and the minarets keep watch. Jump by their light.",
     "Samo mjesec i minareti bdiju. Skači uz njihovu svjetlost.",
     "Night Watch: soft paws on warm tiles, all the way to the last chimney.",
     "Noćna straža: meke šape na toplim crijepovima, sve do posljednjeg dimnjaka."),
    ("Rooftops of Memory", "Krovovi pamćenja",
     "Every lane below holds a story. One last stretch before the letter.",
     "Svaka sokaka ispod čuva priču. Još jedan dio puta do pisma.",
     "Rooftops of Memory: here the cat knew every chimney by name.",
     "Krovovi pamćenja: ovdje je mačka znala svaki dimnjak po imenu."),
    ("A Letter from Sarajevo", "Pismo iz Sarajeva",
     "One last walk over the city before the road leads east.",
     "Još jedna šetnja iznad grada prije nego što put krene na istok.",
     "A Letter from Sarajevo: lanterns over Baščaršija and a letter waiting on the last roof.",
     "Pismo iz Sarajeva: fenjeri nad Baščaršijom i pismo koje čeka na posljednjem krovu."),
]

ISTANBUL = [
    ("First Gulls", "Prvi galebovi",
     "Sunrise over the Bosphorus and a warm roof to start the day.",
     "Izlazak sunca nad Bosforom i topao krov za početak dana.",
     "First Gulls: a gull wheeled once over the water and led the way.",
     "Prvi galebovi: galeb je jednom zakružio nad vodom i pokazao put."),
    ("Galata Morning", "Jutro na Galati",
     "The old tower watches the harbour wake. Mind the narrow roofs.",
     "Stara kula gleda kako luka oživljava. Pazi na uske krovove.",
     "Galata Morning: bells and ferry horns drifted up the hill.",
     "Jutro na Galati: zvona i sirene trajekata dizali su se uz brdo."),
    ("Domes in Haze", "Kupole u sumaglici",
     "Half-domes rise through the morning mist beyond the roofs.",
     "Polukupole se uzdižu kroz jutarnju sumaglicu iza krovova.",
     "Domes in Haze: the city seemed to float on silver light.",
     "Kupole u sumaglici: grad je kao lebdio na srebrnom svjetlu."),
    ("Rain on the Golden Horn", "Kiša na Zlatnom rogu",
     "Fine rain slicks the tiles. Short hops, steady paws.",
     "Sitna kiša kvasi crijep. Kratki skokovi, mirne šape.",
     "Rain on the Golden Horn: every puddle held a small, shaken sky.",
     "Kiša na Zlatnom rogu: svaka lokva nosila je malo, uzburkano nebo."),
    ("Moon over the Bosphorus", "Mjesec nad Bosforom",
     "Lanterns on the water, a moon on the domes. Five roofs down.",
     "Fenjeri na vodi, mjesec na kupolama. Pet krovova prošlo.",
     "Moon over the Bosphorus: silver ripples followed the cat from shore to shore.",
     "Mjesec nad Bosforom: srebrni talasi pratili su mačku s obale na obalu."),
    ("Gull's Route", "Galebova ruta",
     "Follow the gulls along the ridge. Long leaps between big roofs.",
     "Prati galebove duž grebena. Dugi skokovi između velikih krovova.",
     "Gull's Route: the cat learned which way the wind would blow.",
     "Galebova ruta: mačka je naučila odakle vjetar puše."),
    ("Amber Minarets", "Ćilibarski minareti",
     "Leaves and warm rain together. Keep the rhythm, short and long.",
     "Lišće i topla kiša zajedno. Čuvaj ritam, kratko i dugo.",
     "Amber Minarets: six slender towers cut the sunset like pencils.",
     "Ćilibarski minareti: šest vitkih kula rezalo je zalazak kao olovke."),
    ("Violet Harbour", "Ljubičasta luka",
     "The harbour turns violet and ferries fade into the dusk.",
     "Luka postaje ljubičasta, a trajekti se gube u sumraku.",
     "Violet Harbour: a distant flute drifted across the water.",
     "Ljubičasta luka: daleka flauta lebdjela je preko vode."),
    ("Deep Blue Straits", "Tamnoplavi moreuz",
     "Cool evening blue and long straight runs over the roofs.",
     "Prohladna večernja plava i dugi pravi nizovi preko krovova.",
     "Deep Blue Straits: far to the east, the first lamps of Asia blinked.",
     "Tamnoplavi moreuz: daleko na istoku upalile su se prve lampe Azije."),
    ("Storm Lanterns", "Fenjeri u oluji",
     "Rain sweeps the rooftops. Ten levels done; the hardest climb yet.",
     "Kiša briše krovove. Deset nivoa prošlo; najteži uspon tek slijedi.",
     "Storm Lanterns: the lamps swayed but never went out.",
     "Fenjeri u oluji: lampe su se njihale, ali nikada nisu ugasile."),
    ("Peach Morning", "Breskvičasto jutro",
     "A soft pink sky over the water and a run of narrow tiles.",
     "Nježno ružičasto nebo nad vodom i niz uskih crijepova.",
     "Peach Morning: fishermen were already calling to each other below.",
     "Breskvičasto jutro: ribari su već dozivali jedan drugoga ispod."),
    ("The Galata Stairs", "Galatino stepenište",
     "Up and down the steep lanes, every jump a step higher.",
     "Gore-dolje kroz strme sokake, svaki skok stepenicu više.",
     "The Galata Stairs: a cat's shadow stretched long on the stone wall.",
     "Galatino stepenište: mačkina sjena se dugo protezala kamenim zidom."),
    ("Ferry Bells", "Zvona trajekta",
     "Bells ring across the strait. Jump on the echo.",
     "Zvona zvone preko moreuza. Skači na odjek.",
     "Ferry Bells: the sound bounced from roof to roof and came back softer.",
     "Zvona trajekta: zvuk je odskao s krova na krov i vraćao se tiši."),
    ("Dusk on the Roofs", "Sumrak na krovovima",
     "The sky deepens from rose to indigo. Long leaps, patient holds.",
     "Nebo prelazi iz ružičaste u indigo. Dugi skokovi, strpljive drške.",
     "Dusk on the Roofs: the call to prayer rose and the city grew still.",
     "Sumrak na krovovima: ezan se uzdigao i grad je utihnuo."),
    ("Lanterns on the Water", "Fenjeri na vodi",
     "Fifteen levels in. A thousand lights tremble on the Bosphorus.",
     "Petnaest nivoa prošlo. Hiljadu svjetala treperi nad Bosforom.",
     "Lanterns on the Water: the cat counted them and lost track at forty.",
     "Fenjeri na vodi: mačka ih je brojala i izgubila račun na četrdeset."),
    ("Rainwashed Domes", "Kišom oprane kupole",
     "A quick shower leaves the domes shining. Short, careful jumps.",
     "Kratak pljusak ostavlja kupole sjajnim. Kratki, pažljivi skokovi.",
     "Rainwashed Domes: the lead domes gleamed like new coins.",
     "Kišom oprane kupole: olovne kupole sjale su kao novi novčići."),
    ("Rooftops of Beyoğlu", "Krovovi Beyoğlua",
     "Straight runs along the ridge, with the tower always in view.",
     "Pravi nizovi duž grebena, s kulom uvijek na vidiku.",
     "Rooftops of Beyoğlu: music and laughter spilled from a lit window.",
     "Krovovi Beyoğlua: muzika i smijeh širili su se iz osvijetljenog prozora."),
    ("Gulls at Dusk", "Galebovi u sumrak",
     "The last gulls circle home. Follow them through the violet air.",
     "Posljednji galebovi kruže prema domu. Prati ih kroz ljubičasti zrak.",
     "Gulls at Dusk: the cat wished, just once, for wings.",
     "Galebovi u sumrak: mačka je barem jednom poželjela krila."),
    ("Last Ferry Home", "Posljednji trajekt",
     "One more long leap before the harbour goes quiet.",
     "Još jedan dugi skok prije nego luka utihne.",
     "Last Ferry Home: its wake glowed white long after it had passed.",
     "Posljednji trajekt: njegov je trag dugo svjetlucao nakon što je prošao."),
    ("A Letter from Istanbul", "Pismo iz Istanbula",
     "The domes and minarets stand in moonlight. A letter waits at the end of the roofs, and the road turns west.",
     "Kupole i minareti stoje na mjesečini. Pismo čeka na kraju krovova, a put skreće na zapad.",
     "A Letter from Istanbul: a hundred minarets pointed at the moon, and one letter waited under them.",
     "Pismo iz Istanbula: stotinu minareta pokazivalo je na mjesec, a jedno je pismo čekalo pod njima."),
]

PARIS = [
    ("First Light on the Seine", "Prvo svjetlo na Seni",
     "A pale morning over Paris and a gentle start above the chimneys.",
     "Blijedo jutro nad Parizom i blag početak iznad dimnjaka.",
     "First Light on the Seine: the river turned from grey to gold in a single breath.",
     "Prvo svjetlo na Seni: rijeka je u jednom dahu prešla iz sive u zlatnu."),
    ("Grey Roofs of Paris", "Sivi krovovi Pariza",
     "Zinc roofs and slender chimneys. Find your footing in the rain.",
     "Cinkani krovovi i vitki dimnjaci. Nađi oslonac na kiši.",
     "Grey Roofs of Paris: rain tapped out a quiet song on the zinc.",
     "Sivi krovovi Pariza: kiša je tiho kucala pjesmu po cinku."),
    ("Montmartre Steps", "Koraci Montmartrea",
     "The white domes of Sacré-Cœur watch from the hill. Small, tight rooftops ahead.",
     "Bijele kupole Sacré-Cœura bdiju s brda. Mali, zbijeni krovovi pred tobom.",
     "Montmartre Steps: painters' easels stood open on every landing.",
     "Koraci Montmartrea: slikarski su štafelaji bili otvoreni na svakom odmorištu."),
    ("Autumn in the Tuileries", "Jesen u Tuilerijama",
     "Leaves blow over the river and swirl around the roofs.",
     "Lišće leti preko rijeke i kovitla se oko krovova.",
     "Autumn in the Tuileries: gold leaves stuck to the cat's paws like little medals.",
     "Jesen u Tuilerijama: zlatno lišće lijepilo se mački za šape kao male medalje."),
    ("Dusk on the Tower", "Sumrak na tornju",
     "The Eiffel Tower lights up. Five roofs down, and the city glows.",
     "Ajfelov toranj se pali. Pet krovova prošlo, a grad sija.",
     "Dusk on the Tower: the iron lady sparkled like a chandelier.",
     "Sumrak na tornju: željezna dama svjetlucala je kao luster."),
    ("First Snow", "Prvi snijeg",
     "Soft flakes settle on the tiles. Slow, steady jumps.",
     "Blage pahulje padaju na crijep. Spori, sigurni skokovi.",
     "First Snow: the whole city went quiet to listen to the snow.",
     "Prvi snijeg: cijeli grad je utihnuo da sluša snijeg."),
    ("Rose over Montmartre", "Ruža nad Montmartreom",
     "A pink sky behind the basilica. Long leaps between big roofs.",
     "Ružičasto nebo za bazilikom. Dugi skokovi između velikih krovova.",
     "Rose over Montmartre: the sky looked like a watercolor left to dry.",
     "Ruža nad Montmartreom: nebo je izgledalo kao akvarel ostavljen da se osuši."),
    ("Night on the Seine", "Noć na Seni",
     "Lamplight ripples on the river and stars crowd the rooftops.",
     "Svjetlo lampi treperi na rijeci, a zvijezde se skupljaju nad krovovima.",
     "Night on the Seine: the river carried the moon in pieces.",
     "Noć na Seni: rijeka je nosila mjesec u komadićima."),
    ("Notre-Dame Morning", "Jutro Notre-Damea",
     "The cathedral stands clear against the sky. A steady run of middle roofs.",
     "Katedrala se jasno ocrtava na nebu. Siguran niz srednjih krovova.",
     "Notre-Dame Morning: the rose window caught the first sun like a jewel.",
     "Jutro Notre-Damea: rozeta je uhvatila prvo sunce kao dragulj."),
    ("Halfway over Paris", "Na pola Pariza",
     "Ten levels gone. Montmartre is a postcard in the distance.",
     "Deset nivoa prošlo. Montmartre je razglednica u daljini.",
     "Halfway over Paris: the cat could see the whole city at once.",
     "Na pola Pariza: mačka je mogla vidjeti cijeli grad odjednom."),
    ("Rain on the Boulevards", "Kiša na bulevarima",
     "Wet zinc and long reflections. Short and long jumps in the rain.",
     "Mokri cink i duge refleksije. Kratki i dugi skokovi na kiši.",
     "Rain on the Boulevards: umbrellas bloomed like dark flowers below.",
     "Kiša na bulevarima: kišobrani su cvjetali kao tamni cvjetovi ispod."),
    ("Zinc and Sky", "Cink i nebo",
     "Straight runs across the grey roofs, with the tower in reach.",
     "Pravi nizovi preko sivih krovova, s tornjem na dohvat ruke.",
     "Zinc and Sky: every chimney cast a shadow pointing home.",
     "Cink i nebo: svaki dimnjak je bacao sjenu koja je pokazivala domu."),
    ("The Painter's Roofs", "Slikarevi krovovi",
     "A gentle morning over Montmartre. Find three perfect landings.",
     "Blago jutro nad Montmartreom. Pronađi tri savršena doskoka.",
     "The Painter's Roofs: a stranger on a balcony sketched the cat mid-jump.",
     "Slikarevi krovovi: stranac na balkonu skicirao je mačku u skoku."),
    ("Golden Paris", "Zlatni Pariz",
     "The whole city turns to honey. Big roofs, daring leaps.",
     "Cijeli grad postaje med. Veliki krovovi, smjeli skokovi.",
     "Golden Paris: the cat sat still for a moment and let the sun work.",
     "Zlatni Pariz: mačka je načas sjela i pustila suncu da radi svoje."),
    ("Snow over the Seine", "Snijeg nad Senom",
     "Fifteen roofs behind you, and snow falls over the bridges.",
     "Petnaest krovova za tobom, a snijeg pada nad mostovima.",
     "Snow over the Seine: the bridges wore white caps and the river was silent.",
     "Snijeg nad Senom: mostovi su nosili bijele kape, a rijeka je bila tiha."),
    ("Narrow Terraces", "Uske terase",
     "Little townhouses and iron balconies. Careful paws on narrow tiles.",
     "Male gradske kuće i željezni balkoni. Pažljive šape na uskim crijepovima.",
     "Narrow Terraces: geraniums in window boxes brushed the cat's tail.",
     "Uske terase: geranije u kutijama na prozorima doticale su mačkin rep."),
    ("Notre-Dame at Dusk", "Notre-Dame u sumrak",
     "Twin towers darken against a violet sky. Straight, bold leaps.",
     "Blizanki tornjevi tamne na ljubičastom nebu. Pravi, smjeli skokovi.",
     "Notre-Dame at Dusk: the gargoyles seemed to nod as the cat passed.",
     "Notre-Dame u sumrak: gargulci su kao kimnuli dok je mačka prolazila."),
    ("Lamps in the Rain", "Lampe na kiši",
     "Rain again, and the streetlamps bloom gold. Keep your rhythm.",
     "Opet kiša, a ulične lampe cvjetaju zlatno. Čuvaj ritam.",
     "Lamps in the Rain: each lamp wore a soft golden halo.",
     "Lampe na kiši: svaka lampa je nosila mekano zlatno oreol."),
    ("Last Leap to the Tower", "Posljednji skok do tornja",
     "One more alternating run of short and long before the letter.",
     "Još jedan niz kratkih i dugih skokova prije pisma.",
     "Last Leap to the Tower: the tower grew larger with every landing.",
     "Posljednji skok do tornja: toranj je rastao sa svakim doskokom."),
    ("A Letter from Paris", "Pismo iz Pariza",
     "The tower sparkles on the hour, stars fill the Seine, and the letter is in your paws.",
     "Toranj svjetluca na pun sat, zvijezde pune Senu, a pismo je u tvojim šapama.",
     "A Letter from Paris: under the sparkling tower, the journey's last letter waited.",
     "Pismo iz Pariza: pod tornjem koji svjetluca čekalo je posljednje pismo putovanja."),
]

CONTENT = {"sarajevo": SARAJEVO, "istanbul": ISTANBUL, "paris": PARIS}

# ---------------------------------------------------------------------------
# Atmosphere looks. Keys: sky_top, sky_mid, sky_horizon, celestial (0 sun,
# 1 moon), celestial_height, celestial_x, celestial_scale, celestial_color,
# stars, clouds, cloud_tint (RGBA), birds, world_grade, haze, skyline_grade,
# motes (0 none, 1 dust, 2 fireflies, 3 snow, 4 leaves, 5 rain),
# mote_count, landmark (0 none, 1 minarets, 2 sebilj, 3 hagia, 4 galata,
# 5 eiffel, 6 sacre_coeur, 7 notre_dame)
# ---------------------------------------------------------------------------
def look(name, **kw):
    base = dict(
        name=name, sky_top="#2a3557", sky_mid="#6c6a8f", sky_horizon="#f0b987",
        celestial=0, celestial_height=0.1, celestial_x=0.68, celestial_scale=1.0,
        celestial_color="#ffd59a", stars=0.0, clouds=1.0, cloud_tint=(0.949, 0.7765, 0.6275, 0.35),
        birds=4, world_grade=(1.04, 1.0, 0.95), haze=(0.55, 0.47, 0.5),
        skyline_grade=(1.08, 1.02, 1.0), motes=0, mote_count=0, landmark=0,
    )
    base.update(kw)
    return base


MONTH = None
LOOKS = {
    # --- Sarajevo (1-4 and 5/20 are authored individually) ---
    "lanterns": look("lanterns", sky_top="#1a2344", sky_mid="#4a4470", sky_horizon="#d98c5e",
                     celestial=0, celestial_height=0.02, celestial_x=0.32, celestial_scale=1.1,
                     celestial_color="#ffc27a", stars=0.7, clouds=0.7,
                     cloud_tint=(0.56, 0.48, 0.66, 0.4), birds=2, world_grade=(0.95, 0.92, 1.0),
                     haze=(0.24, 0.2, 0.31), skyline_grade=(1.0, 0.92, 1.0),
                     motes=2, mote_count=26, landmark=2),
    "evening": look("evening", sky_top="#0c1226", sky_mid="#1f2a4d", sky_horizon="#6a5a7e",
                    celestial=1, celestial_height=0.16, celestial_x=0.8, celestial_scale=1.0,
                    celestial_color="#f4e9d7", stars=1.3, clouds=0.4,
                    cloud_tint=(0.2275, 0.2706, 0.4, 0.6), birds=0, world_grade=(0.86, 0.87, 1.0),
                    haze=(0.2, 0.22, 0.36), skyline_grade=(0.8, 0.82, 1.0),
                    motes=2, mote_count=18, landmark=2),
    "morning": look("morning", sky_top="#35508a", sky_mid="#8b8fb8", sky_horizon="#f6cf9a",
                    celestial_height=0.14, celestial_scale=1.15, celestial_color="#ffe0a8",
                    clouds=0.9, birds=5, world_grade=(1.04, 1.0, 0.95), haze=(0.55, 0.49, 0.55),
                    skyline_grade=(1.08, 1.02, 1.0), motes=1, mote_count=18),
    "breeze": look("breeze", sky_top="#2f5f96", sky_mid="#7aa6c4", sky_horizon="#f1d2a4",
                   celestial_height=0.18, celestial_x=0.5, clouds=1.5,
                   cloud_tint=(0.9686, 0.9255, 0.8471, 0.4), birds=6, world_grade=(0.98, 1.02, 1.05),
                   haze=(0.5, 0.58, 0.65), skyline_grade=(1.0, 1.05, 1.08), motes=1, mote_count=24, landmark=1),
    "amber": look("amber", sky_top="#3a2e55", sky_mid="#a0564c", sky_horizon="#f9b25e",
                  celestial_height=0.05, celestial_x=0.62, celestial_scale=1.32, stars=0.2,
                  clouds=1.1, cloud_tint=(0.949, 0.6588, 0.3529, 0.5), birds=3,
                  world_grade=(1.1, 0.98, 0.83), haze=(0.6, 0.42, 0.31), skyline_grade=(1.16, 0.98, 0.82),
                  motes=1, mote_count=30, landmark=2),
    "violet_dusk": look("violet_dusk", sky_top="#1e1b46", sky_mid="#51407a", sky_horizon="#d97a72",
                        celestial_height=-0.02, celestial_x=0.72, stars=0.9, clouds=0.8,
                        cloud_tint=(0.5412, 0.4706, 0.6902, 0.45), birds=1, world_grade=(0.94, 0.92, 1.05),
                        haze=(0.29, 0.23, 0.39), skyline_grade=(0.98, 0.92, 1.08), motes=2, mote_count=18),
    "noon": look("noon", sky_top="#2b5f9e", sky_mid="#6fa3cf", sky_horizon="#e9e2c6",
                 celestial_height=0.22, celestial_x=0.8, celestial_scale=0.95, clouds=0.8,
                 cloud_tint=(1.0, 1.0, 1.0, 0.45), birds=5, world_grade=(1.02, 1.03, 1.0),
                 haze=(0.55, 0.64, 0.71), skyline_grade=(1.0, 1.03, 1.06), motes=1, mote_count=14, landmark=1),
    "rose": look("rose", sky_top="#342a58", sky_mid="#8d4d73", sky_horizon="#f4a27f",
                 celestial_height=0.04, celestial_x=0.32, celestial_scale=1.25, stars=0.3, clouds=1.0,
                 cloud_tint=(0.9137, 0.6275, 0.6588, 0.45), birds=2, world_grade=(1.08, 0.95, 0.94),
                 haze=(0.49, 0.35, 0.43), skyline_grade=(1.12, 0.95, 0.96), motes=1, mote_count=22, landmark=2),
    "deep_night": look("deep_night", sky_top="#0a1230", sky_mid="#1a2750", sky_horizon="#3c4a7a",
                       celestial=1, celestial_height=0.2, celestial_x=0.76, celestial_scale=1.1,
                       celestial_color="#f3ecd8", stars=1.45, clouds=0.3,
                       cloud_tint=(0.1686, 0.2078, 0.3451, 0.5), birds=0, world_grade=(0.84, 0.86, 1.0),
                       haze=(0.13, 0.16, 0.29), skyline_grade=(0.82, 0.85, 1.04), motes=2, mote_count=28, landmark=2),
    "autumn": look("autumn", sky_top="#2c3658", sky_mid="#7d6474", sky_horizon="#e9b07c",
                   celestial_height=0.08, celestial_x=0.6, celestial_scale=1.1, celestial_color="#ffd08a",
                   stars=0.1, clouds=1.2, cloud_tint=(0.851, 0.6902, 0.549, 0.4), birds=4,
                   world_grade=(1.06, 0.96, 0.88), haze=(0.53, 0.44, 0.44), skyline_grade=(1.12, 0.98, 0.88),
                   motes=4, mote_count=26, landmark=1),
    # --- Istanbul ---
    "bosphorus_dawn": look("bosphorus_dawn", sky_top="#223060", sky_mid="#6a5d94", sky_horizon="#f2b07c",
                           celestial_height=0.06, celestial_scale=1.2, stars=0.3, clouds=0.9,
                           cloud_tint=(0.9451, 0.7608, 0.6275, 0.4), birds=6, world_grade=(1.04, 0.99, 0.94),
                           haze=(0.43, 0.36, 0.48), skyline_grade=(1.08, 1.0, 0.98), motes=1, mote_count=18, landmark=3),
    "galata_morning": look("galata_morning", sky_top="#2c4f86", sky_mid="#7497bd", sky_horizon="#f0d7ad",
                           celestial_height=0.16, celestial_x=0.42, clouds=1.2,
                           cloud_tint=(0.9843, 0.9412, 0.8627, 0.4), birds=8, world_grade=(0.98, 1.02, 1.04),
                           haze=(0.49, 0.58, 0.66), skyline_grade=(1.0, 1.04, 1.08), motes=1, mote_count=22, landmark=4),
    "golden_horn": look("golden_horn", sky_top="#3a2b58", sky_mid="#a2554f", sky_horizon="#f9b25e",
                        celestial_height=0.03, celestial_x=0.6, celestial_scale=1.35, stars=0.2, clouds=1.0,
                        cloud_tint=(0.9608, 0.6902, 0.4, 0.5), birds=5, world_grade=(1.1, 0.98, 0.84),
                        haze=(0.6, 0.42, 0.31), skyline_grade=(1.16, 0.98, 0.84), motes=1, mote_count=30, landmark=4),
    "rain_dusk": look("rain_dusk", sky_top="#1e2745", sky_mid="#44506e", sky_horizon="#9b8ca0",
                      celestial_height=0.0, celestial_x=0.3, celestial_color="#e8b8a0", stars=0.4, clouds=1.5,
                      cloud_tint=(0.5333, 0.5725, 0.6667, 0.55), birds=2, world_grade=(0.9, 0.93, 1.02),
                      haze=(0.31, 0.34, 0.43), skyline_grade=(0.9, 0.95, 1.06), motes=5, mote_count=36, landmark=3),
    "moon_bosphorus": look("moon_bosphorus", sky_top="#0c1434", sky_mid="#1e2d58", sky_horizon="#4a568c",
                           celestial=1, celestial_height=0.18, celestial_x=0.78, celestial_scale=1.15,
                           celestial_color="#f3ecd8", stars=1.35, clouds=0.4,
                           cloud_tint=(0.1725, 0.2196, 0.3765, 0.5), birds=0, world_grade=(0.86, 0.88, 1.0),
                           haze=(0.14, 0.19, 0.31), skyline_grade=(0.84, 0.88, 1.06), motes=2, mote_count=20, landmark=3),
    "seagulls": look("seagulls", sky_top="#33639c", sky_mid="#7fadd2", sky_horizon="#f2dcc0",
                     celestial_height=0.2, celestial_x=0.72, clouds=1.1,
                     cloud_tint=(1.0, 1.0, 1.0, 0.45), birds=9, world_grade=(1.0, 1.03, 1.05),
                     haze=(0.55, 0.64, 0.71), skyline_grade=(1.02, 1.05, 1.09), motes=1, mote_count=16, landmark=4),
    "amber_rain": look("amber_rain", sky_top="#2a2f52", sky_mid="#6f5c72", sky_horizon="#e0a17e",
                       celestial_height=0.05, celestial_x=0.36, celestial_scale=1.15, stars=0.2, clouds=1.3,
                       cloud_tint=(0.7882, 0.6275, 0.6275, 0.5), birds=3, world_grade=(1.04, 0.96, 0.93),
                       haze=(0.46, 0.39, 0.47), skyline_grade=(1.08, 0.96, 0.95), motes=4, mote_count=24, landmark=3),
    "violet_harbor": look("violet_harbor", sky_top="#251f50", sky_mid="#5b4585", sky_horizon="#e4827a",
                          celestial_height=-0.01, celestial_x=0.7, stars=0.8, clouds=0.8,
                          cloud_tint=(0.5569, 0.4784, 0.7216, 0.45), birds=2, world_grade=(0.95, 0.92, 1.05),
                          haze=(0.3, 0.24, 0.41), skyline_grade=(1.0, 0.92, 1.08), motes=2, mote_count=16, landmark=4),
    "deep_blue": look("deep_blue", sky_top="#16305e", sky_mid="#3a6096", sky_horizon="#9fc1d8",
                      celestial_height=0.12, celestial_x=0.82, celestial_scale=1.05, celestial_color="#ffe6b8",
                      stars=0.2, clouds=0.9, cloud_tint=(0.8471, 0.902, 0.949, 0.4), birds=6,
                      world_grade=(0.94, 0.99, 1.06), haze=(0.31, 0.42, 0.54), skyline_grade=(0.94, 1.0, 1.1),
                      motes=1, mote_count=20, landmark=3),
    "storm_lanterns": look("storm_lanterns", sky_top="#1a1f3b", sky_mid="#3a4160", sky_horizon="#7c7391",
                           celestial_height=-0.03, celestial_x=0.25, celestial_color="#d9a48c", stars=0.6,
                           clouds=1.4, cloud_tint=(0.4627, 0.502, 0.6275, 0.55), birds=1,
                           world_grade=(0.88, 0.9, 1.0), haze=(0.27, 0.29, 0.39), skyline_grade=(0.88, 0.92, 1.04),
                           motes=5, mote_count=38, landmark=4),
    "peach_morning": look("peach_morning", sky_top="#2f4d84", sky_mid="#86a0c4", sky_horizon="#f6cfa4",
                          celestial_height=0.17, celestial_x=0.5, celestial_scale=1.1, clouds=1.0,
                          cloud_tint=(0.9922, 0.902, 0.8, 0.4), birds=7, world_grade=(1.02, 1.0, 0.97),
                          haze=(0.55, 0.6, 0.67), skyline_grade=(1.06, 1.02, 1.0), motes=1, mote_count=18, landmark=3),
    # --- Paris ---
    "paris_morning": look("paris_morning", sky_top="#33477e", sky_mid="#8a9bc2", sky_horizon="#f2d8b6",
                          celestial_height=0.15, celestial_x=0.62, celestial_scale=1.05, clouds=1.0,
                          cloud_tint=(0.9647, 0.902, 0.8157, 0.4), birds=4, world_grade=(1.02, 1.0, 0.96),
                          haze=(0.54, 0.58, 0.67), skyline_grade=(1.05, 1.02, 1.0), motes=1, mote_count=16, landmark=5),
    "seine_grey": look("seine_grey", sky_top="#2c3858", sky_mid="#5f7192", sky_horizon="#b8b2c0",
                       celestial_height=0.05, celestial_x=0.3, celestial_color="#f0d2b0", stars=0.2, clouds=1.4,
                       cloud_tint=(0.6039, 0.651, 0.7373, 0.5), birds=3, world_grade=(0.94, 0.96, 1.02),
                       haze=(0.37, 0.42, 0.52), skyline_grade=(0.95, 0.98, 1.05), motes=5, mote_count=30, landmark=7),
    "montmartre_sunset": look("montmartre_sunset", sky_top="#3b2a5c", sky_mid="#a05a70", sky_horizon="#f7ae80",
                              celestial_height=0.04, celestial_x=0.34, celestial_scale=1.25, stars=0.2, clouds=1.0,
                              cloud_tint=(0.9412, 0.6588, 0.6275, 0.45), birds=3, world_grade=(1.08, 0.96, 0.93),
                              haze=(0.5, 0.36, 0.47), skyline_grade=(1.12, 0.96, 0.95), motes=4, mote_count=26, landmark=6),
    "eiffel_dusk": look("eiffel_dusk", sky_top="#1f2148", sky_mid="#4c4778", sky_horizon="#c8797e",
                        celestial_height=-0.01, celestial_x=0.24, celestial_color="#f0b0a0", stars=0.7, clouds=0.8,
                        cloud_tint=(0.5137, 0.4471, 0.6431, 0.45), birds=1, world_grade=(0.95, 0.92, 1.04),
                        haze=(0.27, 0.23, 0.38), skyline_grade=(0.98, 0.92, 1.08), motes=2, mote_count=16, landmark=5),
    "autumn_tuileries": look("autumn_tuileries", sky_top="#2f3a5e", sky_mid="#80708a", sky_horizon="#eab48a",
                             celestial_height=0.07, celestial_x=0.7, celestial_scale=1.15, celestial_color="#ffd09a",
                             stars=0.1, clouds=1.1, cloud_tint=(0.8863, 0.7216, 0.5882, 0.42), birds=4,
                             world_grade=(1.05, 0.97, 0.9), haze=(0.51, 0.45, 0.5), skyline_grade=(1.1, 0.98, 0.9),
                             motes=4, mote_count=34, landmark=6),
    "first_snow": look("first_snow", sky_top="#2a3859", sky_mid="#667a9c", sky_horizon="#c9d3e2",
                       celestial_height=0.08, celestial_x=0.5, celestial_scale=0.95, celestial_color="#f4e6d0",
                       stars=0.3, clouds=1.6, cloud_tint=(0.9098, 0.9333, 0.9725, 0.6), birds=1,
                       world_grade=(0.96, 0.99, 1.05), haze=(0.54, 0.6, 0.7), skyline_grade=(0.98, 1.02, 1.08),
                       motes=3, mote_count=38, landmark=7),
    "night_seine": look("night_seine", sky_top="#0b1230", sky_mid="#1b2852", sky_horizon="#3f4d82",
                        celestial=1, celestial_height=0.2, celestial_x=0.78, celestial_scale=1.15,
                        celestial_color="#f3ecd8", stars=1.4, clouds=0.35,
                        cloud_tint=(0.1647, 0.2078, 0.3451, 0.5), birds=0, world_grade=(0.85, 0.87, 1.0),
                        haze=(0.13, 0.17, 0.3), skyline_grade=(0.84, 0.87, 1.06), motes=2, mote_count=22, landmark=5),
    "rose_sky": look("rose_sky", sky_top="#3a2c5e", sky_mid="#a25f84", sky_horizon="#f7b294",
                     celestial_height=0.03, celestial_x=0.68, celestial_scale=1.3, stars=0.2, clouds=0.9,
                     cloud_tint=(0.949, 0.7059, 0.7216, 0.45), birds=2, world_grade=(1.08, 0.95, 0.95),
                     haze=(0.49, 0.35, 0.47), skyline_grade=(1.12, 0.95, 0.98), motes=1, mote_count=24, landmark=6),
    "grey_snow_dusk": look("grey_snow_dusk", sky_top="#202a4a", sky_mid="#49577a", sky_horizon="#9aa1b8",
                           celestial_height=0.0, celestial_x=0.32, celestial_color="#e6d4c4", stars=0.5,
                           clouds=1.5, cloud_tint=(0.6627, 0.702, 0.7843, 0.55), birds=1,
                           world_grade=(0.92, 0.95, 1.03), haze=(0.34, 0.38, 0.5), skyline_grade=(0.93, 0.97, 1.06),
                           motes=3, mote_count=34, landmark=7),
    "notre_dame_sun": look("notre_dame_sun", sky_top="#35528c", sky_mid="#87a4ce", sky_horizon="#f4dab6",
                           celestial_height=0.18, celestial_x=0.76, clouds=0.9,
                           cloud_tint=(1.0, 1.0, 1.0, 0.4), birds=5, world_grade=(1.01, 1.02, 1.02),
                           haze=(0.55, 0.63, 0.72), skyline_grade=(1.02, 1.04, 1.06), motes=1, mote_count=18, landmark=7),
    "rain_lamps": look("rain_lamps", sky_top="#1b2342", sky_mid="#3e4a6c", sky_horizon="#8a86a0",
                       celestial_height=-0.02, celestial_x=0.28, celestial_color="#dfb49c", stars=0.5, clouds=1.4,
                       cloud_tint=(0.4863, 0.5333, 0.6431, 0.55), birds=1, world_grade=(0.89, 0.92, 1.02),
                       haze=(0.28, 0.31, 0.42), skyline_grade=(0.9, 0.94, 1.06), motes=5, mote_count=34, landmark=5),
}

# Sarajevo 1-4 and the look schedule per chapter (20 entries each).
LOOK_SCHEDULE = {
    "sarajevo": ["welcome", "mahala", "golden", "minarets", "lanterns", "morning", "breeze", "rose", "autumn",
                 "deep_night", "noon", "breeze_x", "amber", "rose_x", "violet_dusk_x", "morning_x", "amber_x",
                 "deep_night_x", "violet_dusk", "evening"],
    "istanbul": ["bosphorus_dawn", "galata_morning", "golden_horn", "rain_dusk", "moon_bosphorus", "seagulls",
                 "amber_rain", "violet_harbor", "deep_blue", "storm_lanterns", "peach_morning", "golden_horn_x",
                 "rain_dusk_x", "bosphorus_dawn_x", "moon_bosphorus_x", "seagulls_x", "amber_rain_x",
                 "violet_harbor_x", "deep_blue_x", "moon_bosphorus_xx"],
    "paris": ["paris_morning", "seine_grey", "montmartre_sunset", "autumn_tuileries", "eiffel_dusk", "first_snow",
              "rose_sky", "night_seine", "notre_dame_sun", "montmartre_sunset_x", "rain_lamps", "paris_morning_x",
              "seine_grey_x", "rose_sky_x", "eiffel_dusk_x", "first_snow_x", "autumn_tuileries_x",
              "night_seine_x", "rose_sky_xx", "night_seine_xx"],
}

STYLE_SCHEDULE = {
    "sarajevo": ["fixed", "fixed", "fixed", "fixed", "fixed", "gentle", "mixed", "narrow", "zig", "mixed",
                 "leaps", "straight", "narrow", "wide", "mixed", "zig", "narrow", "leaps", "wide", "mixed"],
    "istanbul": ["gentle", "mixed", "zig", "narrow", "wide", "mixed", "leaps", "straight", "mixed", "zig",
                 "narrow", "gentle", "wide", "leaps", "mixed", "narrow", "zig", "straight", "wide", "mixed"],
    "paris": ["gentle", "mixed", "narrow", "zig", "leaps", "mixed", "straight", "wide", "mixed", "narrow",
              "leaps", "zig", "gentle", "wide", "mixed", "narrow", "straight", "zig", "leaps", "mixed"],
}

# Authored Sarajevo 1-4 (untouched) and level 5 (old level 5 route as a lantern milestone).
SARAJEVO_FIXED = {
    1: {
        "steps": [("terracotta_wide", (1, 0), 0.0), ("terracotta_wide", (1, 0), 1.0), ("garden", (1, 0), 0.9),
                  ("terracotta_wide", (0, 1), 1.1), ("skylight_hall", (1, 0), 1.2), ("terracotta_wide", (1, 0), 1.3),
                  ("garden", (0, 1), 1.3)],
        "facades": [1, 0, 1, 0, 5, 1, 0],
        "goals": [(0, 0), (2, 2), (1, 9)],
    },
    2: {
        "steps": [("terracotta_wide", (1, 0), 0.0), ("townhouse", (1, 0), 1.4), ("terracotta_wide", (1, 0), 1.6),
                  ("terracotta_small", (0, 1), 1.5), ("garden", (1, 0), 1.7), ("townhouse", (0, 1), 1.6),
                  ("skylight_hall", (1, 0), 1.9), ("terracotta_small", (0, 1), 1.8), ("terracotta_wide", (1, 0), 2.0)],
        "facades": [1, 3, 1, 4, 1, 3, 5, 4, 1],
        "goals": [(0, 0), (2, 3), (1, 12)],
    },
    3: {
        "steps": [("terracotta_wide", (1, 0), 0.0), ("flat_chimney", (1, 0), 1.6), ("garden", (0, 1), 1.5),
                  ("terracotta_small", (1, 0), 2.0), ("skylight_hall", (0, 1), 1.8), ("terracotta_wide", (1, 0), 2.2),
                  ("townhouse", (0, 1), 1.9), ("garden", (1, 0), 2.3), ("flat_chimney", (0, 1), 2.0),
                  ("terracotta_small", (1, 0), 2.2), ("old_tower", (0, 1), 2.4)],
        "facades": [1, 2, 0, 4, 5, 0, 3, 1, 0, 0, 0],
        "goals": [(0, 0), (2, 3), (1, 15)],
    },
    4: {
        "steps": [("terracotta_wide", (1, 0), 0.0), ("old_tower", (1, 0), 0.6), ("terracotta_small", (1, 0), 3.4),
                  ("old_tower", (0, 1), 0.8), ("skylight_hall", (0, 1), 3.3), ("townhouse", (1, 0), 0.8),
                  ("old_tower", (0, 1), 3.1), ("garden", (1, 0), 0.6), ("flat_chimney", (0, 1), 3.4),
                  ("old_tower", (1, 0), 0.8), ("terracotta_wide", (0, 1), 3.6), ("townhouse", (1, 0), 0.7),
                  ("old_tower", (1, 0), 3.5)],
        "facades": [1, 0, 4, 0, 5, 3, 0, 1, 2, 0, 0, 0, 0],
        "goals": [(0, 0), (2, 4), (1, 19)],
    },
    5: {
        "steps": [("terracotta_wide", (1, 0), 0.0), ("garden", (1, 0), 1.4), ("terracotta_small", (0, 1), 1.6),
                  ("terracotta_wide", (1, 0), 2.0), ("flat_chimney", (0, 1), 1.8), ("skylight_hall", (1, 0), 2.0),
                  ("townhouse", (0, 1), 2.2), ("garden", (1, 0), 2.0), ("terracotta_small", (0, 1), 1.9),
                  ("terracotta_wide", (1, 0), 2.1), ("old_tower", (0, 1), 1.8)],
        "facades": [1, 0, 4, 1, 2, 5, 3, 0, 0, 0, 0],
        "goals": [(0, 0), (3, 3), (1, 17)],
    },
}
# The Sarajevo finale walks the old level-5 route one last time.
SARAJEVO_FIXED[20] = SARAJEVO_FIXED[5]
SARAJEVO_FIXED_ATMOS = {1: "welcome", 2: "mahala", 3: "golden", 4: "minarets"}


# ---------------------------------------------------------------------------
# Geometry and validation (mirrors RouteManager / RooftopGeometry / tests)
# ---------------------------------------------------------------------------
def half_extent(roof, d):
    r = ROOFS[roof]
    return r[0] * 0.5 if d[0] != 0 else r[1] * 0.5


def landing_rect_local(roof):
    w, d, iu, iv = ROOFS[roof]
    return (-w * 0.5 + iu, -d * 0.5 + iv, w - iu, d - iv)


def landing_center_local(roof):
    r = ROOFS[roof]
    return (r[2] * 0.5, r[3] * 0.5)


def layout(steps):
    """steps: [(roof, dir(Vector2i)->(dx,dy), gap)] -> list of (roof, (cx, cy))."""
    roofs = []
    cur = (0.0, 0.0)
    for i, (roof, d, gap) in enumerate(steps):
        if i > 0:
            pr = steps[i - 1][0]
            step = half_extent(pr, d) + gap + half_extent(roof, d)
            cur = (cur[0] + d[0] * step, cur[1] + d[1] * step)
        roofs.append((roof, cur))
    return roofs


def world_geometry(roof, center):
    off = landing_center_local(roof)
    lr = landing_rect_local(roof)
    return {
        "lc": (center[0] + off[0], center[1] + off[1]),
        "rect": (center[0] + lr[0], center[1] + lr[1], lr[2], lr[3]),
        "top": (center[0] - ROOFS[roof][0] * 0.5, center[1] - ROOFS[roof][1] * 0.5, ROOFS[roof][0], ROOFS[roof][1]),
    }


def charge_time(dist):
    if dist <= MIN_DIST:
        return 0.0
    r = (dist - MIN_DIST) / (MAX_DIST - MIN_DIST)
    return MAX_CHARGE * (r ** (1.0 / EXPONENT))


def distance_for_charge(t):
    r = min(max(t / MAX_CHARGE, 0.0), 1.0)
    return MIN_DIST + (MAX_DIST - MIN_DIST) * (r ** EXPONENT)


def rects_intersect(a, b):
    ax, ay, aw, ah = a
    bx, by, bw, bh = b
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by


def jump_ok(a, b, d, gap, need_hold=0.2):
    """Exact validation of the test suite for one jump; returns required distance or None."""
    if gap <= 0.0:
        return None
    roofs = layout([(a, (1, 0), 0.0), (b, d, gap)])
    ga = world_geometry(*roofs[0])
    gb = world_geometry(*roofs[1])
    ca, cb = ga["lc"], gb["lc"]
    required = math.dist(ca, cb)
    if required + PERFECT_R > MAX_DIST + 1e-9 or required - PERFECT_R < MIN_DIST - 1e-9:
        return None
    ax, ay, aw, ah = ga["rect"]
    land_half = aw * 0.5 if d[0] != 0 else ah * 0.5
    back_offset = land_half - EDGE_SAFE
    if required + back_offset + PERFECT_R > MAX_DIST + 1e-4:
        return None
    bx, by, bw, bh = gb["rect"]
    lateral_half = bh * 0.5 if d[0] != 0 else bw * 0.5
    if lateral_half - EDGE_SAFE <= 0.1:
        return None
    # The landing centre must sit on its own surface.
    if not (bx <= cb[0] <= bx + bw and by <= cb[1] <= by + bh):
        return None
    xs = [ax + EDGE_SAFE, ax + aw - EDGE_SAFE]
    ys = [ay + EDGE_SAFE, ay + ah - EDGE_SAFE]
    starts = [ca] + [(x, y) for x in xs for y in ys]
    for f in starts:
        r = math.dist(f, cb)
        if r < MIN_DIST - 1e-9 or r > MAX_DIST + 1e-9:
            return None
        hold = charge_time(r)
        if hold > MAX_CHARGE + 1e-9:
            return None
        if abs(distance_for_charge(hold) - r) > 1e-4:
            return None
    if charge_time(required) < need_hold - 1e-9:
        return None
    return required


_GAP_CACHE = {}


def valid_gaps(a, b, d, min_gap=0.5):
    key = (a, b, d, min_gap)
    if key not in _GAP_CACHE:
        out = []
        for k in range(int(round(min_gap * 100)), 381, 5):
            g = round(k * 0.01, 2)
            req = jump_ok(a, b, d, g)
            if req is not None:
                out.append((g, req))
        _GAP_CACHE[key] = out
    return _GAP_CACHE[key]


def validate_steps(steps, intro_relief=False):
    warnings = []
    roofs = layout(steps)
    for i in range(1, len(steps)):
        a = roofs[i - 1][0]
        b = roofs[i][0]
        d = steps[i][1]
        gap = steps[i][2]
        if abs(d[0]) + abs(d[1]) != 1:
            warnings.append("jump %d not cardinal" % (i + 1))
        if gap <= 0.0:
            warnings.append("jump %d gap <= 0" % (i + 1))
        if jump_ok(a, b, d, gap) is None:
            warnings.append("jump %d (%s->%s dir %s gap %.2f) fails validation/perfectability" % (i + 1, a, b, d, gap))
    for i in range(len(roofs)):
        gi = world_geometry(*roofs[i])
        for j in range(i + 1, len(roofs)):
            gj = world_geometry(*roofs[j])
            if rects_intersect(gi["top"], gj["top"]):
                warnings.append("roofs %d and %d overlap" % (i, j))
    return warnings


# ---------------------------------------------------------------------------
# Route generation
# ---------------------------------------------------------------------------
POOLS = {
    "gentle": ["terracotta_wide", "garden", "flat_chimney", "skylight_hall", "garden", "flat_chimney", "terracotta_wide"],
    "mixed": ALL,
    "narrow": ["old_tower", "terracotta_small", "townhouse", "flat_chimney", "old_tower", "terracotta_small", "townhouse", "garden"],
    "wide": ["terracotta_wide", "garden", "skylight_hall", "flat_chimney"],
    "straight": ALL,
    "zig": ALL,
    "leaps": None,
}


def make_dirs(rng, style, jumps):
    if style == "zig":
        return [(1, 0) if i % 2 == 0 else (0, 1) for i in range(jumps)]
    if style == "straight":
        dirs = []
        cur = (1, 0)
        while len(dirs) < jumps:
            run = rng.choice([2, 3, 3, 4])
            dirs.extend([cur] * min(run, jumps - len(dirs)))
            cur = (0, 1) if cur == (1, 0) else (1, 0)
        return dirs
    dirs = [(1, 0)]
    while len(dirs) < jumps:
        run = rng.choices([1, 2, 3], [0.45, 0.37, 0.18])[0]
        nxt = (0, 1) if dirs[-1] == (1, 0) else (1, 0)
        dirs.extend([nxt] * run)
    return dirs[:jumps]


def lerp(a, b, t):
    return a + (b - a) * t


def gen_route(rng, n, jumps, style):
    prog = (n - 1) / 19.0
    steps = [("terracotta_wide", (1, 0), 0.0)]
    dirs = make_dirs(rng, style, jumps)
    pool = POOLS[style]
    last_roof = "terracotta_wide"
    repeat = 0
    for i in range(1, jumps + 1):
        d = dirs[i - 1]
        if style == "leaps":
            if i % 2 == 1:
                candidates_pool = SMALL if last_roof in BIG else SMALL
                lo, hi = 4.0, 5.2
            else:
                candidates_pool = BIG if last_roof in SMALL else BIG
                lo, hi = 6.7, 7.9
        else:
            if style == "gentle":
                lo, hi = 4.4, lerp(5.5, 6.1, prog)
            elif style == "narrow":
                lo, hi = lerp(4.2, 4.9, prog), lerp(6.8, 8.1, prog)
            elif style == "wide":
                lo, hi = lerp(4.1, 4.6, prog), lerp(5.8, 6.9, prog)
            else:
                lo, hi = lerp(4.0, 4.5, prog), lerp(6.3, 7.7, prog)
            candidates_pool = pool
        choice = None
        for relax in (0.0, 0.35, 0.8, 2.0):
            cands = []
            for nb in candidates_pool:
                if nb == last_roof and repeat >= 1 and len(candidates_pool) > 1:
                    continue
                for g, req in valid_gaps(last_roof, nb, d):
                    if lo - relax <= req <= hi + relax:
                        cands.append((nb, g, req))
            if cands:
                target = rng.uniform(lo, hi)
                cands.sort(key=lambda c: abs(c[2] - target))
                top = cands[:min(4, len(cands))]
                choice = rng.choice(top)
                break
        if choice is None:
            raise RuntimeError("no route candidate for level %d jump %d (%s, %s)" % (n, i, last_roof, d))
        nb, g, _req = choice
        if nb == last_roof:
            repeat += 1
        else:
            repeat = 0
        steps.append((nb, d, g))
        last_roof = nb
    if style == "leaps":
        # Confirm the short/long alternation the "leaps" levels advertise.
        roofs = layout(steps)
        reqs = []
        for i in range(1, len(roofs)):
            ga = world_geometry(*roofs[i - 1])
            gb = world_geometry(*roofs[i])
            reqs.append(math.dist(ga["lc"], gb["lc"]))
        for i in range(1, len(reqs)):
            if abs(reqs[i] - reqs[i - 1]) < 1.2:
                raise RuntimeError("leaps alternation broken at level %d jump %d" % (n, i + 1))
    return steps


# ---------------------------------------------------------------------------
# Objectives
# ---------------------------------------------------------------------------
def gen_goals(n, jumps):
    worst = 2 * jumps + (jumps // 3) * 3
    if n % 4 == 1:
        perfects = max(1, round(jumps * 0.45))
        score = jumps + max(1, round(jumps * 0.5))
        goals = [(0, 0), (2, perfects), (1, score)]
    elif n % 4 == 2:
        perfects = max(2, round(jumps * 0.5))
        score = jumps + max(2, round(jumps * 0.6))
        goals = [(0, 0), (2, perfects), (1, score)]
    elif n % 4 == 3:
        perfects = max(2, round(jumps * 0.4))
        score = jumps + max(2, round(jumps * 0.7))
        goals = [(0, 0), (2, perfects), (1, score)]
    else:
        streak = max(2, round(jumps * 0.4))
        score = jumps + max(2, round(jumps * 0.65))
        goals = [(0, 0), (3, streak), (1, score)]
    for kind, target in goals[1:]:
        if kind == 1:
            assert jumps < target <= worst, (n, jumps, target, worst)
        else:
            assert 1 <= target <= jumps, (n, jumps, target)
    return goals


# ---------------------------------------------------------------------------
# Atmosphere resolution
# ---------------------------------------------------------------------------
def resolve_look(city, n, key):
    authored = {
        "welcome": lambda: look("welcome", sky_top="#2a3557", sky_mid="#6c6a8f", sky_horizon="#f0b987",
                                celestial_height=0.11, celestial_x=0.7, celestial_color="#ffd59a", stars=0.0, clouds=1.1,
                                cloud_tint=(0.949, 0.7765, 0.6275, 0.35), birds=4, world_grade=(1.05, 1.0, 0.94),
                                haze=(0.55, 0.47, 0.5), skyline_grade=(1.1, 1.02, 1.0), motes=0, mote_count=0, landmark=0),
        "mahala": lambda: look("mahala", sky_top="#151d36", sky_mid="#3b4470", sky_horizon="#c98a7a",
                               celestial_height=-0.03, celestial_x=0.62, celestial_color="#f0a070", stars=0.8, clouds=0.6,
                               cloud_tint=(0.5569, 0.5255, 0.6902, 0.4), birds=1, world_grade=(0.9, 0.9, 1.0),
                               haze=(0.28, 0.28, 0.42), skyline_grade=(0.85, 0.85, 1.0), motes=2, mote_count=14, landmark=0),
        "golden": lambda: look("golden", sky_top="#3a3458", sky_mid="#b0705e", sky_horizon="#ffc46b",
                               celestial_height=0.03, celestial_x=0.66, celestial_scale=1.45, celestial_color="#ffc15e",
                               stars=0.0, clouds=1.2, cloud_tint=(1.0, 0.7059, 0.3529, 0.55), birds=3,
                               world_grade=(1.1, 0.97, 0.8), haze=(0.62, 0.45, 0.35), skyline_grade=(1.2, 0.95, 0.8),
                               motes=1, mote_count=30, landmark=0),
        "minarets": lambda: look("minarets", sky_top="#161c38", sky_mid="#4a3f6e", sky_horizon="#d98e6e",
                                 celestial_height=-0.025, celestial_x=0.5, celestial_color="#e98a5a", stars=0.5, clouds=0.7,
                                 cloud_tint=(0.5569, 0.5255, 0.6902, 0.3), birds=2, world_grade=(0.94, 0.92, 1.02),
                                 haze=(0.4, 0.33, 0.48), skyline_grade=(0.95, 0.9, 1.05), motes=0, mote_count=0, landmark=1),
    }
    variant = 0
    base_key = key
    if key in authored:
        lk = authored[key]()
    else:
        base_key = key
        if key.endswith("_xx"):
            base_key = key[:-3]
            variant = 2
        elif key.endswith("_x"):
            base_key = key[:-2]
            variant = 1
        lk = dict(LOOKS[base_key])
    if variant > 0:
        # Same palette family, slightly shifted light and sky dwellers.
        lk["celestial_x"] = max(0.18, min(0.86, lk["celestial_x"] + (0.08 if variant == 1 else -0.07)))
        lk["celestial_height"] = round(lk["celestial_height"] + (0.025 if variant == 1 else -0.015), 3)
        lk["clouds"] = round(min(1.6, lk["clouds"] + 0.15 * variant), 2)
        lk["birds"] = max(0, lk["birds"] + (-1 if variant == 1 else 1))
        if lk["stars"] > 0.2:
            lk["stars"] = round(min(1.5, lk["stars"] + 0.1), 2)
    lk["mood"] = "%s_%02d_%s" % (city, n, base_key)
    if n == 5 and city == "sarajevo":
        lk["mood"] = "lanterns"
        lk["destination"] = 0
    elif n == 20 and city == "sarajevo":
        lk["mood"] = "farewell"
        lk["destination"] = 1
        lk["landmark"] = 2
    else:
        lk["destination"] = 1 if n == 20 else 0
    return lk


# ---------------------------------------------------------------------------
# Resource writers
# ---------------------------------------------------------------------------
def fnum(v, digits=4):
    s = ("%." + str(digits) + "f") % v
    if "." in s:
        s = s.rstrip("0")
        if s.endswith("."):
            s += "0"
    return s


def hexcol(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def gcol(rgb, alpha=None):
    if alpha is None:
        return "Color(%s, %s, %s, 1)" % (fnum(rgb[0]), fnum(rgb[1]), fnum(rgb[2]))
    return "Color(%s, %s, %s, %s)" % (fnum(rgb[0]), fnum(rgb[1]), fnum(rgb[2]), fnum(alpha))


def level_tres(city, n, steps, goals, facades, mood_look, intro_relief, milestone, reward):
    level_id = "%s_%02d" % (city, n)
    route_id = "journey_" + level_id
    used_roofs = sorted(set(s[0] for s in steps))
    rid = {r: "r%d_%s" % (i, r) for i, r in enumerate(used_roofs)}
    lines = []
    ext = [
        '[ext_resource type="Script" path="res://scripts/journey/journey_level.gd" id="1_level"]',
        '[ext_resource type="Script" path="res://scripts/journey/journey_atmosphere.gd" id="5_atm"]',
        '[ext_resource type="Script" path="res://scripts/journey/journey_objective.gd" id="2_goal"]',
        '[ext_resource type="Script" path="res://scripts/gameplay/route_def.gd" id="3_route"]',
        '[ext_resource type="Script" path="res://scripts/gameplay/route_step.gd" id="4_step"]',
    ]
    for r in used_roofs:
        ext.append('[ext_resource type="Resource" path="res://resources/rooftops/%s.tres" id="%s"]' % (r, rid[r]))
    subs = []
    for i, (roof, d, gap) in enumerate(steps):
        subs.append('[sub_resource type="Resource" id="s%d"]\nscript = ExtResource("4_step")\nrooftop = ExtResource("%s")\ndirection = Vector2i(%d, %d)\ngap = %s'
                    % (i, rid[roof], d[0], d[1], fnum(gap, 2)))
    step_refs = ", ".join('SubResource("s%d")' % i for i in range(len(steps)))
    subs.append('[sub_resource type="Resource" id="route"]\nscript = ExtResource("3_route")\nid = &"%s"\ndisplay_name = "%s %02d"\nsteps = Array[ExtResource("4_step")]([%s])'
                % (route_id, city.capitalize(), n, step_refs))
    for i, (kind, target) in enumerate(goals):
        subs.append('[sub_resource type="Resource" id="g%d"]\nscript = ExtResource("2_goal")\nkind = %d\ntarget = %d' % (i, kind, target))
    lk = mood_look
    atm = [
        '[sub_resource type="Resource" id="atm"]',
        'script = ExtResource("5_atm")',
        'mood = "%s"' % lk["mood"],
        'sky_top = %s' % gcol(hexcol(lk["sky_top"])),
        'sky_mid = %s' % gcol(hexcol(lk["sky_mid"])),
        'sky_horizon = %s' % gcol(hexcol(lk["sky_horizon"])),
        'celestial = %d' % lk["celestial"],
        'celestial_height = %s' % fnum(lk["celestial_height"]),
        'celestial_x = %s' % fnum(lk["celestial_x"]),
        'celestial_scale = %s' % fnum(lk["celestial_scale"]),
        'celestial_color = %s' % gcol(hexcol(lk["celestial_color"])),
        'stars = %s' % fnum(lk["stars"]),
        'clouds = %s' % fnum(lk["clouds"]),
        'cloud_tint = %s' % gcol(lk["cloud_tint"][:3], lk["cloud_tint"][3]),
        'birds = %d' % lk["birds"],
        'world_grade = %s' % gcol(lk["world_grade"], 1.0),
        'haze = %s' % gcol(lk["haze"], 1.0),
        'skyline_grade = %s' % gcol(lk["skyline_grade"], 1.0),
        'motes = %d' % lk["motes"],
        'mote_count = %d' % lk["mote_count"],
        'landmark = %d' % lk["landmark"],
        'destination = %d' % lk["destination"],
    ]
    subs.append("\n".join(atm))
    head = '[gd_resource type="Resource" script_class="JourneyLevel" load_steps=%d format=3]' % (len(ext) + len(subs) + 1)
    fac = ", ".join(str(f) for f in facades)
    body = [
        '[resource]',
        'script = ExtResource("1_level")',
        'id = &"%s"' % level_id,
        'city = "%s"' % city,
        'number = %d' % n,
        'title_key = "journey.%s.%02d.title"' % (city, n),
        'story_key = "journey.%s.%02d.story"' % (city, n),
        'route = SubResource("route")',
        'objectives = Array[ExtResource("2_goal")]([%s])' % ", ".join('SubResource("g%d")' % i for i in range(len(goals))),
        'facades = PackedInt32Array(%s)' % fac,
        'intro_relief = %s' % ("true" if intro_relief else "false"),
        'atmosphere = SubResource("atm")',
        'milestone = %s' % ("true" if milestone else "false"),
        'reward_postcard = "%s"' % reward,
    ]
    return head + "\n\n" + "\n".join(ext) + "\n\n" + "\n\n".join(subs) + "\n\n" + "\n".join(body) + "\n"


def chapter_tres(city):
    ext = ['[ext_resource type="Script" path="res://scripts/journey/journey_chapter.gd" id="1_chapter"]',
           '[ext_resource type="Script" path="res://scripts/journey/journey_level.gd" id="2_level"]']
    for n in range(1, SLOTS + 1):
        ext.append('[ext_resource type="Resource" path="res://resources/journey/%s/level_%02d.tres" id="l%d"]' % (city, n, n))
    refs = ", ".join('ExtResource("l%d")' % n for n in range(1, SLOTS + 1))
    body = [
        '[resource]',
        'script = ExtResource("1_chapter")',
        'city = "%s"' % city,
        'title_key = "journey.chapter.%s"' % city,
        'levels = Array[ExtResource("2_level")]([%s])' % refs,
    ]
    head = '[gd_resource type="Resource" script_class="JourneyChapter" load_steps=%d format=3]' % (len(ext) + 1)
    return head + "\n\n" + "\n".join(ext) + "\n\n" + "\n".join(body) + "\n"


def postcard_tres(pid, city, stamp_value, stamp_motif, stamp_color, sky_top, sky_horizon, moon):
    head = '[gd_resource type="Resource" script_class="PostcardDef" load_steps=2 format=3]'
    return (head + '\n\n[ext_resource type="Script" path="res://scripts/journey/postcard_def.gd" id="1_def"]\n\n'
            '[resource]\nscript = ExtResource("1_def")\nid = "%s"\ncity = "%s"\ngreeting_key = "postcard.greeting"\n'
            'city_key = "postcard.%s.city"\ntitle_key = "postcard.%s.title"\nletter_key = "postcard.%s.letter"\n'
            'from_key = "postcard.%s.from"\npostmark_key = "postcard.%s.postmark"\nstamp_value = "%s"\n'
            'stamp_motif = %d\nstamp_color = %s\nsky_top = %s\nsky_horizon = %s\nmoon = %s\n'
            % (pid, city, city, city, city, city, city, stamp_value, stamp_motif, gcol(stamp_color, 1.0),
               gcol(sky_top, 1.0), gcol(sky_horizon, 1.0), "true" if moon else "false"))


# ---------------------------------------------------------------------------
# Locale updates
# ---------------------------------------------------------------------------
POSTCARDS = {
    "istanbul": {
        "title": ("Greetings from Istanbul", "Pozdrav iz Istanbula"),
        "city": ("ISTANBUL", "ISTANBUL"),
        "letter": (
            "Hello from the rooftops of Istanbul! The gulls follow me from dome to dome while ferries hum across the Bosphorus. I drank tea from a tiny glass on a rooftop and watched the minarets turn pink. Tomorrow the road turns west, toward Paris.",
            "Pozdrav s krovova Istanbula! Galebovi me prate s kupole na kupolu dok trajekti bruje preko Bosfora. Popio sam čaj iz male čaše na krovu i gledao kako minareti postaju ružičasti. Sutra put skreće na zapad, prema Parizu.",
        ),
        "from": ("— with love, from the domes", "— s ljubavlju, s kupola"),
        "postmark": ("ISTANBUL · GALATA", "ISTANBUL · GALATA"),
    },
    "paris": {
        "title": ("Greetings from Paris", "Pozdrav iz Pariza"),
        "city": ("PARIS", "PARIS"),
        "letter": (
            "Hello from the rooftops of Paris! The Eiffel Tower sparkles on the hour and the zinc roofs shine like mirrors after the rain. I shared a warm baguette with a girl in a red scarf and watched the snow settle on Notre-Dame. Wherever the rooftops lead next, I will write again.",
            "Pozdrav s krovova Pariza! Ajfelov toranj svjetluca na pun sat, a cinkani krovovi sjaje kao ogledala poslije kiše. Podijelio sam toplu bagetu s djevojčicom u crvenoj marami i gledao kako snijeg pada na Notre-Dame. Kud god krovovi dalje vode, pisat ću ponovo.",
        ),
        "from": ("— with love, from the tower", "— s ljubavlju, s tornja"),
        "postmark": ("PARIS · MONTMARTRE", "PARIS · MONTMARTRE"),
    },
}

EXTRA_KEYS = {
    "journey.chapter_complete": ("%s chapter complete", "Poglavlje %s završeno"),
    "journey.map_subtitle": ("Chapter %s · %s", "Poglavlje %s · %s"),
    "journey.chapter_locked": ("Finish the %s chapter to open this city.", "Završi poglavlje %s da otvoriš ovaj grad."),
    "journey.coming": ("%d more levels are on their way.", "Još %d nivoa je na putu."),
    "journal.sealed": ("Finish “%s” to receive this postcard.", "Završi „%s“ da dobiješ ovu razglednicu."),
    "postcard.caption": ("Postcard · %s", "Razglednica · %s"),
    "menu.journey_progress": ("Journey · %d / %d stars · %d / %d levels", "Putovanje · %d / %d zvjezdica · %d / %d nivoa"),
}


def update_locales():
    for lang_i, lang in enumerate(("en", "bs")):
        path = os.path.join(ROOT, "localization", "%s.json" % lang)
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        for city in CITY_ORDER:
            for n, entry in enumerate(CONTENT[city], start=1):
                title = entry[0 if lang_i == 0 else 1]
                story = entry[2 if lang_i == 0 else 3]
                memory = entry[4 if lang_i == 0 else 5]
                data["journey.%s.%02d.title" % (city, n)] = title
                data["journey.%s.%02d.story" % (city, n)] = story
                data["journal.memory.%s_%02d" % (city, n)] = memory
        for city, pc in POSTCARDS.items():
            for field in ("title", "city", "letter", "from", "postmark"):
                data["postcard.%s.%s" % (city, field)] = pc[field][lang_i]
        for key, vals in EXTRA_KEYS.items():
            data[key] = vals[lang_i]
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent="\t")
            f.write("\n")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def build_all():
    result = {}
    for city in CITY_ORDER:
        rng = random.Random("krovovi-journey-" + city)
        levels = []
        for n in range(1, SLOTS + 1):
            jumps = JUMPS_BY_LEVEL[n - 1]
            style = STYLE_SCHEDULE[city][n - 1]
            fixed = SARAJEVO_FIXED.get(n) if city == "sarajevo" else None
            if fixed is not None:
                steps = [(r, d, g) for r, d, g in fixed["steps"]]
                goals = fixed["goals"]
                facades = list(fixed["facades"])
                if city == "sarajevo" and n in SARAJEVO_FIXED_ATMOS:
                    look_key = SARAJEVO_FIXED_ATMOS[n]
                else:
                    look_key = LOOK_SCHEDULE[city][n - 1]
            else:
                steps = gen_route(rng, n, jumps, style)
                goals = gen_goals(n, jumps)
                if city == "sarajevo":
                    facades = []
                    for r, _d, _g in steps:
                        f = FACADE_OF[r]
                        if f in (1,) and rng.random() < 0.25:
                            f = 0
                        facades.append(f)
                else:
                    facades = [0] * len(steps)
                look_key = LOOK_SCHEDULE[city][n - 1]
            assert len(steps) - 1 == jumps, (city, n, len(steps) - 1, jumps)
            warns = validate_steps(steps)
            if warns:
                raise RuntimeError("%s_%02d invalid: %s" % (city, n, "; ".join(warns)))
            intro = (n == 1)
            milestone = n in MILESTONES
            reward = ("%s_letter" % city) if n == 20 else ""
            lk = resolve_look(city, n, look_key)
            if lk["destination"] != (1 if n == 20 else 0):
                raise RuntimeError("destination mismatch %s_%02d" % (city, n))
            grade = lk["world_grade"]
            if min(grade) < 0.78 or max(grade) > 1.15:
                raise RuntimeError("world grade out of range %s_%02d: %s" % (city, n, grade))
            if lk["mote_count"] > 40:
                raise RuntimeError("too many motes %s_%02d" % (city, n))
            levels.append({"n": n, "steps": steps, "goals": goals, "facades": facades, "look": lk,
                           "intro": intro, "milestone": milestone, "reward": reward, "style": style})
        moods = [lv["look"]["mood"] for lv in levels]
        assert len(set(moods)) == len(moods), "duplicate moods in " + city
        result[city] = levels
    all_moods = [lv["look"]["mood"] for c in CITY_ORDER for lv in result[c]]
    assert len(set(all_moods)) == len(all_moods), "duplicate moods across chapters"
    return result


def write_all(result):
    for city in CITY_ORDER:
        folder = os.path.join(ROOT, "resources", "journey", city)
        os.makedirs(folder, exist_ok=True)
        for lv in result[city]:
            # Sarajevo 1-4 are the handcrafted opening levels; leave them as authored.
            if city == "sarajevo" and lv["n"] <= 4:
                continue
            text = level_tres(city, lv["n"], lv["steps"], lv["goals"], lv["facades"], lv["look"],
                              lv["intro"], lv["milestone"], lv["reward"])
            with open(os.path.join(folder, "level_%02d.tres" % lv["n"]), "w", encoding="utf-8") as f:
                f.write(text)
        with open(os.path.join(folder, "chapter.tres"), "w", encoding="utf-8") as f:
            f.write(chapter_tres(city))
    pc_dir = os.path.join(ROOT, "resources", "journey", "postcards")
    with open(os.path.join(pc_dir, "istanbul_letter.tres"), "w", encoding="utf-8") as f:
        f.write(postcard_tres("istanbul_letter", "istanbul", "30", 2,
                              hexcol("#a0524a") + (1.0,), hexcol("#17214a"), hexcol("#eb9e75"), True))
    with open(os.path.join(pc_dir, "paris_letter.tres"), "w", encoding="utf-8") as f:
        f.write(postcard_tres("paris_letter", "paris", "35", 3,
                              hexcol("#5d6aa2") + (1.0,), hexcol("#1a1f42"), hexcol("#b89ec2"), True))
    update_locales()


def main():
    check_only = "--check" in sys.argv[1:]
    result = build_all()
    for city in CITY_ORDER:
        counts = [len(lv["steps"]) - 1 for lv in result[city]]
        looks = [lv["look"]["mood"] for lv in result[city]]
        print("%-9s levels=%d jumps=%s" % (city, len(result[city]), counts))
        print("          looks=%s" % ", ".join(looks[:5] + ["..."] + looks[-1:]))
    if check_only:
        print("check only: all 60 levels valid")
    else:
        write_all(result)
        print("wrote 60 levels, 3 chapters, 2 postcards and en/bs locale strings")


if __name__ == "__main__":
    main()
