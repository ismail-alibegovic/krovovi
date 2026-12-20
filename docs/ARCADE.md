# KROVOVI · Trideset sekundi

Otvori `scenes/arcade.tscn` u Godotu 4.8 i pritisni F6. Početna scena glavne igre ostaje ista.

| Tipka | Proba | Kontrole |
|---|---|---|
| 1 | N · Parkour | Dodir za odraz, još jedan za dupli skok. Kad mačka uhvati zid, dodirni za spas. Kosi crijep ubrzava trk, a dimnjak odbija mačku. |
| 2 | O · Slingshot | Povuci ulijevo i dolje, pa pusti. U letu ponovi pokret kako bi pripremio sljedeći skok. Zadnji važeći potez zamjenjuje pripremljeni skok. |
| 3 | P · Reflex | Drži lijevu ili desnu stranu ekrana. Mačka odskače sama. Izbjegavaj crvene šiljke. |

Razmaknica pokreće skok ili spas u Parkouru i zadani skok u Slingshotu. U Reflexu koristi strelice. P uključuje pauzu, R vraća igru na početak. Izbor probe počinje novi pokušaj. Rekord za svaku probu ostaje dok je scena otvorena.

Runda traje 30 sekundi od prvog poteza. Novi krov donosi dva boda i bonus za niz, do pet bodova po doskoku. Ribica vrijedi tri boda. Pad prekida niz i oduzima sekundu. Za poređenje probaj po tri runde i zabilježi koliko brzo shvatiš komande, gdje izgubiš ritam i koju bi igru odmah ponovio. Bodovi se razlikuju među probama.

## Izrada i provjera

Iz korijena projekta uz Godot 4.8 na putanji pokreni

    godot --headless --import
    godot --headless --fixed-fps 60 tests/arcade.tscn
    godot scenes/arcade.tscn
    python3 tools/arcade/build.py

Za posljednju komandu potrebni su Python 3.10 ili noviji i Godotov Web predložak. Varijabla GODOT_BIN može sadržavati putanju do izvršne datoteke. Rezultat je `builds/tmp/KROVOVI-NOP.html` za preglednike koji podržavaju WebGL 2 i DecompressionStream. Možeš zadati drugu izlaznu putanju kao prvi argument.

Simulacija u `scripts/arcade/run.gd` koristi korake od 1/120 sekunde za sva tri načina. Prikaz i unos odvojeni su u `arcade.gd`. Test provjerava skokove na 30, 60 i 120 sličica u sekundi te rubne slučajeve sudara. Skripta za web izvozi privremenu kopiju projekta sa zasebnom početnom scenom. Prototipovi ne upisuju rezultate u rang-listu glavne igre.
