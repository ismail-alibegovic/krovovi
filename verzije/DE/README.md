# KROVOVI · Tri ribice

U Godotu 4.8 otvori `proba/project.godot` i pokreni glavnu scenu. Za direktnu igru u pregledniku koristi samostalnu datoteku KROVOVI-Tri-ribice.html.

Igra počinje na **nivou 6, Mače na kuli**, u varijanti E. Mrvica je na zadnjem krovu. Donesi joj tri od četiri ribice u jednom pokušaju. Uspiješ li, u idućem pokušaju u E igraš kao Mrvica. Možeš izabrati i drugi nivo. Nahranjena mačad i izbor lika u ovoj probi traju dok je igra otvorena.

Drži prst ili lijevu tipku miša iznad trake. Kad bijela tačka dođe na željenu oznaku, pusti. Tirkizna ribica znači ulov, zlatni romb savršen doskok. Već u letu možeš ponovo držati za sljedeći skok. Jedan pripremljeni skok čeka siguran doskok. U letu se pritisak kraći od 0,16 s zanemaruje. Promjena nivoa ili varijante odmah počinje novi pokušaj.

| Tipka | Radnja |
|---|---|
| C | Prethodne blage visine i povezani skokovi |
| D | Kule i nova putanja skoka, bez ribica |
| E | Iste kule, četiri prilike za ulov i mače na cilju |
| 1–6 ili N | Izaberi nivo ili prijeđi na sljedeći |
| Razmaknica | Drži pa pusti za skok |
| R | Novi pokušaj, čak i tokom pada |
| G | Sakrij ili vrati oznake na traci |
| M | Isključi ili uključi zvuk |

## Kako je sastavljena proba

Ovo je samostalna kopija na osnovi revizije `0c9dad0` iz grane `feature/journey-mode`. Ima vlastito ime aplikacije i odvojeno spremanje. Nema objave, oglasa ni slanja rezultata na rang-listu. Uključeni su lokalni resursi za igru i web izvoz.

- `proba/ritam.gd` zadržava prvu probu i pripremu skoka u letu. Stare A i B ostale su za regresijske testove.
- `proba/visine.gd` definiše profile krovova, uticaj visine na snagu i vertikalno kretanje uz konstantno ubrzanje. Putanja se računa pri polijetanju. Pri usponu mačka kasnije prelazi u silaznu pozu. Pri silasku se ranije naginje prema nižem krovu. Testovi provjeravaju i prelazak ivice višeg krova.
- `proba/mahala.gd` povezuje visine, kameru, vidljivost zgrada, ribice i mače. Početak i cilj leta određuju liniju duž koje se mjeri zona ulova. Sljedeći skok polazi s mjesta stvarnog doskoka.
- `proba/ribica.gd` crta ribicu, njenu oznaku i srce. `proba/proba.gd` prikazuje upravljanje i rezultat.
- `proba/resources/journey/sarajevo/level_06.tres` sadrži novu rutu od osam skokova. Poglavlje, lokalizacija i dodatni spratovi u skripti za krovove su dio ove kopije.

## Provjera

Za ponovnu izradu jedne HTML datoteke koristi Godot 4.8 s predloškom za Web i Python 3. U ovom direktoriju pokreni `sh OBNOVI.sh`. Ako Godot nije na putanji, postavi `GODOT_BIN` na izvršnu datoteku Godota. Skripta radi u zasebnoj kopiji i pravi `demo.html`. Koristi noviji preglednik s WebGL 2.

Za pojedinačnu provjeru nakon uvoza projekta možeš pokrenuti sljedeće naredbe.

```sh
godot --headless --path proba --fixed-fps 60 probe_tests/measure.tscn
godot --headless --path proba --fixed-fps 60 probe_tests/sequence.tscn
godot --headless --path proba --fixed-fps 60 probe_tests/hunt.tscn
```

Posljednji test obuhvata 54 skoka, 270 početnih položaja i 126 automatskih prolaza kroz šest nivoa na simuliranih 30, 60 i 120 sličica u sekundi. Provjera uključuje odvojene pokušaje s dvije, tri i četiri ribice, vezane skokove, promjenu lika, pad i ponovno pokretanje. U simulaciji na 60 sličica u sekundi osam savršenih skokova na šestom nivou traje oko 8,50 s u C i 9,47 s u D. Simulacija počinje pripremati skok oko 0,15 s poslije polijetanja. To je provjera mehanike. Za procjenu osjećaja igre potreban je test na telefonu.
