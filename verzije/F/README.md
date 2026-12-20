# KROVOVI · F · Trag šapa

Ova samostalna proba razvija šest sarajevskih nivoa iz E+. Pokreni `KROVOVI-Trag-sapa.html` u pregledniku s WebGL 2 ili u Godotu 4.8 otvori `proba/project.godot`. Igra počinje na šestom nivou **Mače na kuli**. Možeš igrati mišem, prstom ili tastaturom.

## Bez donje trake

Kratkim dodirima pomjeri mačku do ivice. Drži prst da vidiš gdje vodi skok. Šapa prati mjesto doskoka, a vanjski krug na krovu se sužava kako se približavaš sredini. Pusti čim šapa pozlati i pojavi se **Pusti!**. Tirkizna poruka **Pusti za ribicu!** znači ulov. Crvena putanja upozorava na pad. U pauzi možeš sakriti tačkice i zadržati znakove na samom krovu.

Za mače su potrebne tri od četiri ribice u jednom pokušaju. Ako uspiješ, u idućoj partiji igraš s tim mačetom. Izbor traje dok je igra otvorena.

- **Mali skok** pomjera mačku po krovu bez bodova, bez potrošnje šape i bez prekida niza. Brz dodir na samoj ivici završava na istom mjestu. Dužim držanjem možeš preskočiti razmak ili pasti u njega. Sljedeći skok polazi s mjesta na kojem je mačka stala.
- **Ulov s ruba** dobijaš kad izvedeš savršen skok s ivice na krov s ribicom. Tako jednim skokom dobiješ ribicu i savršen doskok.
- **Mačji zalet** se puni s tri uzastopna savršena doskoka ako su preostala najmanje dva krova. Kad oko mačke zasjaju iskre, povuci prst ili miš prema gore pa pusti. Mačka automatski cilja sredinu drugog krova i pokupi ribicu s preskočenog krova ako je tamo ima. Običan skok čuva zalet. Možeš pripremiti i sljedeći skok dok mačka leti.
- **Jedan spas po pokušaju** vrijedi kad se mačka uhvati za vanjsku ivicu ciljnog krova. U letu se pojavi upozorenje. Kad mačka visi, dodirni ponovo dok se krug ne isprazni. Ako već držiš, prvo pusti. Prvi put imaš 2,2 s, a svaki sljedeći put u toj sesiji 1,05 s. Spas daje jedan bod i prekida niz. Veliki promašaj je pad.
- **Vježba** vodi kroz mali skok, hvatanje ivice, zalet i savršen skok. Prva dva skoka imaju zadatu dužinu. Mačka čeka dodir na ivici, a posljednji skok zadržava zlatnu šapu dok ne pustiš prst. Vježba ne otključava mačiće.

| Tipka | Radnja |
|---|---|
| Razmaknica | Dodir, držanje ili spas |
| Strelica gore | Zalet kad je spreman |
| V | Uđi u vježbu ili se vrati u igru |
| P ili Esc | Pauza i izbor nivoa |
| 1–6 ili N | Izbor nivoa ili idući nivo |
| R | Ponovi pokušaj |
| G | Sakrij ili prikaži tačkastu putanju |
| M | Uključi ili isključi zvuk |

## Odluke u prototipu

- `proba/trag.gd` računa putanju za prikaz i odraz iz iste tačke na stvarnoj površini krova. Kod malog skoka domet je nula krovova, kod običnog jedan, a kod zaleta dva. Za dodir do 0,17 s pomak se ograničava do ruba. Savršen skok s posljednjih 0,08 prostornih jedinica nosi i ribicu ako je ima.
- Obični skok koristi visine iz E+. Udaljenost napreduje sporije u zoni savršenog doskoka i ribice da igrač stigne reagovati na promjenu boje i zvuk. Vrijeme se u tim zonama produžava za 0,15 s i 0,095 s. Nakon puštanja mačka slijedi balističku putanju.
- `proba/zalet.gd` vodi zalet, spašavanje i zlatni trag. `proba/mahala.gd` vodi kameru, vidljivost, mače i ribice. `proba/ritam.gd` prenosi dodir iz leta. `proba/proba.gd` crta oznake, putanju i menije. `scripts/gameplay/input_controller.gd` prati prvi aktivni prst ili miš i prosljeđuje pomak bez dodatnog dodira.
- Zalet se aktivira svjesnom gestom. Savršen doskok i ulov s ruba mogu se povezati, a igrač može birati brzu direktnu putanju ili kraći zalet s ivice.

## Ponovna izrada

Uz Godot 4.8 s predloškom za Web i Python 3 pokreni `sh OBNOVI.sh` u ovom direktoriju. Ako Godot nije na putanji, postavi `GODOT_BIN` na izvršnu datoteku Godota. Skripta uvozi projekat, provjerava ranije verzije i F te pravi `demo.html`. Web izdanje koristi WebGL 2 i DecompressionStream.

Test za F može se pokrenuti nakon uvoza projekta.

```sh
godot --headless --path proba --fixed-fps 60 probe_tests/trail.tscn
```

Testovi simuliraju 30, 60 i 120 sličica u sekundi na šest nivoa. Obuhvataju putanje, male skokove do granice krova, savršene doskoke, ribice, zalet u letu, spašavanje, pauzu, prekid dodira, novi pokušaj, vježbu i uspješan završetak.
