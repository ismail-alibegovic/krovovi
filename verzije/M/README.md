# KROVOVI · M · U trku

Otvori **KROVOVI-U-trku.html** u novijem pregledniku s podrškom za WebGL 2 i DecompressionStream. Igra je u jednoj datoteci i radi lokalno. Za uređivanje u Godotu 4.8 otvori **proba/project.godot**.

## Trk

Dodirni ekran ili pritisni razmaknicu za početak. Mačka odmah trči prema ivici. Dodirni opet kada dođe na zlatne crte. Pritisak određuje mjesto odraza. Puštanje prsta nema utjecaja na skok. Nakon doskoka trk se nastavlja sam.

Rani skok može završiti bliže rubu. Ako se mačka uhvati šapama, dodirni ekran za spas jednom po pokušaju. Ako zakasniš, pretrčat će ivicu. Ritam zavisi od dužine zaleta i nivoa.

Na krovu s ribicom savršen skok donosi ulov. Tri savršena zaredom pokreću automatski skok preko dva krova kada ima dovoljno prostora. Pokupiš i ribice s oba krova. Za mače trebaju tri ribice, a za zlatnu šapu i niz od tri savršena doskoka. Napredak ostaje dok je igra otvorena.

Vježba uspori trk i zaustavi mačku na zlatu do dodira. Ne dodjeljuje nagrade. Vrati se tipkom V ili dugmetom Igra. Načini Ritam i Luk iz ranije verzije dostupni su za poređenje i imaju svoju vježbu.

| Tipka | Radnja |
|---|---|
| Razmaknica | Početak trka, skok ili spas |
| A, S, D | Trk, Ritam, Luk |
| P ili Escape | Pauza |
| 1–6 ili N | Izbor nivoa ili prelazak na sljedeći |
| V | Vježba ili povratak u igru |
| Enter | Istaknuta radnja na kraju pokušaja ili nastavak iz pauze |
| R | Ponovi pokušaj |
| M | Zvuk |

## Tehničke odluke

Sva tri načina koriste šest ruta i razmake iz verzije I, isti obračun doskoka, spašavanja i bodova. U skripti proba/odraz.gd zalet nastaje nakon upisa bodova za treći doskok u istom koraku simulacije. Nema odbrojavanja. Ulaz prije tog doskoka i priprema nakon odraza obrađuju se odvojeno.

Trk u skripti proba/trka.gd mjeri preostalu dužinu krova pri svakom doskoku. Na osnovu iste pozicije određuje oznaku na krovu i domet odraza. Pokrete nogu izvodi postojeća proceduralna mačka iz projekta. Prethodni način U letu dostupan je samo u regresijskim provjerama.

## Ponovna izrada

Potrebni su Godot 4.8 s predloškom za web i Python 3. U raspakovanom direktoriju pokreni

    sh OBNOVI.sh

Ako Godot nije na putanji, postavi GODOT_BIN na njegovu izvršnu datoteku. Skripta uvozi projekat, pokreće provjere i izrađuje demo.html. Za izdvojenu provjeru nakon uvoza pokreni

    godot --headless --path proba --fixed-fps 60 probe_tests/progression.tscn

Provjera simulira 30, 60 i 120 sličica u sekundi. Obuhvata tri načina skakanja, završavanje nivoa, tačan trenutak automatskog odraza, domet, prekid niza, dodatne dodire, pauzu, ulov, spašavanje i povratak iz vježbe.
